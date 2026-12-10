#include <string.h>
#include "game.h"

#define RUN_SPEED 14.0f
#define CROUCH_SPEED 4.5f
#define GROUND_ACCEL 90.0f
#define STOP_DECEL 70.0f
#define BRAKE_DECEL 45.0f
#define OVERSPEED_DECAY 3.0f
#define OVERSPEED_DRAG 0.06f
#define OVERSPEED_STOP 18.0f
#define GROUND_TURN 6.5f
#define GRAVITY 34.0f
#define JUMP_V 11.5f
#define AIR_JUMP_V 11.0f
#define MAX_AIR_JUMPS 2
#define COYOTE 0.12f
#define JUMP_BUFFER 0.14f
#define BHOP_GRACE 0.15f
#define AIR_CONTROL 3.0f
#define AIR_CAP 1.3f
#define AIR_ACCEL 110.0f
#define AIR_DRAG_FROM 55.0f
#define AIR_DRAG 0.18f
#define MAX_SPEED 150.0f
#define FLOOR_PRESS 1.0f

#define SLIDE_START 16.0f
#define SLIDE_RESTART 0.7f
#define SLIDE_FRICTION 1.2f
#define SLIDE_DRAG 0.06f
#define SLIDE_STEER 2.0f
#define SLIDE_MIN 4.5f
#define SLIDE_HOP_WINDOW 0.35f
#define SLIDE_HOP_PERFECT 0.1f
#define SLIDE_HOP_BONUS 3.4f
#define SLIDE_HOP_JUMP 0.92f

#define DASH_SPEED 38.0f
#define DASH_TIME 0.15f
#define DASH_EXIT 20.0f
#define DASH_JUMP_SPEED 26.0f
#define DASH_JUMP_V 8.5f
#define STAMINA_MAX 3.0f
#define STAMINA_REGEN 1.25f

#define WALL_RAY 1.15f
#define WALL_JUMP_OUT 9.0f
#define WALL_JUMP_V 12.5f
#define WALL_JUMP_BONUS 2.5f

#define WALLRUN_RAY 1.0f
#define WALLRUN_MIN 7.0f
#define WALLRUN_TIME 1.9f
#define WALLRUN_SPEED 15.0f
#define WALLRUN_ACCEL 8.0f
#define WALLRUN_SINK 7.0f
#define WALLRUN_VACCEL 22.0f
#define WALLRUN_JUMP_OUT 10.0f
#define WALLRUN_JUMP_V 10.5f
#define WALLRUN_JUMP_BONUS 2.2f
#define WALLRUN_AIRTIME 0.08f

#define STAND_H 1.8f
#define CROUCH_H 1.0f
#define STEP_H 0.72f
#define EYE_STAND 1.62f
#define EYE_CROUCH 0.8f
#define PAD_LOOK 3.2f
#define HP_MAX 100.0f
#define REGEN_DELAY 3.0f
#define REGEN 22.0f
#define CAM_DIST 3.4f
#define RADIUS 0.4f
#define BASE_FOV 95.0f

Player pl;

static V3 wish_dir(void)
{
	if (!pl.input_on)
		return v3(0, 0, 0);
	float ix = in.lx, iy = in.ly;
	float m = sqrtf(ix * ix + iy * iy);
	if (m < 0.2f)
		return v3(0, 0, 0);
	V3 f = v3(-sinf(pl.yaw), 0, -cosf(pl.yaw));
	V3 r = v3(cosf(pl.yaw), 0, -sinf(pl.yaw));
	V3 w = vsub(vmul(r, ix), vmul(f, iy));
	return hlen(w) > 0.05f ? vnorm(w) : v3(0, 0, 0);
}

static V3 flat_forward(void)
{
	return v3(-sinf(pl.yaw), 0, -cosf(pl.yaw));
}

void end_wallrun_ext(void);

V3 player_forward(void)
{
	float cp = cosf(pl.pitch);
	return v3(-sinf(pl.yaw) * cp, sinf(pl.pitch), -cosf(pl.yaw) * cp);
}

float player_hspeed(void)
{
	return hlen(pl.vel);
}

void player_reset(V3 pos, float yaw)
{
	memset(&pl, 0, sizeof pl);
	pl.pos = pos;
	pl.yaw = yaw;
	pl.stamina = STAMINA_MAX;
	pl.air_jumps = MAX_AIR_JUMPS;
	pl.hp = HP_MAX;
	pl.input_on = 1;
	pl.hurt_t = 9.0f;
	pl.height = STAND_H;
	pl.eye = EYE_STAND;
	pl.eye_target = EYE_STAND;
	pl.fov = BASE_FOV;
	pl.last_pad = -1;
	pl.kick_t = 9.0f;
}

