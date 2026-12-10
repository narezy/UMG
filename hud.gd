extends CanvasLayer

const UI := preload("res://ui.gd")

const STUD := 0.28
const OUTLINE := Color(0.1, 0.1, 0.13)
const LINES := """shader_type canvas_item;
uniform float amount = 0.0;
float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 p = (SCREEN_UV - 0.5) * vec2(res.x / res.y, 1.0);
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2831853 + 0.5;
	float seg = floor(a * 110.0);
	float h = hash(seg + floor(TIME * 16.0) * 17.0);
	float on = step(0.87, h);
	float fade = smoothstep(0.3, 0.78, r);
	COLOR = vec4(1.0, 1.0, 1.0, on * fade * amount * 0.32);
}
"""
const HINT := "wasd move  ·  space jump  ·  ctrl slide  ·  shift dash  ·  1/2/wheel weapon  ·  q/e hooks  ·  lmb/rmb shoot or punch  ·  f kick  ·  r inspect  ·  g coin  ·  v cam  ·  esc menu"
const VR_HINT := "push floor/walls gorilla run & climb  ·  R stick turn  ·  A jump  ·  B dash  ·  L grip slide  ·  L X swap hand  ·  triggers shoot/hooks  ·  swing hands punch/parry  ·  R stick click coin"
const UMOD_HINT := "tab umod menu  ·  1 blaster  ·  2 bare hand  ·  3 gravity gun  ·  wheel swap  ·  q/e hooks  ·  r inspect  ·  v cam  ·  esc menu"
const VIGNETTE := """shader_type canvas_item;
uniform float amount = 0.0;
void fragment() {
	float r = length(UV - 0.5) * 1.6;
	COLOR = vec4(0.75, 0.02, 0.02, smoothstep(0.35, 1.0, r) * amount);
}
"""
const STREAKS := ["", "", "double kill!", "triple kill!", "quad kill!", "rampage!", "untitled kill!!", "unstoppable!!!"]

