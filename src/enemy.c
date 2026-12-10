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

static void part(V3 root, M3 yb, M3 rot, V3 pivot, V3 off, V3 size, float sc, uint32_t col, int flags)
{
	V3 local = vadd(pivot, m3_apply(rot, off));
	V3 c = vadd(root, m3_apply(yb, vmul(local, sc)));
	M3 b = m3_mul(yb, rot);
	r_box(c, b, vmul(size, 0.5f * sc), col, flags);
}

void avatar_draw(V3 pos, float yaw, float sc, uint32_t skin, uint32_t shirt, uint32_t pants, uint32_t eye, float walk, float amt, float arms, float punch, float flash, float lean)
{
	if (flash > 0.0f) {
		skin = rgb_lerp(skin, 0xFFFFFFFF, flash);
		shirt = rgb_lerp(shirt, 0xFFFFFFFF, flash);
		pants = rgb_lerp(pants, 0xFFFFFFFF, flash);
	}
	M3 yb = m3_mul(m3_yaw(yaw), m3_pitch(lean));
	float sw = sinf(walk) * 0.75f * amt;
	M3 id = m3_id();
	part(pos, yb, m3_pitch(sw), v3(-0.5f * S, 2.0f * S, 0), v3(0, -S, 0), v3(S, 2 * S, S), sc, pants, 0);
	part(pos, yb, m3_pitch(-sw), v3(0.5f * S, 2.0f * S, 0), v3(0, -S, 0), v3(S, 2 * S, S), sc, pants, 0);
	part(pos, yb, id, v3(0, 3.0f * S, 0), v3(0, 0, 0), v3(2 * S, 2 * S, S), sc, shirt, 0);
	part(pos, yb, id, v3(0, 4.6f * S, 0), v3(0, 0, 0), v3(1.2f * S, 1.2f * S, 1.2f * S), sc, skin, 0);
	float al = arms * 1.45f - sw * (1.0f - arms) + sinf(walk * 0.5f) * 0.08f * arms;
	float ar = arms * 1.45f + sw * (1.0f - arms) + punch * 0.6f;
	part(pos, yb, m3_pitch(al), v3(-1.5f * S, 3.75f * S, 0), v3(0, -0.75f * S, 0), v3(S, 2 * S, S), sc, skin, 0);
	part(pos, yb, m3_pitch(ar), v3(1.5f * S, 3.75f * S, 0), v3(0, -0.75f * S, -punch * 0.5f * S), v3(S, 2 * S, S), sc, skin, 0);
	float ez = -0.61f * S;
	part(pos, yb, id, v3(-0.25f * S, 4.7f * S, ez), v3(0, 0, 0), v3(0.16f * S, 0.22f * S, 0.04f), sc, eye, R_GLOW);
	part(pos, yb, id, v3(0.25f * S, 4.7f * S, ez), v3(0, 0, 0), v3(0.16f * S, 0.22f * S, 0.04f), sc, eye, R_GLOW);
	part(pos, yb, id, v3(0, 4.3f * S, ez), v3(0, 0, 0), v3(0.42f * S, 0.08f * S, 0.04f), sc, 0xFF161420, R_GLOW);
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
		fx_burst(vadd(pos, v3(0, 1.0f, 0)), rgbf(0.4f, 0.6f, 1.0f), 10, 6.0f, 0.12f, 0.5f);
		return i;
	}
	return -1;
}

