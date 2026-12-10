extends RefCounted

const INK := Color(0.09, 0.08, 0.13)
const PAPER := Color(1.0, 0.96, 0.87)
const NIGHT := Color(0.16, 0.14, 0.24)
const RED := Color(1.0, 0.36, 0.33)
const YELLOW := Color(1.0, 0.82, 0.2)
const BLUE := Color(0.32, 0.62, 1.0)
const GREEN := Color(0.42, 0.86, 0.45)
const PINK := Color(1.0, 0.5, 0.78)
const PURPLE := Color(0.68, 0.5, 1.0)
const ORANGE := Color(1.0, 0.6, 0.22)
const SKY := Color(0.55, 0.82, 1.0)


static func box(fill: Color, border := INK, bw := 4, radius := 10, shadow := 6, margin := 12.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	if shadow > 0:
		s.shadow_color = INK
		s.shadow_size = 1
		s.shadow_offset = Vector2(shadow, shadow)
	s.anti_aliasing = false
	return s


static func panel(accent := YELLOW) -> StyleBoxFlat:
	return box(NIGHT, accent, 5, 14, 9, 22.0)


static func paper(accent := INK) -> StyleBoxFlat:
	return box(PAPER, accent, 5, 12, 9, 18.0)


static func label(text: String, size: int, c := PAPER, outline := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	if outline:
		l.add_theme_color_override("font_outline_color", INK)
		l.add_theme_constant_override("outline_size", maxi(6, size / 4))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func button(b: Button, accent: Color, size := 26, wide := 0.0) -> Button:
	b.add_theme_font_size_override("font_size", size)
	for st: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(st, INK)
	b.add_theme_color_override("font_disabled_color", Color(INK.r, INK.g, INK.b, 0.4))
	var m := maxf(8.0, size * 0.32)
	var n := box(PAPER, INK, 4, 10, 6, m)
	n.content_margin_left = m * 2.0
	n.content_margin_right = m * 2.0
	var h := box(accent, INK, 4, 10, 8, m)
	h.content_margin_left = m * 2.0
	h.content_margin_right = m * 2.0
	var f := box(accent.lightened(0.35), INK, 4, 10, 8, m)
	f.content_margin_left = m * 2.0
	f.content_margin_right = m * 2.0
	var p := box(accent.darkened(0.15), INK, 4, 10, 2, m)
	p.content_margin_left = m * 2.0
	p.content_margin_right = m * 2.0
	var d := box(Color(0.75, 0.72, 0.68), Color(INK.r, INK.g, INK.b, 0.5), 4, 10, 0, m)
	d.content_margin_left = m * 2.0
	d.content_margin_right = m * 2.0
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("focus", f)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("disabled", d)
	if wide > 0.0:
		b.custom_minimum_size.x = wide
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	b.mouse_entered.connect(func() -> void:
		b.grab_focus())
	b.focus_entered.connect(func() -> void: wobble(b, 1.05, -1.5))
	b.focus_exited.connect(func() -> void: wobble(b, 1.0, 0.0))
	return b


static func wobble(c: Control, sc: float, deg: float) -> void:
	if not c.is_inside_tree():
		return
	if c.has_meta("wob"):
		(c.get_meta("wob") as Tween).kill()
	var tw := c.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	c.set_meta("wob", tw)
	tw.tween_property(c, "scale", Vector2.ONE * sc, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(c, "rotation_degrees", deg, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func pop_in(c: Control, delay := 0.0) -> void:
	c.scale = Vector2.ONE * 0.6
	c.modulate.a = 0.0
	var tw := c.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(delay)
	tw.tween_property(c, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(c, "modulate:a", 1.0, 0.12)


static func burst(ci: CanvasItem, center: Vector2, r: float, spikes: int, fill: Color, seed_v := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in spikes * 2:
		var a := TAU * i / (spikes * 2) + seed_v
		var rr := r if i % 2 == 0 else r * (0.62 + 0.08 * sin(i * 2.3 + seed_v * 5.0))
		pts.append(center + Vector2(cos(a), sin(a)) * rr)
	var outer := PackedVector2Array()
	for p in pts:
		outer.append(center + (p - center) * 1.0 + (p - center).normalized() * 5.0)
	ci.draw_colored_polygon(outer, INK)
	ci.draw_colored_polygon(pts, fill)