void player_hurt(float amount, V3 push)
{
	if (pl.dead)
		return;
	pl.hp -= amount;
	pl.hurt_t = 0.0f;
	pl.impulse = vadd(pl.impulse, push);
	pl.shake = maxf(pl.shake, 0.25f);
	pl.roll_kick += randr(-1.0f, 1.0f) * 6.0f * PI_F / 180.0f;
	sfx(SFX_HURT, 0.8f, 1.0f);
	plat_rumble(0.8f, 0.4f);
	juice_aberr(0.7f);
	juice_flash(0xFFFF1A0D, 0.22f);
	if (pl.hp <= 0.0f) {
		pl.hp = 0.0f;
		pl.dead = 1;
		pl.input_on = 0;
		pl.sliding = 0;
		pl.wallrunning = 0;
		pl.hook_on = 0;
		sfx(SFX_DEATH, 0.9f, 1.0f);
		juice_impact(0.11f);
		juice_flash(0xFFFF1A0D, 0.5f);
		juice_slowmo(1.2f);
	}
}

void player_hook(V3 point)
{
	pl.hook_on = 1;
	pl.hook_point = point;
	pl.hook_len = vlen(vsub(vadd(pl.pos, v3(0, 1, 0)), point));
	pl.air_jumps = MAX_AIR_JUMPS;
	if (pl.wallrunning)
		end_wallrun_ext();
	pl.dash_t = 0.0f;
	pl.sliding = 0;
	if (pl.on_floor)
		pl.impulse.y += 6.0f;
	if (pl.pos.y < -0.5f || fabsf(pl.pos.x) > HALF || fabsf(pl.pos.z) > HALF) {
		V3 to = vnorm(hflat(vsub(point, pl.pos)));
		pl.impulse = vadd(pl.impulse, vadd(v3(0, 30.0f, 0), vmul(to, 10.0f)));
	}
	pl.fov_kick = maxf(pl.fov_kick, 6.0f);
	fx_burst(point, 0xFF66F2FF, 12, 7.0f, 0.1f, 0.3f);
	sfx(SFX_WALL, 0.6f, 1.6f);
}

void player_unhook(void)
{
	pl.hook_on = 0;
}

static V3 hook_pull(V3 hv, float dt)
{
	V3 v = v3(hv.x, pl.vel.y, hv.z);
	if (pl.dead) {
		player_unhook();
		return hv;
	}
	V3 anchor = vadd(pl.pos, v3(0, 1, 0));
	const float max_v = 36.0f, pull = 46.0f, reel = 11.0f;
	V3 r = vsub(anchor, pl.hook_point);
	float d = vlen(r);
	if (d > 0.01f) {
		V3 n = vmul(r, 1.0f / d);
		if (d > 4.5f) {
			float toward = -vdot(v, n);
			if (toward < max_v)
				v = vsub(v, vmul(n, minf(pull * dt, max_v - toward)));
			pl.hook_len = maxf(minf(pl.hook_len, d) - reel * dt, 3.5f);
		} else {
			pl.hook_len = maxf(minf(pl.hook_len, d), 3.0f);
			v = vmul(v, expf(-4.5f * dt));
		}
		if (d >= pl.hook_len) {
			float out = vdot(v, n);
			if (out > 0.0f)
				v = vsub(v, vmul(n, out));
			v = vsub(v, vmul(n, minf((d - pl.hook_len) * 10.0f, 6.0f) * dt));
		}
	}
	float spd = vlen(v);
	if (spd > max_v * 1.2f)
		v = vmul(v, max_v * 1.2f / spd);
	pl.vel.y = v.y;
	return v3(v.x, 0.0f, v.z);
}

static float plane_vy(V3 hv)
{
	(void)hv;
	return 0.0f;
}

static float bonus(float base, float spd)
{
	return base * 30.0f / (30.0f + spd);
}

static V3 accelerate(V3 hv, V3 dir, float wish_speed, float accel, float dt)
{
	if (vzero(dir))
		return hv;
	float add = wish_speed - vdot(hv, dir);
	if (add <= 0.0f)
		return hv;
	return vmad(hv, dir, minf(accel * wish_speed * dt, add));
}

