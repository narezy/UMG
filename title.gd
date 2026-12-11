extends CanvasLayer

const UI := preload("res://ui.gd")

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
var tip_card: PanelContainer
var tip_pic: TextureRect
var tips: Array[String] = []
var tip_last := -1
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
	col.add_child(_label("v0.1.1", 16, Color(1, 1, 1, 0.5)))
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
	_build_tip()
	_build_links()
	_build_skins()


func _label(text: String, size: int, c: Color) -> Label:
	return UI.label(text, size, c)


func _style(c: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(7)
	s.content_margin_left = 18
	return s


func _button(parent: Control, text: String, cb: Callable, accent: Color) -> Button:
	var b := UI.button(Button.new(), accent, 24, 340.0)
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(cb)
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
	panel.add_theme_stylebox_override("panel", UI.page())
	UI.decorate(panel, 0)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	v.add_child(UI.pen("achievements", 44))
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
		var medal := Control.new()
		medal.custom_minimum_size = Vector2(48, 48)
		medal.draw.connect(func() -> void:
			var c := Vector2(24, 24)
			if got:
				UI.burst(medal, c, 22.0, 10, UI.YELLOW, 0.3)
				medal.draw_circle(c, 11.0, UI.INK)
				medal.draw_circle(c, 8.0, UI.ORANGE)
			else:
				medal.draw_circle(c, 20.0, UI.INK)
				medal.draw_circle(c, 16.0, Color(0.32, 0.3, 0.4))
				medal.draw_string(medal.get_theme_default_font(), c + Vector2(-6, 8), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.5)))
		row.add_child(medal)
		var t := VBoxContainer.new()
		t.add_theme_constant_override("separation", -4)
		t.add_child(UI.pen(a[1], 22, 1.0 if got else 0.4))
		t.add_child(UI.pen(a[2], 15, 0.75 if got else 0.35))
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
	panel.add_theme_stylebox_override("panel", UI.page())
	UI.decorate(panel, 1)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	v.add_child(head)
	var hl := UI.pen("weapon skins", 40)
	hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hl)
	skins_coins = UI.heading("coins: 0", 24, UI.YELLOW)
	head.add_child(skins_coins)
	var roll_row := HBoxContainer.new()
	roll_row.add_theme_constant_override("separation", 14)
	v.add_child(roll_row)
	skins_roll = _button(roll_row, "roll random skin  (20 coins)", _roll_skin, Color(1.0, 0.85, 0.3))
	skins_roll.custom_minimum_size = Vector2(360, 0)
	skins_msg = UI.pen("", 18, 0.8)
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
		row.add_child(_skin_preview(s, own))
		var t := VBoxContainer.new()
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_theme_constant_override("separation", -4)
		t.add_child(UI.pen(s.name, 22, 1.0 if own else 0.45))
		t.add_child(UI.pen(s.desc, 15, 0.75 if own else 0.35))
		row.add_child(t)
		var act := UI.button(Button.new(), UI.GREEN, 17, 130.0)
		if eq:
			act.text = "equipped"
			act.disabled = true
			act.add_theme_stylebox_override("disabled", UI.box(UI.GREEN, UI.INK, 4, 10, 0, 8.0))
			act.add_theme_color_override("font_disabled_color", UI.INK)
		elif own:
			act.text = "equip"
			act.pressed.connect(func() -> void:
				main.skins.equip(id)
				main.sfx.play("trick", -4.0, 1.25)
				_refresh_skins())
		else:
			act.text = "locked"
			act.disabled = true
		row.add_child(act)
		skins_rows.add_child(row)


func _skin_preview(s: Dictionary, own: bool) -> Control:
	var frame := PanelContainer.new()
	var st := UI.sticker(UI.SKY.lerp(UI.PAPER, 0.4) if own else Color(0.8, 0.79, 0.76), 4.0, 4)
	frame.add_theme_stylebox_override("panel", st)
	var box := SubViewportContainer.new()
	box.stretch = true
	box.custom_minimum_size = Vector2(150, 84)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(box)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_DISABLED if OS.has_feature("mobile") else Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	box.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-40.0), deg_to_rad(35.0), 0.0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 32.0
	vp.add_child(cam)
	cam.position = Vector3(0.95, 0.28, -0.14)
	cam.look_at_from_position(cam.position, Vector3(0.0, -0.02, -0.14), Vector3.UP)
	var pivot := Node3D.new()
	pivot.position = Vector3(0.0, 0.0, -0.14)
	vp.add_child(pivot)
	var model := Skins.build_model(s, 1)
	model.position = Vector3(0.0, 0.0, 0.14)
	pivot.add_child(model)
	var tw := pivot.create_tween().set_loops()
	tw.tween_property(pivot, "rotation:y", TAU, 7.0).from(0.0)
	if not own:
		box.modulate = Color(0.12, 0.11, 0.16)
	return frame


