extends Node

const RATE := 22050

var player: CharacterBody3D
var gun: Node3D
var horde: Node3D
var coins: Node3D
var sounds := {}
var wind: AudioStreamPlayer
var scrape: AudioStreamPlayer
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = 67
	sounds.jump = _make(_chirp(0.14, 260.0, 620.0, 18.0, 0.5), -8.0)
	sounds.air = _make(_chirp(0.16, 420.0, 980.0, 16.0, 0.45), -9.0)
	sounds.wall = _make(_mix(_chirp(0.15, 320.0, 760.0, 16.0, 0.4), _noise(0.15, 0.25, 30.0, 0.35)), -8.0)
	sounds.land = _make(_mix(_chirp(0.2, 110.0, 50.0, 22.0, 0.7), _noise(0.18, 0.12, 25.0, 0.5)), -6.0)
	sounds.dash = _make(_sweep(0.3), -7.0)
	sounds.slam = _make(_mix(_chirp(0.45, 90.0, 30.0, 8.0, 0.9), _noise(0.4, 0.08, 9.0, 0.6)), -3.0)
	sounds.trick = _make(_mix(_chirp(0.22, 880.0, 880.0, 12.0, 0.25), _chirp(0.22, 1320.0, 1320.0, 12.0, 0.18)), -14.0)
	sounds.shot = _make(_mix(_noise(0.12, 0.5, 30.0, 0.6), _chirp(0.1, 180.0, 60.0, 30.0, 0.7)), -10.0)
	sounds.shotgun = _make(_mix(_noise(0.45, 0.35, 9.0, 0.8), _chirp(0.35, 120.0, 35.0, 10.0, 0.9)), -3.0)
	sounds.hit = _make(_chirp(0.05, 1500.0, 1100.0, 60.0, 0.4), -12.0)
	sounds.kill = _make(_mix(_noise(0.3, 0.2, 12.0, 0.7), _chirp(0.3, 220.0, 50.0, 12.0, 0.8)), -4.0)
	sounds.hurt = _make(_mix(_chirp(0.25, 160.0, 70.0, 12.0, 0.8), _noise(0.2, 0.3, 20.0, 0.4)), -4.0)
	sounds.horn = _make(_mix(_mix(_noise(0.5, 0.5, 7.0, 0.6), _chirp(0.18, 180.0, 60.0, 18.0, 0.9)), _bell(0.5, 880.0)), -6.0)
	sounds.die = _make(_mix(_noise(0.4, 0.4, 10.0, 0.9), _chirp(0.3, 140.0, 45.0, 12.0, 1.0)), -3.0)
	sounds.yell = _make(_mix(_mix(_chirp(0.09, 950.0, 700.0, 35.0, 0.8), _noise(0.02, 0.9, 120.0, 0.5)), _sweep(0.35)), -8.0)
	sounds.ring = _make(_mix(_chirp(0.25, 700.0, 1400.0, 9.0, 0.4), _bell(0.4, 1760.0)), -8.0)
	sounds.boing = _make(_boing(0.45), -5.0)
	sounds.kick = _make(_mix(_noise(0.14, 0.5, 30.0, 0.7), _chirp(0.14, 170.0, 55.0, 25.0, 0.9)), -2.0)
	sounds.whoosh = _make(_sweep(0.18), -12.0)
	sounds.boom = _make(_mix(_noise(1.1, 0.12, 4.0, 0.9), _chirp(0.8, 70.0, 22.0, 4.0, 0.9)), 0.0)
	sounds.hook = _make(_mix(_chirp(0.12, 900.0, 2200.0, 20.0, 0.4), _noise(0.1, 0.6, 35.0, 0.3)), -10.0)
	sounds.splat = _make(_mix(_noise(0.3, 0.55, 13.0, 0.8), _chirp(0.25, 320.0, 70.0, 14.0, 0.6)), -5.0)
	sounds.blip = _make(_chirp(0.06, 1250.0, 1250.0, 40.0, 0.3), -20.0)
	sounds.yell.max_polyphony = 3
	sounds.parry = _make(_mix(_bell(1.1, 1500.0), _noise(0.25, 0.7, 14.0, 0.5)), 1.0)
	sounds.thunder = _make(_mix(_noise(1.4, 0.07, 2.5, 0.9), _noise(0.15, 0.9, 25.0, 0.6)), -12.0)
	sounds.crunch = _make(_mix(_noise(0.18, 0.85, 22.0, 0.8), _chirp(0.2, 95.0, 40.0, 14.0, 0.9)), -3.0)
	sounds.ding = _make(_bell(0.4, 2400.0), -9.0)
	sounds.rank = _make(_arp(), -7.0)
	sounds.thunder.max_polyphony = 2
	sounds.coin = _make(_mix(_square(0.07, 988.0, 0.0), _square(0.22, 1319.0, 0.07)), -16.0)
	sounds.toss = _make(_mix(_bell(0.25, 3200.0), _chirp(0.08, 600.0, 1400.0, 20.0, 0.3)), -12.0)
	sounds.rico = _make(_mix(_bell(0.6, 2100.0), _noise(0.12, 0.9, 30.0, 0.7)), -2.0)
	sounds.coin.max_polyphony = 6
	sounds.beep = _make(_chirp(0.06, 1800.0, 1800.0, 35.0, 0.45), -10.0)
	sounds.blink = _make(_mix(_sweep(0.14), _chirp(0.12, 920.0, 320.0, 20.0, 0.4)), -8.0)
	sounds.snipe = _make(_mix(_noise(0.28, 0.85, 16.0, 0.9), _chirp(0.18, 2200.0, 180.0, 20.0, 0.7)), -2.0)
	sounds.ach = _make(_ach_chime(), -5.0)
	sounds.grav = _make(_mix(_chirp(0.18, 220.0, 480.0, 14.0, 0.55), _noise(0.14, 0.25, 18.0, 0.35)), -6.0)
	_buses()
	wind = _make(_loop(2.0, 0.035), -60.0, true)
	scrape = _make(_loop(1.0, 0.2), -60.0, true)
	player.jumped.connect(_on_jump)
	player.landed.connect(func(impact: float) -> void:
		if impact > 4.0:
			play("land", clampf(linear_to_db(impact / 30.0), -18.0, 4.0)))
	player.dashed.connect(play.bind("dash"))
	player.slammed.connect(play.bind("dash", 0.0, 0.6))
	player.slam_landed.connect(func(_p: float) -> void: play("slam"))
	player.wallrun_started.connect(play.bind("wall", -6.0, 0.8))
	gun.shot.connect(func(alt: bool) -> void: play("shotgun" if alt else "shot"))
	gun.hit.connect(func(kill: bool, h: bool) -> void:
		if h:
			play("ding")
		if not kill:
			play("hit"))
	horde.killed.connect(func(_t: String, _p: int) -> void:
		play("kill")
		play("crunch"))
	gun.parried.connect(func(_w: String) -> void:
		play("parry")
		play("boom", -4.0, 0.55))
	horde.spawned.connect(play.bind("thunder"))
	horde.rank_up.connect(func(n: int) -> void: play("rank", 0.0, 0.8 + n * 0.1))
	coins.picked.connect(func(_n: int) -> void: play("coin"))
	coins.tossed.connect(play.bind("toss"))
	coins.ricochet.connect(func(c: int, _p: Vector3) -> void: play("rico", 0.0, 1.0 + c * 0.15))
	coins.empty.connect(play.bind("hit", 0.0, 0.5))
	horde.wave_started.connect(func(_n: int) -> void: play("horn"))
	player.hurt_taken.connect(func(_a: float) -> void: play("hurt"))
	player.died.connect(play.bind("die"))
	player.trick.connect(func(_t: String, _g: float) -> void: play("trick"))
	player.padded.connect(func(kind: String) -> void:
		if kind == "boost":
			play("dash", -2.0, 1.3)
		else:
			play("boing", 0.0, 1.25 if kind == "jump" else 0.9))
	gun.kicked.connect(func(c: bool) -> void: play("kick" if c else "whoosh"))
	gun.hook_fired.connect(play.bind("hook"))
	horde.boomed.connect(play.bind("boom"))
	horde.yelled.connect(func(pitch: float) -> void: play("yell", 0.0, pitch * rng.randf_range(0.85, 1.2)))
	horde.popped.connect(play.bind("splat"))
	horde.talked.connect(play.bind("blip"))
	horde.style.connect(func(_t: String, _p: int) -> void: play("trick", 2.0, 1.2))
	horde.beeped.connect(play.bind("beep"))
	horde.blinked.connect(play.bind("blink"))
	horde.sniped.connect(play.bind("snipe"))
	horde.boss_joined.connect(play.bind("horn", 4.0, 0.55))
	gun.grav_used.connect(func(punt: bool) -> void: play("shotgun" if punt else "grav", -3.0 if punt else 0.0, 1.3 if punt else 1.0))


