#include <string.h>
#include <pthread.h>
#include "game.h"

#define RATE 48000.0f
#define VOICES 24
#define QUEUE 64

enum { W_SINE, W_SQUARE, W_TRI, W_NOISE };

typedef struct {
	int wave;
	float f0, f1, dur, noise, lp, vol, attack;
} Preset;

static const Preset P[] = {
	[SFX_SHOT] = {W_SQUARE, 220.0f, 90.0f, 0.07f, 0.75f, 0.55f, 0.55f, 0.001f},
	[SFX_SHOTGUN] = {W_SQUARE, 120.0f, 45.0f, 0.24f, 0.85f, 0.35f, 0.9f, 0.001f},
	[SFX_JUMP] = {W_TRI, 300.0f, 620.0f, 0.09f, 0.0f, 1.0f, 0.35f, 0.003f},
	[SFX_AIRJUMP] = {W_TRI, 520.0f, 980.0f, 0.1f, 0.05f, 1.0f, 0.35f, 0.003f},
	[SFX_LAND] = {W_SINE, 110.0f, 55.0f, 0.12f, 0.4f, 0.2f, 0.7f, 0.002f},
	[SFX_DASH] = {W_NOISE, 900.0f, 300.0f, 0.22f, 1.0f, 0.12f, 0.7f, 0.02f},
	[SFX_SLIDE] = {W_NOISE, 500.0f, 300.0f, 0.3f, 1.0f, 0.07f, 0.5f, 0.02f},
	[SFX_HIT] = {W_SQUARE, 1500.0f, 1400.0f, 0.035f, 0.0f, 0.8f, 0.3f, 0.001f},
	[SFX_HEAD] = {W_SINE, 1900.0f, 2400.0f, 0.16f, 0.0f, 1.0f, 0.45f, 0.001f},
	[SFX_KILL] = {W_SQUARE, 900.0f, 160.0f, 0.13f, 0.25f, 0.6f, 0.5f, 0.001f},
	[SFX_HURT] = {W_SQUARE, 240.0f, 110.0f, 0.16f, 0.2f, 0.4f, 0.6f, 0.002f},
	[SFX_PAD] = {W_TRI, 180.0f, 900.0f, 0.28f, 0.0f, 1.0f, 0.5f, 0.003f},
	[SFX_WALL] = {W_SINE, 260.0f, 140.0f, 0.08f, 0.5f, 0.3f, 0.5f, 0.002f},
	[SFX_WAVE] = {W_TRI, 660.0f, 990.0f, 0.4f, 0.0f, 1.0f, 0.45f, 0.005f},
	[SFX_DEATH] = {W_SQUARE, 420.0f, 60.0f, 0.7f, 0.1f, 0.4f, 0.6f, 0.005f},
	[SFX_PUNCH] = {W_NOISE, 400.0f, 200.0f, 0.08f, 1.0f, 0.2f, 0.5f, 0.002f},
};

typedef struct {
	int id;
	float vol, pitch;
} Cmd;

typedef struct {
	int on;
	Preset p;
	float t, phase, vol, pitch, lpz;
} Voice;

static Voice voices[VOICES];
static Cmd queue[QUEUE];
static int qn;
static pthread_mutex_t qmu = PTHREAD_MUTEX_INITIALIZER;
static volatile float wind_target;
static float wind_level, wind_z1, wind_z2;
static uint32_t nstate = 0x9E3779B9u;

static inline float noise(void)
{
	nstate ^= nstate << 13;
	nstate ^= nstate >> 17;
	nstate ^= nstate << 5;
	return (float)(int32_t)nstate * (1.0f / 2147483648.0f);
}

void sfx(int id, float vol, float pitch)
{
	pthread_mutex_lock(&qmu);
	if (qn < QUEUE)
		queue[qn++] = (Cmd){id, vol, pitch};
	pthread_mutex_unlock(&qmu);
}

void audio_wind(float amount)
{
	wind_target = amount;
}

static void start(Cmd c)
{
	int best = 0;
	float oldest = -1.0f;
	for (int i = 0; i < VOICES; i++) {
		if (!voices[i].on) {
			best = i;
			oldest = 1e9f;
			break;
		}
		if (voices[i].t > oldest) {
			oldest = voices[i].t;
			best = i;
		}
	}
	Voice *v = &voices[best];
	v->on = 1;
	v->p = P[c.id];
	v->t = 0.0f;
	v->phase = 0.0f;
	v->vol = c.vol;
	v->pitch = c.pitch;
	v->lpz = 0.0f;
}

static void mix(int16_t *out, int frames)
{
	Cmd local[QUEUE];
	int n = 0;
	if (pthread_mutex_trylock(&qmu) == 0) {
		n = qn;
		memcpy(local, queue, sizeof(Cmd) * n);
		qn = 0;
		pthread_mutex_unlock(&qmu);
	}
	for (int i = 0; i < n; i++)
		start(local[i]);
	const float dt = 1.0f / RATE;
	float wt = wind_target;
	for (int f = 0; f < frames; f++) {
		float s = 0.0f;
		for (int i = 0; i < VOICES; i++) {
			Voice *v = &voices[i];
			if (!v->on)
				continue;
			Preset *p = &v->p;
			float k = v->t / p->dur;
			if (k >= 1.0f) {
				v->on = 0;
				continue;
			}
			float freq = p->f0 * powf(p->f1 / p->f0, k) * v->pitch;
			v->phase += freq * dt;
			v->phase -= (float)(int)v->phase;
			float o;
			switch (p->wave) {
			case W_SINE: o = sinf(v->phase * TAU_F); break;
			case W_SQUARE: o = v->phase < 0.5f ? 1.0f : -1.0f; break;
			case W_TRI: o = 4.0f * fabsf(v->phase - 0.5f) - 1.0f; break;
			default: o = 0.0f; break;
			}
			if (p->noise > 0.0f)
				o = o * (1.0f - p->noise) + noise() * p->noise;
			v->lpz += (o - v->lpz) * p->lp;
			float env = v->t < p->attack ? v->t / p->attack : expf(-4.5f * k) * (1.0f - k);
			s += v->lpz * env * v->vol * p->vol;
			v->t += dt;
		}
		wind_level += (wt - wind_level) * 0.0005f;
		if (wind_level > 0.001f) {
			float w = noise();
			wind_z1 += (w - wind_z1) * 0.04f;
			wind_z2 += (wind_z1 - wind_z2) * 0.04f;
			s += wind_z2 * wind_level * 1.6f;
		}
		s *= 0.55f;
		s = s / (1.0f + fabsf(s));
		int16_t v16 = (int16_t)(clampf(s, -1.0f, 1.0f) * 30000.0f);
		out[f * 2] = v16;
		out[f * 2 + 1] = v16;
	}
}

void audio_init(void)
{
	pthread_mutex_init(&qmu, NULL);
	plat_audio(mix);
}