int enemy_hit(int i, float dmg, V3 push, int head)
{
	Enemy *e = &enemies[i];
	if (!e->used || e->dead)
		return 0;
	e->hp -= dmg;
	e->flash = 1.0f;
	float big = vlen(push) > FLING;
	if (e->hp <= 0.0f) {
		e->dead = 1;
		e->dead_t = 0.0f;
		V3 v = vadd(push, v3(0, 5.0f, 0));
		if (!big)
			v = vadd(vmul(push, 2.0f), v3(randr(-2, 2), 7.0f, randr(-2, 2)));
		e->vel = vadd(v, vmul(e->vel, 0.3f));
		e->spin = v3(randr(-8, 8), randr(-6, 6), randr(-8, 8));
		horde_kill(vadd(e->pos, v3(0, 1.2f, 0)), head);
		return 1;
	}
	if (big) {
		e->vel = vadd(e->vel, push);
		e->stun = 0.6f;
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
		if (!a->used || a->dead)
			continue;
		for (int j = i + 1; j < MAX_ENEMIES; j++) {
			Enemy *b = &enemies[j];
			if (!b->used || b->dead)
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

void enemies_update(float dt)
{
	for (int i = 0; i < MAX_ENEMIES; i++) {
		Enemy *e = &enemies[i];
		if (!e->used)
			continue;
		e->flash = maxf(e->flash - dt * 6.0f, 0.0f);
		if (e->dead) {
			e->dead_t += dt;
			e->vel.y -= E_GRAVITY * dt;
			e->pos = vmad(e->pos, e->vel, dt);
			e->rot = vmad(e->rot, e->spin, dt);
			if (e->pos.y < 0.0f && fabsf(e->pos.x) < HALF && fabsf(e->pos.z) < HALF && e->vel.y < 0.0f) {
				e->pos.y = 0.0f;
				e->vel = v3(e->vel.x * 0.55f, -e->vel.y * 0.38f, e->vel.z * 0.55f);
				e->spin = vmul(e->spin, 0.6f);
			}
			if (e->dead_t > 1.3f) {
				fx_burst(vadd(e->pos, v3(0, 0.8f, 0)), rgbf(0.97f, 0.82f, 0.25f), 8, 7.0f, 0.18f, 0.7f);
				fx_burst(vadd(e->pos, v3(0, 0.8f, 0)), rgbf(0.2f, 0.42f, 0.9f), 8, 7.0f, 0.18f, 0.7f);
				e->used = 0;
			}
			continue;
		}
		e->punch_cd -= dt;
		e->stun -= dt;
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
		if (!vzero(dir))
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
		if (ct.hit_wall && e->on_floor && e->stun <= 0.0f && !pl.dead)
			e->vel.y = 11.0f, e->on_floor = 0;
		e->walk_t += dt * hlen(e->vel) * 0.55f;
		e->punch = maxf(e->punch - dt * 4.0f, 0.0f);
		if (e->pos.y < -40.0f) {
			e->used = 0;
			continue;
		}
		if (pl.dead)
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
}

int enemy_ray(V3 o, V3 d, float maxt, float *t_out, int *head)
{
	int best = -1;
	float bt = maxt;
	for (int i = 0; i < MAX_ENEMIES; i++) {
		Enemy *e = &enemies[i];
		if (!e->used || e->dead)
			continue;
		V3 lo = v3(e->pos.x - E_RADIUS, e->pos.y, e->pos.z - E_RADIUS);
		V3 hi = v3(e->pos.x + E_RADIUS, e->pos.y + E_HEIGHT, e->pos.z + E_RADIUS);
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
		*head = p.y > enemies[best].pos.y + HEAD_Y;
	}
	return best;
}

void enemies_draw(void)
{
	uint32_t skin = rgbf(0.97f, 0.82f, 0.25f), shirt = rgbf(0.2f, 0.42f, 0.9f), pants = rgbf(0.38f, 0.72f, 0.3f);
	uint32_t eye = rgbf(1.0f, 0.15f, 0.1f);
	for (int i = 0; i < MAX_ENEMIES; i++) {
		Enemy *e = &enemies[i];
		if (!e->used)
			continue;
		if (e->dead) {
			V3 c = vadd(e->pos, v3(0, 0.9f, 0));
			M3 b = m3_mul(m3_mul(m3_yaw(e->yaw + e->rot.y), m3_pitch(e->rot.x)), m3_roll(e->rot.z));
			M3 yb = b;
			V3 root = vsub(c, m3_apply(yb, v3(0, 0.9f, 0)));
			part(root, yb, m3_pitch(0.4f), v3(-0.5f * S, 2.0f * S, 0), v3(0, -S, 0), v3(S, 2 * S, S), 1.0f, pants, 0);
			part(root, yb, m3_pitch(-0.4f), v3(0.5f * S, 2.0f * S, 0), v3(0, -S, 0), v3(S, 2 * S, S), 1.0f, pants, 0);
			part(root, yb, m3_id(), v3(0, 3.0f * S, 0), v3(0, 0, 0), v3(2 * S, 2 * S, S), 1.0f, shirt, 0);
			part(root, yb, m3_id(), v3(0, 4.6f * S, 0), v3(0, 0, 0), v3(1.2f * S, 1.2f * S, 1.2f * S), 1.0f, skin, 0);
			part(root, yb, m3_roll(1.2f), v3(-1.5f * S, 3.75f * S, 0), v3(0, -0.75f * S, 0), v3(S, 2 * S, S), 1.0f, skin, 0);
			part(root, yb, m3_roll(-1.2f), v3(1.5f * S, 3.75f * S, 0), v3(0, -0.75f * S, 0), v3(S, 2 * S, S), 1.0f, skin, 0);
			continue;
		}
		float amt = clampf(hlen(e->vel) / E_SPEED, 0.0f, 1.0f);
		float arms = e->wind > 0.0f ? 0.4f : 1.0f;
		avatar_draw(e->pos, e->yaw, 1.0f, skin, shirt, pants, eye, e->walk_t, amt, arms, e->punch, e->flash, 0.0f);
	}
}
