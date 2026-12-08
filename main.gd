extends Node

const Player := preload("res://player.gd")
const World := preload("res://world.gd")
const Hud := preload("res://hud.gd")
const Menu := preload("res://menu.gd")
const Sfx := preload("res://sfx.gd")
const Fx := preload("res://fx.gd")
const Gun := preload("res://gun.gd")
const Horde := preload("res://horde.gd")
const Props := preload("res://props.gd")
const Music := preload("res://music.gd")
const Coins := preload("res://coins.gd")
const POST := preload("res://post.gdshader")
const SPAWN := Vector3(0.0, 0.5, 0.0)
const CFG_PATH := "user://settings.cfg"
const BASE_SENS := 0.0022
const PS1_HEIGHT := 360.0

var settings := {
	"sens": 1.0, "pad": 1.0, "fov": 95.0, "volume": 0.8, "fullscreen": false,
	"ps1": true, "enemies": true, "third": false, "music": 0.6,
}
var best := 0.0
var best_score := 0
var view: SubViewport
var screen: TextureRect
var env: Environment
var sun: DirectionalLight3D
var player: Player
var fx: Fx
var gun: Gun
var horde: Horde
var props: Props
var hud: Hud
var menu: Menu
var sfx: Sfx
var stop_until := 0
var slow_until := 0
var death_t := 0.0
var music: Music
var coins: Coins
var bank := 0
var flash_c := Color(0, 0, 0, 0)
var aberr := 0.0
var impact_until := 0
var last_ms := 0
var sil_until := 0
var sil_on := false
var after_sil := false


