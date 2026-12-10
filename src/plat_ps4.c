#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdarg.h>
#include <pthread.h>
#include <orbis/libkernel.h>
#include <orbis/VideoOut.h>
#include <orbis/Pad.h>
#include <orbis/UserService.h>
#include <orbis/AudioOut.h>
#include "plat.h"

static int video = -1;
static OrbisKernelEqueue flip_queue;
static void *vmem;
static uint32_t *fb[2];
static uint32_t *back;
static int cur;
static int64_t frame_id;
static int W, H;
static int user_id = -1;
static int pad_h = -1;
static double pad_retry;
static FILE *log_f;
static AudioFn audio_fn;
static int audio_len = 256;
static uint64_t t0;

void plat_log(const char *fmt, ...)
{
	char buf[512];
	va_list ap;
	va_start(ap, fmt);
	vsnprintf(buf, sizeof buf, fmt, ap);
	va_end(ap);
	sceKernelDebugOutText(0, "[UMG] ");
	sceKernelDebugOutText(0, buf);
	sceKernelDebugOutText(0, "\n");
	if (log_f) {
		fprintf(log_f, "%.3f %s\n", plat_time(), buf);
		fflush(log_f);
	}
}

double plat_time(void)
{
	return (double)(sceKernelGetProcessTime() - t0) / 1000000.0;
}

int plat_cores(void)
{
	return 6;
}

static int open_log(void)
{
	sceKernelMkdir("/data/umg-ps4", 0777);
	log_f = fopen("/data/umg-ps4/log.txt", "w");
	return log_f != NULL;
}

static int video_init(void)
{
	video = sceVideoOutOpen(ORBIS_VIDEO_USER_MAIN, ORBIS_VIDEO_OUT_BUS_MAIN, 0, 0);
	if (video < 0) {
		plat_log("sceVideoOutOpen failed 0x%08X", video);
		return 0;
	}
	int rc = sceKernelCreateEqueue(&flip_queue, "umg flip");
	if (rc < 0) {
		plat_log("sceKernelCreateEqueue failed 0x%08X", rc);
		return 0;
	}
	sceVideoOutAddFlipEvent(flip_queue, video, 0);
	size_t one = (size_t)W * H * 4;
	size_t align = 0x200000;
	size_t total = (one * 2 + align - 1) / align * align;
	off_t off = 0;
	rc = sceKernelAllocateDirectMemory(0, sceKernelGetDirectMemorySize(), total, align, 3, &off);
	if (rc < 0) {
		plat_log("sceKernelAllocateDirectMemory failed 0x%08X", rc);
		return 0;
	}
	rc = sceKernelMapDirectMemory(&vmem, total, 0x33, 0, off, align);
	if (rc < 0) {
		plat_log("sceKernelMapDirectMemory failed 0x%08X", rc);
		return 0;
	}
	fb[0] = (uint32_t *)vmem;
	fb[1] = (uint32_t *)((char *)vmem + one);
	memset(vmem, 0, one * 2);
	OrbisVideoOutBufferAttribute attr;
	memset(&attr, 0, sizeof attr);
	sceVideoOutSetBufferAttribute(&attr, 0x80000000, 1, 0, W, H, W);
	rc = sceVideoOutRegisterBuffers(video, 0, (void **)fb, 2, &attr);
	if (rc != 0) {
		plat_log("sceVideoOutRegisterBuffers failed 0x%08X", rc);
		return 0;
	}
	sceVideoOutSetFlipRate(video, 0);
	return 1;
}

static void pad_open(void)
{
	if (user_id < 0 && sceUserServiceGetInitialUser(&user_id) < 0)
		user_id = -1;
	if (user_id < 0)
		return;
	pad_h = scePadOpen(user_id, 0, 0, NULL);
	if (pad_h < 0)
		plat_log("scePadOpen failed 0x%08X", pad_h);
	else
		plat_log("pad opened %d for user %d", pad_h, user_id);
}

static int audio_open(void)
{
	int users[3] = {0xFF, user_id, 0};
	int lens[2] = {256, 1024};
	for (int u = 0; u < 3; u++) {
		if (users[u] < 0)
			continue;
		for (int l = 0; l < 2; l++) {
			int h = sceAudioOutOpen(users[u], ORBIS_AUDIO_OUT_PORT_TYPE_MAIN, 0, lens[l], 48000, ORBIS_AUDIO_OUT_PARAM_FORMAT_S16_STEREO);
			plat_log("sceAudioOutOpen user 0x%X len %d -> 0x%08X", users[u], lens[l], h);
			if (h >= 0) {
				audio_len = lens[l];
				return h;
			}
		}
	}
	return -1;
}

static void *audio_thread(void *arg)
{
	(void)arg;
	int rc = sceAudioOutInit();
	plat_log("sceAudioOutInit -> 0x%08X", rc);
	int h = audio_open();
	if (h < 0)
		return NULL;
	int32_t vol[2] = {32768, 32768};
	rc = sceAudioOutSetVolume(h, 0x3, vol);
	plat_log("audio port %d len %d volume 0x%08X", h, audio_len, rc);
	static int16_t buf[2][1024 * 2];
	int i = 0;
	long n = 0;
	for (;;) {
		audio_fn(buf[i], audio_len);
		rc = sceAudioOutOutput(h, buf[i]);
		if (rc < 0 && n < 4)
			plat_log("sceAudioOutOutput -> 0x%08X", rc);
		n++;
		i ^= 1;
	}
	return NULL;
}

