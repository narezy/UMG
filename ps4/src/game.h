#pragma once
#include <stddef.h>
#include "mathx.h"
#include "plat.h"
#include "render.h"

#define HALF 100.0f
#define MAX_BOXES 512
#define MAX_ENEMIES 26
#define STUD 0.28f

enum { PAD_NONE, PAD_JUMP, PAD_BOUNCE, PAD_BOOST };

typedef struct {
	V3 c, h;
	float yaw, cs, sn, rxz;
	uint32_t col;
	int flags;
	int pad;
	float power, push;
	V3 dir;
} Box;

typedef struct {
	int on_floor;
	int floor_box;
	int hit_wall;
	V3 wall_n;
	float stepped;
} Contact;

#define MAX_HOOKS 64

extern Box boxes[MAX_BOXES];
extern int nboxes;
extern V3 hook_spots[MAX_HOOKS];
extern int nhook_spots;

void world_build(void);
void world_draw(void);
int ray_world(V3 o, V3 d, float maxt, float *t, V3 *n);
void move_cyl(V3 *pos, V3 *vel, float r, float h, float dt, int grounded, Contact *ct);

typedef struct {
	uint32_t now, prev;
	float lx, ly, rx, ry, l2, r2;
} Input;

extern Input in;
static inline int pressed(uint32_t b) { return (in.now & b) && !(in.prev & b); }
static inline int held(uint32_t b) { return (in.now & b) != 0; }

typedef struct {
	V3 pos, vel, impulse;
	float yaw, pitch;
	float hp, hurt_t;
	int dead;
	int input_on;
	int air_jumps;
	float coyote, jump_buf, ground_t, air_t;
	float stamina, dash_t, dash_entry;
	V3 dash_dir;
	int sliding, crouched;
	float slide_t, slide_cd;
	int wallrunning;
	V3 wall_n, last_wall_n;
	float wall_t;
	int on_floor;
	float height;
	float eye, eye_target, land_dip, shake, fov_kick, roll_kick, turn_left;
	float bob_t, bob, step_smooth, fov, roll;
	float pad_cd;
	int last_pad;
	float cam_dist, cam_target;
	float face_yaw;
	float anim_t;
	float max_speed;
	int hook_on;
	V3 hook_point;
	float hook_len;
	float kick_t;
} Player;

extern Player pl;

void player_reset(V3 pos, float yaw);
void player_physics(float dt);
void player_frame(float dt);
void player_hurt(float amount, V3 push);
float player_hspeed(void);
V3 player_forward(void);
void player_camera(Cam *c);
void player_draw(void);
void player_hook(V3 point);
void player_unhook(void);

typedef struct {
	int used, dead;
	V3 pos, vel;
	float yaw, hp, max_hp;
	float punch_cd, wind, stun, flash, walk_t, dead_t, punch;
	V3 spin, rot;
	int on_floor;
	int flying, kicked;
	float fly_t, down_t, trail_t;
	V3 fly_from;
	char nick[16];
} Enemy;

extern Enemy enemies[MAX_ENEMIES];

void avatar_draw(V3 pos, float yaw, float scale, uint32_t skin, uint32_t shirt, uint32_t pants, uint32_t eye, float walk, float amt, float arms, float punch, float flash, float lean);
void avatar_pose(V3 root, M3 bb, float sc, uint32_t skin, uint32_t shirt, uint32_t pants, uint32_t eye, int angry, float walk, float amt, float arms, float punch, float flash, float kick);
void enemies_reset(void);
void enemies_update(float dt);
void enemies_draw(void);
int enemy_spawn(V3 pos);
int enemy_alive(void);
int enemy_ray(V3 o, V3 d, float maxt, float *t, int *head);
int enemy_hit(int i, float dmg, V3 push, int head);
void enemy_fling(int i, V3 v);
void enemy_yank(int i, V3 toward);

typedef struct {
	int wave, fighting, to_spawn;
	float spawn_t, break_t;
	int score, kills;
	float combo, combo_t;
	float best;
	float wave_banner;
	char banner[48];
} Horde;

extern Horde horde;
void horde_reset(void);
void horde_update(float dt);
void horde_kill(V3 pos, int head, const char *how);

void gun_reset(void);
void gun_update(float dt);
void gun_draw(void);
void gun_draw_world(void);
extern float gun_hit_t;
extern int gun_hit_kill;

void fx_reset(void);
void fx_update(float dt);
void fx_draw(void);
void fx_burst(V3 p, uint32_t col, int n, float speed, float size, float life);
void fx_tracer(V3 a, V3 b, uint32_t col, float width);
void fx_popup(V3 p, const char *text, uint32_t col);
void fx_draw_popups(void);
void fx_trick(const char *text, uint32_t col);
void fx_dust(V3 p, float radius);
void fx_speed(V3 pos, V3 vel, float dt);
void fx_gib(V3 p, V3 push, uint32_t a, uint32_t b, uint32_t c);

void juice_flash(uint32_t col, float a);
void juice_aberr(float a);
void juice_hitstop(float sec);
void juice_slowmo(float sec);
void juice_impact(float sec);
extern int gun_can_hook;

enum {
	SFX_SHOT,
	SFX_SHOTGUN,
	SFX_JUMP,
	SFX_AIRJUMP,
	SFX_LAND,
	SFX_DASH,
	SFX_SLIDE,
	SFX_HIT,
	SFX_HEAD,
	SFX_KILL,
	SFX_HURT,
	SFX_PAD,
	SFX_WALL,
	SFX_WAVE,
	SFX_DEATH,
	SFX_PUNCH,
};

void audio_init(void);
void sfx(int id, float vol, float pitch);
void audio_wind(float amount);

void game_init(void);
void game_tick(float dt);
void game_frame(float dt);
void game_stats(char *buf, int n);
void game_render(uint32_t *fb, int pitch, int w, int h);
