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
const Ach := preload("res://ach.gd")
const Skins := preload("res://skins.gd")
const Title := preload("res://title.gd")
const Tutorial := preload("res://tutorial.gd")
const Umod := preload("res://umod.gd")
const Touch := preload("res://touch.gd")
const Vr := preload("res://vr.gd")
const Perks := preload("res://perks.gd")
const Look := preload("res://look.gd")
const POST := preload("res://post.gdshader")
const SPAWN := Vector3(0.0, 0.5, 0.0)
const OLD_MAP := Vector3(4000.0, 0.0, 0.0)
const WorldOld := preload("res://world_old.gd")
const CFG_PATH := "user://settings.cfg"
const BASE_SENS := 0.0022
const PS1_HEIGHT := 540.0

var settings := {
	"sens": 1.0, "pad": 1.0, "fov": 95.0, "volume": 0.8, "fullscreen": false,
	"ps1": true, "third": false, "music": 0.6, "gorilla": true, "touch": {},
	"stick_slide": true, "stick_size": 1.0,
}
var mode := "title"
var slow_forced := false
var life_parries := 0
var best := 0.0
var best_score := 0
var view: Viewport
var scene: Node
var screen: TextureRect
var env: Environment
var sun: DirectionalLight3D
var title_cam: Camera3D
var title_a := 0.0
var world: World
var player: Player
var fx: Fx
var gun: Gun
var horde: Horde
var props: Props
var hud: Hud
var menu: Menu
var sfx: Sfx
var ach: Ach
var skins: Skins
var title: Title
var tutorial: Tutorial
var umod: Umod
var touch: Touch
var vr: Vr
var vr_on := false
var world_old: Node3D
var rescue_at := 0
var perks: Perks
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


static func xr_runtime() -> String:
	var home := OS.get_environment("HOME")
	for f: String in [home + "/.config/openxr/1/active_runtime.json", "/etc/xdg/openxr/1/active_runtime.json",
			home + "/.local/share/flatpak/app/io.github.wivrn.wivrn/current/active/files/share/openxr/1/openxr_wivrn.json"]:
		if FileAccess.file_exists(f):
			return f
	return ""