var player: CharacterBody3D
var main: Node
var speed_label: Label
var best_label: Label
var pips: Array[ColorRect] = []
var feed: VBoxContainer
var lines: ColorRect
var hint: Label
var click: Label
var shown := 0.0
var best_cd := 0.0
var hint_t := 0.0
var horde: Node3D
var gun: Node3D
var hp_fill: ColorRect
var hp_label: Label
var score_label: Label
var combo_label: Label
var wave_label: Label
var banner: Label
var announce: Label
var marker: Label
var marker_t := 0.0
var vignette: ColorRect
var hurt_a := 0.0
var death: Control
var death_info: Label
var shown_score := 0.0
var bubbles: Control
var bubble_box: StyleBoxFlat
var dot: ColorRect
var rank_label: Label
var coin_label: Label
var rank_bar: ColorRect
var floats: Array = []
var stickers: Array = []
var boss_box: Control
var boss_fill: ColorRect
var tut_box: PanelContainer
var tut_step: Label
var tut_title: Label
var tut_desc: Label
var ach_box: PanelContainer
var ach_title: Label
var ach_desc: Label
var ach_queue: Array = []
var ach_showing := false
var tool_label: Label
const RANK_COLORS := [Color.WHITE, Color(0.6, 1.0, 0.6), Color(0.45, 0.85, 1.0), Color(1.0, 0.85, 0.3), Color(1.0, 0.55, 0.2), Color(1.0, 0.3, 0.4), Color(1.0, 0.4, 1.0)]


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	lines = ColorRect.new()
	lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = LINES
	var sm := ShaderMaterial.new()
	sm.shader = sh
	lines.material = sm
	root.add_child(lines)

	bubbles = Control.new()
	bubbles.set_anchors_preset(Control.PRESET_FULL_RECT)
	bubbles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubbles.draw.connect(_draw_bubbles)
	root.add_child(bubbles)
	bubble_box = StyleBoxFlat.new()
	bubble_box.set_corner_radius_all(10)
	bubble_box.border_color = Color(0.1, 0.1, 0.13)
	bubble_box.set_border_width_all(3)

	var title := _label("untitled momentum game", 22)
	title.position = Vector2(18.0, 12.0)
	root.add_child(title)
	var ver := _label("v0.4", 14, Color(1, 1, 1, 0.6))
	ver.position = Vector2(20.0, 40.0)
	root.add_child(ver)

	dot = ColorRect.new()
	dot.color = Color(1, 1, 1, 0.85)
	dot.set_anchors_preset(Control.PRESET_CENTER)
	dot.offset_left = -2.0
	dot.offset_top = -2.0
	dot.offset_right = 2.0
	dot.offset_bottom = 2.0
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dot)

	var col := VBoxContainer.new()
	col.anchor_left = 0.5
	col.anchor_right = 0.5
	col.anchor_top = 1.0
	col.anchor_bottom = 1.0
	col.offset_left = -200.0
	col.offset_right = 200.0
	col.offset_top = -168.0
	col.offset_bottom = -18.0
	col.alignment = BoxContainer.ALIGNMENT_END
	col.add_theme_constant_override("separation", -4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(col)
	speed_label = _label("0", 64)
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(speed_label)
	var unit := _label("studs/s", 16, Color(1, 1, 1, 0.75))
	unit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(unit)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	col.add_child(gap)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	for i in 3:
		var bg := ColorRect.new()
		bg.color = Color(0, 0, 0, 0.35)
		bg.custom_minimum_size = Vector2(46, 8)
		var fill := ColorRect.new()
		fill.color = Color(1, 1, 1, 0.95)
		fill.size = Vector2(46, 8)
		bg.add_child(fill)
		row.add_child(bg)
		pips.append(fill)
	best_label = _label("best 0", 15, Color(1, 1, 1, 0.7))
	best_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(best_label)

	feed = VBoxContainer.new()
	feed.anchor_left = 0.5
	feed.anchor_right = 0.5
	feed.anchor_top = 0.5
	feed.anchor_bottom = 0.5
	feed.offset_left = -250.0
	feed.offset_right = 250.0
	feed.offset_top = 50.0
	feed.offset_bottom = 200.0
	feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(feed)

	hint = _label(HINT, 16, Color(1, 1, 1, 0.85))
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = 18.0
	hint.offset_top = -34.0
	root.add_child(hint)

	click = _label("click to play", 28)
	click.set_anchors_preset(Control.PRESET_CENTER)
	click.offset_left = -200.0
	click.offset_right = 200.0
	click.offset_top = -70.0
	click.offset_bottom = -30.0
	click.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(click)

	vignette = ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vs := Shader.new()
	vs.code = VIGNETTE
	var vm := ShaderMaterial.new()
	vm.shader = vs
	vignette.material = vm
	root.add_child(vignette)
	root.move_child(vignette, 1)

	var hpbox := Control.new()
	hpbox.anchor_top = 1.0
	hpbox.anchor_bottom = 1.0
	hpbox.offset_left = 18.0
	hpbox.offset_top = -92.0
	hpbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hpbox)
	var hpbg := ColorRect.new()
	hpbg.color = Color(0, 0, 0, 0.45)
	hpbg.size = Vector2(260, 20)
	hpbg.position = Vector2(0, 32)
	hpbox.add_child(hpbg)
	hp_fill = ColorRect.new()
	hp_fill.size = Vector2(260, 20)
	hp_fill.color = Color(0.4, 1.0, 0.45)
	hpbg.add_child(hp_fill)
	hp_label = _label("100", 28)
	hpbox.add_child(hp_label)
	var coin_icon := Panel.new()
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(1.0, 0.8, 0.2)
	cs.set_corner_radius_all(11)
	cs.border_color = Color(0.6, 0.4, 0.05)
	cs.set_border_width_all(3)
	coin_icon.add_theme_stylebox_override("panel", cs)
	coin_icon.size = Vector2(22, 22)
	coin_icon.position = Vector2(2, -30)
	coin_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hpbox.add_child(coin_icon)
	coin_label = _label(str(main.coins.bank), 26, Color(1.0, 0.85, 0.3))
	coin_label.position = Vector2(32, -40)
	coin_label.pivot_offset = Vector2(10, 18)
	hpbox.add_child(coin_label)

	var tr := VBoxContainer.new()
	tr.anchor_left = 1.0
	tr.anchor_right = 1.0
	tr.offset_left = -320.0
	tr.offset_right = -18.0
	tr.offset_top = 10.0
	tr.add_theme_constant_override("separation", -6)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tr)
	score_label = _label("0", 40)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr.add_child(score_label)
	rank_label = _label("", 46)
	rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rank_label.pivot_offset = Vector2(300, 30)
	tr.add_child(rank_label)
	var rb_bg := Control.new()
	rb_bg.custom_minimum_size = Vector2(0, 10)
	tr.add_child(rb_bg)
	rank_bar = ColorRect.new()
	rank_bar.size = Vector2(200, 6)
	rank_bar.position = Vector2(102, 2)
	rb_bg.add_child(rank_bar)
	combo_label = _label("", 26, Color(1.0, 0.8, 0.3))
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr.add_child(combo_label)
	wave_label = _label("", 18, Color(1, 1, 1, 0.8))
	wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr.add_child(wave_label)
	tool_label = _label("", 20, Color(1.0, 0.72, 0.25))
	tool_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tool_label.visible = false
	tr.add_child(tool_label)

	boss_box = VBoxContainer.new()
	boss_box.anchor_left = 0.5
	boss_box.anchor_right = 0.5
	boss_box.offset_left = -240.0
	boss_box.offset_right = 240.0
	boss_box.offset_top = 14.0
	boss_box.offset_bottom = 78.0
	boss_box.add_theme_constant_override("separation", 4)
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_box.visible = false
	root.add_child(boss_box)
	var bl := _label("MEGA NOOB", 28, Color(1.0, 0.35, 0.25))
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_box.add_child(bl)
	var bbg := ColorRect.new()
	bbg.color = Color(0, 0, 0, 0.55)
	bbg.custom_minimum_size = Vector2(480, 18)
	bbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_box.add_child(bbg)
	boss_fill = ColorRect.new()
	boss_fill.color = Color(1.0, 0.22, 0.18)
	boss_fill.size = Vector2(480, 18)
	boss_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bbg.add_child(boss_fill)

	tut_box = PanelContainer.new()
	var ts := StyleBoxFlat.new()
	ts.bg_color = Color(0.08, 0.1, 0.14, 0.86)
	ts.border_color = Color(0.5, 0.9, 1.0, 0.85)
	ts.set_border_width_all(2)
	ts.set_corner_radius_all(12)
	ts.set_content_margin_all(14)
	var note := UI.box(Color(1.0, 0.93, 0.55), Color(1.0, 0.93, 0.55), 0, 3, 14, 18.0)
	note.content_margin_top = 26
	tut_box.add_theme_stylebox_override("panel", note)
	tut_box.rotation_degrees = 1.2
	tut_box.draw.connect(func() -> void: UI._tape(tut_box, Vector2(tut_box.size.x * 0.5, 4), -0.05, UI.TAPES[1]))
	tut_box.anchor_left = 0.5
	tut_box.anchor_right = 0.5
	tut_box.offset_left = -290.0
	tut_box.offset_right = 290.0
	tut_box.offset_top = 18.0
	tut_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tut_box.visible = false
	root.add_child(tut_box)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tut_box.add_child(tv)
	tut_step = UI.pen("", 14, 0.55)
	tut_step.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(tut_step)
	tut_title = UI.pen("", 28)
	tut_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(tut_title)
	tut_desc = UI.pen("", 18, 0.85)
	tut_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tut_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(tut_desc)

	ach_box = PanelContainer.new()
	var asb := StyleBoxFlat.new()
	asb.bg_color = Color(0.05, 0.05, 0.07, 0.82)
	asb.border_color = Color(1.0, 0.85, 0.3)
	asb.border_width_left = 4
	asb.content_margin_left = 12
	asb.content_margin_right = 14
	asb.content_margin_top = 8
	asb.content_margin_bottom = 8
	ach_box.add_theme_stylebox_override("panel", UI.sticker(UI.YELLOW, 14.0, 10))
	ach_box.rotation_degrees = -2.0
	ach_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ach_box.modulate.a = 0.0
	ach_box.visible = false
	root.add_child(ach_box)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 0)
	av.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ach_box.add_child(av)
	ach_title = UI.label("", 24, UI.INK, false)
	av.add_child(ach_title)
	ach_desc = UI.label("", 15, Color(UI.INK.r, UI.INK.g, UI.INK.b, 0.8), false)
	av.add_child(ach_desc)

	banner = _label("", 72)
	banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner.offset_left = -400.0
	banner.offset_right = 400.0
	banner.offset_top = 110.0
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.pivot_offset = Vector2(400, 45)
	banner.modulate.a = 0.0
	root.add_child(banner)

	announce = _label("", 46, Color(1.0, 0.45, 0.3))
	announce.set_anchors_preset(Control.PRESET_CENTER)
	announce.offset_left = -400.0
	announce.offset_right = 400.0
	announce.offset_top = -170.0
	announce.offset_bottom = -110.0
	announce.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	announce.pivot_offset = Vector2(400, 30)
	announce.modulate.a = 0.0
	root.add_child(announce)

	marker = _label("x", 30)
	marker.set_anchors_preset(Control.PRESET_CENTER)
	marker.offset_left = -20.0
	marker.offset_right = 20.0
	marker.offset_top = -24.0
	marker.offset_bottom = 16.0
	marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	marker.modulate.a = 0.0
	root.add_child(marker)

	death = Control.new()
	death.set_anchors_preset(Control.PRESET_FULL_RECT)
	death.mouse_filter = Control.MOUSE_FILTER_IGNORE
	death.visible = false
	root.add_child(death)
	var dbg := ColorRect.new()
	dbg.set_anchors_preset(Control.PRESET_FULL_RECT)
	dbg.color = Color(0.35, 0.0, 0.0, 0.45)
	dbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	death.add_child(dbg)
	var dl := _label("you died", 96, Color(1.0, 0.3, 0.25))
	dl.set_anchors_preset(Control.PRESET_CENTER)
	dl.offset_left = -400.0
	dl.offset_right = 400.0
	dl.offset_top = -110.0
	dl.offset_bottom = 0.0
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death.add_child(dl)
	death_info = _label("", 26)
	death_info.set_anchors_preset(Control.PRESET_CENTER)
	death_info.offset_left = -400.0
	death_info.offset_right = 400.0
	death_info.offset_top = 10.0
	death_info.offset_bottom = 90.0
	death_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death.add_child(death_info)

	player.trick.connect(popup)
	player.hurt_taken.connect(func(a: float) -> void: hurt_a = minf(hurt_a + a / 25.0, 1.0))
	horde.killed.connect(func(t: String, pts: int) -> void: popup(t + "  " + str(pts), 0.0, Color(1.0, 0.55, 0.4)))
	horde.streak.connect(_streak)
	horde.style.connect(func(t: String, pts: int) -> void: popup(t + "  " + str(pts), 0.0, Color(0.5, 0.9, 1.0)))
	horde.wave_started.connect(func(n: int) -> void: _banner("wave " + str(n), Color(1.0, 0.4, 0.35)))
	horde.wave_cleared.connect(func(n: int) -> void: _banner("wave " + str(n) + " cleared", Color(0.5, 1.0, 0.5)))
	gun.hit.connect(_hit)