func _on_jump(kind: String) -> void:
	if kind == "air":
		play("air")
	elif kind == "wall" or kind == "wallrun":
		play("wall")
	else:
		play("jump")


func play(id: String, db := 0.0, pitch := 1.0) -> void:
	var p: AudioStreamPlayer = sounds[id]
	p.volume_db = p.get_meta("db") + db
	p.pitch_scale = pitch * rng.randf_range(0.93, 1.07)
	p.play()


func _process(delta: float) -> void:
	var spd := player.velocity.length()
	var t := clampf((spd - 8.0) / 60.0, 0.0, 1.0)
	var k := 1.0 - exp(-8.0 * delta)
	wind.volume_db = lerpf(wind.volume_db, lerpf(-42.0, -6.0, t), k)
	wind.pitch_scale = 0.7 + t * 0.9
	var hz: float = player.horizontal_speed()
	var on: bool = (player.sliding and player.is_on_floor()) or player.wallrunning
	scrape.volume_db = lerpf(scrape.volume_db, -12.0 if on else -60.0, 1.0 - exp(-20.0 * delta))
	scrape.pitch_scale = 0.6 + clampf(hz / 50.0, 0.0, 1.2)


func _make(samples: PackedFloat32Array, db: float, loop := false) -> AudioStreamPlayer:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = samples.size()
	var p := AudioStreamPlayer.new()
	p.stream = w
	p.volume_db = db
	p.set_meta("db", db)
	p.max_polyphony = 4
	add_child(p)
	if loop:
		p.play()
	return p


