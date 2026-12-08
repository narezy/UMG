extends Node

const BIND := {
	"jump": ["r", "ax_button"], "dash": ["r", "by_button"], "crouch": ["l", "ax_button"], "slam": ["l", "by_button"],
	"shoot": ["r", "trigger"], "alt": ["r", "grip"], "hook": ["l", "trigger"], "kick": ["l", "grip"],
	"coin": ["r", "primary_click"], "umod": ["l", "primary_click"], "pause": ["l", "menu_button"],
}
const PANEL := Vector2(1.6, 0.9)
const TURN := 2.6

var main: Node
var origin: XROrigin3D
var cam: XRCamera3D
var left: XRController3D
var right: XRController3D
var ui: SubViewport
var panel: MeshInstance3D
var laser: MeshInstance3D
var held := {}
var trig_was := false
var scroll_t := 0.0
var was_menu := false
var mirror: SubViewport
var mirror_cam: Camera3D
var hud_yaw := 0.0


func setup() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var p: CharacterBody3D = main.player
	p.vr = true
	origin = XROrigin3D.new()
	origin.process_mode = Node.PROCESS_MODE_ALWAYS
	p.add_child(origin)
	cam = XRCamera3D.new()
	cam.near = 0.05
	cam.far = 2500.0
	origin.add_child(cam)
	left = XRController3D.new()
	left.tracker = &"left_hand"
	left.pose = &"aim"
	origin.add_child(left)
	right = XRController3D.new()
	right.tracker = &"right_hand"
	right.pose = &"aim"
	origin.add_child(right)
	cam.current = true
	p.cam = cam
	var gun: Node3D = main.gun
	gun.touch_mode = true
	gun.aim_node = right
	gun.hook_node = left
	gun.vm.reparent(right, false)
	gun.grav_vm.reparent(right, false)
	gun.vm_base = Vector3(0.0, -0.06, 0.12)
	gun.leg.scale = Vector3.ZERO
	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.04
	sm.height = 0.08
	orb.mesh = sm
	var om := StandardMaterial3D.new()
	om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	om.albedo_color = Color(0.4, 0.95, 1.0)
	orb.material_override = om
	left.add_child(orb)
	main.view.use_xr = true
	ui = SubViewport.new()
	ui.size = Vector2i(1280, 720)
	ui.transparent_bg = true
	ui.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	main.add_child(ui)
	for n: Node in [main.hud, main.menu, main.title, main.umod]:
		n.reparent(ui)
	main.hud.bubbles.visible = false
	panel = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = PANEL
	panel.mesh = q
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.albedo_texture = ui.get_texture()
	pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	pm.no_depth_test = true
	pm.render_priority = 10
	panel.material_override = pm
	origin.add_child(panel)
	main.hud.dot.visible = false
	laser = MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(0.006, 0.006, 1.0)
	laser.mesh = lb
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(0.5, 0.95, 1.0)
	lm.no_depth_test = true
	lm.render_priority = 11
	laser.material_override = lm
	laser.visible = false
	main.view.add_child(laser)
	panel.layers = 1 << 19
	laser.layers = 1 << 19
	mirror = SubViewport.new()
	mirror.size = Vector2i(1280, 720)
	mirror.world_3d = main.view.find_world_3d()
	mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	mirror.process_mode = Node.PROCESS_MODE_ALWAYS
	main.add_child(mirror)
	mirror_cam = Camera3D.new()
	mirror_cam.fov = 85.0
	mirror_cam.near = 0.05
	mirror_cam.far = 2500.0
	mirror_cam.cull_mask = 0xFFFFF & ~(1 << 19)
	mirror.add_child(mirror_cam)
	mirror_cam.current = true
	main.screen.texture = mirror.get_texture()
	var overlay := TextureRect.new()
	overlay.texture = ui.get_texture()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	overlay.stretch_mode = TextureRect.STRETCH_SCALE
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.screen.get_parent().add_child(overlay)


func _menu() -> bool:
	return main.mode == "title" or main.menu.box.visible or main.umod.opened


func _btn(hand: XRController3D, input: String) -> bool:
	if input == "trigger" or input == "grip":
		return hand.get_float(input) > 0.6
	return hand.is_button_pressed(input)


func _send(action: String, on: bool) -> void:
	if bool(held.get(action, false)) == on:
		return
	held[action] = on
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = on
	Input.parse_input_event(ev)


func _axis(action: String, v: float) -> void:
	if v > 0.15:
		Input.action_press(action, v)
	else:
		Input.action_release(action)


