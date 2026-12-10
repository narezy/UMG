extends RefCounted

const SHADER := preload("res://ps1.gdshader")
const GLOW := preload("res://fxglow.gdshader")

static var tex: ImageTexture
static var world_mat: ShaderMaterial
static var flat_mat: ShaderMaterial
static var sil_mat: StandardMaterial3D
static var _cache := {}


static func sil() -> StandardMaterial3D:
	if sil_mat == null:
		sil_mat = StandardMaterial3D.new()
		sil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sil_mat.albedo_color = Color.WHITE
		sil_mat.no_depth_test = true
		sil_mat.render_priority = 50
	return sil_mat


static func checker() -> ImageTexture:
	if tex:
		return tex
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var a := Color(0.96, 0.96, 0.96)
	var b := Color(0.78, 0.79, 0.81)
	for y in n:
		for x in n:
			var c := a if ((x >> 4) + (y >> 4)) % 2 == 0 else b
			if (x & 15) == 0 or (y & 15) == 0:
				c = c.darkened(0.1)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	tex = ImageTexture.create_from_image(img)
	return tex


static func world() -> ShaderMaterial:
	if world_mat == null:
		world_mat = ShaderMaterial.new()
		world_mat.shader = SHADER
		world_mat.set_shader_parameter("tex", checker())
		world_mat.set_shader_parameter("use_tex", true)
		world_mat.set_meta("shared", true)
	return world_mat


static func flat() -> ShaderMaterial:
	if flat_mat == null:
		flat_mat = ShaderMaterial.new()
		flat_mat.shader = SHADER
		flat_mat.set_shader_parameter("use_tex", false)
		flat_mat.set_meta("shared", true)
	return flat_mat


static func paint(mi: GeometryInstance3D, c: Color, glow := 0.0) -> void:
	var cur := mi.material_override as ShaderMaterial
	var use_tex := cur != null and bool(cur.get_shader_parameter("use_tex"))
	var key := "%d|%d|%d" % [1 if use_tex else 0, c.to_rgba32(), roundi(glow * 100.0)]
	var mat: ShaderMaterial = _cache.get(key)
	if mat == null:
		mat = ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("use_tex", use_tex)
		if use_tex:
			mat.set_shader_parameter("tex", checker())
		mat.set_shader_parameter("tint", c)
		mat.set_shader_parameter("glow", glow)
		mat.set_meta("shared", true)
		_cache[key] = mat
	mi.material_override = mat


static func glow(c: Color, g := 0.0) -> ShaderMaterial:
	var key := "glow|%d|%d" % [c.to_rgba32(), roundi(g * 100.0)]
	var mat: ShaderMaterial = _cache.get(key)
	if mat == null:
		mat = ShaderMaterial.new()
		mat.shader = GLOW
		mat.set_shader_parameter("tint", c)
		mat.set_shader_parameter("glow", g)
		mat.set_meta("shared", true)
		_cache[key] = mat
	return mat


static func param(mi: GeometryInstance3D, key: String, val: Variant) -> void:
	var m := mi.material_override as ShaderMaterial
	if m == null:
		return
	if m.get_meta("shared", false):
		m = m.duplicate() as ShaderMaterial
		m.set_meta("shared", false)
		mi.material_override = m
	m.set_shader_parameter(key, val)
