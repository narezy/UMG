extends Node3D

const Look := preload("res://look.gd")

signal shot(alt: bool)
signal hit(kill: bool, headshot: bool)

const RATE := 0.105
const RANGE := 400.0
const SPREAD := 0.009
const ALT_CD := 0.85
const PELLETS := 11
const ALT_SPREAD := 0.065
const ALT_PUSH := 17.0
const VM_POS := Vector3(0.24, -0.21, -0.42)

var player: CharacterBody3D
var fx: Node3D
var vm: Node3D
var vm_muzzle: Node3D
var tp_muzzle: Node3D
var cd := 0.0
var alt_cd := 0.0
var recoil := 0.0
var aim_t := 9.0
var sway := Vector3.ZERO


static func model(layer: int) -> Node3D:
	var root := Node3D.new()
	var dark := Color(0.16, 0.16, 0.19)
	var grey := Color(0.45, 0.46, 0.5)
	var hot := Color(1.0, 0.45, 0.15)
	_box(root, Vector3(0, 0, 0), Vector3(0.09, 0.13, 0.38), dark, layer)
	_box(root, Vector3(0, 0.025, -0.31), Vector3(0.055, 0.055, 0.26), grey, layer)
	_box(root, Vector3(0, 0.025, -0.45), Vector3(0.075, 0.075, 0.04), dark, layer)
	_box(root, Vector3(0, -0.12, 0.1), Vector3(0.07, 0.17, 0.08), dark, layer, Vector3(0.3, 0, 0))
	_box(root, Vector3(0, -0.09, -0.1), Vector3(0.06, 0.12, 0.1), hot, layer)
	_box(root, Vector3(0, 0.072, 0.0), Vector3(0.095, 0.02, 0.26), hot, layer, Vector3.ZERO, 0.6)
	var mz := Node3D.new()
	mz.name = "muzzle"
	mz.position = Vector3(0, 0.025, -0.48)
	root.add_child(mz)
	return root


static func _box(parent: Node3D, pos: Vector3, size: Vector3, c: Color, layer: int, rot := Vector3.ZERO, glow := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = Look.flat()
	mi.position = pos
	mi.rotation = rot
	mi.layers = layer
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	Look.paint(mi, c, glow)


func _ready() -> void:
	vm = model(4)
	vm.position = VM_POS
	player.cam.add_child(vm)
	vm_muzzle = vm.get_node("muzzle")
	var tp := model(4)
	player.avatar.attach_gun(tp)
	tp_muzzle = tp.get_node("muzzle")


func muzzle() -> Vector3:
	return (tp_muzzle if player.third_person() else vm_muzzle).global_position


func _process(delta: float) -> void:
	cd -= delta
	alt_cd -= delta
	aim_t += delta
	var can: bool = player.input_enabled and not player.dead and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if can and Input.is_action_pressed("shoot") and cd <= 0.0:
		fire(false)
	if can and Input.is_action_just_pressed("alt") and alt_cd <= 0.0:
		fire(true)
	recoil = lerpf(recoil, 0.0, 1.0 - exp(-12.0 * delta))
	var spd: float = player.horizontal_speed()
	var target := Vector3(0.0, -minf(spd, 40.0) * 0.0015, 0.0)
	if player.is_on_floor() and not player.sliding and spd > 1.0:
		target += Vector3(sin(player.bob_t) * 0.012, absf(cos(player.bob_t)) * 0.012, 0.0)
	if player.sliding:
		target += Vector3(-0.04, 0.03, 0.0)
	sway = sway.lerp(target, 1.0 - exp(-10.0 * delta))
	vm.position = VM_POS + sway + Vector3(0.0, recoil * 0.015, recoil * 0.07)
	vm.rotation = Vector3(recoil * 0.22, 0.0, 0.0)
	vm.visible = not player.third_person()
	player.avatar.aim = move_toward(player.avatar.aim, 1.0 if aim_t < 1.2 else 0.0, delta * 6.0)


func fire(alt: bool) -> void:
	var cam: Camera3D = player.cam
	var fwd := -cam.global_basis.z
	var origin := cam.global_position
	if player.third_person():
		origin += fwd * (player.cam_dist + 0.4)
	var space := player.get_world_3d().direct_space_state
	var from := muzzle()
	var n := PELLETS if alt else 1
	var spread := ALT_SPREAD if alt else SPREAD
	var hits := {}
	for i in n:
		var dir := (fwd + cam.global_basis.x * randfn(0.0, spread) + cam.global_basis.y * randfn(0.0, spread)).normalized()
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * RANGE, 1 | 2, [player.get_rid()])
		var r := space.intersect_ray(q)
		var end := origin + dir * RANGE
		if not r.is_empty():
			end = r.position
			var col: Object = r.collider
			if col.has_method("hit") and not col.dead:
				var head: bool = end.y > col.global_position.y + col.head_y
				var push := dir * (5.0 if alt else 1.5)
				var kill: bool = col.hit(2.0 if head else 1.0, push, head, "shotgun" if alt else "shot")
				fx.burst(end, Color(0.9, 0.12, 0.1), 6, 6.0, 0.09, 0.4)
				if not hits.has(col) or kill:
					hits[col] = true
					hit.emit(kill, head)
			else:
				fx.burst(end, Color(1.0, 0.9, 0.6), 3 if not alt else 2, 5.0, 0.06, 0.25)
		if not alt or i % 3 == 0:
			fx.tracer(from, end, alt)
	fx.flash(from, alt)
	aim_t = 0.0
	if alt:
		alt_cd = ALT_CD
		recoil = 2.6
		player.impulse += -fwd * ALT_PUSH
		player.shake = maxf(player.shake, 0.18)
		player.fov_kick = maxf(player.fov_kick, 8.0)
		if fwd.y < -0.6:
			player.trick.emit("shotgun jump", 0.0)
	else:
		cd = RATE
		recoil = 1.0
		player.shake = maxf(player.shake, 0.03)
	shot.emit(alt)
