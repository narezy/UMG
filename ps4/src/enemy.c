#include <string.h>
#include <stdio.h>
#include "game.h"

#define S 0.36f
#define E_GRAVITY 34.0f
#define E_SPEED 9.0f
#define E_DMG 12.0f
#define E_HP 3.0f
#define E_RADIUS 0.45f
#define E_HEIGHT 1.9f
#define HEAD_Y (4.0f * S)
#define REACH (1.3f + 0.5f)
#define FLING 9.0f

Enemy enemies[MAX_ENEMIES];

static const char *NICKS[] = {"xX_noob_Xx", "guest_1337", "builderman", "oofer", "bacon_hair", "robloxian", "ez_win", "noob123", "speedrunner", "cool_kid", "bloxxer", "pro_gamer"};

static const uint32_t SKIN = 0xFFF7D140, SHIRT = 0xFF336BE6, PANTS = 0xFF61B84D, EYE = 0xFFFF261A;

static void part(V3 root, M3 bb, M3 rot, V3 pivot, V3 off, V3 size, float sc, uint32_t col, int flags, float radius, int steps)
{
	V3 local = vadd(pivot, m3_apply(rot, off));
	V3 c = vadd(root, m3_apply(bb, vmul(local, sc)));
	M3 b = m3_mul(bb, rot);
	if (steps > 0 && radius > 0.0f)
		r_mesh(r_rounded_box(size, radius, steps), c, m3_scale(b, sc), col, flags);
	else
		r_box(c, b, vmul(size, 0.5f * sc), col, flags);
}

void avatar_pose(V3 root, M3 bb, float sc, uint32_t skin, uint32_t shirt, uint32_t pants, uint32_t eye, int angry, float walk, float amt, float arms, float punch, float flash, float kick)
{
	if (flash > 0.0f) {
		skin = rgb_lerp(skin, 0xFFFFFFFF, flash);
		shirt = rgb_lerp(shirt, 0xFFFFFFFF, flash);
		pants = rgb_lerp(pants, 0xFFFFFFFF, flash);
	}
	float d = r_dist(root);
	int steps = d < 9.0f ? 2 : (d < 32.0f ? 1 : 0);
	float rr = 0.22f * S;
	float sw = sinf(walk) * 0.75f * amt;
	M3 id = m3_id();
	part(root, bb, m3_pitch(sw), v3(-0.5f * S, 2.0f * S, 0), v3(0, -S, 0), v3(S, 2 * S, S), sc, pants, 0, rr, steps);
	part(root, bb, m3_pitch(-sw + kick * 1.6f), v3(0.5f * S, 2.0f * S, 0), v3(0, -S, 0), v3(S, 2 * S, S), sc, pants, 0, rr, steps);
	part(root, bb, id, v3(0, 3.0f * S, 0), v3(0, 0, 0), v3(2 * S, 2 * S, S), sc, shirt, 0, rr, steps);
	part(root, bb, id, v3(0, 4.6f * S, 0), v3(0, 0, 0), v3(1.2f * S, 1.2f * S, 1.2f * S), sc, skin, 0, 0.4f * S, steps);
	float al = arms * 1.45f - sw * (1.0f - arms) + sinf(walk * 0.5f) * 0.08f * arms;
	float ar = arms * 1.45f + sw * (1.0f - arms) + punch * 0.6f;
	part(root, bb, m3_pitch(al), v3(-1.5f * S, 3.75f * S, 0), v3(0, -0.75f * S, 0), v3(S, 2 * S, S), sc, skin, 0, rr, steps);
	part(root, bb, m3_pitch(ar), v3(1.5f * S, 3.75f * S, 0), v3(0, -0.75f * S, -punch * 0.5f * S), v3(S, 2 * S, S), sc, skin, 0, rr, steps);
	if (d > 45.0f)
		return;
	float ez = -0.6f * S - 0.012f;
	for (int i = 0; i < 2; i++) {
		float sx = i ? 0.2f : -0.2f;
		M3 er = angry ? m3_roll(signf(sx) * 0.5f) : id;
		part(root, bb, er, v3(sx * S, 4.7f * S, ez), v3(0, 0, 0), v3(0.1f * S, 0.16f * S, 0.02f), sc, eye, R_GLOW, 0, 0);
		if (angry)
			part(root, bb, m3_roll(signf(sx) * 0.45f), v3(sx * S, 4.9f * S, ez), v3(0, 0, 0), v3(0.3f * S, 0.07f * S, 0.02f), sc, 0xFF0D0808, R_GLOW, 0, 0);
	}
	if (angry)
		part(root, bb, id, v3(0, 4.3f * S, ez), v3(0, 0, 0), v3(0.4f * S, 0.07f * S, 0.02f), sc, 0xFF0D0808, R_GLOW, 0, 0);
}