func _label(text: String, size: int, color := Color.WHITE) -> Label:
	return UI.label(text, size, color if color != Color.WHITE else UI.PAPER)


func _speed_color(s: float) -> Color:
	if s < 30.0:
		return Color.WHITE.lerp(Color(1.0, 0.9, 0.35), clampf((s - 14.0) / 16.0, 0.0, 1.0))
	if s < 55.0:
		return Color(1.0, 0.9, 0.35).lerp(Color(1.0, 0.55, 0.2), (s - 30.0) / 25.0)
	return Color(1.0, 0.55, 0.2).lerp(Color(1.0, 0.25, 0.35), clampf((s - 55.0) / 30.0, 0.0, 1.0))


func _process(delta: float) -> void:
	var s: float = player.horizontal_speed()
	shown = lerpf(shown, s, 1.0 - exp(-14.0 * delta))
	speed_label.text = str(roundi(shown / STUD))
	speed_label.add_theme_color_override("font_color", _speed_color(shown))
	best_label.text = "best " + str(roundi(main.best / STUD))
	for i in pips.size():
		var f := clampf(player.stamina - i, 0.0, 1.0)
		pips[i].size.x = 46.0 * f
		pips[i].color = Color(1, 1, 1, 0.95) if f >= 1.0 else Color(1, 1, 1, 0.45)
	lines.material.set_shader_parameter("amount", clampf((s - 24.0) / 45.0, 0.0, 1.0))
	click.visible = not main.touch and not main.vr_on and main.mode != "title" and not main.umod.opened and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not get_tree().paused
	best_cd -= delta
	var hp: float = player.hp
	hp_fill.size.x = 260.0 * clampf(hp / player.HP_MAX, 0.0, 1.0)
	hp_fill.color = Color(1.0, 0.3, 0.25).lerp(Color(0.4, 1.0, 0.45), clampf((hp - 20.0) / 50.0, 0.0, 1.0))
	hp_label.text = "INF" if player.god else str(ceili(hp))
	shown_score = lerpf(shown_score, float(horde.score), 1.0 - exp(-10.0 * delta))
	score_label.text = str(roundi(shown_score))
	combo_label.text = ("x%.2f" % horde.combo).trim_suffix("0").trim_suffix("0").trim_suffix(".") if horde.combo > 1.01 else ""
	if main.mode == "umod":
		wave_label.text = "umod" if main.touch else ("umod  ·  Y menu" if main.vr_on else "umod  ·  tab menu")
	elif main.mode == "tutorial":
		wave_label.text = "tutorial"
	elif horde.waves:
		wave_label.text = ("wave %d  ·  %d left" % [horde.wave, horde.left()]) if horde.fighting else "next wave soon"
	else:
		wave_label.text = "sandbox"
	tool_label.visible = true
	var keys: bool = not main.touch and not main.vr_on
	if gun.tool == "grav":
		tool_label.text = "gravity gun [3]" if keys else "gravity gun"
		tool_label.add_theme_color_override("font_color", Color(1.0, 0.68, 0.2))
	elif gun.tool == "hand":
		tool_label.text = "bare hand [2]" if keys else "bare hand"
		tool_label.add_theme_color_override("font_color", Color(0.45, 0.95, 1.0))
	else:
		var gname: String = gun.skin.name if gun.skin.id != "classic" else "blaster"
		tool_label.text = (gname + " [1]") if keys else gname
		tool_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.78))
	var b: Object = horde.boss
	boss_box.visible = b != null and is_instance_valid(b) and not b.dead
	if boss_box.visible:
		boss_fill.size.x = 480.0 * clampf(float(b.hp) / maxf(float(b.max_hp), 1.0), 0.0, 1.0)
	marker_t -= delta
	marker.modulate.a = clampf(marker_t / 0.12, 0.0, 1.0)
	hurt_a = maxf(hurt_a - delta * 1.2, 0.0)
	var low := clampf((35.0 - hp) / 35.0, 0.0, 1.0) * (0.35 + 0.15 * sin(Time.get_ticks_msec() * 0.008))
	vignette.material.set_shader_parameter("amount", maxf(hurt_a, low))
	var big: bool = gun.can_hook or player.hook_on or gun.held != null
	var ds := 5.0 if big else 2.0
	dot.offset_left = -ds
	dot.offset_top = -ds
	dot.offset_right = ds
	dot.offset_bottom = ds
	dot.color = Color(1.0, 0.65, 0.2, 0.95) if gun.held != null else (Color(0.45, 0.95, 1.0, 0.95) if big else Color(1, 1, 1, 0.85))
	var rk: int = horde.rank()
	rank_label.text = horde.RANK_NAMES[rk]
	var rc: Color = RANK_COLORS[rk]
	if rk >= 6:
		rc = Color.from_hsv(fmod(Time.get_ticks_msec() * 0.0008, 1.0), 0.6, 1.0)
	rank_label.add_theme_color_override("font_color", rc)
	var jit := float(rk) * 0.8
	rank_label.position.x = randf_range(-jit, jit) if rk >= 4 else 0.0
	var lo: float = horde.RANKS[rk]
	var hi: float = horde.RANKS[rk + 1] if rk + 1 < horde.RANKS.size() else 8.0
	var frac := clampf((horde.combo - lo) / maxf(hi - lo, 0.01), 0.0, 1.0)
	rank_bar.size.x = 200.0 * frac
	rank_bar.position.x = 302.0 - rank_bar.size.x
	rank_bar.color = rc
	rank_bar.visible = rk > 0
	for f in floats:
		f.t += delta
	floats = floats.filter(func(f: Dictionary) -> bool: return f.t < 1.1)
	_tick_stickers(delta)
	bubbles.queue_redraw()
	hint.visible = not main.touch and main.mode != "tutorial"
	hint.text = VR_HINT if main.vr_on else (UMOD_HINT if main.mode == "umod" else HINT)
	hint_t += delta
	if hint_t > 40.0 and main.mode != "umod":
		hint.modulate.a = maxf(hint.modulate.a - delta * 0.5, 0.0)
	elif main.mode == "umod":
		hint.modulate.a = 1.0


