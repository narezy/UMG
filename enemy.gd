extends CharacterBody3D

const Avatar := preload("res://avatar.gd")
const Talk := preload("res://talk.gd")
const GRAVITY := 34.0
const FLING := 9.0
const KINDS := {
	"noob": {"hp": 3.0, "speed": 9.0, "dmg": 12.0, "scale": 1.0, "head": 1.0, "score": 100, "style": "zombie",
		"skin": Color(0.97, 0.82, 0.25), "shirt": Color(0.2, 0.42, 0.9), "pants": Color(0.38, 0.72, 0.3)},
	"speedy": {"hp": 2.0, "speed": 16.5, "dmg": 8.0, "scale": 0.9, "head": 0.9, "score": 150, "style": "naruto",
		"skin": Color(1.0, 0.78, 0.6), "shirt": Color(1.0, 0.5, 0.15), "pants": Color(0.15, 0.15, 0.2)},
	"hopper": {"hp": 2.0, "speed": 12.0, "dmg": 8.0, "scale": 0.62, "head": 1.7, "score": 150, "style": "hop",
		"skin": Color(1.0, 0.7, 0.85), "shirt": Color(0.95, 0.35, 0.7), "pants": Color(0.55, 0.25, 0.75)},
	"big": {"hp": 14.0, "speed": 6.0, "dmg": 25.0, "scale": 1.65, "head": 1.45, "score": 400, "style": "stomp",
		"skin": Color(0.97, 0.82, 0.25), "shirt": Color(0.85, 0.15, 0.15), "pants": Color(0.25, 0.25, 0.3)},
	"thrower": {"hp": 3.0, "speed": 7.5, "dmg": 10.0, "scale": 1.0, "head": 1.0, "score": 200, "style": "zombie",
		"skin": Color(0.45, 0.88, 0.4), "shirt": Color(0.16, 0.42, 0.16), "pants": Color(0.1, 0.26, 0.1)},
	"bomber": {"hp": 1.0, "speed": 14.5, "dmg": 0.0, "scale": 0.9, "head": 1.25, "score": 150, "style": "naruto",
		"skin": Color(1.0, 0.3, 0.25), "shirt": Color(0.12, 0.12, 0.14), "pants": Color(0.12, 0.12, 0.14)},
	"ninja": {"hp": 4.0, "speed": 13.0, "dmg": 14.0, "scale": 0.95, "head": 1.0, "score": 300, "style": "naruto",
		"skin": Color(0.22, 0.22, 0.26), "shirt": Color(0.08, 0.08, 0.1), "pants": Color(0.08, 0.08, 0.1)},
	"sniper": {"hp": 3.0, "speed": 6.0, "dmg": 22.0, "scale": 1.0, "head": 1.0, "score": 300, "style": "",
		"skin": Color(0.75, 0.6, 1.0), "shirt": Color(0.35, 0.2, 0.55), "pants": Color(0.2, 0.12, 0.32)},
	"flyer": {"hp": 2.0, "speed": 14.0, "dmg": 12.0, "scale": 0.8, "head": 1.15, "score": 250, "style": "",
		"skin": Color(0.97, 0.82, 0.25), "shirt": Color(0.3, 0.8, 0.95), "pants": Color(0.95, 0.85, 0.3)},
	"boss": {"hp": 160.0, "speed": 7.5, "dmg": 30.0, "scale": 3.2, "head": 1.3, "score": 3000, "style": "stomp", "heavy": true,
		"skin": Color(0.97, 0.82, 0.25), "shirt": Color(0.2, 0.42, 0.9), "pants": Color(0.38, 0.72, 0.3)},
}