void avatar_draw(V3 pos, float yaw, float sc, uint32_t skin, uint32_t shirt, uint32_t pants, uint32_t eye, float walk, float amt, float arms, float punch, float flash, float lean)
{
	M3 bb = m3_mul(m3_yaw(yaw), m3_pitch(lean));
	avatar_pose(pos, bb, sc, skin, shirt, pants, eye, 0, walk, amt, arms, punch, flash, 0.0f);
}

void enemies_reset(void)
{
	memset(enemies, 0, sizeof enemies);
}

int enemy_alive(void)
{
	int n = 0;
	for (int i = 0; i < MAX_ENEMIES; i++)
		if (enemies[i].used && !enemies[i].dead)
			n++;
	return n;
}

int enemy_spawn(V3 pos)
{
	for (int i = 0; i < MAX_ENEMIES; i++) {
		Enemy *e = &enemies[i];
		if (e->used)
			continue;
		memset(e, 0, sizeof *e);
		e->used = 1;
		e->pos = pos;
		float scale = 1.0f + maxf(0.0f, horde.wave - 4.0f) * 0.08f;
		e->hp = E_HP * scale;
		e->max_hp = e->hp;
		e->punch_cd = 0.6f;
		e->walk_t = randr(0, 6);
		V3 to = vsub(pl.pos, pos);
		e->yaw = atan2f(-to.x, -to.z);
		snprintf(e->nick, sizeof e->nick, "%s", NICKS[rng_u32() % (sizeof NICKS / sizeof NICKS[0])]);
		fx_burst(vadd(pos, v3(0, 1.0f, 0)), rgbf(0.4f, 0.6f, 1.0f), 14, 7.0f, 0.12f, 0.5f);
		for (int k = 0; k < 6; k++)
			fx_burst(vadd(pos, v3(randr(-0.3f, 0.3f), 3.0f + k * 2.5f, randr(-0.3f, 0.3f))), rgbf(0.55f, 0.75f, 1.0f), 2, 2.0f, 0.18f, 0.35f);
		return i;
	}
	return -1;
}

void enemy_fling(int i, V3 v)
{
	Enemy *e = &enemies[i];
	if (!e->flying) {
		e->fly_from = e->pos;
	}
	e->flying = 1;
	e->fly_t = 0.0f;
	e->wind = 0.0f;
	e->vel = v;
	e->on_floor = 0;
	float s = clampf(vlen(v) * 0.35f, 5.0f, 22.0f);
	e->spin = vmul(vnorm(v3(randr(-1, 1), randr(-0.5f, 0.5f), randr(-1, 1))), s);
}

void enemy_yank(int i, V3 toward)
{
	Enemy *e = &enemies[i];
	if (!e->used || e->dead)
		return;
	V3 d = vsub(toward, e->pos);
	float t = clampf(vlen(d) / 30.0f, 0.35f, 0.9f);
	V3 v = vmul(d, 1.0f / t);
	v.y += 0.5f * E_GRAVITY * t;
	enemy_fling(i, v);
}

