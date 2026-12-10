#include <stdio.h>
#include <string.h>
#include "game.h"
#include "text.h"

#define MAX_ALIVE MAX_ENEMIES
#define BREAK_T 4.0f
#define SPAWN_Y 0.5f

Input in;
Horde horde;
uint32_t rng_state = 0x1234567u;

static const uint32_t INK = 0xFF161420;
static const uint32_t PAPER = 0xFFFFF7E6;
static const uint32_t YEL = 0xFFFFD64D;
static const uint32_t RED = 0xFFFF6B61;
static const uint32_t GRN = 0xFF7ADB80;

static int paused;
static float dead_t;
static float shown_speed;
static float shown_score;
static float hint_t = 10.0f;
static float banner_t;
static char banner[48];
static uint32_t banner_col;
static float fps_acc;
static int fps_frames;
static float fps_show;
static float frame_ms;

static float j_aberr, j_flash_a, j_hitstop, j_slowmo, j_impact;
static uint32_t j_flash_col = 0xFFFFFFFF;

void juice_flash(uint32_t col, float a)
{
	j_flash_col = col;
	j_flash_a = maxf(j_flash_a, a);
}

void juice_aberr(float a)
{
	j_aberr = maxf(j_aberr, a);
}

void juice_hitstop(float sec)
{
	j_hitstop = maxf(j_hitstop, sec);
}

void juice_slowmo(float sec)
{
	j_slowmo = maxf(j_slowmo, sec);
}

void juice_impact(float sec)
{
	j_impact = maxf(j_impact, sec);
}

static void set_banner(const char *s, uint32_t col, float t)
{
	snprintf(banner, sizeof banner, "%s", s);
	banner_col = col;
	banner_t = t;
}

void horde_reset(void)
{
	memset(&horde, 0, sizeof horde);
	horde.combo = 1.0f;
	horde.break_t = 3.0f;
	enemies_reset();
}

void horde_kill(V3 pos, int head, const char *how)
{
	int pts = (int)(100.0f * horde.combo) + (head ? 50 : 0);
	juice_hitstop(0.045f);
	juice_aberr(0.45f);
	juice_flash(0xFFFFFFFF, 0.07f);
	if (how && how[0] == 'f')
		fx_trick("noob down!", 0xFFFFD84D);
	else if (how && how[0] == 's' && how[1] == 'p')
		fx_trick("splat!", 0xFFFF6B61);
	horde.score += pts;
	horde.kills++;
	horde.combo = minf(horde.combo + 0.25f, 8.0f);
	horde.combo_t = 2.5f;
	char buf[24];
	snprintf(buf, sizeof buf, head ? "+%d head" : "+%d", pts);
	fx_popup(pos, buf, head ? YEL : PAPER);
	fx_burst(pos, rgbf(0.9f, 0.12f, 0.1f), 10, 8.0f, 0.1f, 0.6f);
	sfx(SFX_KILL, 0.6f, 1.0f + randr(-0.08f, 0.08f));
}

static void spawn_one(void)
{
	for (int attempt = 0; attempt < 12; attempt++) {
		V3 p = v3(randr(-92.0f, 92.0f), 60.0f, randr(-92.0f, 92.0f));
		if (hlen(vsub(p, pl.pos)) < 28.0f)
			continue;
		float t;
		V3 n;
		if (ray_world(p, v3(0, -1, 0), 120.0f, &t, &n) < 0 || n.y < 0.7f)
			continue;
		V3 at = vmad(p, v3(0, -1, 0), t);
		if (at.y > 3.0f)
			continue;
		enemy_spawn(vadd(at, v3(0, 0.1f, 0)));
		return;
	}
}