func _ready() -> void:
	_inputs()
	_load()
	view = SubViewport.new()
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.audio_listener_enable_3d = true
	add_child(view)
	var layer := CanvasLayer.new()
	layer.layer = -1
	add_child(layer)
	screen = TextureRect.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.stretch_mode = TextureRect.STRETCH_SCALE
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.texture = view.get_texture()
	var pm := ShaderMaterial.new()
	pm.shader = POST
	screen.material = pm
	layer.add_child(screen)
	_environment()
	var world := World.new()
	view.add_child(world)
	world.build()
	fx = Fx.new()
	view.add_child(fx)
	player = Player.new()
	view.add_child(player)
	fx.blob(player, 1.3)
	gun = Gun.new()
	gun.player = player
	gun.fx = fx
	player.add_child(gun)
	horde = Horde.new()
	horde.player = player
	horde.fx = fx
	view.add_child(horde)
	gun.horde = horde
	props = Props.new()
	props.horde = horde
	horde.props = props
	view.add_child(props)
	props.build()
	props.spawn(world.prop_spots)
	coins = Coins.new()
	coins.player = player
	coins.fx = fx
	coins.horde = horde
	coins.props = props
	coins.bank = bank
	view.add_child(coins)
	coins.build(world.coin_spots)
	gun.coins = coins
	horde.coins = coins
	respawn()
	sfx = Sfx.new()
	sfx.player = player
	sfx.gun = gun
	sfx.horde = horde
	sfx.coins = coins
	add_child(sfx)
	music = Music.new()
	music.horde = horde
	music.player = player
	add_child(music)
	fx.speed_fx(player)
	hud = Hud.new()
	hud.player = player
	hud.main = self
	hud.horde = horde
	hud.gun = gun
	add_child(hud)
	menu = Menu.new()
	menu.main = self
	add_child(menu)
	player.died.connect(_on_died)
	horde.killed.connect(func(_t: String, _p: int) -> void: hitstop(45))
	horde.wave_cleared.connect(func(_n: int) -> void: slowmo(900))
	gun.kicked.connect(func(c: bool) -> void:
		if c:
			hitstop(70))
	gun.parried.connect(_on_parry)
	horde.killed.connect(func(_t: String, _p: int) -> void:
		aberr = maxf(aberr, 0.45)
		screen_flash(Color(1, 1, 1), 0.07))
	horde.boomed.connect(func() -> void:
		aberr = maxf(aberr, 1.0)
		screen_flash(Color(1.0, 0.6, 0.2), 0.16))
	horde.rank_up.connect(func(n: int) -> void: hud.rank_pop(n))
	horde.float_text.connect(func(p: Vector3, t: String, c: Color, sz: int) -> void: hud.add_float(p, t, c, sz))
	player.trick.connect(func(_t: String, _g: float) -> void: horde.bump(0.12))
	world.player = player
	world.ring_passed.connect(_on_ring)
	coins.ricochet.connect(_on_ricochet)
	coins.picked.connect(func(n: int) -> void: hud.coin(n))
	coins.tossed.connect(func() -> void: hud.coin(coins.bank))
	coins.empty.connect(func() -> void: hud.popup("no coins!", 0.0, Color(1.0, 0.8, 0.2)))
	player.hurt_taken.connect(func(_a: float) -> void:
		aberr = maxf(aberr, 0.7)
		screen_flash(Color(1.0, 0.1, 0.05), 0.22))
	player.slam_landed.connect(func(pw: float) -> void:
		fx.dust(player.global_position, 3.0 + pw * 0.6)
		if pw > 5.0:
			impact(45)
			aberr = maxf(aberr, 0.8))
	player.landed.connect(func(imp: float) -> void:
		if imp > 22.0 and not player.slamming:
			fx.dust(player.global_position, 2.0 + imp * 0.05))
	player.dashed.connect(func() -> void:
		aberr = maxf(aberr, 0.5)
		fx.burst(player.global_position + Vector3.UP, Color(0.8, 0.95, 1.0), 16, 8.0, 0.1, 0.3))
	player.padded.connect(func(kind: String) -> void:
		var c := Color(0.35, 1.0, 0.45) if kind == "jump" else (Color(0.3, 0.85, 1.0) if kind == "bounce" else Color(1.0, 0.6, 0.15))
		fx.burst(player.global_position + Vector3.UP * 0.3, c, 22, 12.0, 0.14, 0.45)
		aberr = maxf(aberr, 0.4))
	player.hooked.connect(func() -> void: fx.burst(player.hook_point, Color(0.4, 0.95, 1.0), 12, 7.0, 0.1, 0.3))
	get_viewport().size_changed.connect(_resize)
	_apply()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _inputs() -> void:
	_act("forward", [KEY_W, KEY_UP], [], [[JOY_AXIS_LEFT_Y, -1.0]])
	_act("back", [KEY_S, KEY_DOWN], [], [[JOY_AXIS_LEFT_Y, 1.0]])
	_act("left", [KEY_A, KEY_LEFT], [], [[JOY_AXIS_LEFT_X, -1.0]])
	_act("right", [KEY_D, KEY_RIGHT], [], [[JOY_AXIS_LEFT_X, 1.0]])
	_act("look_left", [], [], [[JOY_AXIS_RIGHT_X, -1.0]])
	_act("look_right", [], [], [[JOY_AXIS_RIGHT_X, 1.0]])
	_act("look_up", [], [], [[JOY_AXIS_RIGHT_Y, -1.0]])
	_act("look_down", [], [], [[JOY_AXIS_RIGHT_Y, 1.0]])
	_act("jump", [KEY_SPACE], [JOY_BUTTON_A], [])
	_act("crouch", [KEY_CTRL, KEY_C], [JOY_BUTTON_B], [])
	_act("dash", [KEY_SHIFT], [JOY_BUTTON_X], [])
	_act("slam", [KEY_Q], [JOY_BUTTON_LEFT_SHOULDER], [])
	_act("shoot", [], [], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]], [MOUSE_BUTTON_LEFT])
	_act("alt", [], [JOY_BUTTON_RIGHT_SHOULDER], [], [MOUSE_BUTTON_RIGHT])
	_act("hook", [KEY_E], [], [[JOY_AXIS_TRIGGER_LEFT, 1.0]], [MOUSE_BUTTON_XBUTTON1])
	_act("kick", [KEY_F], [JOY_BUTTON_RIGHT_STICK], [], [MOUSE_BUTTON_XBUTTON2])
	_act("coin", [KEY_G], [JOY_BUTTON_DPAD_UP], [], [MOUSE_BUTTON_MIDDLE])
	_act("view", [KEY_V], [JOY_BUTTON_Y], [])
	_act("pause", [KEY_ESCAPE], [JOY_BUTTON_START], [])
	_act("fullscreen", [KEY_F11], [], [])