func _ready() -> void:
	var xri := XRServer.find_interface("OpenXR")
	if xri and not xri.is_initialized() and (OS.has_feature("pico") or ProjectSettings.get_setting("xr/openxr/enabled", false)):
		xri.initialize()
	vr_on = xri != null and xri.is_initialized()
	if not vr_on and "--xr-mode" in OS.get_cmdline_args() and not "retry" in OS.get_cmdline_user_args():
		var rt := xr_runtime()
		if rt != "" and OS.get_environment("XR_RUNTIME_JSON") != rt:
			OS.set_environment("XR_RUNTIME_JSON", rt)
			OS.create_process(OS.get_executable_path(), ["--xr-mode", "on", "--", "retry"])
			get_tree().quit()
			return
	_inputs()
	_load()
	if vr_on and OS.has_feature("mobile"):
		Engine.physics_ticks_per_second = 72
		Engine.max_physics_steps_per_frame = 2
		view = get_viewport()
		view.audio_listener_enable_3d = true
		scene = Node3D.new()
		add_child(scene)
	else:
		var sv := SubViewport.new()
		sv.own_world_3d = true
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		sv.audio_listener_enable_3d = true
		add_child(sv)
		view = sv
		scene = sv
		var layer := CanvasLayer.new()
		layer.layer = -1
		add_child(layer)
		screen = TextureRect.new()
		screen.set_anchors_preset(Control.PRESET_FULL_RECT)
		screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		screen.stretch_mode = TextureRect.STRETCH_SCALE
		screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		screen.texture = sv.get_texture()
		var pm := ShaderMaterial.new()
		pm.shader = POST
		screen.material = pm
		layer.add_child(screen)
	_environment()
	title_cam = Camera3D.new()
	title_cam.fov = 75.0
	title_cam.far = 2500.0
	scene.add_child(title_cam)
	world = World.new()
	scene.add_child(world)
	world.build()
	if not OS.has_feature("mobile") and not vr_on:
		var oq := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(2.0, 2.0)
		oq.mesh = qm
		var om := ShaderMaterial.new()
		om.shader = preload("res://outline.gdshader")
		oq.material_override = om
		oq.extra_cull_margin = 16384.0
		oq.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.add_child(oq)
	fx = Fx.new()
	if vr_on and OS.has_feature("mobile"):
		fx.max_gibs = 16
		fx.low_fx = true
	scene.add_child(fx)
	player = Player.new()
	scene.add_child(player)
	fx.blob(player, 1.3)
	gun = Gun.new()
	gun.player = player
	gun.fx = fx
	gun.world = world
	player.add_child(gun)
	horde = Horde.new()
	horde.player = player
	horde.fx = fx
	scene.add_child(horde)
	gun.horde = horde
	props = Props.new()
	props.horde = horde
	horde.props = props
	scene.add_child(props)
	props.build()
	props.spawn(world.prop_spots)
	coins = Coins.new()
	coins.player = player
	coins.fx = fx
	coins.horde = horde
	coins.props = props
	coins.bank = bank
	scene.add_child(coins)
	coins.build(world.coin_spots)
	gun.coins = coins
	horde.coins = coins
	ach = Ach.new()
	ach.main = self
	add_child(ach)
	skins = Skins.new()
	add_child(skins)
	gun.apply_skin(skins.current())
	skins.changed.connect(gun.apply_skin)
	skins.unlocked_skin.connect(func(_s: Dictionary) -> void:
		ach.unlock("dripped")
		if skins.all_owned():
			ach.unlock("wardrobe")
		hud.coin(coins.bank)
		save())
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
	perks = Perks.new()
	perks.main = self
	add_child(perks)
	player.perks = perks
	gun.perks = perks
	tutorial = Tutorial.new()
	tutorial.main = self
	add_child(tutorial)
	umod = Umod.new()
	umod.main = self
	add_child(umod)
	title = Title.new()
	title.main = self
	add_child(title)
	if not vr_on and not OS.has_feature("pico") and (OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()):
		touch = Touch.new()
		touch.main = self
		touch.player = player
		touch.gun = gun
		touch.layout = settings.get("touch", {})
		touch.stick_slide = bool(settings.stick_slide)
		touch.stick_size = float(settings.stick_size)
		add_child(touch)
		touch.edit_done.connect(func() -> void:
			settings.touch = touch.layout
			save())
		gun.touch_mode = true
	menu = Menu.new()
	menu.main = self
	add_child(menu)
	if vr_on:
		vr = Vr.new()
		vr.main = self
		add_child(vr)
		vr.setup()
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	ach.unlocked.connect(func(_id: String, t: String, d: String) -> void:
		hud.show_ach(t, d)
		sfx.play("ach"))
	horde.achieve.connect(ach.unlock)
	horde.slowmo_req.connect(func() -> void: slowmo(1200))
	horde.boss_joined.connect(func() -> void:
		hud.announce.text = "MEGA NOOB"
		hud.announce.add_theme_color_override("font_color", Color(1.0, 0.3, 0.2))
		hud._punch(hud.announce, 1.8))
	player.died.connect(_on_died)
	player.jumped.connect(func(_k: String) -> void: tutorial.event("jump"))
	player.slide_started.connect(func() -> void: tutorial.event("slide"))
	player.wallrun_started.connect(func() -> void: tutorial.event("wallrun"))
	horde.killed.connect(func(_t: String, _p: int) -> void:
		hitstop(45)
		aberr = maxf(aberr, 0.45)
		screen_flash(Color(1, 1, 1), 0.07))
	horde.wave_cleared.connect(func(_n: int) -> void: slowmo(900))
	gun.kicked.connect(func(c: bool) -> void:
		if c:
			hitstop(70)
		tutorial.event("kick"))
	gun.parried.connect(_on_parry)
	horde.boomed.connect(func() -> void:
		aberr = maxf(aberr, 1.0)
		screen_flash(Color(1.0, 0.6, 0.2), 0.16))
	horde.rank_up.connect(func(n: int) -> void:
		hud.rank_pop(n)
		if n >= 6:
			ach.unlock("untitled"))
	horde.sticker.connect(fx.sticker)
	horde.float_text.connect(func(p: Vector3, t: String, c: Color, sz: int) -> void: hud.add_float(p, t, c, sz))
	player.trick.connect(func(t: String, _g: float) -> void:
		horde.bump(0.12)
		if "slide hop" in t:
			tutorial.event("hop"))
	world.player = player
	world.ring_passed.connect(_on_ring)
	coins.ricochet.connect(_on_ricochet)
	coins.picked.connect(func(n: int) -> void:
		hud.coin(n)
		if n >= 100:
			ach.unlock("bank100"))
	coins.tossed.connect(func() -> void: hud.coin(coins.bank))
	coins.empty.connect(func() -> void: hud.popup("no coins!", 0.0, Color(1.0, 0.8, 0.2)))
	player.hurt_taken.connect(func(_a: float) -> void:
		aberr = maxf(aberr, 0.7)
		screen_flash(Color(1.0, 0.1, 0.05), 0.22))
	player.landed.connect(func(imp: float) -> void:
		if imp > 22.0:
			fx.dust(player.global_position, 2.0 + imp * 0.05))
	player.dashed.connect(func() -> void:
		aberr = maxf(aberr, 0.5)
		fx.burst(player.global_position + Vector3.UP, Color(0.8, 0.95, 1.0), 16, 8.0, 0.1, 0.3)
		tutorial.event("dash"))
	player.padded.connect(func(kind: String) -> void:
		var c := Color(0.35, 1.0, 0.45) if kind == "jump" else (Color(0.3, 0.85, 1.0) if kind == "bounce" else Color(1.0, 0.6, 0.15))
		fx.burst(player.global_position + Vector3.UP * 0.3, c, 22, 12.0, 0.14, 0.45)
		aberr = maxf(aberr, 0.4))
	player.hooked.connect(func() -> void:
		var pp: Vector3 = player.global_position
		if mode != "umod" and (pp.y < -0.5 or absf(pp.x) > 100.0 or absf(pp.z) > 100.0):
			var to: Vector3 = player.hook_point - pp
			to.y = 0.0
			player.impulse += Vector3.UP * 30.0 + to.normalized() * 10.0
			if rescue_at != 0:
				rescue_at = 0
				player.input_enabled = true
				flash_c.a = 0.0
		fx.burst(player.hook_point, Color(0.4, 0.95, 1.0), 12, 7.0, 0.1, 0.3)
		tutorial.event("hook"))
	player.dual_hooked.connect(func() -> void:
		ach.unlock("spider")
		aberr = maxf(aberr, 0.55)
		tutorial.event("hand"))
	get_viewport().size_changed.connect(_resize)
	_apply()
	open_title()


