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
	if (ntris[1]) {
		memset(depth + (size_t)y0 * W, 0, (size_t)(y1 - y0) * W * sizeof(float));
		t = tris[1];
		n = ntris[1];
		for (int i = 0; i < n; i++)
			if (t[i].ymax >= y0 && t[i].ymin < y1)
				raster_tri(&t[i], y0, y1, 1);
	}
}

static void raster_thread(int id)
{
	for (int s = id; s < NSTRIP; s += NT) {
		int y0 = s * STRIP_H;
		int y1 = y0 + STRIP_H;
		if (y1 > H)
			y1 = H;
		raster_strip(y0, y1);
	}
}

void r_end(uint32_t *fb, int pitch)
{
	target = fb;
	tpitch = pitch;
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