static void pop(Enemy *e)
{
	fx_gib(vadd(e->pos, v3(0, 0.9f, 0)), e->vel, SKIN, SHIRT, PANTS);
	e->used = 0;
}

int enemy_hit(int i, float dmg, V3 push, int head)
{
	Enemy *e = &enemies[i];
	if (!e->used || e->dead)
		return 0;
	e->hp -= dmg;
	e->flash = 1.0f;
	int big = vlen(push) > FLING;
	if (e->hp <= 0.0f) {
		e->dead = 1;
		horde_kill(vadd(e->pos, v3(0, 1.2f, 0)), head, e->kicked ? "kick" : "shot");
		if (big || e->flying) {
			enemy_fling(i, vadd(vadd(push, v3(0, 5.0f, 0)), vmul(e->flying ? e->vel : v3(0, 0, 0), 0.5f)));
		} else {
			e->vel = push;
			pop(e);
		}
		return 1;
	}
	if (big) {
		enemy_fling(i, push);
	} else {
		e->vel = vadd(e->vel, push);
		e->stun = maxf(e->stun, 0.12f);
	}
	return 0;
}

static void separate(void)
{
	for (int i = 0; i < MAX_ENEMIES; i++) {
		Enemy *a = &enemies[i];
		if (!a->used || a->dead || a->flying)
			continue;
		for (int j = i + 1; j < MAX_ENEMIES; j++) {
			Enemy *b = &enemies[j];
			if (!b->used || b->dead || b->flying)
				continue;
			V3 d = hflat(vsub(a->pos, b->pos));
			float l2 = d.x * d.x + d.z * d.z;
			if (l2 > 1.0f || l2 < 1e-6f)
				continue;
			float l = sqrtf(l2);
			V3 n = vmul(d, 1.0f / l);
			float push = (1.0f - l) * 0.5f;
			a->pos = vmad(a->pos, n, push);
			b->pos = vmad(b->pos, n, -push);
		}
	}
}

static void ram(void)
{
	for (int i = 0; i < MAX_ENEMIES; i++) {
		Enemy *a = &enemies[i];
		if (!a->used || !a->flying || vlen(a->vel) < 14.0f)
			continue;
		for (int j = 0; j < MAX_ENEMIES; j++) {
			Enemy *b = &enemies[j];
			if (j == i || !b->used || b->dead || b->flying)
				continue;
			V3 d = vsub(vadd(b->pos, v3(0, 0.9f, 0)), vadd(a->pos, v3(0, 0.9f, 0)));
			if (vdot(d, d) > 1.6f * 1.6f)
				continue;
			V3 v = vadd(vmul(a->vel, 0.8f), v3(0, 6.0f, 0));
			b->kicked = a->kicked;
			if (!enemy_hit(j, 2.0f, v, 0))
				enemy_fling(j, v);
			a->vel = vmul(a->vel, 0.6f);
			fx_burst(vadd(b->pos, v3(0, 1, 0)), 0xFFFFFFD9, 10, 9.0f, 0.12f, 0.3f);
			fx_trick("strike!", 0xFFFFD84D);
		}
	}
}

