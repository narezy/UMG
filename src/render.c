#include <stdlib.h>
#include <string.h>
#include <pthread.h>
#include "render.h"
#include "plat.h"

#define MAX_TRIS 90000
#define FOG_N 4096
#define FOG_SCALE 4.0f
#define NEAR 0.05f
#define FAR 900.0f

typedef struct {
	float x, y, iw, uw, vw;
} RV;

typedef struct {
	RV v[3];
	uint32_t col;
	uint16_t flags;
	int16_t ymin, ymax;
} Tri;

typedef struct {
	float x, y, z, u, v;
} CV;

static int W, H, NT, NSTRIP, STRIP_H;
static float *depth;
static uint32_t *target;
static int tpitch;
static Tri *tris[2];
static int ntris[2];
static uint32_t *sky_rows;
static uint16_t fog_lut[FOG_N];
static uint8_t checker[32 * 32];
static Cam cam;
static M3 cam_b;
static float fpx, cx, cy, tanx, tany;
static V3 sun;
static uint32_t fog_col;

static pthread_t threads[16];
static pthread_mutex_t mu = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t cv_go = PTHREAD_COND_INITIALIZER;
static pthread_cond_t cv_done = PTHREAD_COND_INITIALIZER;
static int gen, pending;

static void raster_thread(int id);
static uint32_t shade(uint32_t col, V3 n, int flags);

static void *worker(void *arg)
{
	int id = (int)(intptr_t)arg;
	int last = 0;
	for (;;) {
		pthread_mutex_lock(&mu);
		while (gen == last)
			pthread_cond_wait(&cv_go, &mu);
		last = gen;
		pthread_mutex_unlock(&mu);
		raster_thread(id);
		pthread_mutex_lock(&mu);
		if (--pending == 0)
			pthread_cond_signal(&cv_done);
		pthread_mutex_unlock(&mu);
	}
	return NULL;
}

void r_init(int w, int h, int nthreads)
{
	W = w;
	H = h;
	NT = nthreads < 1 ? 1 : (nthreads > 16 ? 16 : nthreads);
	STRIP_H = 8;
	NSTRIP = (H + STRIP_H - 1) / STRIP_H;
	depth = (float *)aligned_alloc(64, (size_t)W * H * sizeof(float));
	tris[0] = (Tri *)malloc(sizeof(Tri) * MAX_TRIS);
	tris[1] = (Tri *)malloc(sizeof(Tri) * 4096);
	sky_rows = (uint32_t *)malloc(sizeof(uint32_t) * H);
	for (int i = 0; i < FOG_N; i++) {
		float d = i / FOG_SCALE;
		float f = 1.0f - expf(-0.0085f * d);
		fog_lut[i] = (uint16_t)(f * 256.0f);
	}
	for (int y = 0; y < 32; y++)
		for (int x = 0; x < 32; x++) {
			float c = (((x >> 4) + (y >> 4)) % 2 == 0) ? 0.96f : 0.79f;
			if ((x & 15) == 0 || (y & 15) == 0)
				c *= 0.9f;
			checker[y * 32 + x] = (uint8_t)(c * 255.0f);
		}
	sun = vnorm(v3(0.326f, 0.788f, 0.522f));
	fog_col = rgbf(0.7f, 0.83f, 0.97f);
	pthread_mutex_init(&mu, NULL);
	pthread_cond_init(&cv_go, NULL);
	pthread_cond_init(&cv_done, NULL);
	for (int i = 1; i < NT; i++)
		pthread_create(&threads[i], NULL, worker, (void *)(intptr_t)i);
	plat_log("renderer %dx%d threads %d", W, H, NT);
}

M3 r_cam_basis(void)
{
	return cam_b;
}

int r_tri_count(void)
{
	return ntris[0] + ntris[1];
}

void r_begin(const Cam *c)
{
	cam = *c;
	cam_b = m3_mul(m3_mul(m3_yaw(cam.yaw), m3_pitch(cam.pitch)), m3_roll(cam.roll));
	tany = tanf(cam.fov * 0.5f * PI_F / 180.0f);
	tanx = tany * (float)W / (float)H;
	fpx = (H * 0.5f) / tany;
	cx = W * 0.5f;
	cy = H * 0.5f;
	ntris[0] = ntris[1] = 0;
	uint32_t top = rgbf(0.22f, 0.5f, 0.92f);
	uint32_t hor = rgbf(0.66f, 0.81f, 0.97f);
	uint32_t ground = rgbf(0.6f, 0.73f, 0.88f);
	float cp = cosf(cam.pitch), sp = sinf(cam.pitch);
	for (int y = 0; y < H; y++) {
		float vy = (cy - (y + 0.5f)) / fpx;
		float wy = vy * cp + sp;
		float e = wy / sqrtf(1.0f + vy * vy);
		if (e >= 0.0f)
			sky_rows[y] = rgb_lerp(hor, top, powf(clampf(e * 1.35f, 0, 1), 0.7f));
		else
			sky_rows[y] = rgb_lerp(hor, ground, clampf(-e * 4.0f, 0, 1));
	}
}

