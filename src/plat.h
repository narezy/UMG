#pragma once
#include <stdint.h>

enum {
	BTN_CROSS = 1 << 0,
	BTN_CIRCLE = 1 << 1,
	BTN_SQUARE = 1 << 2,
	BTN_TRIANGLE = 1 << 3,
	BTN_L1 = 1 << 4,
	BTN_R1 = 1 << 5,
	BTN_L2 = 1 << 6,
	BTN_R2 = 1 << 7,
	BTN_L3 = 1 << 8,
	BTN_R3 = 1 << 9,
	BTN_OPTIONS = 1 << 10,
	BTN_UP = 1 << 11,
	BTN_DOWN = 1 << 12,
	BTN_LEFT = 1 << 13,
	BTN_RIGHT = 1 << 14,
	BTN_TOUCH = 1 << 15,
};

typedef struct {
	float lx, ly, rx, ry, l2, r2;
	uint32_t buttons;
	int connected;
} Pad;

typedef void (*AudioFn)(int16_t *out, int frames);

int plat_init(int w, int h);
void plat_shutdown(void);
int plat_running(void);
uint32_t *plat_backbuffer(int *pitch);
void plat_present(void);
void plat_pad(Pad *p);
void plat_rumble(float big, float small);
void plat_lightbar(int r, int g, int b);
double plat_time(void);
void plat_audio(AudioFn fn);
void plat_log(const char *fmt, ...);
int plat_cores(void);