func _act(action: String, keys: Array, buttons: Array, axes: Array, mouse: Array = []) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action, 0.2)
	for k: Key in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b: JoyButton in buttons:
		var e := InputEventJoypadButton.new()
		e.device = -1
		e.button_index = b
		InputMap.action_add_event(action, e)
	for a: Array in axes:
		var e := InputEventJoypadMotion.new()
		e.device = -1
		e.axis = a[0]
		e.axis_value = a[1]
		InputMap.action_add_event(action, e)
	for m: MouseButton in mouse:
		var e := InputEventMouseButton.new()
		e.button_index = m
		InputMap.action_add_event(action, e)


func _environment() -> void:
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.22, 0.5, 0.92)
	sm.sky_horizon_color = Color(0.66, 0.81, 0.97)
	sm.ground_horizon_color = Color(0.66, 0.81, 0.97)
	sm.ground_bottom_color = Color(0.4, 0.5, 0.6)
	sm.sun_angle_max = 12.0
	var sky := Sky.new()
	sky.sky_material = sm
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.7, 0.83, 0.97)
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_hdr_threshold = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	view.add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-52.0), deg_to_rad(32.0), 0.0)
	sun.light_energy = 1.15
	sun.directional_shadow_max_distance = 180.0
	view.add_child(sun)


func _resize() -> void:
	var ws := Vector2(get_window().size)
	if ws.y < 1.0:
		return
	if settings.ps1:
		var h := PS1_HEIGHT
		view.size = Vector2i(roundi(h * ws.x / ws.y), int(h))
	else:
		view.size = Vector2i(ws)
	RenderingServer.global_shader_parameter_set("ps1_res", Vector2(view.size))


func _unhandled_input(e: InputEvent) -> void:
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if e is InputEventMouseMotion:
		if captured:
			player.look(e)
		return
	var mb := e as InputEventMouseButton
	if mb and mb.pressed:
		if not captured:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			player.jump_queued = true
	if e.is_action_pressed("pause"):
		menu.open()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("view"):
		set_setting("third", not settings.third)
	elif e.is_action_pressed("fullscreen"):
		set_setting("fullscreen", not settings.fullscreen)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and menu and not get_tree().paused:
		menu.open()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()


func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	var ts := 1.0
	if now < slow_until:
		ts = 0.3
	if now < stop_until:
		ts = 0.05
	Engine.time_scale = ts
	_post(now)
	if player.global_position.y < -60.0 and not player.dead:
		respawn()
	var s := player.horizontal_speed()
	if s > best and player.dash_t <= 0.0:
		if s > 25.0 and s > best + 0.05:
			hud.new_best()
		best = s
	if horde.score > best_score:
		best_score = horde.score
	if player.dead:
		death_t -= delta / maxf(ts, 0.01)
		if death_t <= 0.0:
			hud.hide_death()
			horde.reset()
			props.reset()
			coins.reset()
			respawn()


func screen_flash(c: Color, a: float) -> void:
	flash_c = Color(c.r, c.g, c.b, maxf(flash_c.a, a))


func impact(ms: int) -> void:
	impact_until = Time.get_ticks_msec() + ms


func _on_parry(what: String) -> void:
	var now := Time.get_ticks_msec()
	stop_until = now + 140
	slow_until = now + 350
	sil_until = now + 85
	after_sil = true
	player.hp = minf(player.HP_MAX, player.hp + 30.0)
	player.stamina = player.STAMINA_MAX
	player.shake = maxf(player.shake, 0.35)
	player.fov_kick = maxf(player.fov_kick, 14.0)
	horde.bump(0.8)
	hud.parry(what)


func _on_ring(pos: Vector3) -> void:
	var v := player.velocity
	var dir := v.normalized() if v.length() > 1.0 else -player.global_basis.z
	player.impulse += dir * 14.0 + Vector3.UP * 3.0
	player.fov_kick = maxf(player.fov_kick, 12.0)
	player.stamina = player.STAMINA_MAX
	aberr = maxf(aberr, 0.7)
	screen_flash(Color(1.0, 0.85, 0.3), 0.12)
	horde.bump(0.25)
	coins.bank += 1
	hud.coin(coins.bank)
	hud.add_float(pos + Vector3.UP * 5.0, "BOOST!", Color(1.0, 0.85, 0.3), 30)
	sfx.play("ring")