func _draw_bubbles() -> void:
	var cam: Camera3D = player.cam
	var vs := Vector2(main.view.size)
	if vs.x < 1.0 or not horde.enabled:
		return
	var k := bubbles.size / vs
	var font := bubbles.get_theme_default_font()
	_draw_floats(cam, k, font)
	_draw_stickers(cam, k, font)
	for e in horde.alive:
		if not is_instance_valid(e) or e.dead:
			continue
		var p: Vector3 = e.global_position + Vector3.UP * (float(e.top) + 0.3)
		if cam.is_position_behind(p):
			continue
		var d := cam.global_position.distance_to(p)
		if d > 80.0:
			continue
		var sp := cam.unproject_position(p) * k
		if e.wind > 0.0:
			var ex := font.get_string_size("!", HORIZONTAL_ALIGNMENT_LEFT, -1, 44)
			var epos := sp + Vector2(-ex.x * 0.5, -24.0 - sin(Time.get_ticks_msec() * 0.04) * 4.0)
			bubbles.draw_string_outline(font, epos, "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 44, 8, Color(0.1, 0.0, 0.0))
			bubbles.draw_string(font, epos, "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(1.0, 0.25, 0.15))
			sp.y -= 40.0
		if d < 30.0:
			var nick: String = e.nick
			var ns := font.get_string_size(nick, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
			var np := sp + Vector2(-ns.x * 0.5, -4.0)
			bubbles.draw_string_outline(font, np, nick, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.55))
			bubbles.draw_string(font, np, nick, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.85))
			sp.y -= 20.0
		if e.bubble_t > 0.0:
			var text: String = e.bubble
			var fs := int(lerpf(24.0, 15.0, clampf(d / 60.0, 0.0, 1.0)))
			var a := clampf(e.bubble_t / 0.25, 0.0, 1.0)
			var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			var pad := Vector2(11.0, 6.0)
			var h := font.get_height(fs)
			var rect := Rect2(sp - Vector2(ts.x * 0.5 + pad.x, h + pad.y * 2.0 + 9.0), Vector2(ts.x, h) + pad * 2.0)
			bubble_box.bg_color = Color(1, 1, 1, 0.94 * a)
			bubble_box.border_color = Color(0.1, 0.1, 0.13, a)
			bubbles.draw_style_box(bubble_box, rect)
			var tip := Vector2(sp.x, rect.end.y + 8.0)
			bubbles.draw_colored_polygon(PackedVector2Array([Vector2(sp.x - 7.0, rect.end.y - 1.0), Vector2(sp.x + 7.0, rect.end.y - 1.0), tip]), Color(1, 1, 1, 0.94 * a))
			bubbles.draw_string(font, rect.position + Vector2(pad.x, pad.y + font.get_ascent(fs)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.08, 0.08, 0.1, a))


func _draw_floats(cam: Camera3D, k: Vector2, font: Font) -> void:
	for f in floats:
		var t: float = f.t
		var p: Vector3 = f.pos + Vector3.UP * t * 2.0
		if cam.is_position_behind(p):
			continue
		var sp := cam.unproject_position(p) * k
		var sz := int(float(f.size) * (1.0 + maxf(0.0, 0.15 - t) * 5.0))
		var a := clampf((1.1 - t) / 0.35, 0.0, 1.0)
		var text: String = f.text
		var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz)
		var pos := sp - Vector2(ts.x * 0.5, 0.0)
		var c: Color = f.color
		bubbles.draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 9, Color(UI.INK.r, UI.INK.g, UI.INK.b, a))
		bubbles.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(c.r, c.g, c.b, a))