func _inputs() -> void:
	var mobile := OS.has_feature("mobile")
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
	_act("shoot", [], [], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]], [] if mobile else [MOUSE_BUTTON_LEFT])
	_act("alt", [], [JOY_BUTTON_RIGHT_SHOULDER], [], [] if mobile else [MOUSE_BUTTON_RIGHT])
	_act("hook", [KEY_E], [], [[JOY_AXIS_TRIGGER_LEFT, 1.0]], [] if mobile else [MOUSE_BUTTON_XBUTTON1])
	_act("hook_l", [KEY_Q], [JOY_BUTTON_LEFT_SHOULDER], [])
	_act("kick", [KEY_F], [JOY_BUTTON_RIGHT_STICK], [], [] if mobile else [MOUSE_BUTTON_XBUTTON2])
	_act("coin", [KEY_G], [JOY_BUTTON_DPAD_UP], [], [] if mobile else [MOUSE_BUTTON_MIDDLE])
	_act("inspect", [KEY_R], [JOY_BUTTON_DPAD_DOWN], [])
	_act("item", [KEY_X], [JOY_BUTTON_LEFT_STICK], [])
	_act("view", [KEY_V], [JOY_BUTTON_Y], [])
	_act("umod", [KEY_TAB], [JOY_BUTTON_BACK], [])
	_act("slot_1", [KEY_1], [JOY_BUTTON_DPAD_LEFT], [])
	_act("slot_2", [KEY_2], [JOY_BUTTON_DPAD_RIGHT], [])
	_act("slot_3", [KEY_3], [], [])
	_act("swap", [], [], [])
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
	sm.ground_bottom_color = Color(0.3, 0.58, 0.95)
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
	env.glow_enabled = not (vr_on and OS.has_feature("mobile"))
	env.glow_intensity = 0.6
	env.glow_hdr_threshold = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	scene.add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-52.0), deg_to_rad(32.0), 0.0)
	sun.light_energy = 1.15
	sun.directional_shadow_max_distance = 180.0
	scene.add_child(sun)