func _chirp(length: float, f0: float, f1: float, decay: float, amp: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += TAU * lerpf(f0, f1, t / length) / RATE
		out[i] = sin(ph) * exp(-t * decay) * amp * minf(t / 0.003, 1.0)
	return out


func _noise(length: float, cutoff: float, decay: float, amp: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		y += cutoff * (rng.randf_range(-1.0, 1.0) - y)
		out[i] = y * exp(-t * decay) * minf(t / 0.003, 1.0)
	return _normalize(out, amp)


func _buses() -> void:
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -0.5
	limiter.pre_gain_db = 3.0
	AudioServer.add_bus_effect(0, limiter)
	var i := AudioServer.bus_count
	AudioServer.add_bus(i)
	AudioServer.set_bus_name(i, "verb")
	AudioServer.set_bus_send(i, "Master")
	var verb := AudioEffectReverb.new()
	verb.room_size = 0.75
	verb.damping = 0.4
	verb.wet = 0.28
	verb.dry = 1.0
	AudioServer.add_bus_effect(i, verb)
	for id: String in ["boom", "parry", "slam", "shotgun", "kill", "thunder", "horn", "die", "kick", "rank", "snipe", "ach"]:
		(sounds[id] as AudioStreamPlayer).bus = "verb"


func _square(length: float, f: float, delay: float) -> PackedFloat32Array:
	var n := int((length + delay) * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var d := int(delay * RATE)
	for i in range(d, n):
		var t := float(i - d) / RATE
		out[i] = (0.5 if fmod(t * f, 1.0) < 0.5 else -0.5) * exp(-t * 9.0)
	return out


func _bell(length: float, f: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var parts := [[1.0, 1.0, 5.0], [2.76, 0.6, 7.0], [5.4, 0.4, 10.0], [8.93, 0.25, 14.0]]
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for pt: Array in parts:
			v += sin(TAU * f * float(pt[0]) * t) * float(pt[1]) * exp(-t * float(pt[2]))
		out[i] = v * minf(t / 0.002, 1.0)
	return _normalize(out, 0.7)


func _arp() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k: float in [0.0, 4.0, 7.0, 12.0]:
		out.append_array(_chirp(0.07, 660.0 * pow(2.0, k / 12.0), 660.0 * pow(2.0, k / 12.0), 18.0, 0.5))
	return out


func _ach_chime() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k: float in [0.0, 4.0, 7.0, 12.0, 16.0]:
		out.append_array(_bell(0.09, 523.25 * pow(2.0, k / 12.0)))
	return _normalize(out, 0.65)


func _scream(length: float, f0: float, f1: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := lerpf(f0, f1, t / length)
		ph += f / RATE
		var saw := 2.0 * fmod(ph, 1.0) - 1.0
		y += 0.35 * (saw - y)
		var env := minf(t / 0.04, 1.0) * clampf((length - t) / 0.25, 0.0, 1.0)
		out[i] = y * env
	return _normalize(out, 0.6)


func _boing(length: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := 160.0 + 380.0 * (t / length) + 70.0 * sin(TAU * 28.0 * t) * exp(-t * 4.0)
		ph += TAU * f / RATE
		out[i] = sin(ph) * exp(-t * 6.0) * minf(t / 0.004, 1.0)
	return _normalize(out, 0.7)


func _sweep(length: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / n
		var env := sin(PI * t)
		y += (0.04 + 0.35 * env) * (rng.randf_range(-1.0, 1.0) - y)
		out[i] = y * env
	return _normalize(out, 0.6)


func _loop(length: float, cutoff: float) -> PackedFloat32Array:
	var n := int(length * RATE)
	var raw := PackedFloat32Array()
	raw.resize(n * 2)
	var y := 0.0
	for i in n * 2:
		y += cutoff * (rng.randf_range(-1.0, 1.0) - y)
		raw[i] = y
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var f := float(i) / n
		out[i] = raw[i] * f + raw[i + n] * (1.0 - f)
	return _normalize(out, 0.7)


func _mix(a: PackedFloat32Array, b: PackedFloat32Array) -> PackedFloat32Array:
	var out := a.duplicate() if a.size() >= b.size() else b.duplicate()
	var other := b if a.size() >= b.size() else a
	for i in other.size():
		out[i] += other[i]
	return out


func _normalize(s: PackedFloat32Array, amp: float) -> PackedFloat32Array:
	var peak := 0.0001
	for v in s:
		peak = maxf(peak, absf(v))
	var k := amp / peak
	for i in s.size():
		s[i] *= k
	return s
