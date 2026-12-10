#include <string.h>
#include <stdio.h>
#include "game.h"
#include "text.h"

#define MAX_PART 600
#define MAX_TRACER 64
#define MAX_POP 24
#define MAX_TRICK 4

typedef struct {
	V3 p, v;
	float life, max, size;
	uint32_t col;
} Part;

typedef struct {
	V3 a, b;
	float life, width;
	uint32_t col;
} Tracer;

typedef struct {
	V3 p;
	float life;
	uint32_t col;
	char text[24];
} Pop;

typedef struct {
	float life;
	uint32_t col;
	char text[32];
} Trick;

static Part parts[MAX_PART];
static int npart;
static Tracer tracers[MAX_TRACER];
static int tracer_i;
static Pop pops[MAX_POP];
static int pop_i;
static Trick tricks[MAX_TRICK];
static int trick_i;

#define MAX_STREAK 96
#define MAX_RING 6

typedef struct {
	V3 p, d;
	float life;
} Streak;

typedef struct {
	V3 p;
	float t, radius;
} Ring;

typedef struct {
	V3 p, v, rot, spin, size;
	float life;
	uint32_t col;
} Gib;

#define MAX_GIB 96

static Streak streaks[MAX_STREAK];
static int streak_i;
static float streak_acc;
static Ring rings[MAX_RING];
static int ring_i;
static Gib gibs[MAX_GIB];
static int gib_i;

void fx_dust(V3 p, float radius)
{
	Ring *r = &rings[ring_i];
	ring_i = (ring_i + 1) % MAX_RING;
	r->p = p;
	r->t = 0.0f;
	r->radius = radius;
	int n = (int)(8 + radius * 4.0f);
	for (int i = 0; i < n && npart < MAX_PART; i++) {
		Part *q = &parts[npart++];
		float a = randr(0, TAU_F);
		q->p = vadd(p, v3(0, 0.2f, 0));
		q->v = v3(cosf(a) * radius * randr(2, 4), randr(0.3f, 1.5f), sinf(a) * radius * randr(2, 4));
		q->life = q->max = randr(0.4f, 0.6f);
		q->size = 0.17f;
		q->col = 0xFFCCCCD1;
	}
}

void fx_speed(V3 pos, V3 vel, float dt)
{
	float spd = vlen(vel);
	for (int i = 0; i < MAX_STREAK; i++)
		streaks[i].life -= dt;
	if (spd <= 30.0f) {
		streak_acc = 0.0f;
		return;
	}
	V3 dir = vmul(vel, 1.0f / spd);
	M3 b = m3_look(dir);
	streak_acc += dt * 200.0f;
	while (streak_acc >= 1.0f) {
		streak_acc -= 1.0f;
		Streak *s = &streaks[streak_i];
		streak_i = (streak_i + 1) % MAX_STREAK;
		V3 off = m3_apply(b, v3(randr(-14, 14), randr(-9, 9), randr(-14, 14)));
		s->p = vadd(vadd(vadd(pos, vmul(dir, 16.0f)), v3(0, 1, 0)), off);
		s->d = dir;
		s->life = 0.35f;
	}
}

void fx_gib(V3 p, V3 push, uint32_t a, uint32_t b, uint32_t c)
{
	uint32_t cols[7] = {a, b, b, c, c, a, a};
	V3 sizes[7] = {{0.43f, 0.43f, 0.43f}, {0.72f, 0.72f, 0.36f}, {0.36f, 0.36f, 0.36f}, {0.36f, 0.72f, 0.36f}, {0.36f, 0.72f, 0.36f}, {0.36f, 0.72f, 0.36f}, {0.36f, 0.72f, 0.36f}};
	for (int i = 0; i < 7; i++) {
		Gib *g = &gibs[gib_i];
		gib_i = (gib_i + 1) % MAX_GIB;
		g->p = vadd(p, v3(randr(-0.3f, 0.3f), randr(-0.5f, 0.6f), randr(-0.3f, 0.3f)));
		g->v = vadd(vmul(push, 0.35f), v3(randn() * 4.0f, randr(4, 9), randn() * 4.0f));
		g->rot = v3(randr(0, 6), randr(0, 6), randr(0, 6));
		g->spin = v3(randn() * 8, randn() * 8, randn() * 8);
		g->size = sizes[i];
		g->life = randr(1.2f, 1.8f);
		g->col = cols[i];
	}
	fx_burst(p, 0xFFE61A1A, 12, 9.0f, 0.1f, 0.5f);
}