func _resize() -> void:
	if vr_on:
		RenderingServer.global_shader_parameter_set("ps1_res", Vector2(780.0, 780.0))
		return
	var ws := Vector2(get_window().size)
	if ws.y < 1.0:
		return
	var sv := view as SubViewport
	if sv == null:
		return
	if settings.ps1:
		var h := PS1_HEIGHT
		sv.size = Vector2i(roundi(h * ws.x / ws.y), int(h))
	else:
		sv.size = Vector2i(ws)
	RenderingServer.global_shader_parameter_set("ps1_res", Vector2(sv.size))


func open_title() -> void:
	mode = "title"
	world.visible = true
	if world_old != null:
		world_old.visible = false
	slow_forced = false
	tutorial.stop()
	umod.opened = false
	umod.root.visible = false
	umod.clear()
	gun.set_tool("gun")
	horde.waves = false
	horde.frozen = false
	horde.reset()
	perks.reset()
	props.reset()
	coins.reset()
	player.god = false
	player.grav = 1.0
	respawn()
	player.input_enabled = false
	hud.hide_death()
	hud.visible = false
	if touch:
		touch.reset()
		touch.visible = false
	if vr_on:
		vr.cam.current = true
	else:
		title_cam.current = true
	title.open()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _ensure_old_world() -> void:
	if world_old != null:
		return
	world_old = WorldOld.new()
	world_old.position = OLD_MAP
	scene.add_child(world_old)
	world_old.build()
	world_old.player = player
	world_old.ring_passed.connect(_on_ring)
	props.spawn(world_old.prop_spots)
	coins.build(world_old.coin_spots)


func start(m: String) -> void:
	mode = m
	if m == "umod":
		_ensure_old_world()
	world.visible = m != "umod"
	if world_old != null:
		world_old.visible = m == "umod"
	title.close()
	tutorial.stop()
	umod.opened = false
	umod.root.visible = false
	umod.clear()
	gun.set_tool("gun")
	horde.enabled = true
	horde.waves = m == "evil"
	horde.frozen = false
	horde.reset()
	perks.reset()
	props.reset()
	coins.reset()
	slow_forced = false
	hud.hide_death()
	hud.visible = true
	hud.hint_t = 0.0
	hud.hint.modulate.a = 1.0
	player.cam.current = true
	respawn()
	umod.apply()
	if m == "tutorial":
		tutorial.begin()
	elif m == "umod":
		umod.begin()
	if touch:
		touch.reset()
		touch.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if touch or vr_on else Input.MOUSE_MODE_CAPTURED
	if coins.bank >= 100:
		ach.unlock("bank100")


