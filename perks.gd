extends Node

signal bought(id: String)

const UI := preload("res://ui.gd")
const Icons := preload("res://icons.gd")
const STAT := Color(0.5, 0.9, 1.0)
const AMMO := Color(1.0, 0.6, 0.3)
const ITEM := Color(0.75, 0.55, 1.0)
const POOL := [
	{"id": "sprinter", "name": "sprinter", "desc": "+15% run speed", "cost": 1, "kind": "stat", "max": 3},
	{"id": "dasher", "name": "extra dash", "desc": "+1 dash charge", "cost": 1, "kind": "stat", "max": 2},
	{"id": "bunny", "name": "bunny legs", "desc": "+1 air jump", "cost": 1, "kind": "stat", "max": 2},
	{"id": "tank", "name": "thick skin", "desc": "+30 max health", "cost": 1, "kind": "stat", "max": 3},
	{"id": "vampire", "name": "vampire", "desc": "every kill heals 6 health", "cost": 1, "kind": "stat", "max": 3},
	{"id": "trigger", "name": "hair trigger", "desc": "+30% fire rate", "cost": 1, "kind": "stat", "max": 3},
	{"id": "boots", "name": "steel boots", "desc": "kicks hit 40% harder and recover faster", "cost": 1, "kind": "stat", "max": 2},
	{"id": "rope", "name": "long rope", "desc": "hooks reach 50% further", "cost": 1, "kind": "stat", "max": 2},
	{"id": "pyro", "name": "pyromaniac", "desc": "all explosions are 40% bigger", "cost": 1, "kind": "stat", "max": 2},
	{"id": "midas", "name": "midas touch", "desc": "coin ricochets hit twice as hard", "cost": 1, "kind": "stat", "max": 2},
	{"id": "shells", "name": "fat shells", "desc": "+5 shotgun pellets and a bigger push", "cost": 1, "kind": "stat", "max": 2},
	{"id": "shield", "name": "bubble shield", "desc": "blocks the next 3 hits", "cost": 1, "kind": "stat", "max": 9},
	{"id": "boom", "name": "boom rounds", "desc": "your next 40 shots explode", "cost": 1, "kind": "ammo", "max": 99},
	{"id": "bounce", "name": "bouncy rounds", "desc": "your next 40 shots jump to another dude", "cost": 1, "kind": "ammo", "max": 99},
	{"id": "slug", "name": "slugs", "desc": "next 10 shotgun blasts fire one huge slug", "cost": 1, "kind": "ammo", "max": 99},
	{"id": "nuke", "name": "pocket nuke", "desc": "1 use: blows up everything around you", "cost": 1, "kind": "item", "max": 99},
	{"id": "slowmo", "name": "bullet time", "desc": "3 uses: slow time down for 4 seconds", "cost": 1, "kind": "item", "max": 99},
	{"id": "life", "name": "extra life", "desc": "come back once with full health", "cost": 2, "kind": "stat", "max": 3},
	{"id": "drone", "name": "buddy drone", "desc": "a little drone that shoots dudes for you, forever", "cost": 2, "kind": "stat", "max": 3},
	{"id": "gigakick", "name": "giga kick", "desc": "every kick that lands explodes", "cost": 2, "kind": "stat", "max": 1},
	{"id": "chain", "name": "chain lightning", "desc": "every shot arcs to two more dudes, forever", "cost": 2, "kind": "stat", "max": 1},
	{"id": "nukes", "name": "nuke pack", "desc": "3 uses: blows up everything around you", "cost": 2, "kind": "item", "max": 99},
]

