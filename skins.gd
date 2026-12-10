extends Node

const Look := preload("res://look.gd")
const Avatar := preload("res://avatar.gd")

signal changed(skin: Dictionary)
signal unlocked_skin(skin: Dictionary)

const PATH := "user://skins.cfg"
const COST := 20
const LIST := [
	{"id": "classic", "name": "classic", "desc": "the original blocky blaster",
		"body": Color(0.16, 0.16, 0.19), "barrel": Color(0.45, 0.46, 0.5), "accent": Color(1.0, 0.45, 0.15),
		"tracer": Color(1.0, 0.85, 0.35), "alt_tracer": Color(1.0, 0.55, 0.25), "spark": Color(1.0, 0.9, 0.6),
		"width": 0.045, "alt_width": 0.07, "pitch": 1.0, "shape": "classic"},
	{"id": "mint", "name": "margy mint", "desc": "mint plasma bolts and clean finish",
		"body": Color(0.08, 0.23, 0.17), "barrel": Color(0.55, 0.82, 0.69), "accent": Color(0.55, 0.95, 0.76),
		"tracer": Color(0.55, 0.95, 0.76), "alt_tracer": Color(0.28, 1.0, 0.65), "spark": Color(0.55, 0.95, 0.76),
		"width": 0.06, "alt_width": 0.095, "pitch": 1.18, "shape": "plasma"},
	{"id": "gold", "name": "golden blox", "desc": "24k gold blaster with shining rounds",
		"body": Color(0.95, 0.74, 0.16), "barrel": Color(1.0, 0.9, 0.42), "accent": Color(1.0, 0.98, 0.85),
		"tracer": Color(1.0, 0.88, 0.25), "alt_tracer": Color(1.0, 0.96, 0.58), "spark": Color(1.0, 0.85, 0.2),
		"width": 0.055, "alt_width": 0.085, "pitch": 1.28, "shape": "gold"},
	{"id": "cyber", "name": "hyper rail", "desc": "twin-rail cyan laser beam",
		"body": Color(0.9, 0.93, 0.97), "barrel": Color(0.18, 0.23, 0.3), "accent": Color(0.22, 0.95, 1.0),
		"tracer": Color(0.22, 0.95, 1.0), "alt_tracer": Color(0.65, 1.0, 1.0), "spark": Color(0.35, 0.95, 1.0),
		"width": 0.058, "alt_width": 0.1, "pitch": 1.38, "shape": "rail"},
	{"id": "void", "name": "void cannon", "desc": "heavy dark-matter energy bolts",
		"body": Color(0.09, 0.06, 0.15), "barrel": Color(0.26, 0.14, 0.4), "accent": Color(0.88, 0.28, 1.0),
		"tracer": Color(0.88, 0.28, 1.0), "alt_tracer": Color(1.0, 0.35, 0.85), "spark": Color(0.85, 0.3, 1.0),
		"width": 0.075, "alt_width": 0.12, "pitch": 0.74, "shape": "cannon"},
	{"id": "foam", "name": "foam dart", "desc": "fires real spinning orange foam darts",
		"body": Color(0.14, 0.44, 0.95), "barrel": Color(1.0, 0.48, 0.1), "accent": Color(1.0, 0.88, 0.18),
		"tracer": Color(1.0, 0.45, 0.08), "alt_tracer": Color(0.2, 0.68, 1.0), "spark": Color(1.0, 0.62, 0.15),
		"width": 0.085, "alt_width": 0.11, "pitch": 0.88, "shape": "foam", "dart": true},
	{"id": "zapper", "name": "8-bit zapper", "desc": "retro lightgun with red pixel lasers",
		"body": Color(0.76, 0.76, 0.79), "barrel": Color(0.88, 0.2, 0.18), "accent": Color(1.0, 0.22, 0.2),
		"tracer": Color(1.0, 0.18, 0.18), "alt_tracer": Color(1.0, 0.52, 0.2), "spark": Color(1.0, 0.25, 0.2),
		"width": 0.065, "alt_width": 0.1, "pitch": 1.48, "shape": "zapper"},
	{"id": "rainbow", "name": "UNTITLED!!", "desc": "chaotic rgb momentum beam",
		"body": Color(0.12, 0.12, 0.16), "barrel": Color(0.95, 0.95, 1.0), "accent": Color(1.0, 0.4, 0.9),
		"tracer": Color(1.0, 0.4, 0.9), "alt_tracer": Color(0.4, 1.0, 0.9), "spark": Color(1.0, 0.9, 0.4),
		"width": 0.07, "alt_width": 0.11, "pitch": 1.1, "shape": "rail", "rainbow": true},
]