func _unhandled_input(e: InputEvent) -> void:
	if mode == "title":
		if e.is_action_pressed("pause"):
			if title.ach_panel.visible:
				title.ach_panel.visible = false
				title.ach_btn.grab_focus()
				get_viewport().set_input_as_handled()
			elif title.skins_panel.visible:
				title.skins_panel.visible = false
				title.skins_btn.grab_focus()
				get_viewport().set_input_as_handled()
		elif e.is_action_pressed("fullscreen"):
			set_setting("fullscreen", not settings.fullscreen)
		return
	if umod.opened:
		if e.is_action_pressed("umod") or e.is_action_pressed("pause"):
			umod.close()
			get_viewport().set_input_as_handled()
		return
	if mode == "umod" and e.is_action_pressed("umod"):
		umod.toggle()
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("item") and mode == "evil":
		perks.use_item()
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("slot_1"):
		gun.set_tool("gun")
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("slot_2"):
		gun.set_tool("hand")
		get_viewport().set_input_as_handled()
		return
	if mode == "umod" and e.is_action_pressed("slot_3"):
		gun.set_tool("grav")
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("swap"):
		gun.cycle_tool(mode == "umod")
		get_viewport().set_input_as_handled()
		return
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if e is InputEventMouseMotion:
		if captured and not touch:
			player.look(e)
		return
	var mb := e as InputEventMouseButton
	if mb and mb.pressed and not touch:
		if not captured:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			gun.cycle_tool(mode == "umod", -1)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			gun.cycle_tool(mode == "umod", 1)
			get_viewport().set_input_as_handled()
	if e.is_action_pressed("pause"):
		menu.open()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("view"):
		set_setting("third", not settings.third)
	elif e.is_action_pressed("fullscreen"):
		set_setting("fullscreen", not settings.fullscreen)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and menu and mode != "title" and not get_tree().paused and not (touch and touch.editing):
		menu.open()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if touch and touch.back():
			return
		if menu and menu.box.visible:
			menu.close()
		elif umod and umod.opened:
			umod.close()
		elif mode == "title":
			if title.ach_panel.visible:
				title.ach_panel.visible = false
			elif title.skins_panel.visible:
				title.skins_panel.visible = false
			else:
				quit()
		elif menu:
			menu.open()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()


func _process(delta: float) -> void:
	var now := Time.get_ticks_msec()
	var ts := 1.0
	if not vr_on:
		ts = 0.35 if slow_forced else 1.0
		if now < slow_until:
			ts = minf(ts, 0.3)
		if now < stop_until:
			ts = 0.05
	Engine.time_scale = ts
	_post(now)
	if mode == "title" and not vr_on:
		title_a += delta * 0.14
		title_cam.global_position = Vector3(cos(title_a) * 58.0, 24.0 + sin(title_a * 2.0) * 4.0, sin(title_a) * 58.0)
		title_cam.look_at(Vector3(0.0, 5.0, 0.0), Vector3.UP)
		return
	_rescue_tick()
	var s := player.horizontal_speed()
	var studs := s / Hud.STUD
	if studs >= 300.0:
		ach.unlock("speed300")
	if studs >= 500.0:
		ach.unlock("speed500")
	if not player.dead and player.air_t >= 10.0:
		ach.unlock("air10")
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
			perks.reset()
			props.reset()
			coins.reset()
			respawn()
			umod.apply()


func spawn_point() -> Vector3:
	return OLD_MAP + SPAWN if mode == "umod" else SPAWN


func _rescue_tick() -> void:
	var now := Time.get_ticks_msec()
	if rescue_at == 0:
		if player.global_position.y < (-90.0 if mode == "umod" else -16.0) and not player.dead:
			rescue_at = now
			player.input_enabled = false
		return
	var t := (now - rescue_at) / 1000.0
	if t < 0.3:
		flash_c = Color(1.0, 0.96, 0.87, t / 0.3)
		return
	rescue_at = 0
	gun.drop_held()
	var hp0: float = player.hp
	player.respawn(spawn_point(), player.rotation.y)
	player.hp = hp0
	flash_c = Color(1.0, 0.96, 0.87, 1.0)
	if mode == "evil":
		player.hurt(15.0, Vector3.ZERO)
	sfx.play("boing", 0.0, 0.8)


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
	life_parries += 1
	if life_parries >= 10:
		ach.unlock("parry10")
	if what == "punch":
		tutorial.event("parry")
	elif what == "brick":
		tutorial.event("brick")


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
	if ach.count("rings") >= 50:
		ach.unlock("rings50")
	if coins.bank >= 100:
		ach.unlock("bank100")


