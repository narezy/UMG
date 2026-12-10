extends CanvasLayer

const DUDES := [["noob", "noob"], ["speedy", "speedy"], ["hopper", "hopper"], ["thrower", "brick guy"], ["bomber", "bomber"],
	["ninja", "ninja"], ["sniper", "sniper"], ["flyer", "flyer"], ["big", "big noob"], ["boss", "MEGA NOOB"]]
const STUFF := [["crate", "crate"], ["barrel", "barrel"], ["ball", "beach ball"], ["bigball", "bowling ball"], ["stack", "crate tower"],
	["wall", "barrel wall"], ["dominoes", "dominoes"], ["pins", "bowling pins"], ["bounce", "trampoline"], ["jump", "jump pad"]]

var main: Node
var root: Control
var opened := false
var spawned := 0
var toggles := {"freeze": false, "god": false, "lowgrav": false, "slowmo": false}
var toggle_btns := {}
var tool_btn: Button
var pads: Array[Node] = []


func _ready() -> void:
	layer = 9
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	var panel := PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.1, 0.11, 0.14, 0.94)
	ps.set_corner_radius_all(14)
	ps.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", ps)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	v.add_child(_label("umod", 38, Color(0.6, 1.0, 0.55)))
	v.add_child(_label("dudes", 20, Color(1, 1, 1, 0.6)))
	v.add_child(_grid(DUDES, Color(1.0, 0.5, 0.4)))
	v.add_child(_label("stuff", 20, Color(1, 1, 1, 0.6)))
	v.add_child(_grid(STUFF, Color(1.0, 0.8, 0.35)))
	v.add_child(_label("world", 20, Color(1, 1, 1, 0.6)))
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	v.add_child(g)
	tool_btn = _btn(g, "gravity gun", func() -> void:
		main.gun.set_tool("gun" if main.gun.tool == "grav" else "grav")
		_refresh(), Color(0.45, 0.95, 1.0))
	for id: String in ["freeze", "god", "lowgrav", "slowmo"]:
		var t := {"freeze": "freeze dudes", "god": "god mode", "lowgrav": "low gravity", "slowmo": "slow motion"}[id] as String
		toggle_btns[id] = _btn(g, t, _toggle.bind(id), Color(0.75, 0.75, 1.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	_btn(row, "clear all", clear, Color(1.0, 0.4, 0.4))
	_btn(row, "close", close, Color(1, 1, 1))
	v.add_child(_label("tab opens this · 1 blaster · 2 bare hand · 3 gravity gun · wheel swap · q/e hooks · r inspect · gravity gun: rmb grab/drop, lmb punt/throw", 15, Color(1, 1, 1, 0.5)))


func _label(text: String, size: int, c: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	return l


func _style(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(8)
	s.set_content_margin_all(8)
	return s


func _btn(parent: Control, text: String, cb: Callable, accent: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(150, 44)
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", accent)
	b.add_theme_stylebox_override("normal", _style(Color(1, 1, 1, 0.07)))
	b.add_theme_stylebox_override("hover", _style(Color(accent.r, accent.g, accent.b, 0.25)))
	b.add_theme_stylebox_override("focus", _style(Color(accent.r, accent.g, accent.b, 0.2)))
	b.add_theme_stylebox_override("pressed", _style(Color(accent.r, accent.g, accent.b, 0.4)))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _grid(items: Array, accent: Color) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	for it: Array in items:
		_btn(g, it[1], spawn.bind(it[0]), accent)
	return g


func _refresh() -> void:
	tool_btn.text = "gravity gun: " + ("on" if main.gun.tool == "grav" else "off")
	for id: String in toggle_btns:
		var b: Button = toggle_btns[id]
		b.text = b.text.split(":")[0] + (": on" if toggles[id] else "")


func _toggle(id: String) -> void:
	toggles[id] = not toggles[id]
	apply()
	_refresh()


func apply() -> void:
	var on: bool = main.mode == "umod"
	main.horde.frozen = on and toggles.freeze
	main.player.god = (on and toggles.god) or main.mode == "tutorial"
	main.player.grav = 0.35 if on and toggles.lowgrav else 1.0
	main.slow_forced = on and toggles.slowmo


func begin() -> void:
	spawned = 0
	apply()
	_refresh()


func open() -> void:
	opened = true
	root.visible = true
	main.player.input_enabled = false
	if main.touch:
		main.touch.reset()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()


func close() -> void:
	opened = false
	root.visible = false
	main.player.input_enabled = true
	if not main.touch:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func toggle() -> void:
	if opened:
		close()
	else:
		open()


func _target() -> Vector3:
	var p: CharacterBody3D = main.player
	var cam: Camera3D = p.cam
	var o := cam.global_position
	var f := -cam.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(o, o + f * 120.0, 1 | 16, [p.get_rid()])
	var r: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		var at := o + f * 15.0
		var q2 := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 40.0, at + Vector3.DOWN * 80.0, 1)
		var r2: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q2)
		return (r2.position as Vector3) if not r2.is_empty() else at
	return r.position


func spawn(id: String) -> void:
	var at := _target() + Vector3.UP * 0.1
	var p: CharacterBody3D = main.player
	var f: Vector3 = -p.global_basis.z
	var side := f.cross(Vector3.UP)
	var props: Node3D = main.props
	var dude := false
	for d: Array in DUDES:
		if d[0] == id:
			dude = true
	if dude:
		main.horde.spawn_at(id, at + (Vector3.UP * 8.0 if id == "flyer" else Vector3.ZERO))
	else:
		match id:
			"crate":
				props.extra_prop("crate", at + Vector3.UP * 0.9)
			"barrel":
				props.extra_prop("barrel", at + Vector3.UP * 0.7)
			"ball":
				props.extra_prop("ball", at + Vector3.UP * 1.3)
			"bigball":
				props.extra_prop("bigball", at + Vector3.UP * 1.5)
			"stack":
				for i in 6:
					props.extra_prop("crate", at + Vector3.UP * (0.8 + i * 1.62))
			"wall":
				for k in 7:
					props.extra_prop("barrel", at + side * (k - 3) * 1.3 + Vector3.UP * 0.7)
			"dominoes":
				for k in 20:
					props.extra_prop("domino", at + f * (k * 1.6) + Vector3.UP * 1.75, atan2(-f.z, f.x))
			"pins":
				for row in 4:
					for j in row + 1:
						props.extra_prop("pin", at + f * (row * 1.6) + side * (j - row * 0.5) * 1.5 + Vector3.UP * 1.05)
			"bounce", "jump":
				var w: Node3D = main.world
				var before := w.get_child_count()
				w.pad(at.x, at.z, id, 34.0 if id == "jump" else 0.0, Vector3.ZERO, 0.0, at.y)
				for i in range(before, w.get_child_count()):
					pads.append(w.get_child(i))
	spawned += 1
	if main.ach.count("spawned") >= 50:
		main.ach.unlock("garry")
	main.sfx.play("hook", 0.0, 0.7)


func clear() -> void:
	for e in main.horde.alive.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	main.horde.alive.clear()
	main.props.clear_extra()
	for n in pads:
		if is_instance_valid(n):
			n.queue_free()
	pads.clear()