var owned := {"classic": true}
var equipped := "classic"


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for id: String in cfg.get_section_keys("owned") if cfg.has_section("owned") else []:
			owned[id] = true
		equipped = String(cfg.get_value("state", "equipped", "classic"))
		if not owned.has(equipped):
			equipped = "classic"


func current() -> Dictionary:
	for s: Dictionary in LIST:
		if s.id == equipped:
			return s
	return LIST[0]


func has(id: String) -> bool:
	return owned.has(id)


func owned_count() -> int:
	return owned.size()


func all_owned() -> bool:
	return owned.size() >= LIST.size()


func equip(id: String) -> void:
	if not owned.has(id):
		return
	equipped = id
	_save()
	changed.emit(current())


func roll(coins: Node3D) -> Dictionary:
	var pool: Array[Dictionary] = []
	for s: Dictionary in LIST:
		if not owned.has(s.id):
			pool.append(s)
	if pool.is_empty() or coins.bank < COST:
		return {}
	coins.bank -= COST
	var pick: Dictionary = pool[randi() % pool.size()]
	owned[pick.id] = true
	equipped = pick.id
	_save()
	unlocked_skin.emit(pick)
	changed.emit(pick)
	return pick


func _save() -> void:
	var cfg := ConfigFile.new()
	for id: String in owned:
		cfg.set_value("owned", id, true)
	cfg.set_value("state", "equipped", equipped)
	cfg.save(PATH)


static func _box(parent: Node3D, pos: Vector3, size: Vector3, c: Color, layer: int, rot := Vector3.ZERO, glow := 0.0) -> MeshInstance3D:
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
	Look.param(mi, "hero", 1.0)
	return mi