void horde_update(float dt)
{
	horde.combo_t -= dt;
	if (horde.combo_t <= 0.0f)
		horde.combo = maxf(1.0f, horde.combo - dt * (0.5f + horde.combo * 0.12f));
	if (pl.dead)
		return;
	if (horde.fighting) {
		if (horde.to_spawn > 0) {
			horde.spawn_t -= dt;
			if (horde.spawn_t <= 0.0f && enemy_alive() < MAX_ALIVE) {
				spawn_one();
				horde.to_spawn--;
				horde.spawn_t = randr(0.2f, 0.45f);
			}
		} else if (enemy_alive() == 0) {
			horde.fighting = 0;
			horde.break_t = BREAK_T;
			char buf[48];
			snprintf(buf, sizeof buf, "wave %d cleared", horde.wave);
			set_banner(buf, GRN, 2.5f);
			sfx(SFX_WAVE, 0.6f, 1.25f);
			juice_slowmo(0.9f);
		}
	} else {
		horde.break_t -= dt;
		if (horde.break_t <= 0.0f) {
			horde.wave++;
			horde.fighting = 1;
			horde.to_spawn = horde.wave * 4 + 5;
			if (horde.to_spawn > 90)
				horde.to_spawn = 90;
			horde.spawn_t = 0.0f;
			char buf[48];
			snprintf(buf, sizeof buf, "wave %d", horde.wave);
			set_banner(buf, YEL, 2.0f);
			sfx(SFX_WAVE, 0.6f, 1.0f);
		}
	}
}

static void respawn_player(void)
{
	player_reset(v3(0, SPAWN_Y, 0), 0.0f);
}

void game_init(void)
{
	rng_state ^= (uint32_t)(plat_time() * 1000003.0);
	world_build();
	respawn_player();
	horde_reset();
	gun_reset();
	fx_reset();
	plat_log("world boxes %d", nboxes);
}

static void restart_run(void)
{
	if (horde.score > horde.best)
		horde.best = (float)horde.score;
	float best = horde.best;
	horde_reset();
	horde.best = best;
	respawn_player();
	fx_reset();
	gun_reset();
}

void game_tick(float dt)
{
	float real = dt;
	j_aberr = maxf(j_aberr - real * 2.5f, 0.0f);
	j_flash_a = maxf(j_flash_a - real * 3.5f, 0.0f);
	j_impact -= real;
	if (j_hitstop > 0.0f) {
		j_hitstop -= real;
		return;
	}
	if (j_slowmo > 0.0f) {
		j_slowmo -= real;
		dt *= 0.35f;
	}
	if (pressed(BTN_OPTIONS))
		paused = !paused;
	if (paused) {
		if (pressed(BTN_TOUCH)) {
			paused = 0;
			restart_run();
		}
		audio_wind(0.0f);
		return;
	}
	player_physics(dt);
	if (pl.pos.y < -40.0f && !pl.dead) {
		V3 keep_pos = v3(0, SPAWN_Y, 0);
		float hp = pl.hp;
		player_reset(keep_pos, pl.yaw);
		pl.hp = hp;
		set_banner("whoops", PAPER, 1.2f);
		sfx(SFX_PAD, 0.5f, 0.6f);
	}
	enemies_update(dt);
	horde_update(dt);
	gun_update(dt);
	fx_update(dt);
	fx_speed(pl.pos, pl.vel, dt);
	if (pl.dead) {
		dead_t += dt;
		if (dead_t < dt * 1.5f) {
			char buf[48];
			snprintf(buf, sizeof buf, "you died  -  wave %d", horde.wave);
			set_banner(buf, RED, 3.0f);
		}
		if (dead_t > 3.0f) {
			dead_t = 0.0f;
			restart_run();
		}
	}
	float spd = player_hspeed();
	audio_wind(clampf((spd - 18.0f) / 60.0f, 0.0f, 1.0f) * 0.5f);
}

void game_frame(float dt)
{
	if (!paused)
		player_frame(dt);
	hint_t -= dt;
	banner_t -= dt;
	fps_acc += dt;
	fps_frames++;
	if (fps_acc >= 0.5f) {
		fps_show = fps_frames / fps_acc;
		fps_acc = 0.0f;
		fps_frames = 0;
	}
	float s = player_hspeed();
	shown_speed = lerpf(shown_speed, s, damp(14.0f, dt));
	shown_score = lerpf(shown_score, (float)horde.score, damp(10.0f, dt));
	int r = 40 + (int)clampf((s - 14.0f) * 4.0f, 0, 215);
	plat_lightbar(r, 120 - r / 3, 255 - r);
}

static uint32_t speed_color(float s)
{
	if (s < 30.0f)
		return rgb_lerp(0xFFFFFFFF, 0xFFFFE659, clampf((s - 14.0f) / 16.0f, 0.0f, 1.0f));
	if (s < 55.0f)
		return rgb_lerp(0xFFFFE659, 0xFFFF8C33, (s - 30.0f) / 25.0f);
	return rgb_lerp(0xFFFF8C33, 0xFFFF4059, clampf((s - 55.0f) / 30.0f, 0.0f, 1.0f));
}