void fx_reset(void)
{
	npart = 0;
	memset(streaks, 0, sizeof streaks);
	memset(rings, 0, sizeof rings);
	memset(gibs, 0, sizeof gibs);
	memset(tracers, 0, sizeof tracers);
	memset(pops, 0, sizeof pops);
	memset(tricks, 0, sizeof tricks);
}

void fx_burst(V3 p, uint32_t col, int n, float speed, float size, float life)
{
	for (int i = 0; i < n; i++) {
		if (npart >= MAX_PART)
			return;
		Part *q = &parts[npart++];
		q->p = p;
		q->v = vmul(vnorm(v3(randn(), randn() + 0.8f, randn())), speed * randr(0.4f, 1.0f));
		q->life = q->max = life * randr(0.6f, 1.0f);
		q->size = size * randr(0.6f, 1.2f);
		q->col = col;
	}
}

void fx_tracer(V3 a, V3 b, uint32_t col, float width)
{
	Tracer *t = &tracers[tracer_i];
	tracer_i = (tracer_i + 1) % MAX_TRACER;
	t->a = a;
	t->b = b;
	t->life = 0.07f;
	t->width = width;
	t->col = col;
}

void fx_popup(V3 p, const char *text, uint32_t col)
{
	Pop *q = &pops[pop_i];
	pop_i = (pop_i + 1) % MAX_POP;
	q->p = p;
	q->life = 0.9f;
	q->col = col;
	snprintf(q->text, sizeof q->text, "%s", text);
}

void fx_trick(const char *text, uint32_t col)
{
	Trick *t = &tricks[trick_i];
	trick_i = (trick_i + 1) % MAX_TRICK;
	t->life = 1.4f;
	t->col = col;
	snprintf(t->text, sizeof t->text, "%s", text);
}

void fx_update(float dt)
{
	for (int i = 0; i < npart;) {
		Part *q = &parts[i];
		q->life -= dt;
		if (q->life <= 0.0f) {
			parts[i] = parts[--npart];
			continue;
		}
		q->v.y -= 22.0f * dt;
		q->p = vmad(q->p, q->v, dt);
		if (q->p.y < 0.03f && fabsf(q->p.x) < HALF && fabsf(q->p.z) < HALF && q->p.y > -1.0f) {
			q->p.y = 0.03f;
			q->v = v3(q->v.x * 0.5f, -q->v.y * 0.3f, q->v.z * 0.5f);
		}
		i++;
	}
	for (int i = 0; i < MAX_TRACER; i++)
		tracers[i].life -= dt;
	for (int i = 0; i < MAX_RING; i++)
		rings[i].t += dt;
	for (int i = 0; i < MAX_GIB; i++) {
		Gib *g = &gibs[i];
		if (g->life <= 0.0f)
			continue;
		g->life -= dt;
		g->v.y -= 30.0f * dt;
		g->p = vmad(g->p, g->v, dt);
		g->rot = vmad(g->rot, g->spin, dt);
		if (g->p.y < g->size.y * 0.5f && fabsf(g->p.x) < HALF && fabsf(g->p.z) < HALF && g->p.y > -1.0f) {
			g->p.y = g->size.y * 0.5f;
			g->v = v3(g->v.x * 0.6f, -g->v.y * 0.35f, g->v.z * 0.6f);
			g->spin = vmul(g->spin, 0.6f);
		}
	}
	for (int i = 0; i < MAX_POP; i++) {
		pops[i].life -= dt;
		pops[i].p.y += dt * 1.5f;
	}
	for (int i = 0; i < MAX_TRICK; i++)
		tricks[i].life -= dt;
}

