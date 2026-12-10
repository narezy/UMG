#include <string.h>
#include "game.h"

Box boxes[MAX_BOXES];
int nboxes;
V3 hook_spots[MAX_HOOKS];
int nhook_spots;

static const float WHITE[3] = {1.0f, 1.0f, 1.0f};
static const float STONE[3] = {0.74f, 0.76f, 0.79f};
static const float BASE[3] = {0.56f, 0.58f, 0.6f};
static const float BLUE[3] = {0.5f, 0.68f, 1.0f};
static const float RED[3] = {1.0f, 0.52f, 0.47f};
static const float YELLOW[3] = {1.0f, 0.87f, 0.42f};
static const float GREEN[3] = {0.58f, 0.9f, 0.52f};
static const float ORANGE[3] = {1.0f, 0.7f, 0.38f};
static const float PURPLE[3] = {0.77f, 0.63f, 1.0f};
static const float *PALETTE[8] = {WHITE, STONE, BLUE, RED, YELLOW, GREEN, ORANGE, PURPLE};

static uint32_t C(const float *c) { return rgbf(c[0], c[1], c[2]); }

static Box *box(V3 c, V3 size, uint32_t col, float yaw)
{
	if (nboxes >= MAX_BOXES)
		return &boxes[MAX_BOXES - 1];
	Box *b = &boxes[nboxes++];
	memset(b, 0, sizeof *b);
	b->c = c;
	b->h = vmul(size, 0.5f);
	b->yaw = yaw;
	b->cs = cosf(yaw);
	b->sn = sinf(yaw);
	b->rxz = sqrtf(b->h.x * b->h.x + b->h.z * b->h.z);
	b->col = col;
	b->flags = R_TEX;
	return b;
}

static Box *block(float x, float z, V3 size, uint32_t col, float yaw, float y)
{
	return box(v3(x, y + size.y * 0.5f, z), size, col, yaw);
}

static void pad(float x, float z, int kind, float power, V3 dir, float push, float y)
{
	Box *b;
	if (kind == PAD_JUMP) {
		b = block(x, z, v3(3.6f, 0.3f, 3.6f), rgbf(0.35f, 1.0f, 0.45f), 0.0f, y);
	} else if (kind == PAD_BOUNCE) {
		b = block(x, z, v3(6.0f, 0.5f, 6.0f), rgbf(0.3f, 0.85f, 1.0f), 0.0f, y);
	} else {
		float yaw = atan2f(-dir.x, -dir.z);
		b = block(x, z, v3(5.0f, 0.1f, 7.0f), rgbf(1.0f, 0.6f, 0.15f), yaw, y);
	}
	b->flags = R_GLOW;
	b->pad = kind;
	b->power = power;
	b->dir = dir;
	b->push = push;
}

static void anchor(V3 p, V3 size, uint32_t col, float yaw)
{
	Box *b = box(p, size, col, yaw);
	b->flags = R_TEX;
	if (nhook_spots < MAX_HOOKS)
		hook_spots[nhook_spots++] = p;
}

static V3 fo, ff, fr;
static float fyaw;

static V3 L(float u, float v, float h)
{
	return vadd(vadd(vadd(fo, vmul(fr, u)), vmul(ff, v)), v3(0, h, 0));
}

static void blk(float u, float v, V3 size, uint32_t col, float h)
{
	V3 p = L(u, v, h);
	block(p.x, p.z, size, col, fyaw, p.y);
}

static void crate(V3 p)
{
	box(p, v3(1.6f, 1.6f, 1.6f), rgbf(0.86f, 0.66f, 0.42f), fyaw);
}

static void sp_gate(void)
{
	blk(-3.9f, 0, v3(1.0f, 9.0f, 34.0f), C(PURPLE), 0);
	blk(3.9f, 0, v3(1.0f, 9.0f, 34.0f), C(PURPLE), 0);
	anchor(L(0, 0, 18), v3(12.0f, 1.8f, 2.0f), rgbf(0.55f, 0.92f, 0.85f), fyaw);
	V3 p = L(0, -21, 0);
	pad(p.x, p.z, PAD_BOOST, 12.0f, ff, 0.0f, p.y);
	for (int u = -3; u <= 3; u += 2)
		crate(L((float)u, 22, 0.8f));
	crate(L(-0.5f, 22, 2.42f));
	crate(L(1.5f, 22, 2.42f));
}