var main: Node
var tokens := 0
var owned := {}
var ammo := ""
var ammo_left := 0
var item := ""
var item_uses := 0
var heal := 0.0
var shield := 0
var lives := 0
var gigakick := false
var chain := false
var drones: Array[Node3D] = []
var base := {}
var layer: CanvasLayer
var shop: Control
var cards: HBoxContainer
var token_label: Label
var skip_btn: Button
var info: Label
var open := false
var pending := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var p: Node = main.player
	var g: Node = main.gun
	base = {"run": p.RUN_SPEED, "stam": p.STAMINA_MAX, "air": p.MAX_AIR_JUMPS, "hp": p.HP_MAX,
		"rate": g.RATE, "kp": g.KICK_POWER, "kcd": g.KICK_CD, "hook": g.HOOK_RANGE, "pel": g.PELLETS, "push": g.ALT_PUSH}
	_build()
	info = Label.new()
	info.add_theme_font_size_override("font_size", 20)
	info.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.12))
	info.add_theme_constant_override("outline_size", 5)
	info.anchor_top = 1.0
	info.anchor_bottom = 1.0
	info.offset_left = 18.0
	info.offset_top = -190.0
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.hud.add_child(info)
	main.horde.killed.connect(func(_t: String, _p: int) -> void:
		if heal > 0.0 and not main.player.dead:
			main.player.hp = minf(main.player.HP_MAX, main.player.hp + heal))
	main.horde.wave_cleared.connect(func(n: int) -> void:
		if main.mode == "evil" and n % 5 == 0:
			tokens += 1
			pending = 1.4)
	main.gun.kicked.connect(func(c: bool) -> void:
		if c and gigakick:
			var cam: Camera3D = main.player.cam
			main.horde.explode(cam.global_position - cam.global_basis.z * 2.6, 5.0, 0.8))


func reset() -> void:
	var p: Node = main.player
	var g: Node = main.gun
	p.RUN_SPEED = base.run
	p.STAMINA_MAX = base.stam
	p.MAX_AIR_JUMPS = base.air
	p.HP_MAX = base.hp
	g.RATE = base.rate
	g.KICK_POWER = base.kp
	g.KICK_CD = base.kcd
	g.HOOK_RANGE = base.hook
	g.PELLETS = base.pel
	g.ALT_PUSH = base.push
	main.horde.boom_mul = 1.0
	main.coins.dmg_mul = 1.0
	tokens = 0
	owned.clear()
	ammo = ""
	ammo_left = 0
	item = ""
	item_uses = 0
	heal = 0.0
	shield = 0
	lives = 0
	gigakick = false
	chain = false
	for d in drones:
		if is_instance_valid(d):
			d.queue_free()
	drones.clear()
	if open:
		close()
	pending = 0.0


func _process(delta: float) -> void:
	if pending > 0.0 and not get_tree().paused:
		pending -= delta / maxf(Engine.time_scale, 0.05)
		if pending <= 0.0 and main.mode == "evil" and not main.player.dead:
			show_shop()
	var t := ""
	if shield > 0:
		t += "shield x%d\n" % shield
	if lives > 0:
		t += "extra life x%d\n" % lives
	if ammo != "":
		t += "%s  %d\n" % [_entry(ammo).name, ammo_left]
	if item != "":
		t += "[%s] %s x%d\n" % ["item" if main.touch else "x", _entry(item).name, item_uses]
	info.text = t
	info.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
	info.visible = main.mode == "evil" and main.hud.visible
	_drones(delta)


func _entry(id: String) -> Dictionary:
	for e: Dictionary in POOL:
		if e.id == id:
			return e
	return {}


func _offers() -> Array:
	var cheap := []
	var pricey := []
	for e: Dictionary in POOL:
		if int(owned.get(e.id, 0)) >= int(e.max):
			continue
		if int(e.cost) == 1:
			cheap.append(e)
		else:
			pricey.append(e)
	cheap.shuffle()
	pricey.shuffle()
	var out := cheap.slice(0, 2)
	if not pricey.is_empty():
		out.append(pricey[0])
	return out


func _build() -> void:
	layer = CanvasLayer.new()
	layer.layer = 12
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	shop = Control.new()
	shop.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop.visible = false
	layer.add_child(shop)
	var dim := ColorRect.new()
	dim.color = Color(UI.NIGHT.r, UI.NIGHT.g, UI.NIGHT.b, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop.add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	center.add_child(v)
	var title := UI.label("UPGRADE TIME!", 60, UI.YELLOW)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.pivot_offset = Vector2(300, 40)
	title.rotation_degrees = -2.0
	v.add_child(title)
	token_label = UI.label("", 24, UI.PAPER)
	token_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(token_label)
	cards = HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 26)
	v.add_child(cards)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	skip_btn = UI.button(Button.new(), UI.GREEN, 26, 320.0)
	skip_btn.text = "continue"
	skip_btn.pressed.connect(close)
	row.add_child(skip_btn)


