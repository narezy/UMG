extends CanvasLayer

const Controls := preload("res://controls.gd")

var main: Node
var box: Control
var page_main: Control
var page_settings: Control
var page_controls: Control
var subtitle: Label
var resume: Button
var respawn_btn: Button
var title_btn: Button
var touch_btn: Button
var quit_btn: Button
var controls_btn: Button
var settings_btn: Button
var settings_back: Button
var controls_back: Button
var tab_keys: Button
var tab_pad: Button
var view: Controls
var fullscreen: CheckButton
var checks: Array[CheckButton] = []
var sliders := {}


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	box = Control.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(box)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.08, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_child(dim)
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.02, 0.03, 0.08, 0.85))
	g.set_color(1, Color(0.02, 0.03, 0.08, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_to = Vector2(1, 0)
	shade.texture = gt
	shade.anchor_bottom = 1.0
	shade.anchor_right = 0.6
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(shade)
	_build_main()
	_build_settings()
	_build_controls()
	box.visible = false


func _style(c: Color, radius: int, margin: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	return s


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1))
	l.add_theme_constant_override("outline_size", maxi(3, size / 8))
	return l


func _button(parent: Control, text: String, cb: Callable, accent := Color.WHITE, size := 26) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(320, 0)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", accent)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	var n := _style(Color(1, 1, 1, 0.06), 10, 8)
	n.content_margin_left = 18
	b.add_theme_stylebox_override("normal", n)
	for st: Array in [["hover", 0.28], ["focus", 0.22], ["pressed", 0.4]]:
		var s := _style(Color(accent.r, accent.g, accent.b, st[1]), 10, 8)
		s.content_margin_left = 18
		b.add_theme_stylebox_override(st[0], s)
	b.pressed.connect(cb)
	b.mouse_entered.connect(func() -> void: b.grab_focus())
	parent.add_child(b)
	return b


func _column() -> VBoxContainer:
	var col := VBoxContainer.new()
	col.anchor_bottom = 1.0
	col.offset_left = 70.0
	col.offset_right = 560.0
	col.offset_top = 30.0
	col.offset_bottom = -30.0
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 8)
	return col


func _build_main() -> void:
	page_main = _column()
	box.add_child(page_main)
	page_main.add_child(_label("paused", 64, Color.WHITE))
	subtitle = _label("", 20, Color(1.0, 0.85, 0.3))
	page_main.add_child(subtitle)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	page_main.add_child(gap)
	resume = _button(page_main, "resume", close, Color(0.5, 1.0, 0.6))
	respawn_btn = _button(page_main, "respawn", func() -> void:
		main.respawn()
		close(), Color(1, 1, 1))
	settings_btn = _button(page_main, "settings", _show.bind("settings"), Color(0.5, 0.9, 1.0))
	controls_btn = _button(page_main, "controls", _show.bind("controls"), Color(1.0, 0.85, 0.3))
	touch_btn = _button(page_main, "edit touch buttons", func() -> void:
		close()
		if main.touch:
			main.touch.start_edit(), Color(1, 1, 1))
	title_btn = _button(page_main, "main menu", func() -> void:
		close()
		main.open_title(), Color(1.0, 0.55, 0.45))
	quit_btn = _button(page_main, "quit", func() -> void: main.quit(), Color(1, 1, 1, 0.6))


func _section(parent: Control, text: String) -> void:
	var l := _label(text, 18, Color(0.5, 0.9, 1.0))
	parent.add_child(l)


func _build_settings() -> void:
	page_settings = CenterContainer.new()
	page_settings.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_child(page_settings)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(Color(0.09, 0.1, 0.14, 0.96), 16, 26))
	page_settings.add_child(panel)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(620, 0)
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	v.add_child(_label("settings", 40, Color.WHITE))
	_section(v, "aim")
	_slider(v, "mouse sensitivity", 0.1, 4.0, 0.05, "sens")
	_slider(v, "stick sensitivity", 0.2, 3.0, 0.05, "pad")
	_section(v, "video")
	_slider(v, "field of view", 70.0, 120.0, 1.0, "fov")
	fullscreen = _check(v, "fullscreen", "fullscreen")
	fullscreen.visible = not OS.has_feature("mobile")
	checks.append(_check(v, "ps1 graphics", "ps1"))
	var third_chk := _check(v, "third person", "third")
	third_chk.visible = not main.vr_on
	checks.append(third_chk)
	if main.settings.has("gorilla"):
		var gor_chk := _check(v, "gorilla locomotion", "gorilla")
		gor_chk.visible = main.vr_on
		checks.append(gor_chk)
	_section(v, "audio")
	_slider(v, "volume", 0.0, 1.0, 0.01, "volume")
	_slider(v, "music", 0.0, 1.0, 0.01, "music")
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	v.add_child(gap)
	settings_back = _button(v, "back", _back, Color(1, 1, 1), 22)