static void crosshair(int cx, int cy)
{
	ui_rect(cx - 1, cy - 9, 3, 6, INK, 256);
	ui_rect(cx - 1, cy + 4, 3, 6, INK, 256);
	ui_rect(cx - 9, cy - 1, 6, 3, INK, 256);
	ui_rect(cx + 4, cy - 1, 6, 3, INK, 256);
	ui_rect(cx, cy - 8, 1, 4, PAPER, 256);
	ui_rect(cx, cy + 5, 1, 4, PAPER, 256);
	ui_rect(cx - 8, cy, 4, 1, PAPER, 256);
	ui_rect(cx + 5, cy, 4, 1, PAPER, 256);
	if (gun_can_hook) {
		for (int i = 0; i < 16; i++) {
			float a = TAU_F * i / 16.0f;
			ui_rect(cx + (int)(cosf(a) * 15.0f) - 1, cy + (int)(sinf(a) * 15.0f) - 1, 3, 3, 0xFF66F2FF, 200);
		}
	}
	if (gun_hit_t < 0.15f) {
		uint32_t c = gun_hit_kill ? RED : PAPER;
		int a = (int)((1.0f - gun_hit_t / 0.15f) * 256.0f);
		for (int i = 6; i < 13; i++) {
			ui_rect(cx - i, cy - i, 2, 2, c, a);
			ui_rect(cx + i, cy - i, 2, 2, c, a);
			ui_rect(cx - i, cy + i, 2, 2, c, a);
			ui_rect(cx + i, cy + i, 2, 2, c, a);
		}
	}
}

static void hud(int w, int h)
{
	const Font *fs = ui_font(FONT_S), *fm = ui_font(FONT_M), *fl = ui_font(FONT_L), *fx = ui_font(FONT_XL);
	char buf[64];
	int cx = w / 2;
	crosshair(cx, h / 2);
	fx_draw_popups();

	snprintf(buf, sizeof buf, "%d", (int)(shown_speed / STUD + 0.5f));
	ui_text_c(fx, cx, h - 112, buf, speed_color(shown_speed), 256, INK, 3);
	ui_text_c(fs, cx, h - 58, "studs/s", PAPER, 190, INK, 2);
	for (int i = 0; i < 3; i++) {
		float f = clampf(pl.stamina - i, 0.0f, 1.0f);
		int x = cx - 50 + i * 34;
		ui_rect(x - 2, h - 32, 32, 10, INK, 200);
		ui_rect(x, h - 30, (int)(28 * f), 6, PAPER, f >= 1.0f ? 245 : 115);
	}

	int hx = 28, hy = h - 46;
	ui_rect(hx - 3, hy - 3, 180, 22, INK, 220);
	float hpk = clampf(pl.hp / 100.0f, 0.0f, 1.0f);
	uint32_t hc = rgb_lerp(0xFFFF4D40, 0xFF66FF73, clampf((pl.hp - 20.0f) / 50.0f, 0.0f, 1.0f));
	ui_rect(hx, hy, (int)(174 * hpk), 16, hc, 256);
	snprintf(buf, sizeof buf, "%d", (int)ceilf(pl.hp));
	ui_text(fm, hx + 186, hy - 8, buf, PAPER, 256, INK, 2);

	if (horde.wave > 0) {
		snprintf(buf, sizeof buf, "wave %d", horde.wave);
		ui_text_c(fl, cx, 14, buf, PAPER, 256, INK, 2);
		int left = enemy_alive() + horde.to_spawn;
		snprintf(buf, sizeof buf, horde.fighting ? "%d noobs left" : "next wave in %d", horde.fighting ? left : (int)ceilf(maxf(horde.break_t, 0.0f)));
		ui_text_c(fs, cx, 50, buf, PAPER, 220, INK, 2);
	}
	snprintf(buf, sizeof buf, "%d", (int)(shown_score + 0.5f));
	ui_text(fl, w - 28 - ui_text_w(fl, buf), 14, buf, PAPER, 256, INK, 2);
	if (horde.combo > 1.05f) {
		snprintf(buf, sizeof buf, "x%.1f", horde.combo);
		ui_text(fm, w - 28 - ui_text_w(fm, buf), 50, buf, YEL, 256, INK, 2);
	}
	if (horde.best > 0.0f) {
		snprintf(buf, sizeof buf, "best %d", (int)horde.best);
		ui_text(fs, w - 28 - ui_text_w(fs, buf), 80, buf, PAPER, 180, INK, 2);
	}

	snprintf(buf, sizeof buf, "%.0f fps  %.1f ms  %.1fk tris  r%.1f o%.1f v%.1f p%.1f", fps_show, frame_ms, r_tri_count() / 1000.0f, r_phase_ms[0], r_phase_ms[1], r_phase_ms[2], r_phase_ms[3]);
	ui_text(fs, 10, 8, buf, PAPER, 170, INK, 1);

	if (banner_t > 0.0f) {
		int a = (int)(clampf(banner_t / 0.4f, 0.0f, 1.0f) * 256.0f);
		ui_text_c(fx, cx, h / 2 - 140, banner, banner_col, a, INK, 3);
	}
	if (hint_t > 0.0f && !paused) {
		int a = (int)(clampf(hint_t / 1.0f, 0.0f, 1.0f) * 230.0f);
		ui_text_c(fm, cx, h - 190, "OPTIONS: controls", PAPER, a, INK, 2);
	}
	if (paused) {
		ui_rect(0, 0, w, h, 0xFF161420, 150);
		ui_rect(cx - 250, 120, 500, 430, PAPER, 245);
		ui_rect(cx - 250, 120, 6, 430, RED, 140);
		for (int y = 180; y < 540; y += 34)
			ui_rect(cx - 240, y, 480, 1, 0xFF8CB8F2, 120);
		ui_text_c(fx, cx, 128, "paused", INK, 256, 0, 0);
		static const char *lines[] = {
			"left stick  -  run",
			"right stick  -  look,  R3  -  kick",
			"X  -  jump (x2 in air, walls)",
			"O  -  slide / crouch",
			"square  -  dash",
			"R2  -  shoot,  R1  -  shotgun",
			"L2 / L1  -  grappling hook (hold)",
			"triangle  -  third person",
			"touchpad  -  restart run",
		};
		for (int i = 0; i < 9; i++)
			ui_text(fm, cx - 220, 186 + i * 34, lines[i], INK, 256, 0, 0);
	}
}

