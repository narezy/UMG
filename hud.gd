extends CanvasLayer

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
const HINT := "wasd move  ·  space jump  ·  ctrl slide  ·  shift dash  ·  q slam  ·  r respawn  ·  esc menu"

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

	var title := _label("untitled momentum game", 22)
	title.position = Vector2(18.0, 12.0)
	root.add_child(title)
	var ver := _label("v0.1", 14, Color(1, 1, 1, 0.6))
	ver.position = Vector2(20.0, 40.0)
	root.add_child(ver)

	var dot := ColorRect.new()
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
	player.trick.connect(popup)


func _label(text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", OUTLINE)
	l.add_theme_constant_override("outline_size", maxi(4, size / 8))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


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
	click.visible = Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not get_tree().paused
	best_cd -= delta
	hint_t += delta
	if hint_t > 40.0:
		hint.modulate.a = maxf(hint.modulate.a - delta * 0.5, 0.0)


func popup(text: String, gain := 0.0) -> void:
	var t := text
	if gain > 0.05:
		t += "  +" + str(maxi(1, roundi(gain / STUD)))
	var l := _label(t, 24, Color(1.0, 0.95, 0.6))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feed.add_child(l)
	feed.move_child(l, 0)
	while feed.get_child_count() > 4:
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
