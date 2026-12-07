extends CharacterBody3D

const Avatar := preload("res://avatar.gd")
const GRAVITY := 34.0
const KINDS := {
	"noob": {"hp": 3.0, "speed": 9.0, "dmg": 12.0, "scale": 1.0, "score": 100,
		"skin": Color(0.97, 0.82, 0.25), "shirt": Color(0.2, 0.42, 0.9), "pants": Color(0.38, 0.72, 0.3)},
	"runner": {"hp": 2.0, "speed": 15.5, "dmg": 8.0, "scale": 0.85, "score": 150,
		"skin": Color(1.0, 0.5, 0.2), "shirt": Color(0.13, 0.13, 0.15), "pants": Color(0.13, 0.13, 0.15)},
	"brute": {"hp": 12.0, "speed": 6.5, "dmg": 25.0, "scale": 1.7, "score": 400,
		"skin": Color(0.6, 0.38, 0.85), "shirt": Color(0.32, 0.16, 0.48), "pants": Color(0.2, 0.1, 0.3)},
	"shooter": {"hp": 3.0, "speed": 7.5, "dmg": 10.0, "scale": 1.0, "score": 200,
		"skin": Color(0.45, 0.88, 0.4), "shirt": Color(0.16, 0.42, 0.16), "pants": Color(0.1, 0.26, 0.1)},
}

var kind := "noob"
var info: Dictionary
var hp := 3.0
var player: CharacterBody3D
var horde: Node3D
var avatar: Avatar
var punch_cd := 0.6
var shoot_cd := 2.0
var ram_cd := 0.0
var flash := 0.0
var stun := 0.0
var sep := Vector3.ZERO
var head_y := 1.44
var dead := false


func setup(k: String, p: CharacterBody3D, h: Node3D) -> void:
	kind = k
	info = KINDS[k]
	hp = info.hp
	player = p
	horde = h


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var sc: float = info.scale
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45 * sc
	cap.height = 1.9 * sc
	var cs := CollisionShape3D.new()
	cs.shape = cap
	cs.position.y = cap.height * 0.5
	add_child(cs)
	head_y = 4.0 * Avatar.S * sc
	avatar = Avatar.new()
	avatar.skin_color = info.skin
	avatar.shirt_color = info.shirt
	avatar.pants_color = info.pants
	avatar.eye_color = Color(1.0, 0.15, 0.1)
	avatar.eye_glow = 3.0
	avatar.angry = true
	avatar.scale = Vector3.ONE * sc
	add_child(avatar)
	horde.fx.blob(self, 1.6 * sc)
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.4


func _physics_process(delta: float) -> void:
	if dead:
		return
	punch_cd -= delta
	shoot_cd -= delta
	ram_cd -= delta
	stun -= delta
	var to := player.global_position - global_position
	var flat := Vector3(to.x, 0.0, to.z)
	var dist := flat.length()
	var dir := flat / dist if dist > 0.01 else Vector3.ZERO
	var want := dir * float(info.speed)
	if kind == "shooter":
		if dist < 16.0:
			want = -dir * float(info.speed) * 0.7
		elif dist < 30.0:
			want = dir.cross(Vector3.UP) * float(info.speed) * 0.6 * (1.0 if int(get_instance_id()) % 2 == 0 else -1.0)
	if player.dead:
		want = Vector3.ZERO
	want += sep
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	var accel := 30.0 if is_on_floor() else 5.0
	if stun > 0.0:
		accel = 1.5
	hv = hv.move_toward(want, accel * delta)
	velocity.x = hv.x
	velocity.z = hv.z
	if is_on_floor() and stun <= 0.0:
		if is_on_wall() or (to.y > 2.5 and dist < 10.0 and randf() < 0.03):
			velocity.y = 13.0 if kind != "brute" else 10.0
	velocity.y -= GRAVITY * delta
	move_and_slide()
	if dir != Vector3.ZERO:
		var face := dir if kind != "shooter" or dist >= 16.0 else dir
		rotation.y = lerp_angle(rotation.y, atan2(-face.x, -face.z), 1.0 - exp(-10.0 * delta))
	if player.dead:
		return
	var reach := 1.3 * float(info.scale) + 0.5
	if kind != "shooter" and to.length() < reach + 0.4 and punch_cd <= 0.0 and stun <= 0.0:
		punch_cd = 0.9
		avatar.punch = 1.0
		player.hurt(info.dmg, dir * 9.0 + Vector3.UP * 4.0)
	if kind == "shooter" and dist < 50.0 and shoot_cd <= 0.0 and stun <= 0.0:
		shoot_cd = randf_range(1.8, 3.0)
		avatar.punch = 1.0
		horde.orb(global_position + Vector3.UP * 1.5, player)


func _process(delta: float) -> void:
	if dead:
		return
	flash = move_toward(flash, 0.0, delta * 7.0)
	avatar.set_flash(flash)
	avatar.animate(delta, {
		"speed": Vector2(velocity.x, velocity.z).length(), "vy": velocity.y, "on_floor": is_on_floor(),
		"sliding": false, "crouched": false, "dashing": false, "slamming": false,
	})


func hit(dmg: float, push: Vector3, headshot := false, how := "shot") -> bool:
	if dead:
		return false
	hp -= dmg
	flash = 1.0
	velocity += push
	stun = maxf(stun, 0.12 if push.length() < 3.0 else 0.45)
	if hp <= 0.0:
		dead = true
		horde.on_kill(self, push, headshot, how)
		queue_free()
		return true
	return false
