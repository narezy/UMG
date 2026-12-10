#include "game.h"

#define RATE 0.105f
#define RANGE 400.0f
#define SPREAD 0.009f
#define ALT_CD 0.85f
#define PELLETS 11
#define ALT_SPREAD 0.065f
#define ALT_PUSH 17.0f

static float cd, alt_cd, recoil, flash_t, sway_x, sway_y;
static V3 last_vel;
float gun_hit_t = 9.0f;
int gun_hit_kill;

void gun_reset(void)
{
	cd = alt_cd = recoil = flash_t = 0.0f;
	gun_hit_t = 9.0f;
}

static M3 aim_basis(void)
{
	return m3_mul(m3_yaw(pl.yaw), m3_pitch(pl.pitch));
}

static V3 vm_point(V3 local)
{
	Cam c;
	player_camera(&c);
	M3 b = r_cam_basis();
	return vadd(c.pos, m3_apply(b, local));
}

static V3 muzzle(void)
{
	if (pl.cam_dist > 0.6f) {
		M3 b = aim_basis();
		return vadd(vadd(pl.pos, v3(0, 1.35f, 0)), m3_apply(b, v3(0.55f, 0.0f, -0.6f)));
	}
	return vm_point(v3(0.24f + sway_x, -0.21f + sway_y + recoil * 0.02f, -0.42f - 0.2f + recoil * 0.05f));
}

typedef struct {
	float dmg;
	V3 push;
	int head;
} HitAcc;

static void fire(int alt)
{
	Cam c;
	player_camera(&c);
	M3 ab = aim_basis();
	V3 fwd = player_forward();
	V3 origin = c.pos;
	if (pl.cam_dist > 0.6f) {
		float t;
		V3 aim_to = vmad(c.pos, fwd, RANGE);
		if (ray_world(c.pos, fwd, RANGE, &t, NULL) >= 0)
			aim_to = vmad(c.pos, fwd, t);
		origin = vadd(pl.pos, v3(0, 1.4f, 0));
		fwd = vnorm(vsub(aim_to, origin));
	}
	V3 from = muzzle();
	HitAcc acc[MAX_ENEMIES];
	for (int i = 0; i < MAX_ENEMIES; i++)
		acc[i] = (HitAcc){0, {0, 0, 0}, 0};
	int n = alt ? PELLETS : 1;
	float spread = alt ? ALT_SPREAD : SPREAD;
	uint32_t tc = alt ? rgbf(1.0f, 0.75f, 0.3f) : rgbf(1.0f, 0.95f, 0.55f);
	for (int i = 0; i < n; i++) {
		V3 dir = vnorm(vadd(fwd, vadd(vmul(ab.x, randn() * spread), vmul(ab.y, randn() * spread))));
		float tw = RANGE, te = RANGE;
		V3 wn;
		int wb = ray_world(origin, dir, RANGE, &tw, &wn);
		int head = 0;
		int ei = enemy_ray(origin, dir, wb >= 0 ? tw : RANGE, &te, &head);
		V3 end;
		if (ei >= 0) {
			end = vmad(origin, dir, te);
			acc[ei].dmg += head ? 2.0f : 1.0f;
			acc[ei].push = vmad(acc[ei].push, dir, alt ? 2.3f : 1.5f);
			acc[ei].head |= head;
			fx_burst(end, rgbf(0.9f, 0.12f, 0.1f), 6, 6.0f, 0.06f, 0.4f);
		} else if (wb >= 0) {
			end = vmad(origin, dir, tw);
			fx_burst(vmad(end, wn, 0.05f), rgbf(0.95f, 0.93f, 0.85f), alt ? 2 : 3, 5.0f, 0.05f, 0.25f);
		} else {
			end = vmad(origin, dir, RANGE);
		}
		if (!alt || i % 3 == 0)
			fx_tracer(from, end, tc, alt ? 0.035f : 0.025f);
	}
	int any = 0, kill = 0, head = 0;
	for (int i = 0; i < MAX_ENEMIES; i++) {
		if (acc[i].dmg <= 0.0f)
			continue;
		V3 push = acc[i].push;
		if (alt)
			push = vadd(push, v3(0, 2.5f * minf(acc[i].dmg, 5.0f), 0));
		any = 1;
		head |= acc[i].head;
		kill |= enemy_hit(i, acc[i].dmg, push, acc[i].head);
	}
	if (any) {
		gun_hit_t = 0.0f;
		gun_hit_kill = kill;
		sfx(head ? SFX_HEAD : SFX_HIT, 0.6f, 1.0f + randr(-0.05f, 0.05f));
	}
	flash_t = 0.05f;
	if (alt) {
		alt_cd = ALT_CD;
		recoil = 2.6f;
		pl.impulse = vadd(pl.impulse, vmul(fwd, -ALT_PUSH));
		pl.shake = maxf(pl.shake, 0.18f);
		pl.fov_kick = maxf(pl.fov_kick, 8.0f);
		if (fwd.y < -0.6f)
			fx_trick("shotgun jump", 0xFFFFD84D);
		sfx(SFX_SHOTGUN, 0.9f, 1.0f);
		plat_rumble(0.7f, 0.5f);
	} else {
		cd = RATE;
		recoil = 1.0f;
		pl.shake = maxf(pl.shake, 0.03f);
		sfx(SFX_SHOT, 0.45f, 1.0f + randr(-0.06f, 0.06f));
		plat_rumble(0.0f, 0.35f);
	}
}