func _card(e: Dictionary) -> Button:
	var c: Color = UI.BLUE if e.kind == "stat" else (UI.ORANGE if e.kind == "ammo" else UI.PURPLE)
	if int(e.cost) > 1:
		c = UI.PINK
	var b := Button.new()
	b.custom_minimum_size = Vector2(286, 392)
	b.add_theme_stylebox_override("normal", UI.box(UI.PAPER, Color(1, 1, 1), 8, 18, 8, 0.0))
	b.add_theme_stylebox_override("hover", UI.box(UI.PAPER, Color(1, 1, 1), 8, 18, 18, 0.0))
	b.add_theme_stylebox_override("focus", UI.box(UI.PAPER, Color(1, 1, 1), 8, 18, 18, 0.0))
	b.add_theme_stylebox_override("pressed", UI.box(UI.PAPER.darkened(0.05), Color(1, 1, 1), 8, 18, 3, 0.0))
	b.add_theme_stylebox_override("disabled", UI.box(UI.PAPER.darkened(0.3), Color(0.85, 0.85, 0.85), 8, 18, 0, 0.0))
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	b.mouse_entered.connect(func() -> void: b.grab_focus())
	b.focus_entered.connect(func() -> void: UI.wobble(b, 1.04, -1.5))
	b.focus_exited.connect(func() -> void: UI.wobble(b, 1.0, 0.0))
	var head := Panel.new()
	var hs := UI.box(c, Color(1, 1, 1), 0, 12, 0, 0.0)
	hs.corner_radius_bottom_left = 0
	hs.corner_radius_bottom_right = 0
	head.add_theme_stylebox_override("panel", hs)
	head.position = Vector2(8, 8)
	head.size = Vector2(270, 160)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(head)
	var dots := Control.new()
	dots.set_anchors_preset(Control.PRESET_FULL_RECT)
	dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dots.draw.connect(func() -> void:
		for y in range(12, int(dots.size.y) - 6, 14):
			for x in range(12, int(dots.size.x) - 12, 14):
				dots.draw_circle(Vector2(x + (7 if (y / 14) % 2 == 0 else 0), y), 2.2, c.darkened(0.18)))
	head.add_child(dots)
	var pic := Icons.new()
	pic.id = String(e.id)
	pic.accent = c
	pic.position = Vector2(73, 14)
	pic.size = Vector2(140, 140)
	head.add_child(pic)
	var tag := UI.label({"stat": "upgrade", "ammo": "ammo", "item": "item"}[e.kind] as String, 17, UI.INK, false)
	var tag_box := PanelContainer.new()
	tag_box.add_theme_stylebox_override("panel", UI.sticker(UI.PAPER, 5.0, 4))
	tag_box.add_child(tag)
	tag_box.position = Vector2(12, 10)
	tag_box.rotation_degrees = -6.0
	tag_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(tag_box)
	var v := VBoxContainer.new()
	v.position = Vector2(18, 178)
	v.size = Vector2(250, 200)
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var nm := UI.pen(e.name, 30)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.custom_minimum_size.x = 250
	v.add_child(nm)
	var desc := UI.pen(e.desc, 19, 0.8)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 250
	v.add_child(desc)
	var have := int(owned.get(e.id, 0))
	if have > 0 and e.kind == "stat":
		v.add_child(UI.label("you have x%d" % have, 16, Color(UI.INK.r, UI.INK.g, UI.INK.b, 0.5), false))
	var cost := Control.new()
	cost.position = Vector2(286 - 22 - 44 * int(e.cost), 392 - 62)
	cost.size = Vector2(44 * int(e.cost), 44)
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost.draw.connect(func() -> void:
		for i in int(e.cost):
			var at := Vector2(22 + i * 40, 22)
			cost.draw_circle(at + Vector2(1, 3), 21.0, Color(0, 0, 0, 0.25))
			cost.draw_circle(at, 21.0, Color(1, 1, 1))
			cost.draw_circle(at, 17.0, UI.YELLOW)
			cost.draw_circle(at, 10.0, UI.ORANGE.lightened(0.2))
			cost.draw_string(cost.get_theme_default_font(), at + Vector2(-6, 7), "T", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UI.INK))
	b.add_child(cost)
	b.pressed.connect(func() -> void:
		if tokens < int(e.cost):
			UI.wobble(b, 0.96, 3.0)
			return
		tokens -= int(e.cost)
		apply(String(e.id))
		b.disabled = true
		main.sfx.play("coin", 0.0, 0.8)
		UI.wobble(b, 0.92, 4.0)
		_refresh())
	return b