func _on_ricochet(chain: int, pos: Vector3) -> void:
	hitstop(90 + chain * 40)
	screen_flash(Color(1.0, 0.85, 0.3), 0.18 + chain * 0.08)
	aberr = maxf(aberr, 0.9 + chain * 0.3)
	player.shake = maxf(player.shake, 0.15)
	horde.bump(0.35 + chain * 0.25)
	var t := "RICOCHET!" if chain == 0 else "RICOCHET x%d!!" % (chain + 1)
	hud.add_float(pos, t, Color(1.0, 0.85, 0.3), 30 + chain * 6)


func _post(now: int) -> void:
	var dt := clampf((now - last_ms) / 1000.0, 0.0, 0.1)
	last_ms = now
	var sil := now < sil_until
	if sil != sil_on:
		sil_on = sil
		RenderingServer.global_shader_parameter_set("ps1_sil", 1.0 if sil else 0.0)
		env.background_mode = Environment.BG_COLOR if sil else Environment.BG_SKY
		env.background_color = Color.BLACK
		env.fog_enabled = not sil
		env.glow_enabled = not sil
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR if sil else Environment.TONE_MAPPER_FILMIC
		if not sil and after_sil:
			after_sil = false
			screen_flash(Color(0.85, 1.0, 1.0), 0.55)
			aberr = 1.6
			impact(40)
	flash_c.a = maxf(flash_c.a - dt * 3.5, 0.0)
	aberr = maxf(aberr - dt * 2.5, 0.0)
	var m := screen.material as ShaderMaterial
	var spd := player.velocity.length()
	m.set_shader_parameter("speed", clampf((spd - 25.0) / 70.0, 0.0, 1.0))
	m.set_shader_parameter("aberr", aberr)
	m.set_shader_parameter("impact", 1.0 if now < impact_until else 0.0)
	m.set_shader_parameter("flash", flash_c)
	var low := clampf((35.0 - player.hp) / 35.0, 0.0, 1.0) * 0.5
	m.set_shader_parameter("desat", 0.75 if player.dead else low)
	fx.update_speed(player.velocity)


func hitstop(ms: int) -> void:
	stop_until = Time.get_ticks_msec() + ms


func slowmo(ms: int) -> void:
	slow_until = Time.get_ticks_msec() + ms


func _on_died() -> void:
	death_t = 3.0
	impact(110)
	screen_flash(Color(1.0, 0.1, 0.05), 0.5)
	slowmo(1200)
	hud.show_death(horde.score, horde.wave)
	save()


func respawn() -> void:
	player.respawn(SPAWN, 0.0)
	horde.clear_crumbs()


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	_apply()


func _apply() -> void:
	player.sens = BASE_SENS * float(settings.sens)
	player.pad_sens = float(settings.pad)
	player.base_fov = float(settings.fov)
	player.set_third_person(bool(settings.third))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(settings.volume), 0.0001)))
	music.volume = float(settings.music)
	var ps1 := bool(settings.ps1)
	RenderingServer.global_shader_parameter_set("ps1_on", 1.0 if ps1 else 0.0)
	(screen.material as ShaderMaterial).set_shader_parameter("enabled", ps1)
	view.msaa_3d = Viewport.MSAA_DISABLED if ps1 else Viewport.MSAA_2X
	sun.shadow_enabled = not ps1
	env.fog_density = 0.0035 if ps1 else 0.0011
	var on := bool(settings.enemies)
	if horde.enabled != on:
		horde.enabled = on
		horde.reset()
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
	_resize()


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CFG_PATH) != OK:
		return
	for k: String in settings:
		settings[k] = cfg.get_value("settings", k, settings[k])
	best = float(cfg.get_value("records", "best", 0.0))
	best_score = int(cfg.get_value("records", "score", 0))
	bank = int(cfg.get_value("records", "coins", 0))


func save() -> void:
	var cfg := ConfigFile.new()
	for k: String in settings:
		cfg.set_value("settings", k, settings[k])
	cfg.set_value("records", "best", best)
	cfg.set_value("records", "score", best_score)
	cfg.set_value("records", "coins", coins.bank if coins else bank)
	cfg.save(CFG_PATH)


func quit() -> void:
	save()
	get_tree().quit()