int r_project(V3 p, float *sx, float *sy)
{
	V3 v = m3_tapply(cam_b, vsub(p, cam.pos));
	float z = -v.z;
	if (z < NEAR)
		return 0;
	*sx = cx + v.x * fpx / z;
	*sy = cy - v.y * fpx / z;
	return 1;
}

static void emit(int list, const CV *in, int n, uint32_t col, int flags)
{
	CV a[8];
	int na = 0;
	for (int i = 0; i < n; i++) {
		CV p = in[i], q = in[(i + 1) % n];
		int pin = p.z >= NEAR, qin = q.z >= NEAR;
		if (pin)
			a[na++] = p;
		if (pin != qin) {
			float t = (NEAR - p.z) / (q.z - p.z);
			CV r = {p.x + (q.x - p.x) * t, p.y + (q.y - p.y) * t, NEAR, p.u + (q.u - p.u) * t, p.v + (q.v - p.v) * t};
			a[na++] = r;
		}
	}
	if (na < 3)
		return;
	RV s[8];
	float minx = 1e30f, maxx = -1e30f, miny = 1e30f, maxy = -1e30f;
	for (int i = 0; i < na; i++) {
		float iw = 1.0f / a[i].z;
		s[i].x = cx + a[i].x * fpx * iw;
		s[i].y = cy - a[i].y * fpx * iw;
		s[i].iw = iw;
		s[i].uw = a[i].u * iw;
		s[i].vw = a[i].v * iw;
		minx = minf(minx, s[i].x);
		maxx = maxf(maxx, s[i].x);
		miny = minf(miny, s[i].y);
		maxy = maxf(maxy, s[i].y);
	}
	if (maxx < 0 || minx > W || maxy < 0 || miny > H)
		return;
	int cap = list ? 4096 : MAX_TRIS;
	for (int i = 1; i + 1 < na; i++) {
		if (ntris[list] >= cap)
			return;
		Tri *t = &tris[list][ntris[list]];
		t->v[0] = s[0];
		t->v[1] = s[i];
		t->v[2] = s[i + 1];
		float area = (t->v[1].x - t->v[0].x) * (t->v[2].y - t->v[0].y) - (t->v[2].x - t->v[0].x) * (t->v[1].y - t->v[0].y);
		if (fabsf(area) < 0.01f)
			continue;
		float y0 = minf(t->v[0].y, minf(t->v[1].y, t->v[2].y));
		float y1 = maxf(t->v[0].y, maxf(t->v[1].y, t->v[2].y));
		t->ymin = (int16_t)clampf(floorf(y0), -1, H + 1);
		t->ymax = (int16_t)clampf(ceilf(y1), -1, H + 1);
		t->col = col;
		t->flags = (uint16_t)flags;
		ntris[list]++;
	}
}

static uint32_t shade(uint32_t col, V3 n, int flags)
{
	if (flags & R_GLOW)
		return col;
	float ndl = vdot(n, sun);
	float toon = ndl > 0.5f ? 1.0f : (ndl > 0.12f ? 0.6f : 0.3f);
	float k = 0.6f + 0.42f * toon;
	if (n.y < -0.5f)
		k = 0.58f;
	float r = ((col >> 16) & 255) * k, g = ((col >> 8) & 255) * k, b = (col & 255) * k;
	int R = r > 255 ? 255 : (int)r, G = g > 255 ? 255 : (int)g, B = b > 255 ? 255 : (int)b;
	return 0xFF000000u | (uint32_t)(R << 16) | (uint32_t)(G << 8) | (uint32_t)B;
}

static const int FACE[6][4] = {
	{1, 3, 7, 5},
	{0, 4, 6, 2},
	{2, 6, 7, 3},
	{0, 1, 5, 4},
	{4, 5, 7, 6},
	{0, 2, 3, 1},
};