static func build_model(skin: Dictionary, layer: int, with_hand := false) -> Node3D:
	var root := Node3D.new()
	var body: Color = skin.body
	var barrel: Color = skin.barrel
	var acc: Color = skin.accent
	var shape: String = skin.get("shape", "classic")
	var acc_parts: Array[MeshInstance3D] = []
	_box(root, Vector3(0, -0.12, 0.1), Vector3(0.07, 0.17, 0.08), body, layer, Vector3(0.3, 0, 0))
	match shape:
		"plasma":
			_box(root, Vector3(0, 0, -0.02), Vector3(0.11, 0.13, 0.4), body, layer)
			_box(root, Vector3(0, 0.02, -0.34), Vector3(0.075, 0.075, 0.28), barrel, layer)
			acc_parts.append(_box(root, Vector3(-0.062, 0.01, -0.14), Vector3(0.022, 0.045, 0.28), acc, layer, Vector3.ZERO, 1.5))
			acc_parts.append(_box(root, Vector3(0.062, 0.01, -0.14), Vector3(0.022, 0.045, 0.28), acc, layer, Vector3.ZERO, 1.5))
			acc_parts.append(_box(root, Vector3(0, 0.075, -0.08), Vector3(0.05, 0.025, 0.22), acc, layer, Vector3.ZERO, 1.2))
		"rail":
			_box(root, Vector3(0, 0, 0.02), Vector3(0.1, 0.12, 0.34), body, layer)
			_box(root, Vector3(-0.045, 0.02, -0.32), Vector3(0.025, 0.045, 0.34), barrel, layer)
			_box(root, Vector3(0.045, 0.02, -0.32), Vector3(0.025, 0.045, 0.34), barrel, layer)
			acc_parts.append(_box(root, Vector3(0, 0.02, -0.3), Vector3(0.032, 0.026, 0.34), acc, layer, Vector3.ZERO, 2.0))
			acc_parts.append(_box(root, Vector3(0, 0.072, 0.0), Vector3(0.09, 0.02, 0.24), acc, layer, Vector3.ZERO, 1.2))
		"cannon":
			_box(root, Vector3(0, 0.01, -0.02), Vector3(0.14, 0.16, 0.42), body, layer)
			_box(root, Vector3(0, 0.025, -0.33), Vector3(0.11, 0.11, 0.24), barrel, layer)
			acc_parts.append(_box(root, Vector3(0, 0.025, -0.45), Vector3(0.12, 0.12, 0.04), acc, layer, Vector3.ZERO, 2.2))
			acc_parts.append(_box(root, Vector3(0, 0.095, -0.05), Vector3(0.08, 0.03, 0.32), acc, layer, Vector3.ZERO, 1.6))
		"foam":
			_box(root, Vector3(0, 0.01, -0.02), Vector3(0.11, 0.14, 0.38), body, layer)
			_box(root, Vector3(0, -0.06, -0.14), Vector3(0.12, 0.12, 0.13), acc, layer)
			_box(root, Vector3(0, 0.03, -0.32), Vector3(0.08, 0.08, 0.24), barrel, layer)
			acc_parts.append(_box(root, Vector3(0, 0.03, -0.45), Vector3(0.095, 0.095, 0.05), barrel, layer, Vector3.ZERO, 0.5))
			_box(root, Vector3(0, 0.085, 0.02), Vector3(0.05, 0.035, 0.22), acc, layer)
		"zapper":
			_box(root, Vector3(0, 0.01, 0.02), Vector3(0.08, 0.11, 0.32), body, layer)
			_box(root, Vector3(0, 0.03, -0.34), Vector3(0.055, 0.065, 0.38), barrel, layer)
			acc_parts.append(_box(root, Vector3(0, 0.072, -0.49), Vector3(0.025, 0.03, 0.04), acc, layer, Vector3.ZERO, 1.2))
			acc_parts.append(_box(root, Vector3(0, 0.07, -0.08), Vector3(0.085, 0.018, 0.2), acc, layer, Vector3.ZERO, 0.8))
		"gold":
			_box(root, Vector3(0, 0, 0), Vector3(0.095, 0.135, 0.38), body, layer)
			_box(root, Vector3(0, 0.025, -0.31), Vector3(0.06, 0.06, 0.27), barrel, layer)
			_box(root, Vector3(0, 0.025, -0.46), Vector3(0.085, 0.085, 0.045), body, layer)
			acc_parts.append(_box(root, Vector3(0, 0.078, -0.02), Vector3(0.1, 0.024, 0.28), acc, layer, Vector3.ZERO, 1.4))
			acc_parts.append(_box(root, Vector3(0, -0.09, -0.1), Vector3(0.065, 0.12, 0.1), acc, layer, Vector3.ZERO, 0.7))
		_:
			_box(root, Vector3(0, 0, 0), Vector3(0.09, 0.13, 0.38), body, layer)
			_box(root, Vector3(0, 0.025, -0.31), Vector3(0.055, 0.055, 0.26), barrel, layer)
			_box(root, Vector3(0, 0.025, -0.45), Vector3(0.075, 0.075, 0.04), body, layer)
			_box(root, Vector3(0, -0.09, -0.1), Vector3(0.06, 0.12, 0.1), acc, layer)
			acc_parts.append(_box(root, Vector3(0, 0.072, 0.0), Vector3(0.095, 0.02, 0.26), acc, layer, Vector3.ZERO, 0.6))
	if with_hand:
		var hm := MeshInstance3D.new()
		hm.mesh = Avatar.rounded_box(Vector3(0.115, 0.115, 0.28), 0.025)
		hm.material_override = Look.flat()
		hm.position = Vector3(0.0, -0.11, 0.18)
		hm.layers = layer
		hm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(hm)
		Look.paint(hm, Color(0.035, 0.032, 0.035))
		Look.param(hm, "hero", 1.0)
	var mz := Node3D.new()
	mz.name = "muzzle"
	mz.position = Vector3(0, 0.025, -0.52 if shape == "zapper" else -0.48)
	root.add_child(mz)
	root.set_meta("acc", acc_parts)
	return root
