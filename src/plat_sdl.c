#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdarg.h>
#include <math.h>
#include <SDL2/SDL.h>
#include "plat.h"

static SDL_Window *win;
static SDL_Renderer *ren;
static SDL_Texture *tex;
static uint32_t *back;
static int W, H;
static int running = 1;
static AudioFn audio_fn;
static float mdx, mdy;
static int frames_left = -1;
static int headless;

void plat_log(const char *fmt, ...)
{
	va_list ap;
	va_start(ap, fmt);
	fprintf(stderr, "[UMG] ");
	vfprintf(stderr, fmt, ap);
	fprintf(stderr, "\n");
	va_end(ap);
}

double plat_time(void)
{
	return (double)SDL_GetPerformanceCounter() / (double)SDL_GetPerformanceFrequency();
}

int plat_cores(void)
{
	int n = SDL_GetCPUCount();
	return n > 6 ? 6 : n;
}

int plat_init(int w, int h)
{
	W = w;
	H = h;
	const char *f = getenv("UMG_FRAMES");
	if (f)
		frames_left = atoi(f);
	headless = getenv("UMG_HEADLESS") != NULL;
	if (SDL_Init(SDL_INIT_VIDEO | SDL_INIT_AUDIO | SDL_INIT_TIMER) != 0) {
		plat_log("SDL_Init: %s", SDL_GetError());
		return 0;
	}
	back = (uint32_t *)aligned_alloc(64, (size_t)W * H * 4);
	memset(back, 0, (size_t)W * H * 4);
	if (headless)
		return 1;
	win = SDL_CreateWindow("untitled momentum game (ps4 port, pc build)", SDL_WINDOWPOS_CENTERED, SDL_WINDOWPOS_CENTERED, W, H, SDL_WINDOW_RESIZABLE);
	if (!win) {
		plat_log("SDL_CreateWindow: %s", SDL_GetError());
		return 0;
	}
	ren = SDL_CreateRenderer(win, -1, SDL_RENDERER_PRESENTVSYNC);
	tex = SDL_CreateTexture(ren, SDL_PIXELFORMAT_ARGB8888, SDL_TEXTUREACCESS_STREAMING, W, H);
	SDL_SetRelativeMouseMode(SDL_TRUE);
	return 1;
}

void plat_shutdown(void)
{
	SDL_Quit();
}

int plat_running(void)
{
	if (frames_left == 0)
		return 0;
	if (frames_left > 0)
		frames_left--;
	return running;
}

uint32_t *plat_backbuffer(int *pitch)
{
	*pitch = W;
	return back;
}

void plat_present(void)
{
	if (headless)
		return;
	SDL_UpdateTexture(tex, NULL, back, W * 4);
	SDL_RenderClear(ren);
	SDL_RenderCopy(ren, tex, NULL, NULL);
	SDL_RenderPresent(ren);
}

void plat_pad(Pad *p)
{
	memset(p, 0, sizeof *p);
	SDL_Event e;
	while (SDL_PollEvent(&e)) {
		if (e.type == SDL_QUIT)
			running = 0;
		if (e.type == SDL_MOUSEMOTION) {
			mdx += e.motion.xrel;
			mdy += e.motion.yrel;
		}
		if (e.type == SDL_KEYDOWN && e.key.keysym.sym == SDLK_ESCAPE)
			running = 0;
	}
	if (headless) {
		static long f;
		f++;
		if (!getenv("UMG_SMOKE_INPUT"))
			return;
		p->connected = 1;
		p->ly = -1.0f;
		p->lx = sinf(f * 0.01f);
		p->rx = 0.35f;
		p->ry = (f % 400) < 200 ? -0.2f : 0.2f;
		uint32_t o = BTN_R2;
		p->r2 = 1.0f;
		if (f % 120 < 4) o |= BTN_CROSS;
		if (f % 90 < 2) o |= BTN_R3;
		if (f % 200 < 100) o |= BTN_L2;
		if (f % 60 < 2) o |= BTN_R1;
		if (f % 150 < 2) o |= BTN_SQUARE;
		if (f % 300 < 40) o |= BTN_CIRCLE;
		if (f % 500 == 0) o |= BTN_TRIANGLE;
		p->buttons = o;
		return;
	}
	p->connected = 1;
	const Uint8 *k = SDL_GetKeyboardState(NULL);
	p->lx = (k[SDL_SCANCODE_D] ? 1.0f : 0.0f) - (k[SDL_SCANCODE_A] ? 1.0f : 0.0f);
	p->ly = (k[SDL_SCANCODE_S] ? 1.0f : 0.0f) - (k[SDL_SCANCODE_W] ? 1.0f : 0.0f);
	p->rx = mdx * 0.08f + (k[SDL_SCANCODE_RIGHT] ? 1.0f : 0.0f) - (k[SDL_SCANCODE_LEFT] ? 1.0f : 0.0f);
	p->ry = mdy * 0.08f + (k[SDL_SCANCODE_DOWN] ? 1.0f : 0.0f) - (k[SDL_SCANCODE_UP] ? 1.0f : 0.0f);
	mdx = mdy = 0.0f;
	if (p->rx > 1.0f) p->rx = 1.0f;
	if (p->rx < -1.0f) p->rx = -1.0f;
	if (p->ry > 1.0f) p->ry = 1.0f;
	if (p->ry < -1.0f) p->ry = -1.0f;
	Uint32 mb = SDL_GetMouseState(NULL, NULL);
	uint32_t o = 0;
	if (k[SDL_SCANCODE_SPACE]) o |= BTN_CROSS;
	if (k[SDL_SCANCODE_C] || k[SDL_SCANCODE_LCTRL]) o |= BTN_CIRCLE;
	if (k[SDL_SCANCODE_LSHIFT]) o |= BTN_SQUARE;
	if (k[SDL_SCANCODE_V]) o |= BTN_TRIANGLE;
	if (k[SDL_SCANCODE_RETURN]) o |= BTN_OPTIONS;
	if (mb & SDL_BUTTON(SDL_BUTTON_LEFT)) {
		o |= BTN_R2;
		p->r2 = 1.0f;
	}
	if (mb & SDL_BUTTON(SDL_BUTTON_RIGHT)) o |= BTN_R1;
	p->buttons = o;
}

void plat_rumble(float big, float small)
{
	(void)big;
	(void)small;
}

void plat_lightbar(int r, int g, int b)
{
	(void)r;
	(void)g;
	(void)b;
}

static void sdl_audio(void *ud, Uint8 *stream, int len)
{
	(void)ud;
	audio_fn((int16_t *)stream, len / 4);
}

void plat_audio(AudioFn fn)
{
	audio_fn = fn;
	SDL_AudioSpec want, have;
	memset(&want, 0, sizeof want);
	want.freq = 48000;
	want.format = AUDIO_S16SYS;
	want.channels = 2;
	want.samples = 512;
	want.callback = sdl_audio;
	SDL_AudioDeviceID dev = SDL_OpenAudioDevice(NULL, 0, &want, &have, 0);
	if (!dev) {
		plat_log("no audio: %s", SDL_GetError());
		return;
	}
	SDL_PauseAudioDevice(dev, 0);
}