static void sp_launch(void)
{
	V3 p = L(0, -22, 0);
	pad(p.x, p.z, PAD_BOOST, 12.0f, ff, 0.0f, p.y);
	for (int i = 0; i < 6; i++) {
		float h = 0.6f + i * 0.9f;
		blk(0, -12.0f + i * 1.6f, v3(10.0f, h, 1.6f), C(RED), 0);
	}
	for (int s = -1; s <= 1; s += 2) {
		p = L(s * 4.0f, 20, 0);
		pad(p.x, p.z, PAD_BOUNCE, 0.0f, v3(0, 0, 0), 0.0f, p.y);
	}
	anchor(L(-10, 6, 18), v3(3.8f, 3.8f, 3.8f), rgbf(0.45f, 0.92f, 1.0f), 0);
	anchor(L(10, 6, 18), v3(3.8f, 3.8f, 3.8f), rgbf(0.45f, 0.92f, 1.0f), 0);
}

static void sp_skate(void)
{
	blk(0, 0, v3(3.0f, 1.0f, 10.0f), C(WHITE), 0);
	for (int s = -1; s <= 1; s += 2) {
		blk(0, s * 15.0f, v3(20.0f, 3.0f, 1.2f), C(BLUE), 0);
		blk(0, s * 17.5f, v3(20.0f, 6.0f, 1.2f), C(BLUE), 0);
	}
	anchor(L(-10, 0, 18), v3(3.8f, 3.8f, 3.8f), rgbf(0.45f, 0.92f, 1.0f), 0);
	anchor(L(10, 0, 18), v3(3.8f, 3.8f, 3.8f), rgbf(0.45f, 0.92f, 1.0f), 0);
}

static void sp_tower(void)
{
	V3 p = L(0, 0, 0);
	block(p.x, p.z, v3(5.4f, 26.0f, 5.4f), C(PALETTE[(int)fabsf(p.x) % 8]), fyaw, 0);
	box(L(0, 0, 36), v3(3.5f, 3.5f, 3.5f), C(YELLOW), 0);
	p = L(0, -8, 0);
	pad(p.x, p.z, PAD_JUMP, 34.0f, ff, 3.0f, p.y);
	for (int k = 0; k < 3; k++)
		box(L(-6.0f + k * 1.2f, 7, 0.65f), v3(1.0f, 1.3f, 1.0f), rgbf(0.9f, 0.3f, 0.25f), 0);
}

static void sp_bowl(void)
{
	blk(0, 0, v3(7.0f, 0.2f, 40.0f), C(WHITE), 0);
	blk(-3.9f, 0, v3(0.8f, 1.0f, 40.0f), C(RED), 0);
	blk(3.9f, 0, v3(0.8f, 1.0f, 40.0f), C(RED), 0);
}

static void sp_junk(void)
{
	for (int row = 0; row < 5; row++)
		for (int i = 0; i < 5 - row; i++)
			crate(L((i - (5 - row - 1) * 0.5f) * 1.65f, 0, 0.8f + row * 1.62f));
}

static void sp_slalom(void)
{
	for (int k = 0; k < 5; k++)
		blk(k % 2 == 0 ? 5.0f : -5.0f, -20.0f + k * 10.0f, v3(1.0f, 8.0f, 12.0f), k % 2 == 0 ? C(BLUE) : C(WHITE), 0);
	box(L(0, -10, 22), v3(3.0f, 3.0f, 3.0f), C(GREEN), 0);
	box(L(0, 12, 22), v3(3.0f, 3.0f, 3.0f), C(GREEN), 0);
}

static void sp_boom(void)
{
	for (int k = 0; k < 9; k++) {
		box(L(-10.0f + k * 2.5f, 0, 0.65f), v3(1.0f, 1.3f, 1.0f), rgbf(0.9f, 0.3f, 0.25f), 0);
		box(L(-10.0f + k * 2.5f, 0, 1.97f), v3(1.0f, 1.3f, 1.0f), rgbf(0.9f, 0.3f, 0.25f), 0);
	}
	for (int k = 0; k < 6; k++) {
		crate(L(-4.0f + k * 1.62f, 6, 0.8f));
		crate(L(-4.0f + k * 1.62f, 6, 2.42f));
	}
}