void r_box(V3 c, M3 m, V3 h, uint32_t col, int flags)
{
	int list = (flags & R_VM) ? 1 : 0;
	V3 ax = vmul(m.x, h.x), ay = vmul(m.y, h.y), az = vmul(m.z, h.z);
	float rad = vlen(ax) + vlen(ay) + vlen(az);
	V3 vc = m3_tapply(cam_b, vsub(c, cam.pos));
	float z = -vc.z;
	if (z + rad < NEAR || z - rad > FAR)
		return;
	if (fabsf(vc.x) - rad * 1.6f > z * tanx || fabsf(vc.y) - rad * 1.6f > z * tany)
		return;
	V3 vx = m3_tapply(cam_b, ax), vy = m3_tapply(cam_b, ay), vz = m3_tapply(cam_b, az);
	V3 vp[8], wp[8];
	for (int i = 0; i < 8; i++) {
		float sx = (i & 1) ? 1.0f : -1.0f, sy = (i & 2) ? 1.0f : -1.0f, sz = (i & 4) ? 1.0f : -1.0f;
		vp[i] = vadd(vadd(vadd(vc, vmul(vx, sx)), vmul(vy, sy)), vmul(vz, sz));
		if (flags & R_TEX)
			wp[i] = vadd(vadd(vadd(c, vmul(ax, sx)), vmul(ay, sy)), vmul(az, sz));
	}
	V3 nx = vnorm(m.x), ny = vnorm(m.y), nz = vnorm(m.z);
	V3 normals[6] = {nx, vmul(nx, -1), ny, vmul(ny, -1), nz, vmul(nz, -1)};
	V3 vnormals[6] = {vx, vmul(vx, -1), vy, vmul(vy, -1), vz, vmul(vz, -1)};
	for (int f = 0; f < 6; f++) {
		const int *q = FACE[f];
		V3 fc = vmul(vadd(vadd(vp[q[0]], vp[q[1]]), vadd(vp[q[2]], vp[q[3]])), 0.25f);
		if (vdot(fc, vnormals[f]) >= 0.0f)
			continue;
		V3 n = normals[f];
		uint32_t fcol = shade(col, n, flags);
		CV cv[4];
		int mode = 0;
		if (flags & R_TEX) {
			float axn = fabsf(n.x), ayn = fabsf(n.y), azn = fabsf(n.z);
			if (ayn >= axn && ayn >= azn)
				mode = 0;
			else if (axn >= azn)
				mode = 1;
			else
				mode = 2;
		}
		for (int k = 0; k < 4; k++) {
			V3 p = vp[q[k]];
			cv[k].x = p.x;
			cv[k].y = p.y;
			cv[k].z = -p.z;
			cv[k].u = 0;
			cv[k].v = 0;
			if (flags & R_TEX) {
				V3 w = wp[q[k]];
				float u, v;
				if (mode == 0) {
					u = w.x;
					v = w.z;
				} else if (mode == 1) {
					u = w.z;
					v = w.y;
				} else {
					u = w.x;
					v = w.y;
				}
				cv[k].u = u * 0.25f + 1024.0f;
				cv[k].v = v * 0.25f + 1024.0f;
			}
		}
		emit(list, cv, 4, fcol, flags);
	}
}

void r_beam(V3 a, V3 b, float width, uint32_t col, int flags)
{
	V3 d = vsub(b, a);
	float l = vlen(d);
	if (l < 1e-4f)
		return;
	M3 m = m3_look(d);
	r_box(vmul(vadd(a, b), 0.5f), m, v3(width, width, l * 0.5f), col, flags | R_GLOW);
}