var kind := "noob"
var info: Dictionary
var hp := 3.0
var max_hp := 3.0
var player: CharacterBody3D
var horde: Node3D
var avatar: Avatar
var nick := ""
var punch_cd := 0.6
var shoot_cd := 2.0
var ram_cd := 0.0
var flash := 0.0
var stun := 0.0
var sep := Vector3.ZERO
var head_y := 1.44
var top := 2.2
var dead := false
var flying := false
var fly_t := 0.0
var fly_from := Vector3.ZERO
var spin := Vector3.ZERO
var kicked := false
var down_t := 0.0
var bubble := ""
var bubble_t := 0.0
var talk_t := 0.0
var gloated := false
var pad_cd := 0.0
var wind := 0.0
var wind_max := 0.4
var trail: Node3D
var think_t := 0.0
var sees := true
var crumb := -1
var stuck_t := 0.0
var lunge_cd := 0.0
var hero_t := 0.0
var grabbed := false
var fuse := 0.0
var beep_t := 0.0
var blink_cd := 3.0
var aiming := 0.0
var aim_cd := 2.0
var aim_pt := Vector3.ZERO
var beam: MeshInstance3D
var dive_t := 0.0
var dive_dir := Vector3.ZERO
var dive_cd := 2.0
var orbit := 0.0
var prop_blade: Node3D
var stomp_cd := 3.0
var stomping := false
var throw_cd := 4.0
var yank_ms := -99999
var bowl_n := 0


func setup(k: String, p: CharacterBody3D, h: Node3D) -> void:
	kind = k
	info = KINDS[k]
	hp = info.hp * h.hp_scale()
	max_hp = hp
	player = p
	horde = h
	nick = Talk.username()
	talk_t = randf_range(1.0, 9.0)


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 16
	var sc: float = info.scale
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45 * sc
	cap.height = 1.9 * sc
	var cs := CollisionShape3D.new()
	cs.shape = cap
	cs.position.y = cap.height * 0.5
	add_child(cs)
	head_y = 4.0 * Avatar.S * sc
	top = (4.0 + 1.2 * float(info.head)) * Avatar.S * sc
	avatar = Avatar.new()
	avatar.skin_color = info.skin
	avatar.shirt_color = info.shirt
	avatar.pants_color = info.pants
	avatar.eye_color = Color(1.0, 0.15, 0.1)
	avatar.eye_glow = 3.0
	avatar.angry = true
	avatar.style = info.style
	avatar.head_scale = info.head
	avatar.scale = Vector3.ONE * sc
	add_child(avatar)
	horde.fx.blob(self, 1.6 * sc)
	orbit = randf() * TAU
	if kind == "sniper":
		beam = horde.fx.beam(Color(1.0, 0.15, 0.1))
	if kind == "flyer":
		prop_blade = Node3D.new()
		prop_blade.position = Vector3(0, (4.0 + 1.2 * float(info.head) + 0.15) * Avatar.S, 0)
		avatar.add_child(prop_blade)
		for k in 2:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.4, 0.04, 0.16)
			mi.mesh = bm
			mi.rotation.y = k * PI * 0.5
			mi.material_override = preload("res://look.gd").flat()
			prop_blade.add_child(mi)
			preload("res://look.gd").paint(mi, Color(1.0, 0.3, 0.3))
	if kind == "bomber":
		var b := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.32
		sm.height = 0.64
		sm.radial_segments = 8
		sm.rings = 4
		b.mesh = sm
		b.position = Vector3(0, 2.6 * Avatar.S, 0.5 * Avatar.S)
		b.material_override = preload("res://look.gd").flat()
		avatar.add_child(b)
		preload("res://look.gd").paint(b, Color(0.1, 0.1, 0.12))
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.4


func say(text: String, time := 2.2) -> void:
	bubble = text
	bubble_t = time
	horde.talked.emit()