func _show_skins() -> void:
	skins_msg.text = ""
	_refresh_skins()
	skins_panel.visible = true
	skins_roll.grab_focus() if not skins_roll.disabled else skins_back.grab_focus()


func _build_links() -> void:
	var row := HBoxContainer.new()
	row.anchor_left = 1.0
	row.anchor_right = 1.0
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.offset_right = -40.0
	row.offset_top = 34.0
	row.add_theme_constant_override("separation", 14)
	root.add_child(row)
	var tg := UI.button(Button.new(), UI.SKY, 20)
	tg.text = "telegram"
	_link_icon(tg, "telegram")
	tg.pressed.connect(func() -> void: OS.shell_open("https://t.me/umggame"))
	row.add_child(tg)
	var dc := UI.button(Button.new(), UI.PURPLE, 20)
	dc.text = "discord"
	_link_icon(dc, "discord")
	dc.pressed.connect(func() -> void: _toast(dc, "no discord yet sorry :p"))
	row.add_child(dc)
	var gh := UI.button(Button.new(), UI.GREEN, 20)
	gh.text = "github"
	_link_icon(gh, "github")
	gh.pressed.connect(func() -> void: OS.shell_open("https://github.com/narezy/UMG"))
	row.add_child(gh)


func _link_icon(b: Button, name: String) -> void:
	b.icon = load("res://icons/links/%s.png" % name)
	b.add_theme_constant_override("icon_max_width", 26)
	b.add_theme_constant_override("h_separation", 8)
	for k: String in ["icon_normal_color", "icon_hover_color", "icon_focus_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		b.add_theme_color_override(k, Color(1, 1, 1))


func _toast(near: Control, text: String) -> void:
	var note := PanelContainer.new()
	note.add_theme_stylebox_override("panel", UI.sticker(UI.YELLOW, 10.0, 8))
	note.add_child(UI.pen(text, 20))
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(note)
	note.reset_size()
	note.global_position = near.global_position + Vector2(near.size.x * 0.5 - note.size.x * 0.5, near.size.y + 16.0)
	note.pivot_offset = note.size * 0.5
	note.rotation_degrees = randf_range(-4.0, 4.0)
	UI.pop_in(note)
	var tw := note.create_tween()
	tw.tween_interval(1.8)
	tw.tween_property(note, "modulate:a", 0.0, 0.3)
	tw.tween_callback(note.queue_free)


func _build_tip() -> void:
	tip_card = PanelContainer.new()
	var st := UI.box(Color(1, 1, 1), Color(1, 1, 1), 0, 4, 20, 16.0)
	st.content_margin_bottom = 22
	tip_card.add_theme_stylebox_override("panel", st)
	tip_card.anchor_left = 1.0
	tip_card.anchor_right = 1.0
	tip_card.anchor_top = 1.0
	tip_card.anchor_bottom = 1.0
	tip_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tip_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tip_card.offset_right = -60.0
	tip_card.offset_bottom = -50.0
	tip_card.rotation_degrees = 3.0
	tip_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tip_card)
	tip_card.draw.connect(func() -> void: UI._tape(tip_card, Vector2(tip_card.size.x * 0.5, 2), -0.06, UI.TAPES[0]))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip_card.add_child(v)
	v.add_child(UI.heading("tip of the day:", 24, UI.YELLOW))
	tip_pic = TextureRect.new()
	tip_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tip_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tip_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tip_pic)
	for f: String in ResourceLoader.list_directory("res://tips"):
		var path := "res://tips/" + f.trim_suffix(".import").trim_suffix(".remap")
		if path.get_extension().to_lower() in ["png", "jpg", "jpeg", "webp"] and not tips.has(path):
			tips.append(path)


func _pick_tip() -> void:
	if tips.is_empty():
		tip_card.visible = false
		return
	var i := randi() % tips.size()
	if tips.size() > 1 and i == tip_last:
		i = (i + 1) % tips.size()
	tip_last = i
	var tex := load(tips[i]) as Texture2D
	if tex == null:
		tip_card.visible = false
		return
	tip_card.visible = true
	var w := 400.0
	var h := w * tex.get_height() / maxf(tex.get_width(), 1.0)
	tip_pic.texture = tex
	tip_pic.custom_minimum_size = Vector2(w, h)
	tip_card.offset_left = -60.0 - (w + 32.0)
	tip_card.offset_top = -50.0 - (h + 80.0)
	tip_card.pivot_offset = Vector2(w * 0.5, h * 0.5)


func open() -> void:
	_pick_tip()
	visible = true
	ach_panel.visible = false
	skins_panel.visible = false
	skins_btn.text = "skins  %d/%d" % [main.skins.owned_count(), Skins.LIST.size()]
	ach_btn.text = "achievements  %d/%d" % [main.ach.total(), Ach.LIST.size()]
	first.grab_focus()


func close() -> void:
	visible = false
