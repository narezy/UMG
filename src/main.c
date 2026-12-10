#include <stdlib.h>
#include "game.h"
#include "text.h"

#define W 1280
#define H 720

int main(void)
{
	if (!plat_init(W, H)) {
		plat_log("platform init failed");
		for (;;)
			;
	}
	r_init(W, H, plat_cores());
	audio_init();
	game_init();
	double last = plat_time();
	long frames = 0;
	while (plat_running()) {
		double now = plat_time();
		float dt = (float)(now - last);
		last = now;
		dt = clampf(dt, 1.0f / 240.0f, 1.0f / 20.0f);
		Pad p;
		plat_pad(&p);
		in.prev = in.now;
		in.now = p.buttons;
		in.lx = p.lx;
		in.ly = p.ly;
		in.rx = p.rx;
		in.ry = p.ry;
		in.l2 = p.l2;
		in.r2 = p.r2;
		game_tick(dt);
		game_frame(dt);
		int pitch;
		uint32_t *fb = plat_backbuffer(&pitch);
		game_render(fb, pitch, W, H);
		plat_present();
		frames++;
		if (frames == 1 || frames % 600 == 0) {
			char buf[160];
			game_stats(buf, sizeof buf);
			plat_log("frame %ld %s", frames, buf);
		}
	}
	plat_shutdown();
	return 0;
}