func _physics_process(delta: float) -> void:
	bubble_t -= delta
	pad_cd -= delta
	if global_position.y < -25.0:
		if not dead:
			dead = true
			collision_layer = 0
			horde.on_kill(self, Vector3.ZERO, false, "void")
		if beam:
			beam.queue_free()
		queue_free()
		return
	if flying:
		_fly(delta)
		return
	if dead:
		if beam:
			beam.visible = false
		return
	if grabbed:
		return
	if horde.frozen:
		velocity = Vector3(0.0, velocity.y - GRAVITY * delta, 0.0)
		move_and_slide()
		return
	punch_cd -= delta
	shoot_cd -= delta
	ram_cd -= delta
	stun -= delta
	down_t -= delta
	talk_t -= delta
	if talk_t <= 0.0:
		talk_t = randf_range(7.0, 16.0)
		if horde.can_talk():
			say(Talk.pick("idle"))
	if player.dead and not gloated:
		gloated = true
		if randf() < 0.7:
			say(Talk.pick("gloat"), 3.0)
	lunge_cd -= delta
	think_t -= delta
	if think_t <= 0.0:
		think_t = randf_range(0.18, 0.3)
		_think()
	var to := player.global_position - global_position
	var flat := Vector3(to.x, 0.0, to.z)
	var dist := flat.length()
	var dir := flat / dist if dist > 0.01 else Vector3.ZERO
	if kind == "flyer" and down_t <= 0.0 and stun <= 0.0:
		_flyer(delta, to, dist)
		return
	var goal: Vector3 = player.global_position
	if not sees and crumb >= 0:
		goal = horde.crumb(crumb)
		if Vector2(goal.x - global_position.x, goal.z - global_position.z).length() < 2.5 and absf(goal.y - global_position.y) < 3.0:
			crumb += 1
			if crumb > horde.crumb_last():
				crumb = -1
			else:
				goal = horde.crumb(crumb)
	var gto := goal - global_position
	var gflat := Vector3(gto.x, 0.0, gto.z)
	var gdist := gflat.length()
	var gdir := gflat / gdist if gdist > 0.01 else Vector3.ZERO
	var spd := float(info.speed)
	var want := gdir * spd
	if is_on_wall():
		var n := get_wall_normal()
		n.y = 0.0
		if n.length() > 0.1:
			n = n.normalized()
			var into := want.dot(n)
			if into < 0.0:
				want -= n * into
			if want.length() < spd * 0.35:
				want = n.cross(Vector3.UP) * spd * (1.0 if get_instance_id() % 2 == 0 else -1.0)
		stuck_t += delta
	else:
		stuck_t = maxf(stuck_t - delta * 2.0, 0.0)
	if (kind == "thrower" or kind == "sniper") and sees:
		var near := 16.0 if kind == "thrower" else 34.0
		if dist < near:
			want = -dir * float(info.speed) * 0.7
		elif dist < near * 1.9:
			want = dir.cross(Vector3.UP) * float(info.speed) * 0.6 * (1.0 if get_instance_id() % 2 == 0 else -1.0)
	if player.dead or down_t > 0.0:
		want = Vector3.ZERO
	want += sep
	if is_on_floor() and want.length() > 0.5:
		var ahead := global_position + want.normalized() * (1.4 + float(info.scale)) + Vector3.UP * 0.6
		var eq := PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * 9.0, 1)
		if get_world_3d().direct_space_state.intersect_ray(eq).is_empty():
			want = Vector3.ZERO
			velocity.x *= 0.5
			velocity.z *= 0.5
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	var accel := 30.0 if is_on_floor() or kind == "hopper" else 5.0
	if stun > 0.0:
		accel = 1.5
	hv = hv.move_toward(want, accel * delta)
	velocity.x = hv.x
	velocity.z = hv.z
	if is_on_floor() and stun <= 0.0 and down_t <= 0.0 and not player.dead:
		if kind == "hopper":
			velocity.y = randf_range(8.0, 12.0)
			if sees and dist < 10.0 and lunge_cd <= 0.0:
				lunge_cd = 1.5
				velocity = dir * 18.0 + Vector3.UP * 9.0
		elif gto.y > 1.5 and gto.y < 5.5 and gdist < 8.0:
			velocity.y = clampf(sqrt(2.0 * GRAVITY * (gto.y + 0.8)), 9.0, 14.5)
		elif is_on_wall():
			velocity.y = 13.5 if stuck_t > 0.7 else 10.5
		elif kind == "speedy" and sees and dist > 6.0 and dist < 14.0 and lunge_cd <= 0.0:
			lunge_cd = 2.5
			velocity = dir * 26.0 + Vector3.UP * 7.0
	velocity.y -= GRAVITY * delta
	move_and_slide()
	_pads()
	if flying:
		return
	var face := dir if sees else gdir
	if face != Vector3.ZERO and down_t <= 0.0:
		rotation.y = lerp_angle(rotation.y, atan2(-face.x, -face.z), 1.0 - exp(-10.0 * delta))
	if player.dead or down_t > 0.0:
		return
	if _special(delta, dist, dir):
		return
	var reach := 1.3 * float(info.scale) + 0.5
	if wind > 0.0:
		wind -= delta
		avatar.windup = 1.0
		if wind <= 0.0:
			avatar.windup = 0.0
			avatar.punch = 1.0
			if kind == "thrower":
				horde.orb(global_position + Vector3.UP * 1.5, player, self)
			elif to.length() < reach + 1.1:
				var knock := 22.0 if kind == "big" else 9.0
				player.hurt(info.dmg, dir * knock + Vector3.UP * (10.0 if kind == "big" else 4.0))
				if randf() < 0.45:
					say(Talk.pick("punch"))
		return
	if kind != "thrower" and to.length() < reach + 0.6 and punch_cd <= 0.0 and stun <= 0.0:
		punch_cd = 1.0
		wind_max = 0.55 if kind == "big" else 0.4
		wind = wind_max
	if kind == "thrower" and sees and dist < 50.0 and shoot_cd <= 0.0 and stun <= 0.0:
		shoot_cd = randf_range(1.8, 3.0)
		wind_max = 0.35
		wind = wind_max