static V3 ground_move(V3 hv, V3 wish, float dt)
{
	if (pl.sliding) {
		float s = hlen(hv);
		if (s > 0.0f)
			hv = vmul(hv, maxf(s - (SLIDE_FRICTION + s * SLIDE_DRAG) * dt, 0.0f) / s);
		if (!vzero(wish) && hlen(hv) > 0.5f && vdot(hv, wish) > -0.3f) {
			float a = signed_angle_y(hv, wish);
			hv = rot_y(hv, clampf(a, -SLIDE_STEER * dt, SLIDE_STEER * dt));
		}
		if (hlen(hv) < SLIDE_MIN)
			pl.sliding = 0;
		return hv;
	}
	float top = pl.crouched ? CROUCH_SPEED : RUN_SPEED;
	float spd = hlen(hv);
	if (spd > top + 0.5f) {
		if (pl.ground_t <= BHOP_GRACE)
			return hv;
		if (vzero(wish))
			return vmove_toward(hv, v3(0, 0, 0), (OVERSPEED_STOP + spd * 0.5f) * dt);
		float ang = signed_angle_y(hv, wish);
		if (fabsf(ang) > 2.0f)
			return vmove_toward(hv, v3(0, 0, 0), BRAKE_DECEL * dt);
		hv = rot_y(hv, clampf(ang, -GROUND_TURN * dt, GROUND_TURN * dt));
		return vmul(hv, maxf(spd - (OVERSPEED_DECAY + spd * OVERSPEED_DRAG) * dt, top) / spd);
	}
	if (vzero(wish))
		return vmove_toward(hv, v3(0, 0, 0), STOP_DECEL * dt);
	return vmove_toward(hv, vmul(wish, top), GROUND_ACCEL * dt);
}

static V3 air_move(V3 hv, V3 wish, float dt)
{
	hv = accelerate(hv, wish, RUN_SPEED, AIR_CONTROL, dt);
	if (!vzero(wish)) {
		float add = AIR_CAP - vdot(hv, wish);
		if (add > 0.0f)
			hv = vmad(hv, wish, minf(AIR_ACCEL * dt, add));
	}
	float spd = hlen(hv);
	if (spd > AIR_DRAG_FROM)
		hv = vmul(hv, (spd - (spd - AIR_DRAG_FROM) * AIR_DRAG * dt) / spd);
	return hv;
}

static V3 start_slide(V3 hv, V3 wish)
{
	float spd = hlen(hv);
	V3 dir = spd > 1.0f ? vmul(hv, 1.0f / spd) : (!vzero(wish) ? wish : flat_forward());
	float target = spd;
	if (pl.slide_cd <= 0.0f)
		target = maxf(spd, SLIDE_START);
	pl.sliding = 1;
	pl.slide_t = 0.0f;
	pl.slide_cd = SLIDE_RESTART;
	sfx(SFX_SLIDE, 0.6f, 1.0f);
	return vmul(dir, target);
}

static void end_wallrun(void)
{
	pl.wallrunning = 0;
	pl.last_wall_n = pl.wall_n;
}

void end_wallrun_ext(void)
{
	end_wallrun();
}

static int ray_wall(V3 dir, float length, const float *heights, int nh, V3 *n_out, V3 *p_out)
{
	for (int i = 0; i < nh; i++) {
		V3 from = vadd(pl.pos, v3(0, heights[i], 0));
		float t;
		V3 n;
		if (ray_world(from, dir, length, &t, &n) >= 0 && fabsf(n.y) < 0.35f) {
			*n_out = n;
			if (p_out)
				*p_out = vmad(from, dir, t);
			return 1;
		}
	}
	return 0;
}

static int nearest_wall(V3 *n_out)
{
	static const float hs[2] = {0.6f, 1.3f};
	float best = 1e9f;
	int found = 0;
	for (int i = 0; i < 8; i++) {
		V3 d = rot_y(v3(0, 0, -1), TAU_F * i / 8.0f);
		V3 n, p;
		if (!ray_wall(d, WALL_RAY, hs, 2, &n, &p))
			continue;
		float dist = hlen(vsub(p, pl.pos));
		if (dist < best) {
			best = dist;
			*n_out = n;
			found = 1;
		}
	}
	return found;
}

