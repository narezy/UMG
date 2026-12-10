extends CanvasLayer

const Ach := preload("res://ach.gd")
const Skins := preload("res://skins.gd")

var main: Node
var root: Control
var first: Button
var skins_btn: Button
var skins_panel: Control
var skins_rows: VBoxContainer
var skins_back: Button
var skins_coins: Label
var skins_roll: Button
var skins_msg: Label
var ach_btn: Button
var ach_panel: Control
var ach_rows: VBoxContainer
var ach_back: Button


func _ready() -> void:
	layer = 8
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.02, 0.03, 0.08, 0.82))
	g.set_color(1, Color(0.02, 0.03, 0.08, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	shade.texture = gt
	shade.anchor_bottom = 1.0
	shade.anchor_right = 0.62
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	var col := VBoxContainer.new()
	col.anchor_top = 0.0
	col.anchor_bottom = 1.0
	col.offset_left = 70.0
	col.offset_right = 520.0
	col.offset_top = 24.0
	col.offset_bottom = -24.0
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 7)
	root.add_child(col)
	col.add_child(_label("untitled", 66, Color.WHITE))
	var l2 := _label("momentum game", 36, Color(1.0, 0.85, 0.3))
	col.add_child(l2)
	col.add_child(_label("v0.4", 16, Color(1, 1, 1, 0.5)))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	col.add_child(gap)
	first = _button(col, "evil dudes", func() -> void: main.start("evil"), Color(1.0, 0.45, 0.35))
	_button(col, "tutorial", func() -> void: main.start("tutorial"), Color(0.5, 0.9, 1.0))
	_button(col, "umod", func() -> void: main.start("umod"), Color(0.6, 1.0, 0.55))
	skins_btn = _button(col, "skins", _show_skins, Color(0.55, 0.82, 0.69))
	ach_btn = _button(col, "achievements", _show_ach, Color(1.0, 0.85, 0.3))
	_button(col, "settings", func() -> void: main.menu.open(), Color(1, 1, 1))
	if not OS.has_feature("mobile") and not OS.has_feature("editor") and not main.vr_on:
		_button(col, "play in vr", func() -> void:
			if OS.get_environment("XR_RUNTIME_JSON") == "":
				OS.set_environment("XR_RUNTIME_JSON", main.xr_runtime())
			OS.create_process(OS.get_executable_path(), ["--xr-mode", "on"])
			main.quit(), Color(0.8, 0.6, 1.0))
	_button(col, "quit", func() -> void: main.quit(), Color(1, 1, 1, 0.7))
	_build_ach()
	_build_skins()


func _label(text: String, size: int, c: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.1))
	l.add_theme_constant_override("outline_size", maxi(4, size / 7))
	return l


func _style(c: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(7)
	s.content_margin_left = 18
	return s


func _button(parent: Control, text: String, cb: Callable, accent: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(340, 0)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_color_override("font_color", accent)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _style(Color(1, 1, 1, 0.06), 10))
	b.add_theme_stylebox_override("hover", _style(Color(accent.r, accent.g, accent.b, 0.28), 10))
	b.add_theme_stylebox_override("focus", _style(Color(accent.r, accent.g, accent.b, 0.22), 10))
	b.add_theme_stylebox_override("pressed", _style(Color(accent.r, accent.g, accent.b, 0.4), 10))
	b.pressed.connect(cb)
	b.mouse_entered.connect(func() -> void: b.grab_focus())
	parent.add_child(b)
	return b


func _build_ach() -> void:
	ach_panel = Control.new()
	ach_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	ach_panel.visible = false
	root.add_child(ach_panel)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	ach_panel.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	ach_panel.add_child(center)
	var panel := PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.1, 0.1, 0.14, 0.96)
	ps.set_corner_radius_all(14)
	ps.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", ps)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	v.add_child(_label("achievements", 40, Color(1.0, 0.85, 0.3)))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(620, 470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	ach_rows = VBoxContainer.new()
	ach_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ach_rows.add_theme_constant_override("separation", 6)
	scroll.add_child(ach_rows)
	ach_back = _button(v, "back", func() -> void:
		ach_panel.visible = false
		ach_btn.grab_focus(), Color(1, 1, 1))


func _show_ach() -> void:
	for c in ach_rows.get_children():
		c.queue_free()
	for a: Array in Ach.LIST:
		var got: bool = main.ach.got.has(a[0])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var bar := ColorRect.new()
		bar.color = Color(1.0, 0.85, 0.3) if got else Color(1, 1, 1, 0.14)
		bar.custom_minimum_size = Vector2(4, 38)
		row.add_child(bar)
		var t := VBoxContainer.new()
		t.add_theme_constant_override("separation", -4)
		t.add_child(_label(a[1], 22, Color(1.0, 0.85, 0.3) if got else Color(1, 1, 1, 0.42)))
		t.add_child(_label(a[2], 15, Color(1, 1, 1, 0.78) if got else Color(1, 1, 1, 0.3)))
		row.add_child(t)
		ach_rows.add_child(row)
	ach_panel.visible = true
	ach_back.grab_focus()


