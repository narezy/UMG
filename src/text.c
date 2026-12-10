#include <string.h>
#include "text.h"
#include "font_data.h"

static uint32_t *T;
static int TP, TW, TH;

void ui_target(uint32_t *fb, int pitch, int w, int h)
{
	T = fb;
	TP = pitch;
	TW = w;
	TH = h;
}

const Font *ui_font(int which)
{
	switch (which) {
	case FONT_S: return &font16;
	case FONT_M: return &font22;
	case FONT_L: return &font30;
	default: return &font48;
	}
}

static inline uint32_t blend(uint32_t d, uint32_t s, int a)
{
	int dr = (d >> 16) & 255, dg = (d >> 8) & 255, db = d & 255;
	int sr = (s >> 16) & 255, sg = (s >> 8) & 255, sb = s & 255;
	dr += ((sr - dr) * a) >> 8;
	dg += ((sg - dg) * a) >> 8;
	db += ((sb - db) * a) >> 8;
	return 0xFF000000u | (uint32_t)(dr << 16) | (uint32_t)(dg << 8) | (uint32_t)db;
}

void ui_rect(int x, int y, int w, int h, uint32_t col, int alpha)
{
	int x0 = x < 0 ? 0 : x, y0 = y < 0 ? 0 : y;
	int x1 = x + w > TW ? TW : x + w, y1 = y + h > TH ? TH : y + h;
	for (int j = y0; j < y1; j++) {
		uint32_t *row = T + (size_t)j * TP;
		if (alpha >= 256)
			for (int i = x0; i < x1; i++)
				row[i] = col | 0xFF000000u;
		else
			for (int i = x0; i < x1; i++)
				row[i] = blend(row[i], col, alpha);
	}
}

int ui_text_w(const Font *f, const char *s)
{
	int w = 0;
	for (; *s; s++) {
		int c = (unsigned char)*s;
		if (c < 32 || c > 126)
			c = '?';
		w += f->g[c - 32].adv;
	}
	return w;
}

static void glyphs(const Font *f, int x, int base, const char *s, uint32_t col, int alpha)
{
	for (; *s; s++) {
		int c = (unsigned char)*s;
		if (c < 32 || c > 126)
			c = '?';
		const Glyph *g = &f->g[c - 32];
		int gx = x + g->ox, gy = base + g->oy;
		for (int j = 0; j < g->h; j++) {
			int py = gy + j;
			if (py < 0 || py >= TH)
				continue;
			const uint8_t *src = f->px + (size_t)(g->y + j) * f->aw + g->x;
			uint32_t *row = T + (size_t)py * TP;
			for (int i = 0; i < g->w; i++) {
				int px = gx + i;
				int a = src[i];
				if (!a || px < 0 || px >= TW)
					continue;
				row[px] = blend(row[px], col, (a * alpha) >> 8);
			}
		}
		x += g->adv;
	}
}

void ui_text(const Font *f, int x, int y, const char *s, uint32_t col, int alpha, uint32_t outline, int ow)
{
	int base = y + f->ascent;
	if (ow > 0) {
		static const int D[8][2] = {{-1, 0}, {1, 0}, {0, -1}, {0, 1}, {-1, -1}, {1, -1}, {-1, 1}, {1, 1}};
		for (int k = 0; k < 8; k++)
			glyphs(f, x + D[k][0] * ow, base + D[k][1] * ow, s, outline, alpha);
	}
	glyphs(f, x, base, s, col, alpha);
}

void ui_text_c(const Font *f, int cx, int y, const char *s, uint32_t col, int alpha, uint32_t outline, int ow)
{
	ui_text(f, cx - ui_text_w(f, s) / 2, y, s, col, alpha, outline, ow);
}
