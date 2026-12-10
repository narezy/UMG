#pragma once
#include "mathx.h"

enum {
	R_TEX = 1,
	R_GLOW = 2,
	R_VM = 4,
	R_NOFOG = 8,
	R_FLAT = 16,
};

typedef struct {
	V3 pos;
	float yaw, pitch, roll;
	float fov;
} Cam;

void r_init(int w, int h, int threads);
void r_begin(const Cam *cam);
void r_box(V3 c, M3 basis, V3 half, uint32_t col, int flags);
void r_beam(V3 a, V3 b, float width, uint32_t col, int flags);
void r_end(uint32_t *fb, int pitch);
int r_project(V3 p, float *sx, float *sy);
int r_tri_count(void);
M3 r_cam_basis(void);