func _think() -> void:
	var eye := global_position + Vector3.UP * 1.4 * float(info.scale)
	sees = horde.los(eye, player.global_position + Vector3.UP * 1.2)
	if sees:
		crumb = -1
		return
	var last: int = horde.crumb_last()
	if last < horde.crumb_base:
		crumb = -1
		return
	var lo := maxi(crumb + 1, horde.crumb_base) if crumb >= 0 else maxi(horde.crumb_base, last - 60)
	var checks := 0
	var i := last
	while i >= lo and checks < 10:
		if horde.los(eye, horde.crumb(i) + Vector3.UP * 0.8):
			crumb = i
			return
		checks += 1
		i -= 1 if checks < 4 else 3
	if crumb >= 0 and crumb >= horde.crumb_base:
		return
	var best := INF
	for k in range(horde.crumb_base, last + 1):
		var d := global_position.distance_squared_to(horde.crumb(k))
		if d < best:
			best = d
			crumb = k


func set_hero(t: float) -> void:
	hero_t = t
	avatar.set_hero(1.0)


func _pads() -> void:
	if pad_cd > 0.0:
		return
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var o := c.get_collider()
		if o == null or not o.has_meta("pad") or c.get_normal().y < 0.6:
			continue
		pad_cd = 1.2
		var tp: Vector3 = player.global_position - global_position
		tp.y = 0.0
		var toward := tp.normalized() * clampf(tp.length() * 0.6, 6.0, 16.0) if tp.length() > 0.5 else Vector3(randf_range(-8, 8), 0.0, randf_range(-8, 8))
		var kind_p: String = o.get_meta("pad")
		var power: float = o.get_meta("power")
		var dir: Vector3 = o.get_meta("dir")
		match kind_p:
			"jump":
				fling(toward + Vector3.UP * power + dir * float(o.get_meta("push")))
				say(Talk.pick("bounce"), 1.5)
			"bounce":
				fling(toward + Vector3.UP * 17.0)
				say(Talk.pick("bounce"), 1.5)
			"boost":
				velocity += dir * power * 1.5
			"lava":
				hit(2.0, Vector3(randf_range(-4, 4), 18.0, randf_range(-4, 4)), false, "lava")
		return