static V3 ground_jump(V3 hv, int from_dash)
{
	float vy = JUMP_V;
	float spd = hlen(hv);
	if (from_dash) {
		vy = DASH_JUMP_V;
		pl.fov_kick = maxf(pl.fov_kick, 10.0f);
		fx_trick("long jump", 0xFFFFD84D);
	} else if (pl.sliding) {
		vy *= SLIDE_HOP_JUMP;
		if (pl.slide_t <= SLIDE_HOP_WINDOW && spd > 2.0f) {
			int perfect = pl.slide_t <= SLIDE_HOP_PERFECT;
			float gain = bonus(SLIDE_HOP_BONUS, spd) * (perfect ? 1.0f : 0.5f);
			hv = vmul(hv, (spd + gain) / spd);
			pl.fov_kick = maxf(pl.fov_kick, perfect ? 6.0f : 3.0f);
			fx_trick(perfect ? "perfect slide hop" : "slide hop", perfect ? 0xFFFFD84D : 0xFFFFF7E6);
		}
	}
	vy += maxf(plane_vy(hv), 0.0f) * 0.5f;
	pl.sliding = 0;
	pl.coyote = 0.0f;
	pl.vel.y = vy;
	sfx(SFX_JUMP, 0.5f, 1.0f + randr(-0.05f, 0.05f));
	return hv;
}

static V3 air_jump(V3 hv, V3 wish)
{
	pl.air_jumps--;
	float spd = hlen(hv);
	if (!vzero(wish)) {
		V3 dir = wish;
		if (spd > 0.5f) {
			dir = vlerp(vnorm(hv), wish, 0.65f);
			dir = hlen(dir) > 0.1f ? vnorm(dir) : wish;
		}
		hv = vmul(dir, maxf(spd, RUN_SPEED * 0.8f));
	}
	pl.vel.y = AIR_JUMP_V;
	pl.fov_kick = maxf(pl.fov_kick, 4.0f);
	sfx(SFX_AIRJUMP, 0.5f, 1.0f + (MAX_AIR_JUMPS - pl.air_jumps) * 0.12f);
	return hv;
}

static V3 wall_jump(V3 hv, V3 wn)
{
	V3 n = vnorm(hflat(wn));
	float spd = maxf(hlen(hv), RUN_SPEED);
	float into = vdot(hv, n);
	if (into < 0.0f)
		hv = vsub(hv, vmul(n, into));
	V3 dir = vnorm(vmad(hv, n, WALL_JUMP_OUT));
	float gain = bonus(WALL_JUMP_BONUS, spd);
	hv = vmul(dir, spd + gain);
	pl.air_jumps--;
	pl.vel.y = WALL_JUMP_V;
	float target = atan2f(-dir.x, -dir.z);
	pl.turn_left = wrap_pi(target - pl.yaw) * 0.3f;
	V3 right = v3(cosf(pl.yaw), 0, -sinf(pl.yaw));
	pl.roll_kick = signf(vdot(n, right)) * 7.0f * PI_F / 180.0f;
	pl.fov_kick = maxf(pl.fov_kick, 7.0f);
	pl.shake = maxf(pl.shake, 0.1f);
	sfx(SFX_WALL, 0.6f, 1.0f);
	fx_trick("wall jump", 0xFFFFF7E6);
	return hv;
}

static void try_wallrun(V3 hv, V3 wish)
{
	static const float hs[1] = {1.0f};
	float spd = hlen(hv);
	if (spd < WALLRUN_MIN || vzero(wish))
		return;
	V3 d = vmul(hv, 1.0f / spd);
	V3 right = vcross(d, v3(0, 1, 0));
	for (int s = 0; s < 2; s++) {
		float side = s == 0 ? 1.0f : -1.0f;
		V3 n;
		if (!ray_wall(vmul(right, side), RADIUS + WALLRUN_RAY, hs, 1, &n, NULL))
			continue;
		n = vnorm(hflat(n));
		if (!vzero(pl.last_wall_n) && vdot(n, pl.last_wall_n) > 0.9f)
			continue;
		if (fabsf(vdot(d, n)) > 0.8f || vdot(wish, n) > 0.3f)
			continue;
		pl.wallrunning = 1;
		pl.wall_n = n;
		pl.wall_t = 0.0f;
		pl.air_jumps = MAX_AIR_JUMPS;
		pl.vel.y = clampf(pl.vel.y, 2.5f, 12.0f);
		sfx(SFX_WALL, 0.4f, 1.3f);
		return;
	}
}