void gun_update(float dt)
{
	cd -= dt;
	alt_cd -= dt;
	gun_hit_t += dt;
	flash_t -= dt;
	recoil = lerpf(recoil, 0.0f, damp(14.0f, dt));
	V3 dv = vsub(pl.vel, last_vel);
	last_vel = pl.vel;
	M3 ab = aim_basis();
	float lx = vdot(dv, ab.x), ly = dv.y;
	sway_x = lerpf(sway_x, clampf(-lx * 0.004f, -0.05f, 0.05f), damp(10.0f, dt));
	sway_y = lerpf(sway_y, clampf(-ly * 0.003f, -0.05f, 0.05f) + pl.bob * 0.5f, damp(10.0f, dt));
	if (!pl.input_on || pl.dead)
		return;
	if (held(BTN_R1) && alt_cd <= 0.0f)
		fire(1);
	else if ((in.r2 > 0.35f || held(BTN_R2)) && cd <= 0.0f && alt_cd < ALT_CD - 0.25f)
		fire(0);
}

void gun_draw(void)
{
	if (pl.cam_dist > 0.6f || pl.dead)
		return;
	M3 b = r_cam_basis();
	float k = recoil;
	V3 base = v3(0.24f + sway_x, -0.21f + sway_y - k * 0.012f, -0.42f + k * 0.05f);
	M3 tilt = m3_mul(b, m3_pitch(k * 0.06f));
	Cam c;
	player_camera(&c);
	V3 o = vadd(c.pos, m3_apply(b, base));
	r_box(o, tilt, v3(0.045f, 0.06f, 0.16f), rgbf(0.2f, 0.21f, 0.27f), R_VM);
	r_box(vadd(o, m3_apply(tilt, v3(0, 0.025f, -0.2f))), tilt, v3(0.022f, 0.022f, 0.1f), rgbf(0.32f, 0.33f, 0.4f), R_VM);
	r_box(vadd(o, m3_apply(tilt, v3(0, -0.09f, 0.06f))), tilt, v3(0.035f, 0.06f, 0.035f), rgbf(0.2f, 0.21f, 0.27f), R_VM);
	r_box(vadd(o, m3_apply(tilt, v3(0, 0.075f, -0.05f))), tilt, v3(0.012f, 0.015f, 0.012f), rgbf(1.0f, 0.42f, 0.38f), R_VM | R_GLOW);
	r_box(vadd(o, m3_apply(tilt, v3(0.01f, -0.12f, 0.08f))), tilt, v3(0.05f, 0.05f, 0.05f), rgbf(1.0f, 0.86f, 0.72f), R_VM);
	if (flash_t > 0.0f) {
		V3 mz = vadd(o, m3_apply(tilt, v3(0, 0.025f, -0.33f)));
		r_box(mz, m3_mul(tilt, m3_roll(randr(0, 1.5f))), v3(0.05f, 0.05f, 0.02f), rgbf(1.0f, 0.9f, 0.5f), R_VM | R_GLOW);
	}
}