func _fly(delta: float) -> void:
	fly_t += delta
	velocity.y -= GRAVITY * delta
	var pre := velocity
	move_and_slide()
	avatar.rotation += spin * delta
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var n := c.get_normal()
		var into := -pre.dot(n)
		var rb := c.get_collider() as RigidBody3D
		if rb:
			rb.apply_central_impulse(pre * 0.6 * minf(rb.mass, 8.0))
			continue
		if (into > 17.0 and n.y < 0.6) or into > 30.0:
			horde.splat(self, n)
			return
	if is_on_floor() and fly_t > 0.12:
		if dead:
			pop(pre)
			return
		if pre.y < -9.0:
			velocity = Vector3(pre.x * 0.55, -pre.y * 0.38, pre.z * 0.55)
			spin *= 0.6
		else:
			_landed()
	elif dead and fly_t > 2.5:
		pop(velocity)


func _landed() -> void:
	flying = false
	floor_snap_length = 0.4
	if kicked:
		horde.home_run(self, Vector2(global_position.x - fly_from.x, global_position.z - fly_from.z).length())
	kicked = false
	var r := avatar.rotation
	avatar.rotation = Vector3(wrapf(r.x, -PI, PI), wrapf(r.y, -PI, PI), wrapf(r.z, -PI, PI))
	velocity = Vector3.ZERO
	down_t = 0.9
	stun = 0.9


func fling(v: Vector3) -> void:
	if not flying:
		fly_from = global_position
		bowl_n = 0
		if not dead and randf() < 0.75:
			say(Talk.pick("fly"), 1.6)
		horde.yelled.emit(1.4 if kind == "hopper" else (0.7 if kind == "big" else 1.0))
	flying = true
	fly_t = 0.0
	wind = 0.0
	avatar.windup = 0.0
	velocity = v
	if trail == null:
		trail = horde.fx.trail(self, Color(0.85, 0.1, 0.1) if dead else Color(1, 1, 1))
	trail.emitting = true
	floor_snap_length = 0.0
	var s := clampf(v.length() * 0.35, 5.0, 22.0)
	spin = Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)).normalized() * s
	horde.add_flyer(self)


func _process(delta: float) -> void:
	if not flying:
		avatar.rotation = avatar.rotation.lerp(Vector3.ZERO, 1.0 - exp(-(4.0 if down_t > 0.0 else 12.0) * delta))
	if hero_t > 0.0:
		hero_t -= delta
		if hero_t <= 0.0:
			avatar.set_hero(0.0)
	flash = move_toward(flash, 0.0, delta * 7.0)
	if wind > 0.0:
		flash = maxf(flash, 0.35 + 0.35 * sin(Time.get_ticks_msec() * 0.05))
	avatar.set_flash(flash)
	if trail and not flying:
		trail.emitting = false
	avatar.animate(delta, {
		"speed": Vector2(velocity.x, velocity.z).length(), "vy": velocity.y, "on_floor": is_on_floor(),
		"sliding": false, "crouched": false, "dashing": false, "slamming": false,
		"flying": flying, "down": down_t > 0.0, "dance": player.dead and not flying,
	})


func hit(dmg: float, push: Vector3, headshot := false, how := "shot") -> bool:
	if dead:
		return false
	hp -= dmg
	flash = 1.0
	var big := push.length() > FLING * (9.0 if info.get("heavy", false) else 1.0)
	kicked = how == "kick" or (kicked and flying)
	if how == "fuse":
		big = false
	if hp <= 0.0:
		dead = true
		collision_layer = 0
		horde.on_kill(self, push, headshot, how)
		if big or flying:
			fling(push + Vector3.UP * 5.0 + (velocity if flying else Vector3.ZERO) * 0.5)
		else:
			pop(push)
		return true
	if big:
		fling(push)
	else:
		velocity += push * (0.15 if info.get("heavy", false) else 1.0)
		stun = maxf(stun, 0.12 if not info.get("heavy", false) else 0.0)
		if kind == "ninja" and is_on_floor() and randf() < 0.4:
			var side := push.cross(Vector3.UP).normalized() * (1.0 if randf() < 0.5 else -1.0)
			velocity = side * 20.0 + Vector3.UP * 6.0
			horde.fx.burst(global_position + Vector3.UP, Color(0.6, 0.6, 0.65), 10, 5.0, 0.3, 0.4)
		if randf() < 0.3 and horde.can_talk():
			say(Talk.pick("hurt"), 1.4)
	return false


