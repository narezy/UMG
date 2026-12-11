extends CanvasLayer

const LOOK_GAIN := 1.5
const STICK_R := 100.0
const SLIDE_OUT := 1.3
const DEF := {
	"jump": [0.915, 0.838, 1.4], "shoot": [0.801, 0.46, 1.05], "alt": [0.151, 0.476, 1.35],
	"crouch": [0.968, 0.70, 1.0], "dash": [0.842, 0.728, 1.05], "hook": [0.725, 0.34, 1.55],
	"coin": [0.952, 0.324, 1.25], "kick": [0.842, 0.919, 0.9], "hook_l": [0.221, 0.337, 1.5],
	"item": [0.179, 0.142, 0.9], "pause": [0.03, 0.133, 1.0], "view": [0.073, 0.133, 1.0],
	"swap": [0.051, 0.249, 1.25], "umod": [0.126, 0.133, 0.9],
}

signal edit_done

var main: Node
var player: CharacterBody3D
var gun: Node3D

var canvas: Control
var font: Font
var stick_id := -1
var stick_origin := Vector2.ZERO
var stick_pos := Vector2.ZERO
var look_id := -1
var look_last := Vector2.ZERO
var held := {}
var aim_last := {}
var buttons := {}
var layout := {}
var editing := false
var sel := ""
var drag_id := -1
var drag_off := Vector2.ZERO
var tools := {}
var stick_size := 1.3
var stick_slide := true
var sliding := false


func _ready() -> void:
	layer = 5
	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_draw_ui)
	add_child(canvas)
	font = canvas.get_theme_default_font()


func _layout() -> void:
	var vs := canvas.size
	var grav: bool = gun != null and gun.tool == "grav"
	var hand: bool = gun != null and gun.tool == "hand"
	var shoot_lbl := ("THROW" if gun.held != null else "PUNT") if grav else ("L-PUNCH" if hand else "SHOOT")
	var alt_lbl := ("DROP" if gun.held != null else "GRAB") if grav else ("R-PUNCH" if hand else "ALT")
	var swap_lbl := "HAND" if (gun == null or gun.tool == "gun") else ("GRAV" if (hand and main != null and main.mode == "umod") else "GUN")
	buttons = {
		"jump": [50.0, "JUMP"],
		"shoot": [54.0, shoot_lbl],
		"alt": [38.0, alt_lbl],
		"dash": [40.0, "DASH"],
		"hook": [38.0, "R-HOOK" if hand else "HOOK"],
		"coin": [34.0, "COIN"],
		"pause": [26.0, "II"],
		"view": [26.0, "CAM"],
		"swap": [30.0, swap_lbl],
	}
	if editing or not stick_slide:
		buttons["crouch"] = [40.0, "SLIDE"]
	if editing or hand:
		buttons["hook_l"] = [42.0, "L-HOOK"]
	if editing or not hand:
		buttons["kick"] = [42.0, "KICK"]
	if editing or (main != null and main.perks != null and main.perks.item != ""):
		buttons["item"] = [34.0, "ITEM"]
	if editing or (main != null and main.mode == "umod"):
		buttons["umod"] = [32.0, "UMOD"]
	for action: String in buttons:
		var l: Array = layout.get(action, DEF[action])
		buttons[action] = [Vector2(float(l[0]) * vs.x, float(l[1]) * vs.y), float(buttons[action][0]) * float(l[2]), buttons[action][1]]


func start_edit() -> void:
	editing = true
	sel = ""
	reset()
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	visible = true


func _tools() -> void:
	var vs := canvas.size
	var w := 130.0
	var x0 := vs.x * 0.5 - (w * 4.0 + 30.0) * 0.5
	tools = {}
	var ids := [["smaller", "SMALLER"], ["bigger", "BIGGER"], ["reset", "RESET"], ["done", "DONE"]]
	for i in ids.size():
		tools[ids[i][0]] = [Rect2(x0 + i * (w + 10.0), 60.0, w, 44.0), ids[i][1]]