static void raster_tri(const Tri *t, int y0, int y1, int nofog)
{
	const RV *a = &t->v[0], *b = &t->v[1], *c = &t->v[2];
	const RV *tmp;
	if (b->y < a->y) {
		tmp = a;
		a = b;
		b = tmp;
	}
	if (c->y < a->y) {
		tmp = a;
		a = c;
		c = tmp;
	}
	if (c->y < b->y) {
		tmp = b;
		b = c;
		c = tmp;
	}
	float area = (b->x - a->x) * (c->y - a->y) - (c->x - a->x) * (b->y - a->y);
	if (fabsf(area) < 1e-6f)
		return;
	float ia = 1.0f / area;
	float e1y = b->y - a->y, e2y = c->y - a->y, e1x = b->x - a->x, e2x = c->x - a->x;
	float diw_dx = ((b->iw - a->iw) * e2y - (c->iw - a->iw) * e1y) * ia;
	float diw_dy = ((c->iw - a->iw) * e1x - (b->iw - a->iw) * e2x) * ia;
	int tex = t->flags & R_TEX;
	float du_dx = 0, du_dy = 0, dv_dx = 0, dv_dy = 0;
	if (tex) {
		du_dx = ((b->uw - a->uw) * e2y - (c->uw - a->uw) * e1y) * ia;
		du_dy = ((c->uw - a->uw) * e1x - (b->uw - a->uw) * e2x) * ia;
		dv_dx = ((b->vw - a->vw) * e2y - (c->vw - a->vw) * e1y) * ia;
		dv_dy = ((c->vw - a->vw) * e1x - (b->vw - a->vw) * e2x) * ia;
	}
	int ys = (int)ceilf(a->y - 0.5f);
	int ye = (int)ceilf(c->y - 0.5f);
	if (ys < y0)
		ys = y0;
	if (ye > y1)
		ye = y1;
	float inv_ac = e2y > 1e-9f ? e2x / e2y : 0.0f;
	float inv_ab = e1y > 1e-9f ? e1x / e1y : 0.0f;
	float bcy = c->y - b->y;
	float inv_bc = bcy > 1e-9f ? (c->x - b->x) / bcy : 0.0f;
	int cr = (t->col >> 16) & 255, cg = (t->col >> 8) & 255, cb = t->col & 255;
	int fr = (fog_col >> 16) & 255, fg = (fog_col >> 8) & 255, fb = fog_col & 255;
	for (int py = ys; py < ye; py++) {
		float yc = py + 0.5f;
		float xl = a->x + (yc - a->y) * inv_ac;
		float xs = yc < b->y ? a->x + (yc - a->y) * inv_ab : b->x + (yc - b->y) * inv_bc;
		float left = xl < xs ? xl : xs;
		float right = xl < xs ? xs : xl;
		int ix0 = (int)ceilf(left - 0.5f);
		int ix1 = (int)ceilf(right - 0.5f);
		if (ix0 < 0)
			ix0 = 0;
		if (ix1 > W)
			ix1 = W;
		if (ix0 >= ix1)
			continue;
		float px = ix0 + 0.5f;
		float iw = a->iw + diw_dx * (px - a->x) + diw_dy * (yc - a->y);
		float *zrow = depth + (size_t)py * W;
		uint32_t *crow = target + (size_t)py * tpitch;
		if (tex) {
			float uw = a->uw + du_dx * (px - a->x) + du_dy * (yc - a->y);
			float vw = a->vw + dv_dx * (px - a->x) + dv_dy * (yc - a->y);
			for (int x = ix0; x < ix1; x++) {
				if (iw > zrow[x]) {
					zrow[x] = iw;
					float z = 1.0f / iw;
					int tu = (int)(uw * z * 32.0f) & 31;
					int tv = (int)(vw * z * 32.0f) & 31;
					int tx = checker[tv * 32 + tu];
					int r = (cr * tx) >> 8, g = (cg * tx) >> 8, bb = (cb * tx) >> 8;
					int fi = (int)(z * FOG_SCALE);
					int f = fog_lut[fi < FOG_N ? fi : FOG_N - 1];
					r += ((fr - r) * f) >> 8;
					g += ((fg - g) * f) >> 8;
					bb += ((fb - bb) * f) >> 8;
					crow[x] = 0xFF000000u | (uint32_t)(r << 16) | (uint32_t)(g << 8) | (uint32_t)bb;
				}
				iw += diw_dx;
				uw += du_dx;
				vw += dv_dx;
			}
		} else if (nofog) {
			uint32_t col = t->col;
			for (int x = ix0; x < ix1; x++) {
				if (iw > zrow[x]) {
					zrow[x] = iw;
					crow[x] = col;
				}
				iw += diw_dx;
			}
		} else {
			for (int x = ix0; x < ix1; x++) {
				if (iw > zrow[x]) {
					zrow[x] = iw;
					float z = 1.0f / iw;
					int fi = (int)(z * FOG_SCALE);
					int f = fog_lut[fi < FOG_N ? fi : FOG_N - 1];
					int r = cr + (((fr - cr) * f) >> 8);
					int g = cg + (((fg - cg) * f) >> 8);
					int bb = cb + (((fb - cb) * f) >> 8);
					crow[x] = 0xFF000000u | (uint32_t)(r << 16) | (uint32_t)(g << 8) | (uint32_t)bb;
				}
				iw += diw_dx;
			}
		}
	}
}


#define MESH_CACHE 32

typedef struct {
	float sx, sy, sz, r;
	int steps;
	Mesh m;
} MeshEntry;

static MeshEntry mesh_cache[MESH_CACHE];
static int nmesh;

static float axis_coord(int i, int n, float h, float inner, int steps)
{
	if (i == 0)
		return -h;
	if (i == n)
		return h;
	if (i <= steps)
		return -(inner + (h - inner) * (float)(steps - i) / (float)steps);
	if (i >= n - steps) {
		int j = n - i;
		return inner + (h - inner) * (float)(steps - j) / (float)steps;
	}
	return 0.0f;
}