func yank(toward: Vector3) -> void:
	if dead:
		return
	var d := toward - global_position
	var t := clampf(d.length() / 30.0, 0.35, 0.9)
	var v := d / t
	v.y += 0.5 * GRAVITY * t
	fling(v)
	yank_ms = Time.get_ticks_msec()
	say(Talk.pick("yank"), 1.4)


func pop(v: Vector3) -> void:
	if not is_inside_tree():
		return
	if kicked:
		horde.home_run(self, Vector2(global_position.x - fly_from.x, global_position.z - fly_from.z).length())
		kicked = false
	var push := v.normalized() * clampf(v.length() * 0.6, 4.0, 26.0) + Vector3.UP * 4.0
	horde.fx.gib(avatar.pieces(), push)
	horde.fx.burst(global_position + Vector3.UP * float(info.scale), Color(0.85, 0.08, 0.08), 22, 11.0, 0.14, 0.7)
	horde.popped.emit()
	if kind == "bomber":
		horde.call_deferred("bomb", global_position + Vector3.UP)
	if kind == "boss":
		horde.fx.explosion(global_position + Vector3.UP * 3.0, 12.0)
		horde.fx.gib(avatar.pieces(), Vector3.UP * 20.0)
	if beam:
		beam.queue_free()
	dead = true
	flying = false
	queue_free()


func _special(delta: float, dist: float, dir: Vector3) -> bool:
	match kind:
		"bomber":
			if fuse > 0.0:
				fuse -= delta
				flash = 1.0 if int(fuse * 12.0) % 2 == 0 else 0.0
				beep_t -= delta
				if beep_t <= 0.0:
					beep_t = 0.12
					horde.beeped.emit()
				if fuse <= 0.0:
					hit(99.0, Vector3.ZERO, false, "fuse")
				return true
			if dist < 4.5 and absf(player.global_position.y - global_position.y) < 3.0:
				fuse = 0.75
				say("bye", 1.0)
			return true
		"ninja":
			blink_cd -= delta
			if sees and dist > 8.0 and dist < 45.0 and blink_cd <= 0.0 and wind <= 0.0:
				blink_cd = randf_range(3.5, 5.5)
				var back: Vector3 = player.cam.global_basis.z
				back.y = 0.0
				var target: Vector3 = player.global_position + back.normalized() * 3.0
				var q := PhysicsRayQueryParameters3D.create(target + Vector3.UP * 6.0, target + Vector3.DOWN * 10.0, 1)
				var r := get_world_3d().direct_space_state.intersect_ray(q)
				if not r.is_empty():
					horde.fx.smoke(global_position + Vector3.UP, 8, 0.6)
					global_position = (r.position as Vector3) + Vector3.UP * 0.1
					velocity = Vector3.ZERO
					horde.fx.smoke(global_position + Vector3.UP, 8, 0.6)
					horde.blinked.emit()
					wind_max = 0.42
					wind = wind_max
					punch_cd = 0.0
					if randf() < 0.5:
						say("nothin personnel kid", 1.5)
		"sniper":
			var eye := global_position + Vector3.UP * 1.5
			var chest: Vector3 = player.global_position + Vector3.UP * 1.0
			aim_cd -= delta
			if not sees:
				aiming = 0.0
				beam.visible = false
				return true
			if aiming <= 0.0 and aim_cd <= 0.0 and dist < 95.0:
				aiming = 1.5
				aim_pt = chest + Vector3(randf_range(-3, 3), 1.0, randf_range(-3, 3))
			if aiming > 0.0:
				aiming -= delta
				aim_pt = aim_pt.lerp(chest, 1.0 - exp(-2.4 * delta))
				var d := (aim_pt - eye).normalized()
				var q := PhysicsRayQueryParameters3D.create(eye, eye + d * 140.0, 1)
				var r := get_world_3d().direct_space_state.intersect_ray(q)
				var end: Vector3 = r.position if not r.is_empty() else eye + d * 140.0
				horde.fx.stretch(beam, eye, end)
				if aiming <= 0.0:
					beam.visible = false
					aim_cd = randf_range(2.2, 3.2)
					horde.fx.tracer(eye, end, true)
					horde.fx.flash(eye, true)
					horde.sniped.emit()
					var ab := end - eye
					var t := clampf((chest - eye).dot(ab) / maxf(ab.length_squared(), 0.01), 0.0, 1.0)
					if (eye + ab * t).distance_to(chest) < 1.0:
						player.hurt(info.dmg, d * 8.0)
			else:
				beam.visible = false
			return true
		"boss":
			stomp_cd -= delta
			throw_cd -= delta
			if stomping and is_on_floor() and velocity.y <= 0.0:
				stomping = false
				horde.boss_stomp(self, global_position)
			if not stomping and stomp_cd <= 0.0 and dist < 18.0 and is_on_floor():
				stomp_cd = randf_range(3.5, 5.0)
				stomping = true
				velocity.y = 17.0
				say("STOMP", 1.0)
			if throw_cd <= 0.0 and sees and dist > 14.0:
				throw_cd = randf_range(3.5, 5.0)
				avatar.punch = 1.0
				horde.boss_throw(self)
	return false