func _build_controls() -> void:
	page_controls = CenterContainer.new()
	page_controls.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_child(page_controls)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(Color(0.09, 0.1, 0.14, 0.96), 16, 22))
	page_controls.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	v.add_child(top)
	top.add_child(_label("controls", 40, Color.WHITE))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	tab_keys = _button(top, "keyboard + mouse", _tab.bind(false), Color(0.5, 0.9, 1.0), 20)
	tab_pad = _button(top, "gamepad", _tab.bind(true), Color(1.0, 0.85, 0.3), 20)
	tab_keys.custom_minimum_size = Vector2(0, 0)
	tab_pad.custom_minimum_size = Vector2(0, 0)
	view = Controls.new()
	v.add_child(view)
	controls_back = _button(v, "back", _back, Color(1, 1, 1), 22)


func _tab(p: bool) -> void:
	view.pad = p
	view.queue_redraw()
	tab_keys.add_theme_color_override("font_color", Color(0.5, 0.9, 1.0, 1.0 if not p else 0.45))
	tab_pad.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3, 1.0 if p else 0.45))


func _slider(parent: Control, text: String, lo: float, hi: float, step: float, key: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var l := _label(text, 18, Color(1, 1, 1, 0.9))
	l.custom_minimum_size = Vector2(200, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(main.settings[key])
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(s)
	var val := _label(_fmt(s.value, step), 18, Color(1.0, 0.85, 0.3))
	val.custom_minimum_size = Vector2(52, 0)
	row.add_child(val)
	s.value_changed.connect(func(x: float) -> void:
		val.text = _fmt(x, step)
		main.set_setting(key, x))
	sliders[key] = s
	parent.add_child(row)


func _check(parent: Control, text: String, key: String) -> CheckButton:
	var c := CheckButton.new()
	c.text = text
	c.set_meta("key", key)
	c.add_theme_font_size_override("font_size", 18)
	c.toggled.connect(func(on: bool) -> void: main.set_setting(key, on))
	parent.add_child(c)
	return c


func _fmt(x: float, step: float) -> String:
	return str(roundi(x)) if step >= 1.0 else "%.2f" % x


func _show(page: String) -> void:
	page_main.visible = page == "main"
	page_settings.visible = page == "settings"
	page_controls.visible = page == "controls"
	match page:
		"main":
			resume.grab_focus()
		"settings":
			settings_back.grab_focus()
		"controls":
			_tab(view.pad)
			controls_back.grab_focus()


func _back() -> void:
	if main.mode == "title":
		close()
	else:
		_show("main")


func _subtitle() -> String:
	match String(main.mode):
		"evil":
			return "evil dudes  ·  wave %d  ·  %d points" % [main.horde.wave, main.horde.score]
		"umod":
			return "umod"
		"tutorial":
			return "tutorial"
	return ""


func open(page := "") -> void:
	if box.visible:
		return
	var on_title: bool = main.mode == "title"
	box.visible = true
	subtitle.text = _subtitle()
	touch_btn.visible = main.touch != null
	quit_btn.visible = not OS.has_feature("mobile")
	controls_btn.visible = main.touch == null
	fullscreen.set_pressed_no_signal(bool(main.settings.fullscreen))
	for c in checks:
		c.set_pressed_no_signal(bool(main.settings.get(c.get_meta("key"), false)))
	for k: String in sliders:
		(sliders[k] as HSlider).set_value_no_signal(float(main.settings[k]))
	if main.touch:
		main.touch.reset()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show(page if page != "" else ("settings" if on_title else "main"))


func close() -> void:
	box.visible = false
	get_tree().paused = false
	main.save()
	if main.mode == "title":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		main.title.first.grab_focus()
	elif main.umod.opened or main.touch or main.vr_on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(e: InputEvent) -> void:
	if box.visible and e.is_action_pressed("pause"):
		if page_main.visible or main.mode == "title":
			close()
		else:
			_show("main")
		get_viewport().set_input_as_handled()