func _on_ricochet(chain: int, pos: Vector3) -> void:
	hitstop(90 + chain * 40)
	screen_flash(Color(1.0, 0.85, 0.3), 0.18 + chain * 0.08)
	aberr = maxf(aberr, 0.9 + chain * 0.3)
	player.shake = maxf(player.shake, 0.15)
	horde.bump(0.35 + chain * 0.25)
	var t := "RICOCHET!" if chain == 0 else "RICOCHET x%d!!" % (chain + 1)
	horde.sticker.emit(pos, t, Color(1.0, 0.82, 0.25))
	tutorial.event("coin")
	if chain >= 2:
		ach.unlock("trickshot")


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
		env.glow_enabled = not sil and not (vr_on and OS.has_feature("mobile"))
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR if sil else Environment.TONE_MAPPER_FILMIC
		var ov: Material = Look.sil() if sil else null
		for n in gun.parry_nodes:
			if is_instance_valid(n):
				n.material_overlay = ov
		if not sil:
			gun.parry_nodes.clear()
		if not sil and after_sil:
			after_sil = false
			screen_flash(Color(0.85, 1.0, 1.0), 0.55)
			aberr = 1.6
			impact(40)
	flash_c.a = maxf(flash_c.a - dt * 3.5, 0.0)
	aberr = maxf(aberr - dt * 2.5, 0.0)
	if screen != null:
		var m := screen.material as ShaderMaterial
		var spd := 0.0 if mode == "title" else player.velocity.length()
		m.set_shader_parameter("speed", clampf((spd - 25.0) / 70.0, 0.0, 1.0))
		m.set_shader_parameter("aberr", aberr)
		m.set_shader_parameter("impact", 1.0 if now < impact_until else 0.0)
		m.set_shader_parameter("flash", flash_c)
		var low := 0.0 if mode == "title" else clampf((35.0 - player.hp) / 35.0, 0.0, 1.0) * 0.5
		m.set_shader_parameter("desat", 0.75 if player.dead else low)
	fx.update_speed(Vector3.ZERO if mode == "title" else player.velocity)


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
	ach.unlock("oof")
	if touch:
		touch.reset()
	save()


func respawn() -> void:
	life_parries = 0
	gun.drop_held()
	gun.world = world_old if mode == "umod" else world
	player.respawn(spawn_point(), 0.0)
	if vr:
		vr.reset_followers()
	horde.clear_crumbs()


func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	_apply()


func _apply() -> void:
	player.sens = BASE_SENS * float(settings.sens)
	player.pad_sens = float(settings.pad)
	player.base_fov = float(settings.fov)
	player.set_third_person(false if vr_on else bool(settings.third))
	if vr:
		vr.gorilla_on = bool(settings.gorilla)
	if touch:
		touch.stick_slide = bool(settings.stick_slide)
		touch.stick_size = float(settings.stick_size)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(settings.volume), 0.0001)))
	music.volume = float(settings.music)
	var ps1 := bool(settings.ps1)
	RenderingServer.global_shader_parameter_set("ps1_on", 1.0 if ps1 else 0.0)
	RenderingServer.global_shader_parameter_set("ps1_vr", 1.0 if (ps1 and vr_on) else 0.0)
	if screen != null:
		var sm := screen.material as ShaderMaterial
		sm.set_shader_parameter("enabled", ps1)
		sm.set_shader_parameter("levels", 40.0 if vr_on else 32.0)
	view.msaa_3d = Viewport.MSAA_2X if vr_on else (Viewport.MSAA_DISABLED if (ps1 or OS.has_feature("mobile")) else Viewport.MSAA_2X)
	if vr_on:
		if OS.has_feature("mobile"):
			var xri := XRServer.find_interface("OpenXR") as OpenXRInterface
			if xri != null:
				xri.render_target_size_multiplier = 1.0
		else:
			view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			view.scaling_3d_scale = 1.0
		if vr != null and vr.mirror != null:
			vr.mirror.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			vr.mirror.scaling_3d_scale = 1.0
			vr.mirror.msaa_3d = view.msaa_3d
	sun.shadow_enabled = not ps1
	env.fog_density = (0.0026 if vr_on else 0.0035) if ps1 else 0.0011
	if not OS.has_feature("mobile"):
		var wmode := DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != wmode:
			DisplayServer.window_set_mode(wmode)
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
