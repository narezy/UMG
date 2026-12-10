#include <math.h>
#include <string.h>
#include "plat.h"

#define W 1280
#define H 720

static volatile int beep;

static void audio(int16_t *out, int frames)
{
	static float ph;
	static int left;
	if (beep) {
		beep = 0;
		left = 4800;
	}
	for (int i = 0; i < frames; i++) {
		int16_t s = 0;
		if (left > 0) {
			left--;
			ph += 660.0f / 48000.0f;
			if (ph > 1.0f)
				ph -= 1.0f;
			s = (int16_t)((ph < 0.5f ? 1 : -1) * 6000 * left / 4800);
		}
		out[i * 2] = s;
		out[i * 2 + 1] = s;
	}
}

static void rect(uint32_t *fb, int pitch, int x, int y, int w, int h, uint32_t c)
{
	for (int j = y; j < y + h; j++) {
		if (j < 0 || j >= H)
			continue;
		for (int i = x; i < x + w; i++)
			if (i >= 0 && i < W)
				fb[j * pitch + i] = c;
	}
}

int main(void)
{
	if (!plat_init(W, H))
		for (;;)
			;
	plat_audio(audio);
	float px = W / 2, py = H / 2;
	uint32_t prev = 0;
	double last = plat_time();
	while (plat_running()) {
		double now = plat_time();
		float dt = (float)(now - last);
		last = now;
		Pad p;
		plat_pad(&p);
		if ((p.buttons & BTN_CROSS) && !(prev & BTN_CROSS)) {
			beep = 1;
			plat_log("cross pressed");
		}
		prev = p.buttons;
		float lx = fabsf(p.lx) > 0.15f ? p.lx : 0.0f;
		float ly = fabsf(p.ly) > 0.15f ? p.ly : 0.0f;
		px += lx * 600.0f * dt;
		py += ly * 600.0f * dt;
		int pitch;
		uint32_t *fb = plat_backbuffer(&pitch);
		uint32_t bg = 0xFF3A80EB;
		if (p.buttons & BTN_CROSS) bg = 0xFF5AE673;
		if (p.buttons & BTN_CIRCLE) bg = 0xFFFF6B60;
		if (p.buttons & BTN_SQUARE) bg = 0xFFB894FF;
		if (p.buttons & BTN_TRIANGLE) bg = 0xFF4DD9C4;
		if (!p.connected) bg = 0xFF404040;
		for (int i = 0; i < W * H; i++)
			fb[i] = bg;
		rect(fb, pitch, (int)px - 40, (int)py - 40, 80, 80, 0xFFFFF7E6);
		rect(fb, pitch, W / 2 - 300 + (int)(p.rx * 280), 40, 40, 40, 0xFF161420);
		rect(fb, pitch, 40, H - 60, (int)(p.r2 * 400), 20, 0xFFFFD84D);
		rect(fb, pitch, 40, H - 90, (int)(p.l2 * 400), 20, 0xFF6BCB7F);
		plat_present();
		plat_lightbar(lx != 0 ? 255 : 60, 120, 255);
	}
	plat_shutdown();
	return 0;
}