static void fly_update(int idx, Enemy *e, float dt)
{
	e->fly_t += dt;
	e->trail_t -= dt;
	if (e->trail_t <= 0.0f) {
		e->trail_t = 0.025f;
		fx_burst(vadd(e->pos, v3(0, 0.9f, 0)), e->dead ? 0xFFD91A1A : 0xFFFFFFFF, 1, 0.5f, 0.13f, 0.35f);
	}
	V3 pre = e->vel;
	e->vel.y -= E_GRAVITY * dt;
	Contact ct;
	move_cyl(&e->pos, &e->vel, E_RADIUS, E_HEIGHT, dt, 0, &ct);
	e->rot = vmad(e->rot, e->spin, dt);
	if (ct.hit_wall) {
		float into = -vdot(pre, ct.wall_n);
		if (into > 17.0f) {
			fx_burst(vadd(e->pos, v3(0, 0.9f, 0)), 0xFFE61A1A, 24, 10.0f, 0.14f, 0.6f);
			if (!e->dead) {
				e->dead = 1;
				horde_kill(vadd(e->pos, v3(0, 1.2f, 0)), 0, "splat");
			}
			sfx(SFX_KILL, 0.8f, 0.7f);
			pop(e);
			(void)idx;
			return;
		}
	}
	if (ct.on_floor && e->fly_t > 0.12f) {
		if (e->dead) {
			pop(e);
			return;
		}
		if (pre.y < -9.0f) {
			e->vel = v3(pre.x * 0.55f, -pre.y * 0.38f, pre.z * 0.55f);
			e->spin = vmul(e->spin, 0.6f);
		} else {
			e->flying = 0;
			e->kicked = 0;
			e->rot = v3(0, 0, 0);
			e->vel = v3(0, 0, 0);
			e->down_t = 0.9f;
			e->stun = 0.9f;
			e->on_floor = 1;
		}
	} else if (e->dead && e->fly_t > 2.5f) {
		pop(e);
	}
}

void enemies_update(float dt)
{
	for (int i = 0; i < MAX_ENEMIES; i++) {
		Enemy *e = &enemies[i];
		if (!e->used)
			continue;
		e->flash = maxf(e->flash - dt * 6.0f, 0.0f);
		if (e->pos.y < -25.0f) {
			if (!e->dead) {
				e->dead = 1;
				horde_kill(vadd(pl.pos, v3(0, 2.0f, 0)), 0, "fall");
			}
			e->used = 0;
			continue;
		}
		if (e->flying) {
			fly_update(i, e, dt);
			continue;
		}
		if (e->dead) {
			pop(e);
			continue;
		}
		e->punch_cd -= dt;
		e->stun -= dt;
		e->down_t -= dt;
		V3 to = vsub(pl.pos, e->pos);
		V3 dir = vnorm(hflat(to));
		float dist = vlen(to);
		V3 hv = hflat(e->vel);
		if (e->stun > 0.0f || pl.dead) {
			if (e->on_floor)
				hv = vmove_toward(hv, v3(0, 0, 0), 20.0f * dt);
		} else if (e->wind > 0.0f) {
			hv = vmove_toward(hv, v3(0, 0, 0), 30.0f * dt);
		} else {
			float want = dist > 1.4f ? E_SPEED : 0.0f;
			float acc = e->on_floor ? 40.0f : 8.0f;
			hv = vmove_toward(hv, vmul(dir, want), acc * dt);
		}
		if (!vzero(dir) && e->down_t <= 0.0f)
			e->yaw = lerp_angle(e->yaw, atan2f(-dir.x, -dir.z), damp(10.0f, dt));
		e->vel.x = hv.x;
		e->vel.z = hv.z;
		if (e->on_floor && e->vel.y <= 0.0f)
			e->vel.y = -1.0f;
		else
			e->vel.y -= E_GRAVITY * dt;
		Contact ct;
		move_cyl(&e->pos, &e->vel, E_RADIUS, E_HEIGHT, dt, e->on_floor, &ct);
		e->on_floor = ct.on_floor;
		if (ct.hit_wall && e->on_floor && e->stun <= 0.0f && !pl.dead) {
			e->vel.y = 11.0f;
			e->on_floor = 0;
		}
		e->walk_t += dt * hlen(e->vel) * 0.55f;
		e->punch = maxf(e->punch - dt * 4.0f, 0.0f);
		if (pl.dead || e->down_t > 0.0f)
			continue;
		if (e->wind > 0.0f) {
			e->wind -= dt;
			if (e->wind <= 0.0f) {
				e->punch = 1.0f;
				sfx(SFX_PUNCH, 0.5f, 1.0f);
				if (dist < REACH + 1.1f)
					player_hurt(E_DMG, vadd(vmul(dir, 9.0f), v3(0, 4.0f, 0)));
			}
			continue;
		}
		if (dist < REACH + 0.6f && e->punch_cd <= 0.0f && e->stun <= 0.0f) {
			e->punch_cd = 1.0f;
			e->wind = 0.4f;
		}
	}
	separate();
	ram();
}