func add_sticker(pos: Vector3, text: String, c: Color) -> void:
	stickers = stickers.filter(func(o: Dictionary) -> bool: return (o.pos as Vector3).distance_to(pos) > 3.0)
	stickers.append({"pos": pos, "text": text, "color": c, "t": 0.0, "rot": randf_range(-0.16, 0.16), "vis": 1.0,
		"shape": ["burst", "burst", "cloud", "pill"].pick_random(), "seed": randf() * TAU})
	while stickers.size() > 4:
		stickers.pop_front()


func _sticker_size(text: String, font: Font) -> Vector2:
	var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
	return Vector2(ts.x + 46.0, 70.0)


func _tick_stickers(delta: float) -> void:
	var cam: Camera3D = player.cam
	var vs := Vector2(main.view.size)
	if vs.x < 1.0:
		return
	var k := bubbles.size / vs
	var font := bubbles.get_theme_default_font()
	var space := player.get_world_3d().direct_space_state
	var keep := []
	for s in stickers:
		s.t += delta
		if s.t > 0.95:
			continue
		var p: Vector3 = s.pos
		var blocked := cam.is_position_behind(p)
		if not blocked:
			var q := PhysicsRayQueryParameters3D.create(cam.global_position, p, 1, [player.get_rid()])
			blocked = not space.intersect_ray(q).is_empty()
		if not blocked:
			var sp := cam.unproject_position(p) * k
			var half := _sticker_size(s.text, font) * 0.55
			var rect := Rect2(sp - half, half * 2.0)
			for e in horde.alive:
				if e.dead or cam.is_position_behind(e.global_position):
					continue
				var top := cam.unproject_position(e.global_position + Vector3.UP * float(e.top)) * k
				var bot := cam.unproject_position(e.global_position) * k
				var hgt := absf(bot.y - top.y)
				var er := Rect2(Vector2(top.x - hgt * 0.32, top.y), Vector2(hgt * 0.64, hgt))
				if er.intersects(rect):
					blocked = true
					break
		s.vis = move_toward(float(s.vis), 0.0 if blocked else 1.0, delta * 14.0)
		keep.append(s)
	stickers = keep


