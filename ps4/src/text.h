#pragma once
#include <stdint.h>

typedef struct {
	int16_t x, y, w, h, ox, oy, adv;
} Glyph;

typedef struct {
	int size, ascent, descent, aw, ah;
	const Glyph *g;
	const uint8_t *px;
} Font;

enum { FONT_S, FONT_M, FONT_L, FONT_XL };

void ui_target(uint32_t *fb, int pitch, int w, int h);
const Font *ui_font(int which);
int ui_text_w(const Font *f, const char *s);
void ui_text(const Font *f, int x, int y, const char *s, uint32_t col, int alpha, uint32_t outline, int ow);
void ui_text_c(const Font *f, int cx, int y, const char *s, uint32_t col, int alpha, uint32_t outline, int ow);
void ui_rect(int x, int y, int w, int h, uint32_t col, int alpha);
