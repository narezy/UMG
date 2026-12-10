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

void fx_reset(void)
{
	npart = 0;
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
		r_box(q->p, id, v3(s, s, s), q->col, 0);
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