void plat_audio(AudioFn fn)
{
	audio_fn = fn;
	pthread_t t;
	pthread_create(&t, NULL, audio_thread, NULL);
}

int plat_init(int w, int h)
{
	W = w;
	H = h;
	t0 = sceKernelGetProcessTime();
	open_log();
	plat_log("untitled momentum game ps4 start %dx%d", W, H);
	OrbisUserServiceInitializeParams param;
	memset(&param, 0, sizeof param);
	param.priority = ORBIS_KERNEL_PRIO_FIFO_LOWEST;
	int rc = sceUserServiceInitialize(&param);
	if (rc < 0)
		plat_log("sceUserServiceInitialize 0x%08X", rc);
	rc = scePadInit();
	if (rc < 0)
		plat_log("scePadInit failed 0x%08X", rc);
	pad_open();
	if (!video_init())
		return 0;
	back = (uint32_t *)aligned_alloc(64, (size_t)W * H * 4);
	if (!back) {
		plat_log("backbuffer alloc failed");
		return 0;
	}
	memset(back, 0, (size_t)W * H * 4);
	plat_log("init ok");
	return 1;
}

void plat_shutdown(void)
{
	if (log_f)
		fclose(log_f);
}

int plat_running(void)
{
	return 1;
}

uint32_t *plat_backbuffer(int *pitch)
{
	*pitch = W;
	return back;
}

static void wait_flip(int64_t arg)
{
	for (int guard = 0; guard < 8; guard++) {
		OrbisVideoOutFlipStatus st;
		sceVideoOutGetFlipStatus(video, &st);
		if (st.flipArg >= arg)
			return;
		OrbisKernelEvent ev;
		int n = 0;
		OrbisKernelUseconds tmo = 50000;
		sceKernelWaitEqueue(flip_queue, &ev, 1, &n, &tmo);
	}
}

void plat_present(void)
{
	wait_flip(frame_id);
	memcpy(fb[cur], back, (size_t)W * H * 4);
	frame_id++;
	sceVideoOutSubmitFlip(video, cur, ORBIS_VIDEO_OUT_FLIP_VSYNC, frame_id);
	cur ^= 1;
}

static float axis(uint8_t v)
{
	return ((float)v - 127.5f) / 127.5f;
}

void plat_pad(Pad *p)
{
	memset(p, 0, sizeof *p);
	if (pad_h < 0) {
		double t = plat_time();
		if (t > pad_retry) {
			pad_retry = t + 1.0;
			pad_open();
		}
		return;
	}
	OrbisPadData d;
	memset(&d, 0, sizeof d);
	if (scePadReadState(pad_h, &d) < 0 || !d.connected)
		return;
	p->connected = 1;
	p->lx = axis(d.leftStick.x);
	p->ly = axis(d.leftStick.y);
	p->rx = axis(d.rightStick.x);
	p->ry = axis(d.rightStick.y);
	p->l2 = d.analogButtons.l2 / 255.0f;
	p->r2 = d.analogButtons.r2 / 255.0f;
	uint32_t b = d.buttons, o = 0;
	if (b & ORBIS_PAD_BUTTON_CROSS) o |= BTN_CROSS;
	if (b & ORBIS_PAD_BUTTON_CIRCLE) o |= BTN_CIRCLE;
	if (b & ORBIS_PAD_BUTTON_SQUARE) o |= BTN_SQUARE;
	if (b & ORBIS_PAD_BUTTON_TRIANGLE) o |= BTN_TRIANGLE;
	if (b & ORBIS_PAD_BUTTON_L1) o |= BTN_L1;
	if (b & ORBIS_PAD_BUTTON_R1) o |= BTN_R1;
	if (b & ORBIS_PAD_BUTTON_L2) o |= BTN_L2;
	if (b & ORBIS_PAD_BUTTON_R2) o |= BTN_R2;
	if (b & ORBIS_PAD_BUTTON_L3) o |= BTN_L3;
	if (b & ORBIS_PAD_BUTTON_R3) o |= BTN_R3;
	if (b & ORBIS_PAD_BUTTON_OPTIONS) o |= BTN_OPTIONS;
	if (b & ORBIS_PAD_BUTTON_UP) o |= BTN_UP;
	if (b & ORBIS_PAD_BUTTON_DOWN) o |= BTN_DOWN;
	if (b & ORBIS_PAD_BUTTON_LEFT) o |= BTN_LEFT;
	if (b & ORBIS_PAD_BUTTON_RIGHT) o |= BTN_RIGHT;
	if (b & ORBIS_PAD_BUTTON_TOUCH_PAD) o |= BTN_TOUCH;
	p->buttons = o;
}

void plat_rumble(float big, float small)
{
	if (pad_h < 0)
		return;
	OrbisPadVibeParam v;
	v.lgMotor = (uint8_t)(big < 0 ? 0 : big > 1 ? 255 : big * 255);
	v.smMotor = (uint8_t)(small < 0 ? 0 : small > 1 ? 255 : small * 255);
	scePadSetVibration(pad_h, &v);
}

void plat_lightbar(int r, int g, int b)
{
	if (pad_h < 0)
		return;
	OrbisPadColor c = {(uint8_t)r, (uint8_t)g, (uint8_t)b, 255};
	scePadSetLightBar(pad_h, &c);
}
