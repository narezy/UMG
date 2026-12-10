#include "game.h"

#define RATE 0.105f
#define RANGE 400.0f
#define SPREAD 0.009f
#define ALT_CD 0.85f
#define PELLETS 11
#define ALT_SPREAD 0.065f
#define ALT_PUSH 17.0f

#define HOOK_RANGE 90.0f
#define HOOK_CD 0.2f
#define KICK_CD 0.42f
#define KICK_POWER 30.0f

static float cd, alt_cd, recoil, flash_t, sway_x, sway_y, hook_cd, kick_cd, rope_t;
static V3 rope_end;
int gun_can_hook;
static V3 last_vel;
float gun_hit_t = 9.0f;
int gun_hit_kill;

void gun_reset(void)
{
	cd = alt_cd = recoil = flash_t = hook_cd = kick_cd = rope_t = 0.0f;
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

static void hook_ray(V3 *o, V3 *f)
{
	Cam c;
	player_camera(&c);
	*f = player_forward();
	*o = c.pos;
	if (pl.cam_dist > 0.6f)
		*o = vmad(c.pos, *f, pl.cam_dist + 0.4f);
}

static int hook_assist(V3 o, V3 fwd, V3 *out)
{
	float best_dot = 0.962f;
	int found = 0;
	for (int i = 0; i < nhook_spots; i++) {
		V3 to = vsub(hook_spots[i], o);
		float d = vlen(to);
		if (d < 3.0f || d > HOOK_RANGE)
			continue;
		float dt = vdot(vmul(to, 1.0f / d), fwd);
		if (dt <= best_dot)
			continue;
		float t;
		V3 dir = vmul(to, 1.0f / d);
		int hit = ray_world(o, dir, d, &t, NULL);
		V3 at = hit >= 0 ? vmad(o, dir, t) : hook_spots[i];
		if (hit < 0 || vlen(vsub(at, hook_spots[i])) < 8.0f) {
			best_dot = dt;
			*out = at;
			found = 1;
		}
	}
	return found;
}

static void hook_fire(void)
{
	hook_cd = HOOK_CD;
	V3 o, f;
	hook_ray(&o, &f);
	float tw = HOOK_RANGE, te = HOOK_RANGE;
	int wb = ray_world(o, f, HOOK_RANGE, &tw, NULL);
	int head;
	int ei = enemy_ray(o, f, wb >= 0 ? tw : HOOK_RANGE, &te, &head);
	sfx(SFX_DASH, 0.35f, 1.8f);
	if (ei >= 0) {
		V3 toward = vadd(vadd(pl.pos, vmul(vnorm(hflat(f)), 3.0f)), v3(0, 1.2f, 0));
		enemy_yank(ei, toward);
		rope_end = vmad(o, f, te);
		rope_t = 0.18f;
		fx_trick("yoink", 0xFF66F2FF);
		return;
	}
	if (wb >= 0) {
		player_hook(vmad(o, f, tw));
		return;
	}
	V3 mag;
	if (hook_assist(o, f, &mag)) {
		player_hook(mag);
		return;
	}
	rope_end = vmad(o, f, 25.0f);
	rope_t = 0.12f;
}

static void kick(void)
{
	kick_cd = KICK_CD;
	pl.kick_t = 0.0f;
	V3 fwd = player_forward();
	V3 center = vadd(pl.pos, v3(0, 1.0f, 0));
	int any = 0;
	for (int i = 0; i < MAX_ENEMIES; i++) {
		Enemy *e = &enemies[i];
		if (!e->used || e->dead)
			continue;
		V3 to = vsub(vadd(e->pos, v3(0, 0.9f, 0)), center);
		float d = vlen(to);
		if (d >= 3.4f + 0.55f || (d >= 1.6f && vdot(vmul(to, 1.0f / maxf(d, 1e-4f)), fwd) <= 0.35f))
			continue;
		any = 1;
		e->kicked = 1;
		if (e->wind > 0.0f) {
			enemy_hit(i, 3.0f, vadd(vmul(fwd, 52.0f), v3(0, 10.0f, 0)), 0);
			fx_burst(vadd(e->pos, v3(0, 1, 0)), 0xFF80FFFF, 30, 18.0f, 0.14f, 0.4f);
			pl.hp = minf(100.0f, pl.hp + 30.0f);
			pl.stamina = 3.0f;
			pl.fov_kick = maxf(pl.fov_kick, 14.0f);
			pl.shake = maxf(pl.shake, 0.35f);
			juice_hitstop(0.14f);
			juice_slowmo(0.35f);
			juice_flash(0xFFD9FFFF, 0.55f);
			juice_aberr(1.6f);
			fx_trick("PARRY!", 0xFF66F2FF);
		} else {
			V3 v = vadd(vadd(vmul(fwd, KICK_POWER), v3(0, 9.0f, 0)), vmul(pl.vel, 0.7f));
			enemy_hit(i, 1.0f, v, 0);
			fx_burst(vadd(e->pos, v3(0, 1, 0)), 0xFFFFFFD9, 14, 10.0f, 0.12f, 0.3f);
		}
	}
	if (any) {
		pl.shake = maxf(pl.shake, 0.2f);
		juice_hitstop(0.07f);
		sfx(SFX_HIT, 0.9f, 0.6f);
		plat_rumble(0.9f, 0.6f);
	} else {
		sfx(SFX_PUNCH, 0.4f, 1.3f);
	}
}

void gun_update(float dt)
{
	cd -= dt;
	alt_cd -= dt;
	gun_hit_t += dt;
	flash_t -= dt;
	recoil = lerpf(recoil, 0.0f, damp(14.0f, dt));
	hook_cd -= dt;
	kick_cd -= dt;
	rope_t -= dt;
	{
		V3 o, f;
		hook_ray(&o, &f);
		float t;
		V3 tmp;
		gun_can_hook = !pl.hook_on && (ray_world(o, f, HOOK_RANGE, &t, NULL) >= 0 || hook_assist(o, f, &tmp));
	}
	V3 dv = vsub(pl.vel, last_vel);
	last_vel = pl.vel;
	M3 ab = aim_basis();
	float lx = vdot(dv, ab.x), ly = dv.y;
	sway_x = lerpf(sway_x, clampf(-lx * 0.004f, -0.05f, 0.05f), damp(10.0f, dt));
	sway_y = lerpf(sway_y, clampf(-ly * 0.003f, -0.05f, 0.05f) + pl.bob * 0.5f, damp(10.0f, dt));
	if (!pl.input_on || pl.dead) {
		player_unhook();
		return;
	}
	int hook_btn = held(BTN_L1) || held(BTN_L2) || in.l2 > 0.35f;
	static int hook_prev;
	if (hook_btn && !hook_prev && hook_cd <= 0.0f)
		hook_fire();
	hook_prev = hook_btn;
	if (pl.hook_on && !hook_btn)
		player_unhook();
	if (pressed(BTN_R3) && kick_cd <= 0.0f)
		kick();
	if (held(BTN_R1) && alt_cd <= 0.0f)
		fire(1);
	else if ((in.r2 > 0.35f || held(BTN_R2)) && cd <= 0.0f && alt_cd < ALT_CD - 0.25f)
		fire(0);
}

static void rope(V3 a, V3 b, float slack)
{
	V3 prev = a;
	for (int i = 1; i <= 6; i++) {
		float t = i / 6.0f;
		V3 p = vlerp(a, b, t);
		p.y -= slack * 4.0f * t * (1.0f - t);
		r_beam(prev, p, 0.022f, 0xFF262433, 0);
		prev = p;
	}
}

void gun_draw_world(void)
{
	V3 from = muzzle();
	if (pl.hook_on) {
		float sl = maxf(0.0f, pl.hook_len - vlen(vsub(from, pl.hook_point)));
		rope(from, pl.hook_point, minf(sl, 3.0f));
		r_box(pl.hook_point, m3_id(), v3(0.12f, 0.12f, 0.12f), 0xFF66F2FF, R_GLOW);
	} else if (rope_t > 0.0f) {
		rope(from, rope_end, 1.2f);
	}
}

void gun_draw(void)
{
	if (pl.cam_dist > 0.6f || pl.dead)
		return;
	{
		M3 b0 = r_cam_basis();
		Cam c0;
		player_camera(&c0);
		if (pl.kick_t < 0.35f) {
			float k = sinf(clampf(pl.kick_t / 0.35f, 0, 1) * PI_F);
			V3 lp = vadd(c0.pos, m3_apply(b0, v3(0.05f, -0.75f + k * 0.45f, -0.25f - k * 0.45f)));
			M3 lb = m3_mul(b0, m3_pitch(0.5f + k * 0.9f));
			r_mesh(r_rounded_box(v3(0.36f, 0.72f, 0.36f), 0.08f, 1), lp, lb, 0xFF090809, R_VM);
		}
		if (pl.hook_on) {
			V3 hp = vadd(c0.pos, m3_apply(b0, v3(-0.28f, -0.2f, -0.5f)));
			r_mesh(r_rounded_box(v3(0.1f, 0.1f, 0.1f), 0.03f, 1), hp, b0, 0xFF090809, R_VM);
		}
	}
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
	r_mesh(r_rounded_box(v3(0.1f, 0.1f, 0.1f), 0.03f, 1), vadd(o, m3_apply(tilt, v3(0.01f, -0.12f, 0.08f))), tilt, 0xFF090809, R_VM);
	if (flash_t > 0.0f) {
		V3 mz = vadd(o, m3_apply(tilt, v3(0, 0.025f, -0.33f)));
		r_box(mz, m3_mul(tilt, m3_roll(randr(0, 1.5f))), v3(0.05f, 0.05f, 0.02f), rgbf(1.0f, 0.9f, 0.5f), R_VM | R_GLOW);
	}
}