func _build_skins() -> void:
	skins_panel = Control.new()
	skins_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	skins_panel.visible = false
	root.add_child(skins_panel)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	skins_panel.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	skins_panel.add_child(center)
	var panel := PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.1, 0.1, 0.14, 0.96)
	ps.set_corner_radius_all(14)
	ps.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", ps)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	v.add_child(head)
	var hl := _label("weapon skins", 38, Color(0.55, 0.82, 0.69))
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hl)
	skins_coins = _label("coins: 0", 26, Color(1.0, 0.85, 0.3))
	head.add_child(skins_coins)
	var roll_row := HBoxContainer.new()
	roll_row.add_theme_constant_override("separation", 14)
	v.add_child(roll_row)
	skins_roll = _button(roll_row, "roll random skin  (20 coins)", _roll_skin, Color(1.0, 0.85, 0.3))
	skins_roll.custom_minimum_size = Vector2(360, 0)
	skins_msg = _label("", 18, Color(0.55, 0.95, 0.76))
	skins_msg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	roll_row.add_child(skins_msg)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(660, 410)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	skins_rows = VBoxContainer.new()
	skins_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skins_rows.add_theme_constant_override("separation", 8)
	scroll.add_child(skins_rows)
	skins_back = _button(v, "back", func() -> void:
		skins_panel.visible = false
		skins_btn.grab_focus(), Color(1, 1, 1))


func _roll_skin() -> void:
	if main.skins.all_owned():
		skins_msg.text = "all skins unlocked!"
		skins_msg.add_theme_color_override("font_color", Color(0.55, 0.95, 0.76))
		return
	if main.coins.bank < Skins.COST:
		skins_msg.text = "need %d coins!" % Skins.COST
		skins_msg.add_theme_color_override("font_color", Color(1.0, 0.4, 0.35))
		main.sfx.play("hurt", -4.0, 1.4)
		return
	var pick: Dictionary = main.skins.roll(main.coins)
	if not pick.is_empty():
		skins_msg.text = "unlocked: %s!" % pick.name
		skins_msg.add_theme_color_override("font_color", Color(1.0, 0.88, 0.3))
		main.sfx.play("ach")
	_refresh_skins()


func _refresh_skins() -> void:
	skins_btn.text = "skins  %d/%d" % [main.skins.owned_count(), Skins.LIST.size()]
	skins_coins.text = "coins: %d" % main.coins.bank
	if main.skins.all_owned():
		skins_roll.text = "all skins unlocked!"
		skins_roll.disabled = true
	else:
		skins_roll.text = "roll random skin  (%d coins)" % Skins.COST
		skins_roll.disabled = false
	for c in skins_rows.get_children():
		c.queue_free()
	for s: Dictionary in Skins.LIST:
		var id: String = s.id
		var own: bool = main.skins.has(id)
		var eq: bool = main.skins.equipped == id
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var sw := HBoxContainer.new()
		sw.add_theme_constant_override("separation", 2)
		sw.custom_minimum_size = Vector2(66, 44)
		for col_key: String in ["body", "barrel", "accent"]:
			var cr := ColorRect.new()
			var c: Color = s[col_key]
			cr.color = c if own else c.darkened(0.65)
			cr.custom_minimum_size = Vector2(20, 44)
			sw.add_child(cr)
		row.add_child(sw)
		var t := VBoxContainer.new()
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_theme_constant_override("separation", -4)
		t.add_child(_label(s.name, 22, Color.WHITE if own else Color(1, 1, 1, 0.45)))
		t.add_child(_label(s.desc, 15, Color(1, 1, 1, 0.75) if own else Color(1, 1, 1, 0.32)))
		row.add_child(t)
		var act := Button.new()
		act.custom_minimum_size = Vector2(126, 40)
		act.add_theme_font_size_override("font_size", 18)
		if eq:
			act.text = "equipped"
			act.disabled = true
			act.add_theme_color_override("font_disabled_color", Color(0.55, 0.95, 0.76))
			act.add_theme_stylebox_override("disabled", _style(Color(0.55, 0.82, 0.69, 0.22), 8))
		elif own:
			act.text = "equip"
			act.add_theme_color_override("font_color", Color.WHITE)
			act.add_theme_stylebox_override("normal", _style(Color(1, 1, 1, 0.12), 8))
			act.add_theme_stylebox_override("hover", _style(Color(0.55, 0.82, 0.69, 0.35), 8))
			act.add_theme_stylebox_override("focus", _style(Color(0.55, 0.82, 0.69, 0.28), 8))
			act.add_theme_stylebox_override("pressed", _style(Color(0.55, 0.82, 0.69, 0.48), 8))
			act.pressed.connect(func() -> void:
				main.skins.equip(id)
				main.sfx.play("trick", -4.0, 1.25)
				_refresh_skins())
		else:
			act.text = "locked"
			act.disabled = true
			act.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
			act.add_theme_stylebox_override("disabled", _style(Color(1, 1, 1, 0.04), 8))
		row.add_child(act)
		skins_rows.add_child(row)


func _show_skins() -> void:
	skins_msg.text = ""
	_refresh_skins()
	skins_panel.visible = true
	skins_roll.grab_focus() if not skins_roll.disabled else skins_back.grab_focus()


func open() -> void:
	visible = true
	ach_panel.visible = false
	skins_panel.visible = false
	skins_btn.text = "skins  %d/%d" % [main.skins.owned_count(), Skins.LIST.size()]
	ach_btn.text = "achievements  %d/%d" % [main.ach.total(), Ach.LIST.size()]
	first.grab_focus()


func close() -> void:
	visible = false
