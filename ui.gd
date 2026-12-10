extends RefCounted

const INK := Color(0.09, 0.08, 0.13)
const PEN := Color(0.15, 0.17, 0.32)
const PAPER := Color(1.0, 0.97, 0.9)
const NIGHT := Color(0.16, 0.14, 0.24)
const RULE := Color(0.55, 0.72, 0.95, 0.45)
const MARGIN := Color(0.95, 0.45, 0.45, 0.55)
const RED := Color(1.0, 0.42, 0.38)
const YELLOW := Color(1.0, 0.84, 0.3)
const BLUE := Color(0.42, 0.68, 1.0)
const GREEN := Color(0.48, 0.86, 0.5)
const PINK := Color(1.0, 0.58, 0.8)
const PURPLE := Color(0.72, 0.58, 1.0)
const ORANGE := Color(1.0, 0.66, 0.3)
const SKY := Color(0.6, 0.84, 1.0)
const TAPES := [Color(1.0, 0.84, 0.3, 0.7), Color(0.6, 0.84, 1.0, 0.7), Color(1.0, 0.58, 0.8, 0.7), Color(0.48, 0.86, 0.5, 0.7)]

static var _tex := {}


static func box(fill: Color, border := Color(1, 1, 1), bw := 5, radius := 14, shadow := 6, margin := 12.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	if shadow > 0:
		s.shadow_color = Color(0.0, 0.0, 0.0, 0.3)
		s.shadow_size = shadow
		s.shadow_offset = Vector2(shadow * 0.3, shadow * 0.6)
	return s


static func sticker(fill: Color, margin := 12.0, shadow := 6) -> StyleBoxFlat:
	return box(fill, Color(1, 1, 1), 5, 16, shadow, margin)


static func page() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = PAPER
	s.set_corner_radius_all(6)
	s.set_content_margin_all(28)
	s.content_margin_left = 84
	s.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	s.shadow_size = 22
	s.shadow_offset = Vector2(0, 10)
	return s


static func panel(_accent := YELLOW) -> StyleBoxFlat:
	return page()


static func paper(_accent := INK) -> StyleBoxFlat:
	return page()


static func decorate(p: Control, seed_v := 0) -> void:
	p.draw.connect(func() -> void:
		var sz := p.size
		var y := 86.0
		while y < sz.y - 14.0:
			p.draw_line(Vector2(10, y), Vector2(sz.x - 10, y), RULE, 1.5, true)
			y += 34.0
		p.draw_line(Vector2(62, 8), Vector2(62, sz.y - 8), MARGIN, 2.0, true)
		var hy := 34.0
		while hy < sz.y - 20.0:
			p.draw_circle(Vector2(26, hy), 9.0, Color(0.2, 0.18, 0.25))
			p.draw_arc(Vector2(26, hy - 8.0), 11.0, PI * 1.05, PI * 1.95, 12, Color(0.55, 0.56, 0.62), 4.0, true)
			hy += 42.0
		var t1: Color = TAPES[seed_v % TAPES.size()]
		var t2: Color = TAPES[(seed_v + 1) % TAPES.size()]
		_tape(p, Vector2(sz.x - 70, 4), 0.5, t1)
		_tape(p, Vector2(sz.x * 0.45, sz.y - 6), -0.08, t2))


static func _tape(ci: CanvasItem, at: Vector2, ang: float, c: Color) -> void:
	ci.draw_set_transform(at, ang, Vector2.ONE)
	var w := 110.0
	var h := 30.0
	var pts := PackedVector2Array()
	for i in 7:
		pts.append(Vector2(-w * 0.5 + w * i / 6.0, -h * 0.5 + (3.0 if i % 2 == 1 else 0.0)))
	for i in 7:
		pts.append(Vector2(w * 0.5 - w * i / 6.0, h * 0.5 - (3.0 if i % 2 == 1 else 0.0)))
	ci.draw_colored_polygon(pts, c)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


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


static func pen(text: String, size: int, alpha := 1.0) -> Label:
	return label(text, size, Color(PEN.r, PEN.g, PEN.b, alpha), false)


static func heading(text: String, size: int, marker := YELLOW) -> Label:
	var l := pen(text, size)
	var s := StyleBoxFlat.new()
	s.bg_color = Color(marker.r, marker.g, marker.b, 0.55)
	s.set_corner_radius_all(4)
	s.content_margin_left = 8
	s.content_margin_right = 10
	s.content_margin_top = -2
	s.content_margin_bottom = 0
	s.skew = Vector2(-0.15, 0)
	l.add_theme_stylebox_override("normal", s)
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return l


static func button(b: Button, accent: Color, size := 26, wide := 0.0) -> Button:
	b.add_theme_font_size_override("font_size", size)
	for st: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(st, INK)
	b.add_theme_color_override("font_disabled_color", Color(INK.r, INK.g, INK.b, 0.4))
	var m := maxf(8.0, size * 0.32)
	var looks := {
		"normal": sticker(accent.lerp(PAPER, 0.25), m, 5),
		"hover": sticker(accent, m, 12),
		"focus": sticker(accent, m, 12),
		"pressed": sticker(accent.darkened(0.1), m, 2),
		"disabled": box(Color(0.82, 0.8, 0.76), Color(1, 1, 1, 0.7), 5, 16, 0, m),
	}
	for k: String in looks:
		var sb: StyleBoxFlat = looks[k]
		sb.content_margin_left = m * 2.0
		sb.content_margin_right = m * 2.0
		b.add_theme_stylebox_override(k, sb)
	if wide > 0.0:
		b.custom_minimum_size.x = wide
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	b.mouse_entered.connect(func() -> void: b.grab_focus())
	b.focus_entered.connect(func() -> void: wobble(b, 1.05, -1.5))
	b.focus_exited.connect(func() -> void: wobble(b, 1.0, 0.0))
	return b


static func slider(s: HSlider, accent: Color) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(PEN.r, PEN.g, PEN.b, 0.25)
	track.set_corner_radius_all(4)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	s.add_theme_stylebox_override("slider", track)
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = accent
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	var knob := _knob(accent)
	s.add_theme_icon_override("grabber", knob)
	s.add_theme_icon_override("grabber_highlight", _knob(accent.lightened(0.2)))


static func toggle(c: CheckButton, accent: Color) -> void:
	c.add_theme_icon_override("checked", _switch(true, accent))
	c.add_theme_icon_override("unchecked", _switch(false, accent))
	c.add_theme_icon_override("checked_mirrored", _switch(true, accent))
	c.add_theme_icon_override("unchecked_mirrored", _switch(false, accent))
	for st: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		c.add_theme_color_override(st, PEN)
	var clear := StyleBoxEmpty.new()
	for k: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		c.add_theme_stylebox_override(k, clear)


static func _aa_img(w: int, h: int, f: Callable) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			img.set_pixel(x, y, f.call(Vector2(x + 0.5, y + 0.5)))
	return ImageTexture.create_from_image(img)


static func _knob(c: Color) -> ImageTexture:
	var key := "knob%d" % c.to_rgba32()
	if _tex.has(key):
		return _tex[key]
	var t := _aa_img(30, 30, func(p: Vector2) -> Color:
		var d := p.distance_to(Vector2(15, 14))
		var sh := clampf(13.5 - p.distance_to(Vector2(15, 16.5)), 0.0, 1.0) * 0.3
		if d < 8.5:
			return Color(1, 1, 1).lerp(c, clampf(8.5 - d, 0.0, 1.0))
		if d < 12.0:
			var a := clampf(12.0 - d, 0.0, 1.0)
			return Color(1, 1, 1, a)
		return Color(0, 0, 0, sh))
	_tex[key] = t
	return t


static func _switch(on: bool, c: Color) -> ImageTexture:
	var key := "sw%s%d" % [on, c.to_rgba32()]
	if _tex.has(key):
		return _tex[key]
	var fill := c if on else Color(0.78, 0.76, 0.74)
	var kx := 39.0 if on else 17.0
	var t := _aa_img(56, 32, func(p: Vector2) -> Color:
		var q := Vector2(clampf(p.x, 16.0, 40.0), 16.0)
		var d := p.distance_to(q)
		var kd := p.distance_to(Vector2(kx, 16.0))
		if kd < 9.0:
			return fill.lerp(Color(1, 1, 1), clampf(9.0 - kd, 0.0, 1.0))
		if d < 11.0:
			return fill
		if d < 15.0:
			return Color(1, 1, 1, clampf(15.0 - d, 0.0, 1.0))
		return Color(0, 0, 0, 0))
	_tex[key] = t
	return t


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
		outer.append(p + (p - center).normalized() * 5.0)
	ci.draw_colored_polygon(outer, Color(1, 1, 1, fill.a))
	ci.draw_colored_polygon(pts, fill)