func _shape_pts(shape: String, w: float, h: float, grow: float, seed_v: float) -> Array:
	var out := []
	match shape:
		"burst":
			var n := 22
			var poly := PackedVector2Array()
			for i in n:
				var a := TAU * i / n + seed_v
				var r := 1.0 if i % 2 == 0 else 0.72 + 0.06 * sin(i * 1.7 + seed_v * 3.0)
				var v := Vector2(cos(a) * w * 0.62, sin(a) * h * 0.72) * r
				poly.append(v + v.normalized() * grow)
			out.append(["poly", poly])
		"cloud":
			for i in 8:
				var a := TAU * i / 8.0 + seed_v * 0.3
				var at := Vector2(cos(a) * w * 0.36, sin(a) * h * 0.26)
				out.append(["circle", at, h * 0.3 + grow])
			out.append(["circle", Vector2.ZERO, h * 0.38 + grow])
			out.append(["rect", Rect2(-w * 0.36 - grow, -h * 0.26 - grow, w * 0.72 + grow * 2.0, h * 0.52 + grow * 2.0)])
		_:
			out.append(["pill", Rect2(-w * 0.5 - grow, -h * 0.32 - grow, w + grow * 2.0, h * 0.64 + grow * 2.0)])
	return out


func _fill_shape(parts: Array, off: Vector2, c: Color) -> void:
	for part: Array in parts:
		match String(part[0]):
			"poly":
				var pts := PackedVector2Array()
				for v: Vector2 in part[1]:
					pts.append(v + off)
				bubbles.draw_colored_polygon(pts, c)
			"circle":
				bubbles.draw_circle((part[1] as Vector2) + off, part[2], c, true, -1.0, true)
			"rect":
				var r: Rect2 = part[1]
				bubbles.draw_rect(Rect2(r.position + off, r.size), c)
			"pill":
				var r: Rect2 = part[1]
				var sb := StyleBoxFlat.new()
				sb.bg_color = c
				sb.set_corner_radius_all(int(r.size.y * 0.5))
				bubbles.draw_style_box(sb, Rect2(r.position + off, r.size))