func _edit_touch(e: InputEvent) -> void:
	var vs := canvas.size
	if e is InputEventScreenTouch:
		if e.pressed:
			_tools()
			for id: String in tools:
				if (tools[id][0] as Rect2).grow(8.0).has_point(e.position):
					_tool(id)
					return
			_layout()
			for action: String in buttons:
				var b: Array = buttons[action]
				if e.position.distance_to(b[0]) < float(b[1]) + 14.0:
					sel = action
					drag_id = e.index
					drag_off = (b[0] as Vector2) - e.position
					return
		elif e.index == drag_id:
			drag_id = -1
	elif e is InputEventScreenDrag and e.index == drag_id and sel != "":
		var p: Vector2 = (e.position + drag_off).clamp(Vector2(30, 30), vs - Vector2(30, 30))
		var sc: float = layout.get(sel, DEF[sel])[2]
		layout[sel] = [p.x / vs.x, p.y / vs.y, sc]


func back() -> bool:
	if not editing:
		return false
	_tool("done")
	return true


func _tool(id: String) -> void:
	var vs := canvas.size
	match id:
		"smaller", "bigger":
			if sel == "":
				return
			_layout()
			var c: Vector2 = buttons[sel][0]
			var sc: float = layout.get(sel, DEF[sel])[2]
			sc = clampf(sc * (0.87 if id == "smaller" else 1.15), 0.55, 2.2)
			layout[sel] = [c.x / vs.x, c.y / vs.y, sc]
		"reset":
			layout = {}
			sel = ""
		"done":
			editing = false
			sel = ""
			layer = 5
			process_mode = Node.PROCESS_MODE_INHERIT
			get_tree().paused = false
			visible = main.mode != "title"
			edit_done.emit()


func _input(e: InputEvent) -> void:
	if editing:
		if e is InputEventScreenTouch or e is InputEventScreenDrag:
			get_viewport().set_input_as_handled()
			_edit_touch(e)
		return
	if not visible or main == null or main.mode == "title" or main.umod.opened or get_tree().paused:
		return
	if e is InputEventScreenTouch:
		_touch(e)
		get_viewport().set_input_as_handled()
	elif e is InputEventScreenDrag:
		_drag(e)
		get_viewport().set_input_as_handled()


func _touch(e: InputEventScreenTouch) -> void:
	var vs := canvas.size
	if e.pressed:
		_layout()
		for action: String in buttons:
			var b: Array = buttons[action]
			if e.position.distance_to(b[0]) < float(b[1]) + 10.0:
				held[e.index] = action
				if action == "shoot" or action == "hook" or action == "hook_l":
					aim_last[e.index] = e.position
				_send(action, true)
				return
		if e.position.x < vs.x * 0.42 and stick_id == -1:
			stick_id = e.index
			stick_origin = e.position
			stick_pos = e.position
		elif look_id == -1:
			look_id = e.index
			look_last = e.position
	else:
		if held.has(e.index):
			_send(held[e.index], false)
			held.erase(e.index)
			aim_last.erase(e.index)
		if e.index == stick_id:
			stick_id = -1
			_stick(Vector2.ZERO)
			_slide(false)
		if e.index == look_id:
			look_id = -1


func _drag(e: InputEventScreenDrag) -> void:
	if e.index == stick_id:
		stick_pos = e.position
		var r := _stick_r()
		var v := (stick_pos - stick_origin) / r
		if stick_slide:
			_slide(v.length() > (SLIDE_OUT - 0.08 if sliding else SLIDE_OUT))
		if v.length() > 1.0:
			v = v.normalized()
		_stick(v)
	elif e.index == look_id:
		player.look_delta((e.position - look_last) * LOOK_GAIN)
		look_last = e.position
	elif aim_last.has(e.index):
		player.look_delta((e.position - (aim_last[e.index] as Vector2)) * LOOK_GAIN)
		aim_last[e.index] = e.position


func _stick_r() -> float:
	return STICK_R * stick_size


func _slide(on: bool) -> void:
	if on == sliding:
		return
	sliding = on
	_send("crouch", on)