const Mesh *r_rounded_box(V3 size, float radius, int steps)
{
	for (int i = 0; i < nmesh; i++) {
		MeshEntry *e = &mesh_cache[i];
		if (e->steps == steps && fabsf(e->sx - size.x) < 1e-4f && fabsf(e->sy - size.y) < 1e-4f && fabsf(e->sz - size.z) < 1e-4f && fabsf(e->r - radius) < 1e-4f)
			return &e->m;
	}
	if (nmesh >= MESH_CACHE)
		return &mesh_cache[0].m;
	MeshEntry *e = &mesh_cache[nmesh++];
	e->sx = size.x;
	e->sy = size.y;
	e->sz = size.z;
	e->r = radius;
	e->steps = steps;
	V3 h = vmul(size, 0.5f);
	V3 inner = v3(maxf(h.x - radius, 0), maxf(h.y - radius, 0), maxf(h.z - radius, 0));
	int n = 2 * steps + 1;
	int per = (n + 1) * (n + 1);
	Mesh *m = &e->m;
	m->v = (V3 *)malloc(sizeof(V3) * per * 6);
	m->n = (V3 *)malloc(sizeof(V3) * n * n * 2 * 6);
	m->idx = (uint16_t *)malloc(sizeof(uint16_t) * n * n * 6 * 6);
	m->nv = 0;
	m->nt = 0;
	float hh[3] = {h.x, h.y, h.z}, in[3] = {inner.x, inner.y, inner.z};
	for (int f = 0; f < 6; f++) {
		int ax = f / 2;
		float sgn = (f & 1) ? -1.0f : 1.0f;
		int a1 = (ax + 1) % 3, a2 = (ax + 2) % 3;
		int base = m->nv;
		for (int j = 0; j <= n; j++)
			for (int i = 0; i <= n; i++) {
				float p[3];
				p[ax] = hh[ax] * sgn;
				p[a1] = axis_coord(i, n, hh[a1], in[a1], steps);
				p[a2] = axis_coord(j, n, hh[a2], in[a2], steps);
				float c[3], d[3], dl = 0;
				for (int k = 0; k < 3; k++) {
					c[k] = clampf(p[k], -in[k], in[k]);
					d[k] = p[k] - c[k];
					dl += d[k] * d[k];
				}
				if (dl > 1e-12f && radius > 0.0f) {
					dl = sqrtf(dl);
					for (int k = 0; k < 3; k++)
						p[k] = c[k] + d[k] / dl * radius;
				}
				m->v[m->nv++] = v3(p[0], p[1], p[2]);
			}
		for (int j = 0; j < n; j++)
			for (int i = 0; i < n; i++) {
				int q0 = base + j * (n + 1) + i, q1 = q0 + 1, q2 = q0 + (n + 1), q3 = q2 + 1;
				int tri[2][3] = {{q0, q1, q3}, {q0, q3, q2}};
				for (int t = 0; t < 2; t++) {
					V3 A = m->v[tri[t][0]], B = m->v[tri[t][1]], C = m->v[tri[t][2]];
					V3 nn = vcross(vsub(B, A), vsub(C, A));
					float l = vlen(nn);
					if (l < 1e-9f)
						continue;
					nn = vmul(nn, 1.0f / l);
					V3 cen = vmul(vadd(vadd(A, B), C), 1.0f / 3.0f);
					if (vdot(nn, cen) < 0.0f)
						nn = vmul(nn, -1.0f);
					m->n[m->nt] = nn;
					m->idx[m->nt * 3] = (uint16_t)tri[t][0];
					m->idx[m->nt * 3 + 1] = (uint16_t)tri[t][1];
					m->idx[m->nt * 3 + 2] = (uint16_t)tri[t][2];
					m->nt++;
				}
			}
	}
	return m;
}

float r_dist(V3 p)
{
	return vlen(vsub(p, cam.pos));
}

void r_mesh(const Mesh *m, V3 c, M3 b, uint32_t col, int flags)
{
	int list = (flags & R_VM) ? 1 : 0;
	float sc = vlen(b.x);
	float rad = 0.0f;
	for (int i = 0; i < m->nv; i += 7)
		rad = maxf(rad, vlen(m->v[i]));
	rad = rad * sc * 1.2f + 0.05f;
	V3 vc = m3_tapply(cam_b, vsub(c, cam.pos));
	float z = -vc.z;
	if (z + rad < NEAR || z - rad > FAR)
		return;
	if (fabsf(vc.x) - rad * 1.6f > z * tanx || fabsf(vc.y) - rad * 1.6f > z * tany)
		return;
	V3 vx = m3_tapply(cam_b, b.x), vy = m3_tapply(cam_b, b.y), vz = m3_tapply(cam_b, b.z);
	static V3 vp[1024];
	int nv = m->nv > 1024 ? 1024 : m->nv;
	for (int i = 0; i < nv; i++) {
		V3 v = m->v[i];
		vp[i] = vadd(vadd(vadd(vc, vmul(vx, v.x)), vmul(vy, v.y)), vmul(vz, v.z));
	}
	float isc = sc > 1e-6f ? 1.0f / sc : 1.0f;
	for (int t = 0; t < m->nt; t++) {
		int i0 = m->idx[t * 3], i1 = m->idx[t * 3 + 1], i2 = m->idx[t * 3 + 2];
		if (i0 >= nv || i1 >= nv || i2 >= nv)
			continue;
		V3 n = m->n[t];
		V3 vn = vadd(vadd(vmul(vx, n.x), vmul(vy, n.y)), vmul(vz, n.z));
		if (vdot(vp[i0], vn) >= 0.0f)
			continue;
		V3 wn = vmul(vadd(vadd(vmul(b.x, n.x), vmul(b.y, n.y)), vmul(b.z, n.z)), isc);
		uint32_t fcol = shade(col, wn, flags);
		CV cv[3];
		int ids[3] = {i0, i1, i2};
		for (int k = 0; k < 3; k++) {
			cv[k].x = vp[ids[k]].x;
			cv[k].y = vp[ids[k]].y;
			cv[k].z = -vp[ids[k]].z;
			cv[k].u = cv[k].v = 0;
		}
		emit(list, cv, 3, fcol, flags & ~R_TEX);
	}
}