int enemy_ray(V3 o, V3 d, float maxt, float *t_out, int *head)
{
	int best = -1;
	float bt = maxt;
	for (int i = 0; i < MAX_ENEMIES; i++) {
		Enemy *e = &enemies[i];
		if (!e->used || e->dead)
			continue;
		float hgt = e->flying || e->down_t > 0.0f ? 1.2f : E_HEIGHT;
		float y0 = e->flying ? e->pos.y + 0.3f : e->pos.y;
		V3 lo = v3(e->pos.x - E_RADIUS, y0, e->pos.z - E_RADIUS);
		V3 hi = v3(e->pos.x + E_RADIUS, y0 + hgt, e->pos.z + E_RADIUS);
		float tmin = 0.0f, tmax = bt;
		float oo[3] = {o.x, o.y, o.z}, dd[3] = {d.x, d.y, d.z}, l[3] = {lo.x, lo.y, lo.z}, h[3] = {hi.x, hi.y, hi.z};
		int ok = 1;
		for (int k = 0; k < 3 && ok; k++) {
			if (fabsf(dd[k]) < 1e-9f) {
				if (oo[k] < l[k] || oo[k] > h[k])
					ok = 0;
				continue;
			}
			float inv = 1.0f / dd[k];
			float t1 = (l[k] - oo[k]) * inv, t2 = (h[k] - oo[k]) * inv;
			if (t1 > t2) {
				float tmp = t1;
				t1 = t2;
				t2 = tmp;
			}
			tmin = maxf(tmin, t1);
			tmax = minf(tmax, t2);
			if (tmin > tmax)
				ok = 0;
		}
		if (ok && tmin < bt) {
			bt = tmin;
			best = i;
		}
	}
	if (best >= 0) {
		*t_out = bt;
		V3 p = vmad(o, d, bt);
		*head = !enemies[best].flying && p.y > enemies[best].pos.y + HEAD_Y;
	}
	return best;
}

void enemies_draw(void)
{
	for (int i = 0; i < MAX_ENEMIES; i++) {
		Enemy *e = &enemies[i];
		if (!e->used)
			continue;
		if (e->flying) {
			V3 c = vadd(e->pos, v3(0, 0.9f, 0));
			M3 b = m3_mul(m3_mul(m3_yaw(e->yaw + e->rot.y), m3_pitch(e->rot.x)), m3_roll(e->rot.z));
			V3 root = vsub(c, m3_apply(b, v3(0, 0.9f, 0)));
			avatar_pose(root, b, 1.0f, SKIN, SHIRT, PANTS, EYE, 1, 0.0f, 0.0f, 0.6f, 0.0f, e->flash, 0.0f);
			continue;
		}
		M3 bb = m3_yaw(e->yaw);
		V3 root = e->pos;
		if (e->down_t > 0.0f) {
			bb = m3_mul(bb, m3_pitch(-1.45f));
			root = vadd(e->pos, m3_apply(bb, v3(0, 0, 0.35f)));
			root.y = e->pos.y + 0.2f;
		}
		float amt = clampf(hlen(e->vel) / E_SPEED, 0.0f, 1.0f);
		float arms = e->wind > 0.0f ? 0.4f : 1.0f;
		avatar_pose(root, bb, 1.0f, SKIN, SHIRT, PANTS, EYE, 1, e->walk_t, amt, arms, e->punch, e->flash, 0.0f);
	}
}