func _stick(v: Vector2) -> void:
	_axis("right", v.x)
	_axis("left", -v.x)
	_axis("back", v.y)
	_axis("forward", -v.y)


func _axis(action: String, strength: float) -> void:
	if strength > 0.15:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


func _send(action: String, pressed: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	Input.parse_input_event(ev)


func reset() -> void:
	for idx: int in held:
		_send(held[idx], false)
	held.clear()
	aim_last.clear()
	stick_id = -1
	look_id = -1
	_stick(Vector2.ZERO)
	_slide(false)


func _process(_delta: float) -> void:
	canvas.queue_redraw()


func _draw_ui() -> void:
	_layout()
	if editing:
		canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), Color(0.05, 0.06, 0.09, 0.78))
	if stick_id != -1:
		var r := _stick_r()
		canvas.draw_arc(stick_origin, r, 0.0, TAU, 48, Color(1, 1, 1, 0.3), 3.0)
		if stick_slide:
			var slide_c := Color(1.0, 0.85, 0.3, 0.9 if sliding else 0.35)
			var segs := 28
			for i in segs:
				var a0 := TAU * i / segs
				canvas.draw_arc(stick_origin, r * SLIDE_OUT, a0, a0 + TAU / segs * 0.55, 4, slide_c, 3.0)
		var knob := stick_origin + (stick_pos - stick_origin).limit_length(r * (SLIDE_OUT if stick_slide else 1.0))
		canvas.draw_circle(knob, 32.0 * stick_size, Color(1.0, 0.85, 0.3, 0.5) if sliding else Color(1, 1, 1, 0.35))
	for action: String in buttons:
		var b: Array = buttons[action]
		var down: bool = held.values().has(action)
		var rim := Color(1, 1, 1, 0.65 if not down else 1.0)
		if (action == "hook" or action == "hook_l") and gun != null and (gun.can_hook or player.hook_on or gun.tool == "hand"):
			rim = Color(0.45, 0.95, 1.0, 0.95)
		elif action == "shoot" and gun != null and gun.tool == "grav":
			rim = Color(1.0, 0.68, 0.22, 0.95)
		elif action == "swap" and gun != null and gun.tool == "hand":
			rim = Color(0.45, 0.95, 1.0, 0.92)
		elif action == "umod":
			rim = Color(0.6, 1.0, 0.55, 0.9)
		canvas.draw_circle(b[0], float(b[1]), Color(0.06, 0.07, 0.1, 0.42 if not down else 0.68))
		canvas.draw_arc(b[0], float(b[1]), 0.0, TAU, 36, rim, 3.0)
		var lbl: String = b[2]
		var sz := 16 if lbl.length() > 3 else 20
		var w := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var pos := (b[0] as Vector2) + Vector2(-w * 0.5, sz * 0.35)
		canvas.draw_string_outline(font, pos, lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 4, Color(0.05, 0.05, 0.08, 0.9))
		canvas.draw_string(font, pos, lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, rim)
		if editing and action == sel:
			canvas.draw_arc(b[0], float(b[1]) + 7.0, 0.0, TAU, 36, Color(1.0, 0.85, 0.3, 0.95), 3.0)
	if editing:
		var vs := canvas.size
		canvas.draw_rect(Rect2(0, 0, vs.x, 120.0), Color(0, 0, 0, 0.6))
		var hint := "drag buttons to move, tap to select"
		var hw := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		canvas.draw_string(font, Vector2(vs.x * 0.5 - hw * 0.5, 42.0), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1.0, 0.85, 0.3))
		_tools()
		for id: String in tools:
			var r: Rect2 = tools[id][0]
			canvas.draw_rect(r, Color(0.12, 0.13, 0.17, 0.92))
			canvas.draw_rect(r, Color(1.0, 0.85, 0.3, 0.85), false, 2.0)
			var tw := font.get_string_size(tools[id][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			canvas.draw_string(font, r.get_center() + Vector2(-tw * 0.5, 6.0), tools[id][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