func _draw_stickers(cam: Camera3D, k: Vector2, font: Font) -> void:
	for s in stickers:
		var p: Vector3 = s.pos
		if cam.is_position_behind(p):
			continue
		var t: float = s.t
		var a: float = clampf((0.95 - t) / 0.25, 0.0, 1.0) * float(s.vis)
		if a <= 0.01:
			continue
		var sp := cam.unproject_position(p) * k
		var pop := 1.0 + maxf(0.0, 0.12 - t) * 3.5
		var sc := pop * (0.9 + 0.1 * clampf((0.95 - t) / 0.25, 0.0, 1.0))
		var text: String = s.text
		var fs := 26
		var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var sz := _sticker_size(text, font)
		var c: Color = s.color
		var shape: String = s.shape
		var sd: float = s.seed
		bubbles.draw_set_transform(sp, float(s.rot), Vector2.ONE * sc)
		var outer := _shape_pts(shape, sz.x, sz.y, 6.0, sd)
		_fill_shape(outer, Vector2(3, 5), Color(0, 0, 0, 0.28 * a))
		_fill_shape(outer, Vector2.ZERO, Color(1, 1, 1, a))
		_fill_shape(_shape_pts(shape, sz.x, sz.y, 0.0, sd), Vector2.ZERO, Color(c.r, c.g, c.b, a))
		bubbles.draw_string(font, Vector2(-ts.x * 0.5, fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(UI.INK.r, UI.INK.g, UI.INK.b, a))
	bubbles.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func add_float(pos: Vector3, text: String, c: Color, size: int) -> void:
	floats.append({"pos": pos, "text": text, "color": c, "size": size, "t": 0.0})
	if floats.size() > 24:
		floats.pop_front()


func coin(n: int) -> void:
	coin_label.text = str(n)
	if coin_label.has_meta("tw"):
		(coin_label.get_meta("tw") as Tween).kill()
	coin_label.scale = Vector2.ONE * 1.4
	var tw := coin_label.create_tween()
	coin_label.set_meta("tw", tw)
	tw.tween_property(coin_label, "scale", Vector2.ONE, 0.15)


func rank_pop(n: int) -> void:
	if n <= 0:
		return
	if rank_label.has_meta("tw"):
		(rank_label.get_meta("tw") as Tween).kill()
	rank_label.scale = Vector2.ONE * 1.8
	var tw := rank_label.create_tween()
	rank_label.set_meta("tw", tw)
	tw.tween_property(rank_label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func parry(what: String) -> void:
	announce.text = "PARRY!" if what == "punch" else ("SPECIAL DELIVERY!" if what == "crate" else "RETURN TO SENDER!")
	announce.add_theme_color_override("font_color", Color(0.5, 1.0, 1.0))
	_punch(announce, 0.9)


func tutorial(title: String, desc: String, cur: int, total: int) -> void:
	if title == "":
		tut_box.visible = false
		return
	tut_box.visible = true
	tut_step.text = "tutorial  %d / %d" % [cur, total]
	tut_title.text = title
	tut_desc.text = desc


func show_ach(title: String, desc: String) -> void:
	ach_queue.append([title, desc])
	if not ach_showing:
		_next_ach()


func _next_ach() -> void:
	if ach_queue.is_empty():
		ach_showing = false
		ach_box.visible = false
		return
	ach_showing = true
	var a: Array = ach_queue.pop_front()
	ach_title.text = a[0]
	ach_desc.text = a[1]
	ach_box.visible = true
	ach_box.reset_size()
	var w := maxf(ach_box.get_combined_minimum_size().x, 220.0)
	var h := maxf(ach_box.get_combined_minimum_size().y, 52.0)
	var mobile: bool = main.touch != null
	if mobile:
		ach_box.anchor_left = 0.0
		ach_box.anchor_right = 0.0
		ach_box.anchor_top = 0.0
		ach_box.anchor_bottom = 0.0
		ach_box.offset_top = 142.0
		ach_box.offset_bottom = 142.0 + h
		ach_box.offset_left = -w - 20.0
		ach_box.offset_right = -20.0
	else:
		ach_box.anchor_left = 1.0
		ach_box.anchor_right = 1.0
		ach_box.anchor_top = 1.0
		ach_box.anchor_bottom = 1.0
		ach_box.offset_top = -46.0 - h
		ach_box.offset_bottom = -46.0
		ach_box.offset_left = 20.0
		ach_box.offset_right = 20.0 + w
	ach_box.modulate.a = 0.0
	var tw := ach_box.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	var target_l := 18.0 if mobile else (-w - 20.0)
	var target_r := (18.0 + w) if mobile else -20.0
	var exit_l := (-w - 20.0) if mobile else 20.0
	var exit_r := -20.0 if mobile else (20.0 + w)
	tw.set_parallel(true)
	tw.tween_property(ach_box, "modulate:a", 1.0, 0.16)
	tw.tween_property(ach_box, "offset_left", target_l, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ach_box, "offset_right", target_r, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.set_parallel(false)
	tw.tween_interval(2.6)
	tw.set_parallel(true)
	tw.tween_property(ach_box, "modulate:a", 0.0, 0.25)
	tw.tween_property(ach_box, "offset_left", exit_l, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(ach_box, "offset_right", exit_r, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.set_parallel(false)
	tw.tween_callback(_next_ach)


func _hit(kill: bool, head: bool) -> void:
	marker_t = 0.18 if kill else 0.1
	marker.add_theme_color_override("font_color", Color(1.0, 0.25, 0.2) if kill else (Color(1.0, 0.85, 0.3) if head else Color.WHITE))


func _streak(n: int) -> void:
	announce.text = STREAKS[mini(n, STREAKS.size() - 1)]
	announce.add_theme_color_override("font_color", Color(1.0, 0.45, 0.3))
	_punch(announce, 1.6)


func _banner(text: String, c: Color) -> void:
	banner.text = text
	banner.add_theme_color_override("font_color", c)
	_punch(banner, 2.2)


func _punch(l: Label, hold: float) -> void:
	if l.has_meta("tw"):
		(l.get_meta("tw") as Tween).kill()
	l.modulate.a = 1.0
	l.scale = Vector2.ONE * 1.6
	var tw := l.create_tween()
	l.set_meta("tw", tw)
	tw.tween_property(l, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(hold)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)


func show_death(score: int, wave: int) -> void:
	death.visible = true
	death_info.text = "score %d  ·  wave %d  ·  best %d" % [score, wave, main.best_score]


func hide_death() -> void:
	death.visible = false


func popup(text: String, gain := 0.0, color := Color(1.0, 0.95, 0.6)) -> void:
	var t := text
	if gain > 0.05:
		t += "  +" + str(maxi(1, roundi(gain / STUD)))
	var l := _label(t, 24, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feed.add_child(l)
	feed.move_child(l, 0)
	while feed.get_child_count() > 5:
		var old := feed.get_child(feed.get_child_count() - 1)
		feed.remove_child(old)
		old.queue_free()
	var tw := l.create_tween()
	tw.tween_interval(0.7)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)


func new_best() -> void:
	if best_cd > 0.0:
		return
	best_cd = 4.0
	popup("new best!")