static Post post;
float r_phase_ms[4];
static uint32_t *post_src;
static uint8_t *vign_lut, *seg_lut, *fade_lut;
static uint8_t half_lut[10][10];
static uint8_t line_on[128];
static int need_copy;
static int line_frame;

void r_post(const Post *p)
{
	post = *p;
}

static void post_init(void)
{
	post_src = (uint32_t *)aligned_alloc(64, (size_t)W * H * 4);
	vign_lut = (uint8_t *)malloc((size_t)W * H);
	seg_lut = (uint8_t *)malloc((size_t)W * H);
	fade_lut = (uint8_t *)malloc((size_t)W * H);
	float asp = (float)W / (float)H;
	for (int y = 0; y < H; y++)
		for (int x = 0; x < W; x++) {
			float u = (x + 0.5f) / W - 0.5f, v = (y + 0.5f) / H - 0.5f;
			float r = sqrtf(u * u + v * v);
			float t = clampf((r - 0.45f) / 0.4f, 0, 1);
			float sm = t * t * (3 - 2 * t);
			vign_lut[y * W + x] = (uint8_t)((1.0f - sm * 0.35f) * 255.0f);
			float px = u * asp, py = -v;
			float rr = sqrtf(px * px + py * py);
			float a = atan2f(py, px) / TAU_F + 0.5f;
			int seg = (int)(a * 110.0f);
			seg_lut[y * W + x] = (uint8_t)(seg < 0 ? 0 : seg > 109 ? 109 : seg);
			float ft = clampf((rr - 0.3f) / 0.48f, 0, 1);
			fade_lut[y * W + x] = (uint8_t)(ft * ft * (3 - 2 * ft) * 255.0f);
		}
	float cell = 5.0f;
	for (int y = 0; y < 10; y++)
		for (int x = 0; x < 10; x++) {
			float cx2 = (x + 0.5f) / cell, cy2 = (y + 0.5f) / cell;
			float fx = cx2 + floorf(cy2) * 0.5f;
			fx = fx - floorf(fx) - 0.5f;
			float fy = cy2 - floorf(cy2) - 0.5f;
			half_lut[y][x] = (uint8_t)(clampf(sqrtf(fx * fx + fy * fy), 0, 0.99f) * 255.0f);
		}
}

static void outline_strip(int y0, int y1)
{
	uint32_t ink = 0xFF171421;
	for (int y = y0; y < y1; y++) {
		const float *row = depth + (size_t)y * W;
		const float *up = depth + (size_t)(y > 0 ? y - 1 : y) * W;
		const float *dn = depth + (size_t)(y < H - 1 ? y + 1 : y) * W;
		uint32_t *crow = target + (size_t)y * tpitch;
		for (int x = 0; x < W; x++) {
			float iw = row[x];
			if (iw <= 0.0f)
				continue;
			float l = row[x > 0 ? x - 1 : x], r = row[x < W - 1 ? x + 1 : x], u = up[x], d = dn[x];
			float lx = fabsf(l + r - 2.0f * iw), ly = fabsf(u + d - 2.0f * iw);
			if (maxf(lx, ly) <= 0.12f * iw)
				continue;
			float mn = minf(minf(l, r), minf(u, d));
			float dz = 1.0f / iw;
			float far = mn > 0.0f ? 1.0f / mn : 1e9f;
			if (far - dz <= maxf(0.9f, dz * 0.06f))
				continue;
			float fade = 1.0f - clampf((dz - 35.0f) / 75.0f, 0, 1);
			if (fade <= 0.0f)
				continue;
			crow[x] = fade >= 1.0f ? ink : rgb_lerp(crow[x], ink, fade);
		}
	}
}

static inline int lum8(uint32_t c)
{
	return (((c >> 16) & 255) * 77 + ((c >> 8) & 255) * 150 + (c & 255) * 29) >> 8;
}

static uint16_t *ru_lut;
static uint16_t shade_lut[256];
static uint8_t rad_lut[256];