func _flyer(delta: float, to: Vector3, dist: float) -> void:
	prop_blade.rotation.y += delta * 30.0
	dive_cd -= delta
	if dive_t > 0.0:
		dive_t -= delta
		velocity = dive_dir * 30.0
		move_and_slide()
		if (player.global_position + Vector3.UP).distance_to(global_position + Vector3.UP * 0.8) < 1.8 and not player.dead:
			player.hurt(info.dmg, dive_dir * 10.0 + Vector3.UP * 5.0)
			dive_t = 0.0
			velocity = -dive_dir * 8.0 + Vector3.UP * 10.0
			if randf() < 0.5:
				say(Talk.pick("punch"))
		elif get_slide_collision_count() > 0:
			dive_t = 0.0
			stun = 1.4
			down_t = 1.2
			horde.fx.dust(global_position, 2.0)
		return
	if wind > 0.0:
		wind -= delta
		avatar.windup = 1.0
		velocity = velocity.lerp(Vector3.ZERO, 1.0 - exp(-6.0 * delta))
		move_and_slide()
		if wind <= 0.0:
			avatar.windup = 0.0
			dive_dir = (player.global_position + Vector3.UP - global_position).normalized()
			dive_t = 1.1
		return
	orbit += delta * 0.9
	var target: Vector3 = player.global_position + Vector3(cos(orbit), 0.0, sin(orbit)) * 11.0 + Vector3.UP * 8.0
	var want := (target - global_position).limit_length(1.0) * float(info.speed)
	velocity = velocity.lerp(want, 1.0 - exp(-2.5 * delta))
	move_and_slide()
	var face := Vector3(to.x, 0.0, to.z).normalized()
	if face != Vector3.ZERO:
		rotation.y = lerp_angle(rotation.y, atan2(-face.x, -face.z), 1.0 - exp(-8.0 * delta))
	if sees and dive_cd <= 0.0 and dist < 30.0 and not player.dead:
		dive_cd = randf_range(2.5, 4.0)
		wind_max = 0.5
		wind = wind_max
