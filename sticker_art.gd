extends Control

const INK := Color(0.09, 0.08, 0.13)
const FS := 62

var text := ""
var color := Color(1.0, 0.84, 0.3)
var shape := "burst"
var seed_v := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _box() -> Vector2:
	var ts := get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FS)
	return Vector2(ts.x + 110.0, 168.0)


func _parts(w: float, h: float, grow: float) -> Array:
	var out := []
	match shape:
		"burst":
			var n := 22
			var poly := PackedVector2Array()
			for i in n:
				var a := TAU * i / n + seed_v
				var r := 1.0 if i % 2 == 0 else 0.72 + 0.06 * sin(i * 1.7 + seed_v * 3.0)
				var v := Vector2(cos(a) * w * 0.62, sin(a) * h * 0.72) * r
				poly.append(v + v.normalized() * grow)
			out.append(["poly", poly])
		"cloud":
			for i in 8:
				var a := TAU * i / 8.0 + seed_v * 0.3
				out.append(["circle", Vector2(cos(a) * w * 0.36, sin(a) * h * 0.26), h * 0.3 + grow])
			out.append(["circle", Vector2.ZERO, h * 0.38 + grow])
			out.append(["rect", Rect2(-w * 0.36 - grow, -h * 0.26 - grow, w * 0.72 + grow * 2.0, h * 0.52 + grow * 2.0)])
		_:
			out.append(["pill", Rect2(-w * 0.5 - grow, -h * 0.32 - grow, w + grow * 2.0, h * 0.64 + grow * 2.0)])
	return out


func _fill(parts: Array, at: Vector2, c: Color) -> void:
	for part: Array in parts:
		match String(part[0]):
			"poly":
				var pts := PackedVector2Array()
				for v: Vector2 in part[1]:
					pts.append(v + at)
				draw_colored_polygon(pts, c)
			"circle":
				draw_circle((part[1] as Vector2) + at, part[2], c, true, -1.0, true)
			"rect":
				var r: Rect2 = part[1]
				draw_rect(Rect2(r.position + at, r.size), c)
			"pill":
				var r: Rect2 = part[1]
				var sb := StyleBoxFlat.new()
				sb.bg_color = c
				sb.set_corner_radius_all(int(r.size.y * 0.5))
				draw_style_box(sb, Rect2(r.position + at, r.size))


func _draw() -> void:
	var font := get_theme_default_font()
	var c := size * 0.5 - Vector2(4, 6)
	var b := _box()
	var outer := _parts(b.x, b.y, 14.0)
	_fill(outer, c + Vector2(7, 11), Color(0, 0, 0, 0.3))
	_fill(outer, c, Color(1, 1, 1))
	_fill(_parts(b.x, b.y, 0.0), c, color)
	var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FS)
	draw_string(font, c + Vector2(-ts.x * 0.5, FS * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FS, INK)