static void post_tables(void)
{
	ru_lut = (uint16_t *)malloc(sizeof(uint16_t) * (size_t)W * H);
	for (int y = 0; y < H; y++)
		for (int x = 0; x < W; x++) {
			float u = (x + 0.5f) / W - 0.5f, v = (y + 0.5f) / H - 0.5f;
			ru_lut[y * W + x] = (uint16_t)(sqrtf(u * u + v * v) * 65535.0f);
		}
	for (int g = 0; g < 256; g++) {
		float gf = g / 255.0f;
		float t = clampf((gf - 0.18f) / 0.32f, 0, 1);
		float sh = 1.0f - t * t * (3 - 2 * t);
		shade_lut[g] = (uint16_t)(sh * 256.0f);
		rad_lut[g] = (uint8_t)(sh * 0.48f * 255.0f);
	}
}

static inline int clampi(int v, int a, int b)
{
	return v < a ? a : (v > b ? b : v);
}

static void post_strip(int y0, int y1)
{
	float blur = post.blur;
	float aberr = post.aberr;
	int do_src = need_copy;
	int lines = post.lines > 0.01f;
	int la = (int)(post.lines * 0.32f * 256.0f);
	int desat = (int)(clampf(post.desat, 0, 1) * 256.0f);
	int fa = (int)(clampf(post.flash_a, 0, 1) * 256.0f);
	int fr = (post.flash_col >> 16) & 255, fg = (post.flash_col >> 8) & 255, fb = post.flash_col & 255;
	int impact = post.impact > 0.5f;
	int hurt = (int)(clampf(post.hurt, 0, 1) * 256.0f);
	float cxp = W * 0.5f, cyp = H * 0.5f;
	int src_min = aberr > 0.01f ? 0 : (int)(0.15f * 65535.0f);
	for (int y = y0; y < y1; y++) {
		uint32_t *row = target + (size_t)y * tpitch;
		const uint8_t *vl = vign_lut + (size_t)y * W;
		const uint8_t *sl = seg_lut + (size_t)y * W;
		const uint8_t *fl = fade_lut + (size_t)y * W;
		const uint16_t *rl = ru_lut + (size_t)y * W;
		const uint8_t *hl = half_lut[y % 10];
		float dy = y + 0.5f - cyp;
		int hx = 0;
		for (int x = 0; x < W; x++, hx = hx == 9 ? 0 : hx + 1) {
			uint32_t c = row[x];
			int R = (c >> 16) & 255, G = (c >> 8) & 255, B = c & 255;
			if (do_src && rl[x] > src_min) {
				float ru = rl[x] * (1.0f / 65535.0f);
				float bt = (ru - 0.15f) * (1.0f / 0.55f);
				bt = bt < 0 ? 0 : (bt > 1 ? 1 : bt);
				float bl = blur * 0.06f * bt * bt * (3 - 2 * bt);
				float ca = (aberr * 0.012f + blur * 0.006f) * ru;
				if (bl > 0.003f || ca > 0.0008f) {
					float dx = x + 0.5f - cxp;
					int sr = 0, sg = 0, sb = 0;
					int split = ca * (fabsf(dx) + fabsf(dy)) > 0.7f;
					for (int i = 0; i < 3; i++) {
						float k = 1.0f - bl * i * 0.5f;
						int gx = clampi((int)(cxp + dx * k), 0, W - 1), gy = clampi((int)(cyp + dy * k), 0, H - 1);
						uint32_t sc = post_src[gy * W + gx];
						sg += (sc >> 8) & 255;
						if (split) {
							int rx = clampi((int)(cxp + dx * (k + ca)), 0, W - 1), ry = clampi((int)(cyp + dy * (k + ca)), 0, H - 1);
							int bx = clampi((int)(cxp + dx * (k - ca)), 0, W - 1), by = clampi((int)(cyp + dy * (k - ca)), 0, H - 1);
							sr += (post_src[ry * W + rx] >> 16) & 255;
							sb += post_src[by * W + bx] & 255;
						} else {
							sr += (sc >> 16) & 255;
							sb += sc & 255;
						}
					}
					R = (sr * 85) >> 8;
					G = (sg * 85) >> 8;
					B = (sb * 85) >> 8;
				}
			}
			int g = (R * 77 + G * 150 + B * 29) >> 8;
			if (g < 128) {
				int shade = shade_lut[g];
				int rad = rad_lut[g];
				int dist = hl[hx];
				int lo = rad - 15, hi = rad + 15;
				int dm = dist <= lo ? 256 : dist >= hi ? 0 : ((hi - dist) * 256) / 30;
				int k = (dm * shade) >> 8;
				if (k > 0) {
					int tr = (R >> 1) + 6, tg = (G >> 1) + 5, tb = (B >> 1) + 8;
					R += ((tr - R) * k) >> 8;
					G += ((tg - G) * k) >> 8;
					B += ((tb - B) * k) >> 8;
				}
			}
			if (desat) {
				int gr = (g * 269) >> 8, gg = (g * 218) >> 8, gb = (g * 218) >> 8;
				if (gr > 255)
					gr = 255;
				R += ((gr - R) * desat) >> 8;
				G += ((gg - G) * desat) >> 8;
				B += ((gb - B) * desat) >> 8;
			}
			if (fa) {
				R += ((fr - R) * fa) >> 8;
				G += ((fg - G) * fa) >> 8;
				B += ((fb - B) * fa) >> 8;
			}
			int v = vl[x];
			if (v < 255) {
				R = (R * v) >> 8;
				G = (G * v) >> 8;
				B = (B * v) >> 8;
				if (hurt) {
					int a = ((255 - v) * hurt * 3) >> 8;
					if (a > 256)
						a = 256;
					R += ((191 - R) * a) >> 8;
					G += ((5 - G) * a) >> 8;
					B += ((5 - B) * a) >> 8;
				}
			}
			if (impact) {
				int bw = g >= 107 ? 0 : 255;
				R = G = B = bw;
			}
			if (lines && fl[x] && line_on[sl[x]]) {
				int a = (fl[x] * la) >> 8;
				R += ((255 - R) * a) >> 8;
				G += ((255 - G) * a) >> 8;
				B += ((255 - B) * a) >> 8;
			}
			row[x] = 0xFF000000u | (uint32_t)(R << 16) | (uint32_t)(G << 8) | (uint32_t)B;
		}
	}
}