func show_shop() -> void:
	for c in cards.get_children():
		c.queue_free()
	for e: Dictionary in _offers():
		cards.add_child(_card(e))
	open = true
	shop.visible = true
	var i := 0
	for cd in cards.get_children():
		UI.pop_in(cd, 0.08 * i)
		i += 1
	get_tree().paused = true
	if not main.touch and not main.vr_on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()
	main.sfx.play("ach")
	skip_btn.grab_focus()


func _refresh() -> void:
	token_label.text = "you have %d token%s  ·  they only last this run" % [tokens, "" if tokens == 1 else "s"]
	skip_btn.text = "continue" if tokens == 0 else "save tokens for later"


func close() -> void:
	open = false
	shop.visible = false
	get_tree().paused = false
	if not main.touch and not main.vr_on and main.mode != "title":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func apply(id: String) -> void:
	owned[id] = int(owned.get(id, 0)) + 1
	var p: Node = main.player
	var g: Node = main.gun
	match id:
		"sprinter":
			p.RUN_SPEED *= 1.15
		"dasher":
			p.STAMINA_MAX += 1.0
			p.stamina = p.STAMINA_MAX
		"bunny":
			p.MAX_AIR_JUMPS += 1
		"tank":
			p.HP_MAX += 30.0
			p.hp += 30.0
		"vampire":
			heal += 6.0
		"trigger":
			g.RATE *= 0.77
		"boots":
			g.KICK_POWER *= 1.4
			g.KICK_CD *= 0.75
		"rope":
			g.HOOK_RANGE *= 1.5
		"pyro":
			main.horde.boom_mul *= 1.4
		"midas":
			main.coins.dmg_mul *= 2.0
		"shells":
			g.PELLETS += 5
			g.ALT_PUSH *= 1.2
		"shield":
			shield += 3
		"boom", "bounce":
			ammo = id
			ammo_left = 40
		"slug":
			ammo = id
			ammo_left = 10
		"nuke":
			item = "nuke"
			item_uses = 1
		"nukes":
			item = "nuke"
			item_uses = 3
		"slowmo":
			item = "slowmo"
			item_uses = 3
		"life":
			lives += 1
		"drone":
			_add_drone()
		"gigakick":
			gigakick = true
		"chain":
			chain = true
	bought.emit(id)


func use_item() -> void:
	if item == "" or item_uses <= 0 or main.player.dead:
		return
	item_uses -= 1
	var p: CharacterBody3D = main.player
	match item:
		"nuke":
			main.horde.explode(p.global_position + Vector3.UP, 26.0, 2.0)
			main.impact(90)
			main.screen_flash(Color(1.0, 0.95, 0.8), 0.6)
		"slowmo":
			main.slowmo(4000)
	if item_uses <= 0:
		item = ""


func block_hit() -> bool:
	if shield > 0:
		shield -= 1
		main.fx.burst(main.player.global_position + Vector3.UP, Color(0.5, 0.9, 1.0), 20, 8.0, 0.12, 0.4)
		main.screen_flash(Color(0.5, 0.9, 1.0), 0.2)
		return true
	return false


