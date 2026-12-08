extends Node

const RATE := 22050
const BPM := 174.0
const BARS := 8
const ROOTS := [55.0, 43.65, 65.41, 49.0]
const CHORDS := [[0, 3, 7, 12], [0, 4, 7, 12], [0, 4, 7, 11], [0, 4, 7, 10]]
const KICK := [1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0]
const SNARE := [0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0]
const GHOST := [0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0, 0, 0, 1]
const BASS := [0, -1, 12, 0, -1, 0, 7, -1, 0, -1, 12, -1, 10, -1, 7, -1]

var horde: Node3D
var player: CharacterBody3D
var calm: AudioStreamPlayer
var fight: AudioStreamPlayer
var volume := 0.6
var heat := 0.0
var rng := RandomNumberGenerator.new()
var cache := {}
var task := -1
var done_a: PackedByteArray
var done_b: PackedByteArray


func _ready() -> void:
	rng.seed = 174
	task = WorkerThreadPool.add_task(_build)


func _exit_tree() -> void:
	if task >= 0:
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1


func _cached(kind: String, f: float, len_s: float) -> PackedFloat32Array:
	var key := "%s%.2f" % [kind, f]
	if not cache.has(key):
		match kind:
			"bass":
				cache[key] = _bass(f, len_s)
			"pluck":
				cache[key] = _pluck(f, len_s)
			"sub":
				cache[key] = _bass(f, len_s)
			_:
				cache[key] = _pad(f, len_s)
	return cache[key]


func _build() -> void:
	var step := 60.0 / BPM / 4.0
	var n := int(BARS * 16 * step * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	var b := PackedFloat32Array()
	b.resize(n)
	var kick := _kick()
	var snare := _snare()
	var hat := _hat(0.04)
	var open_hat := _hat(0.16)
	for bar in BARS:
		var chord: int = (bar / 2) % 4
		var root: float = ROOTS[chord]
		var fill := bar == BARS - 1
		for s in 16:
			var at := int(((bar * 16) + s) * step * RATE)
			if KICK[s] == 1 or (fill and s >= 12 and s % 2 == 0) or (bar % 2 == 1 and s == 13):
				_put(b, kick, at, 0.95)
			if SNARE[s] == 1 or (fill and s >= 8 and s % 2 == 1):
				_put(b, snare, at, 0.7)
			if GHOST[s] == 1:
				_put(b, snare, at, 0.18)
			_put(b, hat if s % 4 != 2 else open_hat, at, 0.22 if s % 2 == 0 else 0.12)
			if s % 4 == 2:
				_put(a, hat, at, 0.08)
			var bn: int = BASS[s]
			if bn >= 0:
				_put(b, _cached("bass", root * pow(2.0, bn / 12.0), step * 1.8), at, 0.5)
			var tones: Array = CHORDS[chord]
			var note: int = tones[(s + bar) % tones.size()] + (12 if s % 8 >= 4 else 0)
			_put(b, _cached("pluck", root * 4.0 * pow(2.0, note / 12.0), step * 1.2), at, 0.13)
			if s % 8 == 0:
				for t: int in tones.slice(0, 3):
					_put(a, _cached("pad", root * 4.0 * pow(2.0, t / 12.0), step * 8.2), at, 0.07)
			if s % 4 == 0:
				_put(a, _cached("sub", root, step * 3.5), at, 0.25)
	for i in n:
		b[i] += a[i]
	done_a = _encode(a)
	done_b = _encode(b)


func _process(delta: float) -> void:
	if calm == null:
		if task < 0 or not WorkerThreadPool.is_task_completed(task):
			return
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1
		calm = _player(done_a)
		fight = _player(done_b)
		calm.volume_db = -60.0
		fight.volume_db = -60.0
		calm.play()
		fight.play()
	var want := 0.0
	if horde and horde.enabled and horde.fighting and not player.dead:
		want = 1.0
	heat = move_toward(heat, want, delta * (1.5 if want > heat else 0.4))
	var v := maxf(volume, 0.0001) * (0.35 if player.dead else 1.0)
	calm.volume_db = linear_to_db(v * (1.0 - heat * 0.85) * 0.9 + 0.0001)
	fight.volume_db = linear_to_db(v * heat + 0.0001)


func _encode(s: PackedFloat32Array) -> PackedByteArray:
	var peak := 0.0001
	for v in s:
		peak = maxf(peak, absf(v))
	var k := 0.85 / peak
	var data := PackedByteArray()
	data.resize(s.size() * 2)
	for i in s.size():
		data.encode_s16(i * 2, int(clampf(s[i] * k, -1.0, 1.0) * 32767.0))
	return data


func _player(data: PackedByteArray) -> AudioStreamPlayer:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = data.size() / 2
	var p := AudioStreamPlayer.new()
	p.stream = w
	add_child(p)
	return p


func _put(out: PackedFloat32Array, s: PackedFloat32Array, at: int, gain: float) -> void:
	var n := out.size()
	for i in s.size():
		out[(at + i) % n] += s[i] * gain


func _kick() -> PackedFloat32Array:
	var n := int(0.32 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += TAU * (45.0 + 140.0 * exp(-t * 28.0)) / RATE
		out[i] = tanh(sin(ph) * 1.6) * exp(-t * 9.0)
	return out


func _snare() -> PackedFloat32Array:
	var n := int(0.22 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		var nz := rng.randf_range(-1.0, 1.0)
		y += 0.6 * (nz - y)
		out[i] = (nz - y) * 0.8 * exp(-t * 16.0) + sin(TAU * 190.0 * t) * 0.6 * exp(-t * 30.0)
	return out


func _hat(len_s: float) -> PackedFloat32Array:
	var n := int(len_s * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		var nz := rng.randf_range(-1.0, 1.0)
		y += 0.8 * (nz - y)
		out[i] = (nz - y) * exp(-t * 3.0 / len_s)
	return out


func _bass(f: float, len_s: float) -> PackedFloat32Array:
	var n := int(len_s * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	var y := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += f / RATE
		var saw := 2.0 * fmod(ph, 1.0) - 1.0
		y += (0.08 + 0.25 * exp(-t * 18.0)) * (saw - y)
		out[i] = tanh(y * 2.2) * minf(t / 0.003, 1.0) * clampf((len_s - t) / 0.02, 0.0, 1.0)
	return out


func _pluck(f: float, len_s: float) -> PackedFloat32Array:
	var n := int(len_s * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += f / RATE
		var sq := 1.0 if fmod(ph, 1.0) < 0.5 else -1.0
		out[i] = sq * exp(-t * 14.0) * minf(t / 0.002, 1.0)
	return out


func _pad(f: float, len_s: float) -> PackedFloat32Array:
	var n := int(len_s * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var p1 := 0.0
	var p2 := 0.0
	for i in n:
		var t := float(i) / RATE
		p1 += f / RATE
		p2 += f * 1.006 / RATE
		var env := minf(t / 0.3, 1.0) * clampf((len_s - t) / 0.4, 0.0, 1.0)
		out[i] = (sin(TAU * p1) + sin(TAU * p2) + 0.3 * sin(TAU * p1 * 2.0)) * env
	return out
