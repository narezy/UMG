extends Node3D

const Player := preload("res://player.gd")
const World := preload("res://world.gd")
const Hud := preload("res://hud.gd")
const Menu := preload("res://menu.gd")
const Sfx := preload("res://sfx.gd")
const SPAWN := Vector3(0.0, 0.5, 0.0)
const CFG_PATH := "user://settings.cfg"
const BASE_SENS := 0.0022

var settings := {"sens": 1.0, "pad": 1.0, "fov": 95.0, "volume": 0.8, "fullscreen": false}
var best := 0.0
var player: Player
var hud: Hud
var menu: Menu
var sfx: Sfx


func _ready() -> void:
	_inputs()
	_load()
	_environment()
	var world := World.new()
	add_child(world)
	world.build()
	player = Player.new()
	add_child(player)
	respawn()
	sfx = Sfx.new()
	sfx.player = player
	add_child(sfx)
	hud = Hud.new()
	hud.player = player
	hud.main = self
	add_child(hud)
	menu = Menu.new()
	menu.main = self
	add_child(menu)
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
	_act("crouch", [KEY_CTRL, KEY_C], [JOY_BUTTON_B, JOY_BUTTON_RIGHT_STICK], [[JOY_AXIS_TRIGGER_LEFT, 1.0]])
	_act("dash", [KEY_SHIFT], [JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]])
	_act("slam", [KEY_Q], [JOY_BUTTON_LEFT_SHOULDER], [])
	_act("reset", [KEY_R], [JOY_BUTTON_BACK], [])
	_act("pause", [KEY_ESCAPE], [JOY_BUTTON_START], [])
	_act("fullscreen", [KEY_F11], [], [])


func _act(action: String, keys: Array, buttons: Array, axes: Array) -> void:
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


func _environment() -> void:
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.22, 0.5, 0.92)
	sm.sky_horizon_color = Color(0.66, 0.81, 0.97)
	sm.ground_horizon_color = Color(0.66, 0.81, 0.97)
	sm.ground_bottom_color = Color(0.4, 0.5, 0.6)
	sm.sun_angle_max = 12.0
	var sky := Sky.new()
	sky.sky_material = sm
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.7, 0.83, 0.97)
	env.fog_density = 0.0011
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-52.0), deg_to_rad(32.0), 0.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 180.0
	add_child(sun)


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
	elif e.is_action_pressed("reset"):
		respawn()
	elif e.is_action_pressed("fullscreen"):
		set_setting("fullscreen", not settings.fullscreen)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and menu and not get_tree().paused:
		menu.open()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()


func _process(_delta: float) -> void:
	if player.global_position.y < -60.0:
		respawn()
	var s := player.horizontal_speed()
	if s > best and player.dash_t <= 0.0:
		if s > 25.0 and s > best + 0.05:
			hud.new_best()
		best = s


func respawn() -> void:
	player.respawn(SPAWN, 0.0)


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	_apply()


func _apply() -> void:
	player.sens = BASE_SENS * float(settings.sens)
	player.pad_sens = float(settings.pad)
	player.base_fov = float(settings.fov)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(settings.volume), 0.0001)))
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)


func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CFG_PATH) != OK:
		return
	for k: String in settings:
		settings[k] = cfg.get_value("settings", k, settings[k])
	best = float(cfg.get_value("records", "best", 0.0))


func save() -> void:
	var cfg := ConfigFile.new()
	for k: String in settings:
		cfg.set_value("settings", k, settings[k])
	cfg.set_value("records", "best", best)
	cfg.save(CFG_PATH)


func quit() -> void:
	save()
	get_tree().quit()