void fx_draw(void)
{
	M3 id = m3_id();
	for (int i = 0; i < npart; i++) {
		Part *q = &parts[i];
		float s = q->size * clampf(q->life / q->max * 1.5f, 0.0f, 1.0f);
		r_box(q->p, id, v3(s * 0.5f, s * 0.5f, s * 0.5f), q->col, 0);
	}
	for (int i = 0; i < MAX_STREAK; i++) {
		Streak *st = &streaks[i];
		if (st->life <= 0.0f)
			continue;
		r_box(st->p, m3_look(st->d), v3(0.02f, 0.02f, 1.1f), 0xFFFFFFFF, R_GLOW | R_NOFOG);
	}
	for (int i = 0; i < MAX_RING; i++) {
		Ring *r = &rings[i];
		if (r->t > 0.42f)
			continue;
		float k = r->t < 0.3f ? 1.0f - powf(1.0f - r->t / 0.3f, 3.0f) : 1.0f;
		float rad = 0.4f + (r->radius - 0.4f) * k + (r->t > 0.3f ? r->radius * 0.1f * (r->t - 0.3f) / 0.12f : 0.0f);
		float hgt = r->t < 0.3f ? 0.15f : 0.15f * (1.0f - (r->t - 0.3f) / 0.12f);
		for (int j = 0; j < 16; j++) {
			float a = TAU_F * j / 16.0f;
			V3 c = vadd(r->p, v3(sinf(a) * rad, 0.15f, cosf(a) * rad));
			r_box(c, m3_yaw(a), v3(rad * 0.2f, hgt, 0.07f), 0xFFE6E6EB, R_GLOW);
		}
	}
	for (int i = 0; i < MAX_GIB; i++) {
		Gib *g = &gibs[i];
		if (g->life <= 0.0f)
			continue;
		float s = clampf(g->life / 0.3f, 0.0f, 1.0f);
		M3 b = m3_mul(m3_mul(m3_yaw(g->rot.y), m3_pitch(g->rot.x)), m3_roll(g->rot.z));
		if (r_dist(g->p) < 25.0f)
			r_mesh(r_rounded_box(g->size, 0.22f * 0.36f, 1), g->p, m3_scale(b, s), g->col, 0);
		else
			r_box(g->p, m3_scale(b, s), vmul(g->size, 0.5f), g->col, 0);
	}
	for (int i = 0; i < MAX_TRACER; i++) {
		Tracer *t = &tracers[i];
		if (t->life <= 0.0f)
			continue;
		float k = t->life / 0.07f;
		r_beam(t->a, t->b, t->width * k, t->col, R_NOFOG);
	}
}

void fx_draw_popups(void)
{
	const Font *f = ui_font(FONT_M);
	for (int i = 0; i < MAX_POP; i++) {
		Pop *q = &pops[i];
		if (q->life <= 0.0f)
			continue;
		float sx, sy;
		if (!r_project(q->p, &sx, &sy))
			continue;
		int a = (int)(clampf(q->life / 0.3f, 0.0f, 1.0f) * 256.0f);
		ui_text_c(f, (int)sx, (int)sy, q->text, q->col, a, 0xFF161420, 2);
	}
	const Font *fl = ui_font(FONT_L);
	int y = 470;
	for (int k = 0; k < MAX_TRICK; k++) {
		int i = (trick_i - 1 - k + MAX_TRICK * 2) % MAX_TRICK;
		Trick *t = &tricks[i];
		if (t->life <= 0.0f)
			continue;
		int a = (int)(clampf(t->life / 0.4f, 0.0f, 1.0f) * 256.0f);
		int rise = (int)((1.4f - t->life) * 20.0f);
		ui_text_c(fl, 640, y - rise, t->text, t->col, a, 0xFF161420, 2);
		y -= 34;
	}
}