static V3 wallrun_move(V3 hv, V3 wish, float dt)
{
	static const float hs[1] = {1.0f};
	pl.wall_t += dt;
	V3 n;
	if (!ray_wall(vmul(pl.wall_n, -1.0f), RADIUS + WALLRUN_RAY + 0.3f, hs, 1, &n, NULL)) {
		end_wallrun();
		return hv;
	}
	pl.wall_n = vnorm(hflat(n));
	V3 along = vsub(hv, vmul(pl.wall_n, vdot(hv, pl.wall_n)));
	float spd = hlen(along);
	if (spd < 0.5f) {
		end_wallrun();
		return hv;
	}
	if (spd < WALLRUN_SPEED && vdot(wish, along) > 0.0f)
		spd = minf(spd + WALLRUN_ACCEL * dt, WALLRUN_SPEED);
	if (vdot(wish, along) < -0.5f * hlen(along))
		spd = maxf(spd - BRAKE_DECEL * 0.5f * dt, 0.0f);
	hv = vmul(vnorm(along), spd);
	if ((vdot(wish, pl.wall_n) > 0.5f && pl.wall_t > 0.2f) || pl.wall_t > WALLRUN_TIME || spd < WALLRUN_MIN * 0.6f) {
		end_wallrun();
		return hv;
	}
	float sink = -WALLRUN_SINK * (pl.wall_t / WALLRUN_TIME);
	pl.vel.y = move_toward(pl.vel.y, sink, WALLRUN_VACCEL * dt);
	return vsub(hv, vmul(pl.wall_n, 2.0f));
}

static V3 wallrun_jump(V3 hv, V3 wish)
{
	V3 n = pl.wall_n;
	V3 along = vsub(hv, vmul(n, vdot(hv, n)));
	float spd = maxf(hlen(along), WALLRUN_MIN);
	V3 dir = vnorm(vmad(vmul(vnorm(along), spd), n, WALLRUN_JUMP_OUT));
	if (!vzero(wish)) {
		dir = vnorm(vlerp(dir, wish, 0.25f));
		if (vdot(dir, n) < 0.15f)
			dir = vnorm(vmad(dir, n, 0.15f - vdot(dir, n)));
	}
	float gain = bonus(WALLRUN_JUMP_BONUS, spd);
	hv = vmul(dir, spd + gain);
	end_wallrun();
	pl.vel.y = WALLRUN_JUMP_V;
	V3 right = v3(cosf(pl.yaw), 0, -sinf(pl.yaw));
	pl.roll_kick = -signf(vdot(n, right)) * 4.0f * PI_F / 180.0f;
	pl.fov_kick = maxf(pl.fov_kick, 6.0f);
	sfx(SFX_JUMP, 0.5f, 1.2f);
	return hv;
}

static void land(V3 pre)
{
	float impact = -pre.y;
	if (impact > 22.0f)
		fx_dust(pl.pos, 2.0f + impact * 0.05f);
	pl.land_dip = clampf(impact * 0.01f, 0.0f, 0.35f);
	pl.shake = maxf(pl.shake, clampf((impact - 18.0f) * 0.01f, 0.0f, 0.2f));
	if (impact > 4.0f)
		sfx(SFX_LAND, clampf(impact / 30.0f, 0.2f, 0.9f), 1.0f);
	if (impact > 20.0f)
		plat_rumble(clampf(impact / 60.0f, 0.2f, 0.8f), 0.0f);
	V3 hv = hflat(pl.vel);
	if (pl.input_on && held(BTN_CIRCLE) && hlen(hv) > SLIDE_MIN)
		hv = start_slide(hv, v3(0, 0, 0));
	pl.vel.x = hv.x;
	pl.vel.z = hv.z;
}

static int pad_bounce(V3 pre, const Box *b, int idx)
{
	if (idx == pl.last_pad && pl.pad_cd > 0.0f)
		return 0;
	pl.last_pad = idx;
	pl.pad_cd = 0.35f;
	V3 hv = hflat(pl.vel);
	if (b->pad == PAD_JUMP) {
		pl.vel.y = 0.0f;
		pl.impulse.y += b->power;
		if (b->push > 0.0f)
			pl.impulse = vadd(pl.impulse, vsub(vmul(b->dir, b->push), hv));
		pl.fov_kick = maxf(pl.fov_kick, 10.0f);
	} else if (b->pad == PAD_BOUNCE) {
		float up = maxf(-pre.y * 0.95f, 17.0f);
		pl.vel.y = 0.0f;
		pl.impulse.y += up;
		pl.fov_kick = maxf(pl.fov_kick, 6.0f);
	} else if (b->pad == PAD_BOOST) {
		float along = maxf(vdot(hv, b->dir), RUN_SPEED);
		pl.impulse = vadd(pl.impulse, vsub(vmul(b->dir, along + b->power), hv));
		pl.fov_kick = maxf(pl.fov_kick, 9.0f);
	}
	pl.air_jumps = MAX_AIR_JUMPS;
	pl.stamina = minf(STAMINA_MAX, pl.stamina + 0.5f);
	fx_burst(vadd(pl.pos, v3(0, 0.3f, 0)), b->col, 22, 12.0f, 0.14f, 0.45f);
	juice_aberr(0.4f);
	sfx(SFX_PAD, 0.7f, b->pad == PAD_BOOST ? 1.4f : 1.0f);
	return b->pad != PAD_BOOST;
}