static void raster_strip(int y0, int y1)
{
	for (int y = y0; y < y1; y++) {
		uint32_t *row = target + (size_t)y * tpitch;
		uint32_t c = sky_rows[y];
		for (int x = 0; x < W; x++)
			row[x] = c;
	}
	memset(depth + (size_t)y0 * W, 0, (size_t)(y1 - y0) * W * sizeof(float));
	int n = ntris[0];
	const Tri *t = tris[0];
	for (int i = 0; i < n; i++)
		if (t[i].ymax >= y0 && t[i].ymin < y1)
			raster_tri(&t[i], y0, y1, t[i].flags & R_NOFOG);
}

static void vm_strip(int y0, int y1)
{
	if (ntris[1]) {
		memset(depth + (size_t)y0 * W, 0, (size_t)(y1 - y0) * W * sizeof(float));
		const Tri *t = tris[1];
		int n = ntris[1];
		for (int i = 0; i < n; i++)
			if (t[i].ymax >= y0 && t[i].ymin < y1)
				raster_tri(&t[i], y0, y1, 1);
	}
	if (need_copy)
		for (int y = y0; y < y1; y++)
			memcpy(post_src + (size_t)y * W, target + (size_t)y * tpitch, (size_t)W * 4);
}

enum { PH_RASTER, PH_OUTLINE, PH_VM, PH_POST };
static int phase;

static void raster_thread(int id)
{
	for (int s = id; s < NSTRIP; s += NT) {
		int y0 = s * STRIP_H;
		int y1 = y0 + STRIP_H;
		if (y1 > H)
			y1 = H;
		switch (phase) {
		case PH_RASTER: raster_strip(y0, y1); break;
		case PH_OUTLINE: outline_strip(y0, y1); break;
		case PH_VM: vm_strip(y0, y1); break;
		default: post_strip(y0, y1); break;
		}
	}
}

static void run_phase(int ph)
{
	phase = ph;
	if (NT > 1) {
		pthread_mutex_lock(&mu);
		pending = NT - 1;
		gen++;
		pthread_cond_broadcast(&cv_go);
		pthread_mutex_unlock(&mu);
	}
	raster_thread(0);
	if (NT > 1) {
		pthread_mutex_lock(&mu);
		while (pending > 0)
			pthread_cond_wait(&cv_done, &mu);
		pthread_mutex_unlock(&mu);
	}
}

static uint32_t hash_u(uint32_t x)
{
	x ^= x >> 16;
	x *= 0x7feb352dU;
	x ^= x >> 15;
	x *= 0x846ca68bU;
	x ^= x >> 16;
	return x;
}

void r_end(uint32_t *fb, int pitch)
{
	target = fb;
	tpitch = pitch;
	if (!post_src) {
		post_init();
		post_tables();
	}
	need_copy = post.blur > 0.01f || post.aberr > 0.01f;
	line_frame++;
	if (post.lines > 0.01f) {
		uint32_t f = (uint32_t)(line_frame / 4);
		for (int i = 0; i < 110; i++)
			line_on[i] = (hash_u((uint32_t)i + f * 17u * 131u) & 1023) > 891;
	}
	double t0 = plat_time();
	run_phase(PH_RASTER);
	double t1 = plat_time();
	run_phase(PH_OUTLINE);
	double t2 = plat_time();
	run_phase(PH_VM);
	double t3 = plat_time();
	run_phase(PH_POST);
	double t4 = plat_time();
	float m[4] = {(float)(t1 - t0), (float)(t2 - t1), (float)(t3 - t2), (float)(t4 - t3)};
	for (int i = 0; i < 4; i++)
		r_phase_ms[i] = r_phase_ms[i] * 0.9f + m[i] * 100.0f;
}