func _process(delta: float) -> void:
	var ct := cam.global_transform
	var k := 1.0 - exp(-14.0 * delta)
	mirror_cam.global_transform = Transform3D(mirror_cam.global_basis.slerp(ct.basis.orthonormalized(), k), ct.origin)
	var menu := _menu()
	var p: CharacterBody3D = main.player
	var mv := left.get_vector2("primary") if not menu else Vector2.ZERO
	_axis("right", mv.x)
	_axis("left", -mv.x)
	_axis("forward", mv.y)
	_axis("back", -mv.y)
	var t := right.get_vector2("primary")
	if not menu and absf(t.x) > 0.25 and not get_tree().paused:
		p.rotate_y(-t.x * TURN * delta)
	_align()
	_center()
	for action: String in BIND:
		var b: Array = BIND[action]
		var on := _btn(left if b[0] == "l" else right, b[1])
		if menu and action != "pause":
			on = false
		_send(action, on)
	_place(delta, menu)
	if menu:
		_pointer(delta)
	else:
		laser.visible = false
		trig_was = right.get_float("trigger") > 0.6
	was_menu = menu


func _align() -> void:
	var p: CharacterBody3D = main.player
	var f := -cam.global_basis.z
	f.y = 0.0
	if f.length() < 0.1:
		return
	var head := atan2(-f.x, -f.z)
	var d := wrapf(head - p.global_rotation.y, -PI, PI)
	if absf(d) < 0.0001:
		return
	var keep := cam.global_transform
	p.rotate_y(d)
	origin.global_transform = keep * cam.transform.affine_inverse()


func _center() -> void:
	var p: CharacterBody3D = main.player
	var off := cam.global_position - p.global_position
	off.y = 0.0
	if off.length() < 0.002:
		return
	if off.length() < 1.5 and not get_tree().paused:
		p.move_and_collide(off)
	var after := cam.global_position - p.global_position
	after.y = 0.0
	origin.global_position -= after


func _place(delta: float, menu: bool) -> void:
	var f := -cam.transform.basis.z
	f.y = 0.0
	if f.length() < 0.1:
		f = Vector3.FORWARD
	var yaw := atan2(-f.x, -f.z)
	var eye := cam.transform.origin
	if menu:
		if not was_menu:
			hud_yaw = yaw
			_face(eye + Vector3(-sin(yaw), 0.0, -cos(yaw)) * 1.7, eye)
		return
	hud_yaw = lerp_angle(hud_yaw, yaw, 1.0 - exp(-10.0 * delta))
	_face(eye + Vector3(-sin(hud_yaw), 0.0, -cos(hud_yaw)) * 1.35 + Vector3.DOWN * 0.42, eye)


func _face(at: Vector3, eye: Vector3) -> void:
	var back := (eye - at)
	if back.length() < 0.01:
		return
	panel.transform = Transform3D(Basis.looking_at(-back.normalized(), Vector3.UP), at)


func _pointer(delta: float) -> void:
	var o := right.global_position
	var d := -right.global_basis.z
	var n := panel.global_basis.z
	var den := d.dot(n)
	laser.visible = true
	var length := 3.0
	var inside := false
	var px := Vector2.ZERO
	if absf(den) > 0.0001:
		var tt := (panel.global_position - o).dot(n) / den
		if tt > 0.0:
			var hit := o + d * tt
			var local := panel.global_transform.affine_inverse() * hit
			var uv := Vector2(local.x / PANEL.x + 0.5, 0.5 - local.y / PANEL.y)
			if uv.x >= 0.0 and uv.x <= 1.0 and uv.y >= 0.0 and uv.y <= 1.0:
				inside = true
				length = tt
				px = uv * Vector2(ui.size)
	var lb := Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT)
	laser.global_transform = Transform3D(Basis(lb.x, lb.y, lb.z * length), o + d * length * 0.5)
	var trig := right.get_float("trigger") > 0.6
	if inside:
		var mm := InputEventMouseMotion.new()
		mm.position = px
		mm.global_position = px
		ui.push_input(mm)
		if trig != trig_was:
			var mb := InputEventMouseButton.new()
			mb.position = px
			mb.global_position = px
			mb.button_index = MOUSE_BUTTON_LEFT
			mb.pressed = trig
			ui.push_input(mb)
		scroll_t -= delta
		var sy := right.get_vector2("primary").y
		if absf(sy) > 0.5 and scroll_t <= 0.0:
			scroll_t = 0.12
			for pressed: bool in [true, false]:
				var wb := InputEventMouseButton.new()
				wb.position = px
				wb.global_position = px
				wb.button_index = MOUSE_BUTTON_WHEEL_UP if sy > 0.0 else MOUSE_BUTTON_WHEEL_DOWN
				wb.pressed = pressed
				ui.push_input(wb)
	trig_was = trig