static int ceiling_blocked(void)
{
	float t;
	return ray_world(vadd(pl.pos, v3(0, 0.5f, 0)), v3(0, 1, 0), STAND_H - 0.45f, &t, NULL) >= 0;
}

static void update_shape(void)
{
	int low = pl.sliding || pl.crouched;
	if (!low && pl.height < STAND_H && ceiling_blocked())
		low = 1;
	pl.height = low ? CROUCH_H : STAND_H;
	pl.eye_target = low ? EYE_CROUCH : EYE_STAND;
}

void player_physics(float dt)
{
	int was_floor = pl.on_floor;
	int on_floor = was_floor;
	V3 wish = wish_dir();
	V3 hv = hflat(pl.vel);
	int jp = pl.input_on && pressed(BTN_CROSS);
	int cp = pl.input_on && pressed(BTN_CIRCLE);
	int ch = pl.input_on && held(BTN_CIRCLE);
	int jumped_now = 0;
	if (jp && pl.hook_on)
		player_unhook();

	pl.jump_buf = jp ? JUMP_BUFFER : pl.jump_buf - dt;
	pl.hurt_t += dt;
	if (pl.hurt_t > REGEN_DELAY && !pl.dead)
		pl.hp = minf(HP_MAX, pl.hp + REGEN * dt);
	pl.pad_cd -= dt;
	pl.slide_t += dt;
	pl.slide_cd -= dt;
	if (pl.dash_t <= 0.0f)
		pl.stamina = minf(STAMINA_MAX, pl.stamina + STAMINA_REGEN * dt);

	if (on_floor) {
		pl.coyote = COYOTE;
		pl.air_jumps = MAX_AIR_JUMPS;
		pl.ground_t += dt;
		pl.air_t = 0.0f;
		pl.last_wall_n = v3(0, 0, 0);
		if (pl.wallrunning)
			end_wallrun();
	} else {
		pl.coyote -= dt;
		pl.ground_t = 0.0f;
		pl.air_t += dt;
	}

	if (cp && on_floor && (hlen(hv) > 3.0f || !vzero(wish)))
		hv = start_slide(hv, wish);
	if (cp && pl.wallrunning)
		end_wallrun();
	if (!ch)
		pl.sliding = 0;
	pl.crouched = ch && on_floor && !pl.sliding;

	if (pl.input_on && pressed(BTN_SQUARE) && pl.stamina >= 1.0f) {
		pl.stamina -= 1.0f;
		pl.dash_dir = !vzero(wish) ? wish : flat_forward();
		pl.dash_entry = hlen(hv);
		pl.dash_t = DASH_TIME;
		pl.sliding = 0;
		if (pl.wallrunning)
			end_wallrun();
		pl.fov_kick = maxf(pl.fov_kick, 12.0f);
		player_unhook();
		sfx(SFX_DASH, 0.7f, 1.0f);
		juice_aberr(0.5f);
		fx_burst(vadd(pl.pos, v3(0, 1, 0)), 0xFFCCF2FF, 16, 8.0f, 0.1f, 0.3f);
	}

	if (!on_floor && !pl.wallrunning && pl.dash_t <= 0.0f && pl.air_t > WALLRUN_AIRTIME)
		try_wallrun(hv, wish);

	if (pl.jump_buf > 0.0f) {
		int kind = 0;
		V3 wn = v3(0, 0, 0);
		if (on_floor || pl.coyote > 0.0f)
			kind = 1;
		else if (pl.wallrunning)
			kind = 2;
		else if (pl.air_jumps > 0 && nearest_wall(&wn))
			kind = 3;
		else if (pl.air_jumps > 0)
			kind = 4;
		if (kind) {
			pl.jump_buf = 0.0f;
			jumped_now = 1;
			int from_dash = pl.dash_t > 0.0f;
			if (from_dash) {
				hv = vmul(pl.dash_dir, maxf(pl.dash_entry, DASH_JUMP_SPEED));
				pl.dash_t = 0.0f;
			}
			if (kind == 1)
				hv = ground_jump(hv, from_dash);
			else if (kind == 2)
				hv = wallrun_jump(hv, wish);
			else if (kind == 3)
				hv = wall_jump(hv, wn);
			else
				hv = air_jump(hv, wish);
			on_floor = 0;
		}
	}

	if (!vzero(pl.impulse)) {
		hv = vadd(hv, hflat(pl.impulse));
		if (pl.impulse.y > 0.0f) {
			pl.vel.y = maxf(pl.vel.y, 0.0f) + pl.impulse.y;
			if (on_floor) {
				on_floor = 0;
				pl.coyote = 0.0f;
				jumped_now = 1;
			}
			if (pl.wallrunning)
				end_wallrun();
		} else {
			pl.vel.y += pl.impulse.y;
		}
		pl.impulse = v3(0, 0, 0);
	}

	if (pl.dash_t > 0.0f) {
		pl.dash_t -= dt;
		hv = vmul(pl.dash_dir, maxf(DASH_SPEED, pl.dash_entry));
		pl.vel.y = 0.0f;
		if (pl.dash_t <= 0.0f)
			hv = vmul(pl.dash_dir, maxf(pl.dash_entry, DASH_EXIT));
	} else if (pl.hook_on) {
		hv = air_move(hv, wish, dt);
	} else if (pl.wallrunning) {
		hv = wallrun_move(hv, wish, dt);
	} else if (on_floor) {
		hv = ground_move(hv, wish, dt);
		pl.vel.y = plane_vy(hv) - FLOOR_PRESS;
	} else {
		hv = air_move(hv, wish, dt);
	}

	if (pl.dash_t <= 0.0f && (pl.hook_on || (!pl.wallrunning && !on_floor)))
		pl.vel.y -= GRAVITY * dt;
	if (pl.hook_on && pl.dash_t <= 0.0f)
		hv = hook_pull(hv, dt);

	float spd = hlen(hv);
	if (spd > MAX_SPEED)
		hv = vmul(hv, MAX_SPEED / spd);
	pl.vel.x = hv.x;
	pl.vel.z = hv.z;

	V3 pre = pl.vel;
	Contact ct;
	move_cyl(&pl.pos, &pl.vel, RADIUS, pl.height, dt, (was_floor || on_floor) && !jumped_now, &ct);
	if (ct.stepped > 0.0f && !jumped_now)
		pl.step_smooth = clampf(pl.step_smooth - ct.stepped, -STEP_H, STEP_H);
	pl.on_floor = ct.on_floor && pl.vel.y <= 0.5f;
	if (jumped_now && pl.vel.y > 0.5f)
		pl.on_floor = 0;

	int padded = 0;
	if (ct.on_floor && ct.floor_box >= 0 && boxes[ct.floor_box].pad != PAD_NONE)
		padded = pad_bounce(pre, &boxes[ct.floor_box], ct.floor_box);
	if (!padded) {
		if (pl.on_floor && !was_floor)
			land(pre);
		else if (was_floor && !pl.on_floor && !jumped_now && pl.vel.y > 7.0f)
			pl.fov_kick = maxf(pl.fov_kick, 6.0f);
	}
	update_shape();
}