void world_build(void)
{
	nboxes = 0;
	nhook_spots = 0;
	box(v3(0, -1.0f, 0), v3(HALF * 2, 2.0f, HALF * 2), C(BASE), 0);
	for (int s = -1; s <= 1; s += 2) {
		box(v3(0, 0.12f, s * (HALF - 0.6f)), v3(HALF * 2, 0.24f, 1.2f), C(YELLOW), 0);
		box(v3(s * (HALF - 0.6f), 0.12f, 0), v3(1.2f, 0.24f, HALF * 2 - 2.4f), C(YELLOW), 0);
	}
	box(v3(0, -2.6f, 0), v3(HALF * 2 - 4, 1.2f, HALF * 2 - 4), rgbf(0.74f * 0.75f, 0.76f * 0.75f, 0.79f * 0.75f), 0);
	box(v3(0, 0.2f, 0), v3(12, 0.4f, 12), C(STONE), 0);

	anchor(v3(0, 29, 0), v3(4.2f, 4.2f, 4.2f), rgbf(0.55f, 0.88f, 0.78f), 0);
	for (int i = 0; i < 6; i++) {
		float a = TAU_F * i / 6.0f;
		anchor(v3(sinf(a) * 21, 14.5f, cosf(a) * 21), v3(3.4f, 3.4f, 3.4f), rgbf(0.45f, 0.92f, 1.0f), 0);
	}
	for (int i = 0; i < 8; i++) {
		float a = TAU_F * i / 8.0f + PI_F / 8.0f;
		anchor(v3(sinf(a) * 35, 23, cosf(a) * 35), v3(3.8f, 3.8f, 3.8f), C(PALETTE[(i + 2) % 8]), 0);
	}
	for (int i = 0; i < 8; i++) {
		float a = TAU_F * i / 8.0f;
		anchor(v3(sinf(a) * 55, 30, cosf(a) * 55), v3(4.2f, 4.2f, 4.2f), C(PALETTE[(i + 4) % 8]), 0);
	}
	for (int i = 0; i < 4; i++) {
		float a = TAU_F * i / 4.0f + PI_F / 4.0f;
		anchor(v3(sinf(a) * 27, 19.5f, cosf(a) * 27), v3(13.0f, 1.8f, 1.8f), rgbf(0.55f, 0.92f, 0.85f), a);
	}
	pad(16, 0, PAD_JUMP, 30.0f, v3(0, 0, 0), 0, 0);
	pad(-16, 0, PAD_JUMP, 30.0f, v3(0, 0, 0), 0, 0);
	pad(0, 16, PAD_JUMP, 30.0f, v3(0, 0, 0), 0, 0);
	block(28, 5, v3(20, 8, 1), C(PURPLE), 0, 0);
	block(28, -5, v3(20, 8, 1), C(PURPLE), 0, 0);

	static const float spots[8][2] = {{0, 70}, {62, 62}, {70, 0}, {62, -62}, {0, -70}, {-62, -62}, {-70, 0}, {-62, 62}};
	void (*fns[8])(void) = {sp_gate, sp_launch, sp_skate, sp_tower, sp_bowl, sp_junk, sp_slalom, sp_boom};
	for (int i = 0; i < 8; i++) {
		float a = atan2f(spots[i][0], spots[i][1]) + PI_F * 0.5f;
		fo = v3(spots[i][0], 0, spots[i][1]);
		ff = v3(sinf(a), 0, cosf(a));
		fr = vcross(ff, v3(0, 1, 0));
		fyaw = a + PI_F;
		fns[i]();
	}
	for (int i = 0; i < 8; i++) {
		float a = TAU_F * i / 8.0f + TAU_F / 16.0f;
		V3 d = v3(sinf(a), 0, cosf(a));
		anchor(vadd(vmul(d, 58.0f), v3(0, 24, 0)), v3(3.8f, 3.8f, 3.8f), C(PALETTE[(i + 3) % 8]), 0);
	}
}

void world_draw(void)
{
	for (int i = 0; i < nboxes; i++) {
		Box *b = &boxes[i];
		r_box(b->c, m3_yaw(b->yaw), b->h, b->col, b->flags);
	}
}

static inline void to_local(const Box *b, V3 d, float *lx, float *lz)
{
	*lx = d.x * b->cs - d.z * b->sn;
	*lz = d.x * b->sn + d.z * b->cs;
}

static inline V3 from_local(const Box *b, float lx, float ly, float lz)
{
	return v3(lx * b->cs + lz * b->sn, ly, -lx * b->sn + lz * b->cs);
}

