extends RefCounted

const SHADER := preload("res://ps1.gdshader")

static var tex: ImageTexture
static var world_mat: ShaderMaterial
static var flat_mat: ShaderMaterial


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
	return world_mat


static func flat() -> ShaderMaterial:
	if flat_mat == null:
		flat_mat = ShaderMaterial.new()
		flat_mat.shader = SHADER
		flat_mat.set_shader_parameter("use_tex", false)
	return flat_mat


static func paint(mi: GeometryInstance3D, c: Color, glow := 0.0) -> void:
	mi.set_instance_shader_parameter("tint", c)
	if glow > 0.0:
		mi.set_instance_shader_parameter("glow", glow)