func revive() -> bool:
	if lives > 0 and main.mode == "evil":
		lives -= 1
		main.player.hp = main.player.HP_MAX
		main.fx.shockwave(main.player.global_position, 12.0)
		main.horde.explode(main.player.global_position + Vector3.UP, 10.0, 1.2)
		main.hud.add_float(main.player.global_position + Vector3.UP * 3.0, "EXTRA LIFE!", Color(0.5, 1.0, 0.6), 40)
		main.slowmo(900)
		return true
	return false


func ammo_for(alt: bool) -> String:
	if ammo == "" or ammo_left <= 0:
		return ""
	if ammo == "slug" and not alt:
		return ""
	if ammo != "slug" and alt:
		return ""
	ammo_left -= 1
	var kind := ammo
	if ammo_left <= 0:
		ammo = ""
	return kind


func after_shot(kind: String, end: Vector3, hit: Array, from: Vector3) -> void:
	var g: Node = main.gun
	if kind == "boom":
		main.horde.explode(end, 3.6, 0.6)
	if kind == "bounce" or chain:
		var jumps := 2 if chain else 1
		var done: Array = hit.duplicate()
		var at := end
		for i in jumps:
			var best: Node3D = null
			var bd := 22.0
			for e in main.horde.alive:
				if e.dead or done.has(e):
					continue
				var d := at.distance_to(e.global_position + Vector3.UP)
				if d < bd:
					bd = d
					best = e
			if best == null:
				break
			var to: Vector3 = best.global_position + Vector3.UP * float(best.info.scale)
			main.fx.tracer(at, to, true, Color(0.6, 0.95, 1.0), 0.05)
			best.hit(1.0, (to - at).normalized() * 3.0, false, "shot")
			done.append(best)
			at = to


func _add_drone() -> void:
	var d := Node3D.new()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.3, 0.5)
	mi.mesh = bm
	mi.material_override = preload("res://look.gd").flat()
	d.add_child(mi)
	preload("res://look.gd").paint(mi, Color(0.75, 0.55, 1.0), 1.2)
	var rotor := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(1.1, 0.04, 0.12)
	rotor.mesh = rm
	rotor.position.y = 0.22
	rotor.material_override = preload("res://look.gd").flat()
	rotor.name = "rotor"
	d.add_child(rotor)
	preload("res://look.gd").paint(rotor, Color(1, 1, 1))
	d.set_meta("cd", 0.5)
	d.set_meta("phase", drones.size() * 2.1)
	main.view.add_child(d)
	d.global_position = main.player.global_position + Vector3.UP * 3.0
	drones.append(d)


func _drones(delta: float) -> void:
	if drones.is_empty() or get_tree().paused:
		return
	var p: CharacterBody3D = main.player
	var space := p.get_world_3d().direct_space_state
	var t := Time.get_ticks_msec() * 0.001
	for d in drones:
		var ph: float = d.get_meta("phase")
		var want := p.global_position + Vector3(cos(t * 1.3 + ph) * 2.2, 3.0 + sin(t * 2.0 + ph) * 0.3, sin(t * 1.3 + ph) * 2.2)
		d.global_position = d.global_position.lerp(want, 1.0 - exp(-6.0 * delta))
		(d.get_node("rotor") as Node3D).rotation.y += delta * 30.0
		var cd: float = float(d.get_meta("cd")) - delta
		if cd <= 0.0 and not p.dead:
			cd = 0.55
			var best: Node3D = null
			var bd := 55.0
			for e in main.horde.alive:
				if e.dead:
					continue
				var to: Vector3 = e.global_position + Vector3.UP * float(e.info.scale)
				var dist := d.global_position.distance_to(to)
				if dist < bd and space.intersect_ray(PhysicsRayQueryParameters3D.create(d.global_position, to, 1)).is_empty():
					bd = dist
					best = e
			if best:
				var to: Vector3 = best.global_position + Vector3.UP * float(best.info.scale)
				main.fx.tracer(d.global_position, to, false, Color(0.8, 0.6, 1.0), 0.04)
				best.hit(1.0, (to - d.global_position).normalized() * 2.0, false, "shot")
				main.sfx.play("shot", -6.0, 1.5)
		d.set_meta("cd", cd)
