#pragma once
#include <math.h>
#include <stdint.h>

#define PI_F 3.14159265f
#define TAU_F 6.2831853f

typedef struct {
	float x, y, z;
} V3;

typedef struct {
	V3 x, y, z;
} M3;

static inline V3 v3(float x, float y, float z) { return (V3){x, y, z}; }
static inline V3 vadd(V3 a, V3 b) { return (V3){a.x + b.x, a.y + b.y, a.z + b.z}; }
static inline V3 vsub(V3 a, V3 b) { return (V3){a.x - b.x, a.y - b.y, a.z - b.z}; }
static inline V3 vmul(V3 a, float s) { return (V3){a.x * s, a.y * s, a.z * s}; }
static inline V3 vmad(V3 a, V3 b, float s) { return (V3){a.x + b.x * s, a.y + b.y * s, a.z + b.z * s}; }
static inline float vdot(V3 a, V3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static inline V3 vcross(V3 a, V3 b) { return (V3){a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }
static inline float vlen(V3 a) { return sqrtf(vdot(a, a)); }
static inline float hlen(V3 a) { return sqrtf(a.x * a.x + a.z * a.z); }
static inline V3 hflat(V3 a) { return (V3){a.x, 0.0f, a.z}; }
static inline int vzero(V3 a) { return a.x == 0.0f && a.y == 0.0f && a.z == 0.0f; }
static inline V3 vnorm(V3 a)
{
	float l = vlen(a);
	return l > 1e-6f ? vmul(a, 1.0f / l) : (V3){0, 0, 0};
}
static inline V3 vlerp(V3 a, V3 b, float t) { return vadd(a, vmul(vsub(b, a), t)); }

static inline float clampf(float v, float a, float b) { return v < a ? a : (v > b ? b : v); }
static inline float minf(float a, float b) { return a < b ? a : b; }
static inline float maxf(float a, float b) { return a > b ? a : b; }
static inline float lerpf(float a, float b, float t) { return a + (b - a) * t; }
static inline float damp(float k, float dt) { return 1.0f - expf(-k * dt); }
static inline float signf(float v) { return v > 0.0f ? 1.0f : (v < 0.0f ? -1.0f : 0.0f); }
static inline float move_toward(float a, float b, float d)
{
	if (fabsf(b - a) <= d)
		return b;
	return a + signf(b - a) * d;
}
static inline float wrap_pi(float a)
{
	while (a > PI_F)
		a -= TAU_F;
	while (a < -PI_F)
		a += TAU_F;
	return a;
}
static inline float lerp_angle(float a, float b, float t) { return a + wrap_pi(b - a) * t; }

static inline V3 vmove_toward(V3 a, V3 b, float d)
{
	V3 v = vsub(b, a);
	float l = vlen(v);
	if (l <= d || l < 1e-6f)
		return b;
	return vmad(a, v, d / l);
}

static inline V3 rot_y(V3 v, float a)
{
	float c = cosf(a), s = sinf(a);
	return (V3){v.x * c + v.z * s, v.y, -v.x * s + v.z * c};
}

static inline float signed_angle_y(V3 from, V3 to)
{
	float a = atan2f(from.x, from.z);
	float b = atan2f(to.x, to.z);
	return wrap_pi(b - a);
}

static inline M3 m3_id(void) { return (M3){{1, 0, 0}, {0, 1, 0}, {0, 0, 1}}; }
static inline M3 m3_yaw(float a)
{
	float c = cosf(a), s = sinf(a);
	return (M3){{c, 0, -s}, {0, 1, 0}, {s, 0, c}};
}
static inline M3 m3_pitch(float a)
{
	float c = cosf(a), s = sinf(a);
	return (M3){{1, 0, 0}, {0, c, s}, {0, -s, c}};
}
static inline M3 m3_roll(float a)
{
	float c = cosf(a), s = sinf(a);
	return (M3){{c, s, 0}, {-s, c, 0}, {0, 0, 1}};
}
static inline V3 m3_apply(M3 m, V3 v)
{
	return (V3){m.x.x * v.x + m.y.x * v.y + m.z.x * v.z, m.x.y * v.x + m.y.y * v.y + m.z.y * v.z, m.x.z * v.x + m.y.z * v.y + m.z.z * v.z};
}
static inline V3 m3_tapply(M3 m, V3 v) { return (V3){vdot(m.x, v), vdot(m.y, v), vdot(m.z, v)}; }
static inline M3 m3_mul(M3 a, M3 b) { return (M3){m3_apply(a, b.x), m3_apply(a, b.y), m3_apply(a, b.z)}; }
static inline M3 m3_scale(M3 m, float s) { return (M3){vmul(m.x, s), vmul(m.y, s), vmul(m.z, s)}; }

static inline M3 m3_look(V3 fwd)
{
	V3 z = vmul(vnorm(fwd), -1.0f);
	V3 up = fabsf(z.y) > 0.98f ? v3(1, 0, 0) : v3(0, 1, 0);
	V3 x = vnorm(vcross(up, z));
	V3 y = vcross(z, x);
	return (M3){x, y, z};
}

extern uint32_t rng_state;
static inline uint32_t rng_u32(void)
{
	uint32_t x = rng_state;
	x ^= x << 13;
	x ^= x >> 17;
	x ^= x << 5;
	rng_state = x;
	return x;
}
static inline float randf(void) { return (rng_u32() >> 8) * (1.0f / 16777216.0f); }
static inline float randr(float a, float b) { return a + (b - a) * randf(); }
static inline float randn(void)
{
	float u = maxf(randf(), 1e-7f), v = randf();
	return sqrtf(-2.0f * logf(u)) * cosf(TAU_F * v);
}

static inline uint32_t rgbf(float r, float g, float b)
{
	int R = (int)(clampf(r, 0, 1) * 255.0f + 0.5f);
	int G = (int)(clampf(g, 0, 1) * 255.0f + 0.5f);
	int B = (int)(clampf(b, 0, 1) * 255.0f + 0.5f);
	return 0xFF000000u | (uint32_t)(R << 16) | (uint32_t)(G << 8) | (uint32_t)B;
}

static inline uint32_t rgb_lerp(uint32_t a, uint32_t b, float t)
{
	int k = (int)(clampf(t, 0, 1) * 256.0f);
	int ar = (a >> 16) & 255, ag = (a >> 8) & 255, ab = a & 255;
	int br = (b >> 16) & 255, bg = (b >> 8) & 255, bb = b & 255;
	return 0xFF000000u | (uint32_t)((ar + (((br - ar) * k) >> 8)) << 16) | (uint32_t)((ag + (((bg - ag) * k) >> 8)) << 8) | (uint32_t)(ab + (((bb - ab) * k) >> 8));
}
