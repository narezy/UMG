extends CanvasLayer

const CONTROLS := "wasd move · space or wheel jump · ctrl slide · shift dash · q slam · lmb shoot · rmb shotgun (it pushes you) · e hook, hold to swing · f kick · g or mmb toss a coin, then shoot it · v camera · r respawn · f11 fullscreen\ngamepad: a jump · b slide · x dash · lb slam · rt shoot · rb shotgun · lt hook · right stick kick · dpad up coin · y camera · back respawn"

var main: Node
var box: Control
var resume: Button
var fullscreen: CheckButton
var checks: Array[CheckButton] = []


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	box = Control.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(box)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(Color(0.12, 0.12, 0.15, 0.92), 12, 24))
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(460, 0)
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	v.add_child(_label("untitled momentum game", 30, Color.WHITE))
	v.add_child(_label("paused", 18, Color(1, 1, 1, 0.55)))
	resume = _button(v, "resume", close)
	_button(v, "respawn", func() -> void:
		main.respawn()
		close())
	_slider(v, "mouse sensitivity", 0.1, 4.0, 0.05, "sens")
	_slider(v, "stick sensitivity", 0.2, 3.0, 0.05, "pad")
	_slider(v, "fov", 70.0, 120.0, 1.0, "fov")
	_slider(v, "volume", 0.0, 1.0, 0.01, "volume")
	_slider(v, "music", 0.0, 1.0, 0.01, "music")
	fullscreen = _check(v, "fullscreen", "fullscreen")
	checks.append(_check(v, "ps1 graphics", "ps1"))
	checks.append(_check(v, "evil dudes", "enemies"))
	checks.append(_check(v, "third person", "third"))
	var c := _label(CONTROLS, 14, Color(1, 1, 1, 0.55))
	c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(c)
	_button(v, "quit", func() -> void: main.quit())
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
	return l


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_stylebox_override("normal", _style(Color(1, 1, 1, 0.1), 8, 8))
	b.add_theme_stylebox_override("hover", _style(Color(1, 1, 1, 0.2), 8, 8))
	b.add_theme_stylebox_override("pressed", _style(Color(1, 1, 1, 0.3), 8, 8))
	b.add_theme_stylebox_override("focus", _style(Color(1, 1, 1, 0.16), 8, 8))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _slider(parent: Control, text: String, lo: float, hi: float, step: float, key: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var l := _label(text, 17, Color(1, 1, 1, 0.85))
	l.custom_minimum_size = Vector2(170, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(main.settings[key])
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(s)
	var val := _label(_fmt(s.value, step), 17, Color(1, 1, 1, 0.85))
	val.custom_minimum_size = Vector2(44, 0)
	row.add_child(val)
	s.value_changed.connect(func(x: float) -> void:
		val.text = _fmt(x, step)
		main.set_setting(key, x))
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


func open() -> void:
	if box.visible:
		return
	box.visible = true
	fullscreen.set_pressed_no_signal(bool(main.settings.fullscreen))
	for c in checks:
		c.set_pressed_no_signal(bool(main.settings[c.get_meta("key")]))
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	resume.grab_focus()


func close() -> void:
	box.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	main.save()


func _unhandled_input(e: InputEvent) -> void:
	if box.visible and e.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()