int ray_world(V3 o, V3 d, float maxt, float *t_out, V3 *n_out)
{
	float best = maxt;
	int hit = -1;
	V3 bn = v3(0, 1, 0);
	for (int i = 0; i < nboxes; i++) {
		const Box *b = &boxes[i];
		V3 oc = vsub(o, b->c);
		float ox, oz, dx, dz;
		to_local(b, oc, &ox, &oz);
		to_local(b, d, &dx, &dz);
		float lo[3] = {ox, oc.y, oz}, ld[3] = {dx, d.y, dz}, hh[3] = {b->h.x, b->h.y, b->h.z};
		float tmin = 0.0f, tmax = best;
		int axis = -1;
		float sgn = 0;
		int ok = 1;
		for (int k = 0; k < 3; k++) {
			if (fabsf(ld[k]) < 1e-9f) {
				if (lo[k] < -hh[k] || lo[k] > hh[k]) {
					ok = 0;
					break;
				}
				continue;
			}
			float inv = 1.0f / ld[k];
			float t1 = (-hh[k] - lo[k]) * inv, t2 = (hh[k] - lo[k]) * inv;
			float s = -1.0f;
			if (t1 > t2) {
				float tmp = t1;
				t1 = t2;
				t2 = tmp;
				s = 1.0f;
			}
			if (t1 > tmin) {
				tmin = t1;
				axis = k;
				sgn = s;
			}
			if (t2 < tmax)
				tmax = t2;
			if (tmin > tmax) {
				ok = 0;
				break;
			}
		}
		if (!ok || axis < 0 || tmin >= best)
			continue;
		best = tmin;
		hit = i;
		float n[3] = {0, 0, 0};
		n[axis] = sgn;
		bn = from_local(b, n[0], n[1], n[2]);
	}
	if (hit >= 0) {
		*t_out = best;
		if (n_out)
			*n_out = bn;
	}
	return hit;
}

static int resolve(V3 *p, float r, float h, const Box *b, float step_allow, V3 *n_out, float *pen_out)
{
	float top = b->c.y + b->h.y, bot = b->c.y - b->h.y;
	float feet = p->y, head = p->y + h;
	if (head <= bot || feet >= top)
		return 0;
	V3 d = vsub(*p, b->c);
	if (fabsf(d.x) > b->rxz + r || fabsf(d.z) > b->rxz + r)
		return 0;
	float lx, lz;
	to_local(b, d, &lx, &lz);
	float qx = clampf(lx, -b->h.x, b->h.x), qz = clampf(lz, -b->h.z, b->h.z);
	float dx = lx - qx, dz = lz - qz;
	float d2 = dx * dx + dz * dz;
	if (d2 >= r * r)
		return 0;
	float pen_h, nx, nz;
	if (d2 > 1e-10f) {
		float dist = sqrtf(d2);
		pen_h = r - dist;
		nx = dx / dist;
		nz = dz / dist;
	} else {
		float px = b->h.x - lx, mx = b->h.x + lx, pz = b->h.z - lz, mz = b->h.z + lz;
		pen_h = px;
		nx = 1;
		nz = 0;
		if (mx < pen_h) {
			pen_h = mx;
			nx = -1;
			nz = 0;
		}
		if (pz < pen_h) {
			pen_h = pz;
			nx = 0;
			nz = 1;
		}
		if (mz < pen_h) {
			pen_h = mz;
			nx = 0;
			nz = -1;
		}
		pen_h += r;
	}
	float up = top - feet, down = head - bot;
	if (up <= step_allow || (up <= pen_h && up <= down)) {
		*n_out = v3(0, 1, 0);
		*pen_out = up;
	} else if (down <= pen_h) {
		*n_out = v3(0, -1, 0);
		*pen_out = down;
	} else {
		*n_out = from_local(b, nx, 0, nz);
		*pen_out = pen_h;
	}
	return 1;
}

void move_cyl(V3 *pos, V3 *vel, float r, float h, float dt, int grounded, Contact *ct)
{
	memset(ct, 0, sizeof *ct);
	ct->floor_box = -1;
	V3 mv = vmul(*vel, dt);
	float len = vlen(mv);
	int n = (int)ceilf(len / 0.2f);
	if (n < 1)
		n = 1;
	if (n > 64)
		n = 64;
	V3 stepv = vmul(mv, 1.0f / n);
	for (int s = 0; s < n; s++) {
		*pos = vadd(*pos, stepv);
		for (int it = 0; it < 3; it++) {
			int any = 0;
			for (int i = 0; i < nboxes; i++) {
				const Box *b = &boxes[i];
				V3 nrm;
				float pen;
				float allow = grounded ? 0.72f : (vel->y < 4.0f ? 0.3f : 0.0f);
				if (!resolve(pos, r, h, b, allow, &nrm, &pen))
					continue;
				any = 1;
				*pos = vadd(*pos, vmul(nrm, pen + 1e-4f));
				if (nrm.y > 0.7f) {
					ct->on_floor = 1;
					ct->floor_box = i;
					if (pen > 0.05f && grounded)
						ct->stepped += pen;
				} else if (nrm.y < -0.7f) {
				} else {
					ct->hit_wall = 1;
					ct->wall_n = nrm;
				}
				float vn = vdot(*vel, nrm);
				if (vn < 0.0f) {
					*vel = vsub(*vel, vmul(nrm, vn));
					if (nrm.y <= 0.7f)
						stepv = vsub(stepv, vmul(nrm, vdot(stepv, nrm)));
					else if (stepv.y < 0.0f)
						stepv.y = 0.0f;
				}
			}
			if (!any)
				break;
		}
	}
}