void player_frame(float dt)
{
	pl.step_smooth = lerpf(pl.step_smooth, 0.0f, damp(8.5f, dt));
	pl.kick_t += dt;
	if (pl.input_on) {
		float lx = in.rx, ly = in.ry;
		float m = sqrtf(lx * lx + ly * ly);
		if (m > 0.12f) {
			float k = (m - 0.12f) / (1.0f - 0.12f) / m;
			lx *= k;
			ly *= k;
			float mm = sqrtf(lx * lx + ly * ly);
			pl.yaw -= lx * mm * PAD_LOOK * dt;
			pl.pitch = clampf(pl.pitch - ly * mm * PAD_LOOK * dt, -1.55f, 1.55f);
		}
		if (pressed(BTN_TRIANGLE))
			pl.cam_target = pl.cam_target > 0.0f ? 0.0f : CAM_DIST;
	}
	if (fabsf(pl.turn_left) > 0.0005f) {
		float step = pl.turn_left * damp(26.0f, dt);
		pl.yaw += step;
		pl.turn_left -= step;
	}
	float spd = player_hspeed();
	pl.max_speed = maxf(pl.max_speed, spd);
	pl.fov_kick = lerpf(pl.fov_kick, 0.0f, damp(6.0f, dt));
	float fov_t = BASE_FOV + clampf((spd - RUN_SPEED) * 0.45f, 0.0f, 32.0f) + pl.fov_kick;
	pl.fov = lerpf(pl.fov, minf(fov_t, 150.0f), damp(8.0f, dt));
	pl.roll_kick = lerpf(pl.roll_kick, 0.0f, damp(6.0f, dt));
	float roll = pl.roll_kick;
	V3 right = v3(cosf(pl.yaw), 0, -sinf(pl.yaw));
	if (pl.wallrunning)
		roll -= signf(vdot(pl.wall_n, right)) * 11.0f * PI_F / 180.0f;
	if (pl.sliding)
		roll += -3.0f * PI_F / 180.0f;
	if (pl.input_on)
		roll -= (fabsf(in.lx) > 0.2f ? in.lx : 0.0f) * 1.2f * PI_F / 180.0f;
	if (pl.dead)
		roll += 0.6f;
	pl.roll = lerpf(pl.roll, roll, damp(10.0f, dt));
	float bob_target = 0.0f;
	if (pl.on_floor && !pl.sliding && spd > 1.0f) {
		pl.bob_t += dt * minf(spd, 20.0f) * 0.85f;
		bob_target = sinf(pl.bob_t) * 0.035f * clampf(spd / RUN_SPEED, 0.0f, 1.0f);
	}
	pl.bob = lerpf(pl.bob, bob_target, damp(14.0f, dt));
	pl.eye = lerpf(pl.eye, pl.dead ? 0.35f : pl.eye_target, damp(pl.dead ? 4.0f : 14.0f, dt));
	pl.land_dip = lerpf(pl.land_dip, 0.0f, damp(9.0f, dt));
	pl.shake = maxf(pl.shake - dt, 0.0f);
	pl.cam_dist = lerpf(pl.cam_dist, pl.cam_target, damp(10.0f, dt));
	if (pl.cam_dist < 0.02f)
		pl.cam_dist = 0.0f;
	V3 hv = hflat(pl.vel);
	float want = 0.0f;
	if (hlen(hv) > 1.5f) {
		want = wrap_pi(atan2f(-hv.x, -hv.z) - pl.yaw);
		if (fabsf(want) > 2.4f && !pl.wallrunning && !pl.sliding)
			want = 0.0f;
	}
	pl.face_yaw = lerp_angle(pl.face_yaw, want, damp(12.0f, dt));
	pl.anim_t += dt * minf(hlen(hv), 20.0f) * 0.6f;
}