void game_stats(char *buf, int n)
{
	snprintf(buf, (size_t)n, "wave %d alive %d score %d tris %d render %.2f ms (r %.2f o %.2f v %.2f p %.2f) fps %.0f pos %.1f %.1f %.1f", horde.wave, enemy_alive(), horde.score, r_tri_count(), frame_ms, r_phase_ms[0], r_phase_ms[1], r_phase_ms[2], r_phase_ms[3], fps_show, pl.pos.x, pl.pos.y, pl.pos.z);
}

void game_render(uint32_t *fb, int pitch, int w, int h)
{
	double t0 = plat_time();
	Cam c;
	player_camera(&c);
	r_begin(&c);
	world_draw();
	enemies_draw();
	player_draw();
	gun_draw_world();
	fx_draw();
	gun_draw();
	Post pp;
	float spd = vlen(pl.vel);
	pp.blur = paused ? 0.0f : clampf((spd - 25.0f) / 70.0f, 0.0f, 1.0f);
	pp.aberr = j_aberr;
	pp.lines = paused ? 0.0f : clampf((player_hspeed() - 24.0f) / 45.0f, 0.0f, 1.0f);
	pp.flash_a = j_flash_a;
	pp.flash_col = j_flash_col;
	pp.desat = pl.dead ? 0.75f : clampf((35.0f - pl.hp) / 35.0f, 0.0f, 1.0f) * 0.5f;
	pp.impact = j_impact > 0.0f ? 1.0f : 0.0f;
	pp.hurt = clampf(1.0f - pl.hurt_t / 0.5f, 0.0f, 1.0f) * 0.6f;
	r_post(&pp);
	r_end(fb, pitch);
	ui_target(fb, pitch, w, h);
	hud(w, h);
	frame_ms = lerpf(frame_ms, (float)((plat_time() - t0) * 1000.0), 0.1f);
}