void player_camera(Cam *c)
{
	V3 head = vadd(pl.pos, v3(0, pl.eye - pl.land_dip + pl.bob + pl.step_smooth, 0));
	c->yaw = pl.yaw;
	c->pitch = pl.pitch;
	c->roll = pl.roll;
	c->fov = pl.fov;
	V3 sh = v3(randr(-1, 1) * pl.shake * 0.15f, randr(-1, 1) * pl.shake * 0.15f, 0);
	M3 b = m3_mul(m3_yaw(pl.yaw), m3_pitch(pl.pitch));
	c->pos = vadd(head, m3_apply(b, sh));
	if (pl.cam_dist > 0.0f) {
		float k = clampf(pl.cam_dist, 0.0f, 1.0f);
		V3 pivot = vlerp(head, vadd(pl.pos, v3(0, 1.55f + pl.step_smooth, 0)), k);
		V3 off = vadd(vmul(v3(0.6f, 0.35f, 0.0f), clampf(pl.cam_dist / 1.5f, 0.0f, 1.0f)), v3(0, 0, pl.cam_dist));
		V3 to = vadd(pivot, m3_apply(b, off));
		V3 d = vsub(to, pivot);
		float dl = vlen(d);
		if (dl > 1e-3f) {
			V3 dn = vmul(d, 1.0f / dl);
			float t;
			if (ray_world(pivot, dn, dl + 0.25f, &t, NULL) >= 0)
				to = vmad(pivot, dn, minf(maxf(t - 0.3f, 0.0f), dl));
		}
		c->pos = to;
	}
}

void player_draw(void)
{
	if (pl.cam_dist <= 0.6f)
		return;
	float amt = clampf(player_hspeed() / RUN_SPEED, 0.0f, 1.0f);
	if (!pl.on_floor || pl.sliding)
		amt *= 0.3f;
	M3 bb = m3_mul(m3_yaw(pl.yaw + pl.face_yaw), m3_pitch(pl.sliding ? -0.9f : 0.0f));
	float sc = pl.height < STAND_H ? 0.75f : 1.0f;
	uint32_t black = 0xFF090809;
	float kick = clampf(1.0f - pl.kick_t / 0.3f, 0.0f, 1.0f);
	avatar_pose(vadd(pl.pos, v3(0, pl.step_smooth, 0)), bb, sc, black, black, black, 0xFFE6E0CC, 0, pl.anim_t, amt, pl.hook_on ? 0.6f : 0.0f, 0.0f, 0.0f, kick);
}
