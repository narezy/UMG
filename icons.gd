extends Control

const UI := preload("res://ui.gd")

var id := ""
var accent := UI.YELLOW


func _ready() -> void:
	custom_minimum_size = Vector2(130, 130)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _poly(pts: Array, fill: Color, w := 4.0) -> void:
	var p := PackedVector2Array()
	for v: Vector2 in pts:
		p.append(_t(v))
	draw_colored_polygon(p, fill)
	var c := p.duplicate()
	c.append(p[0])
	draw_polyline(c, UI.INK, w * _k(), true)


func _circ(at: Vector2, r: float, fill: Color) -> void:
	draw_circle(_t(at), _s(r) + 3.0 * _k(), UI.INK)
	draw_circle(_t(at), _s(r), fill)


func _line(a: Vector2, b: Vector2, w: float, c := UI.INK) -> void:
	if c != UI.INK:
		draw_line(_t(a), _t(b), UI.INK, (w + 5.0) * _k(), true)
		draw_circle(_t(a), (w + 5.0) * 0.5 * _k(), UI.INK)
		draw_circle(_t(b), (w + 5.0) * 0.5 * _k(), UI.INK)
	draw_line(_t(a), _t(b), c, w * _k(), true)
	draw_circle(_t(a), w * 0.5 * _k(), c)
	draw_circle(_t(b), w * 0.5 * _k(), c)


func _k() -> float:
	return minf(size.x, size.y) / 100.0


func _rect(r: Rect2, fill: Color) -> void:
	_poly([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], fill)


func _t(v: Vector2) -> Vector2:
	var k := minf(size.x, size.y) / 100.0
	return (size - Vector2(100, 100) * k) * 0.5 + v * k


func _s(r: float) -> float:
	return r * minf(size.x, size.y) / 100.0


func _heart(at: Vector2, s: float, fill: Color) -> void:
	var pts := []
	for i in 24:
		var t := TAU * i / 24.0
		var x := 16.0 * pow(sin(t), 3.0)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(at + Vector2(x, y) * s)
	_poly(pts, fill)


func _bolt(at: Vector2, s: float, fill: Color) -> void:
	var b := [Vector2(4, -30), Vector2(-14, 4), Vector2(-2, 4), Vector2(-8, 30), Vector2(14, -6), Vector2(2, -6), Vector2(10, -30)]
	_poly(b.map(func(v: Vector2) -> Vector2: return at + v * s), fill)


func _bullet(at: Vector2, s: float, fill: Color, ang := 0.0) -> void:
	var b := [Vector2(-6, 18), Vector2(-6, -6), Vector2(-4, -14), Vector2(0, -19), Vector2(4, -14), Vector2(6, -6), Vector2(6, 18)]
	_poly(b.map(func(v: Vector2) -> Vector2: return at + v.rotated(ang) * s), fill)


func _boot(at: Vector2, s: float, fill: Color) -> void:
	var b := [Vector2(-14, -26), Vector2(6, -26), Vector2(6, 2), Vector2(26, 10), Vector2(26, 22), Vector2(-14, 22)]
	_poly(b.map(func(v: Vector2) -> Vector2: return at + v * s), fill)
	_line(at + Vector2(-14, 14) * s, at + Vector2(26, 14) * s, 4.0)


func _bomb(at: Vector2, s: float) -> void:
	_line(at + Vector2(10, -16) * s, at + Vector2(20, -28) * s, 5.0)
	_circ(at + Vector2(22, -30) * s, 5.0 * s, UI.YELLOW)
	_circ(at, 22.0 * s, UI.NIGHT)
	_circ(at + Vector2(-8, -8) * s, 4.0 * s, UI.PAPER)


func _burst_at(at: Vector2, r: float, fill: Color) -> void:
	var pts := []
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(at + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.6))
	_poly(pts, fill)


func _speed(at: Vector2) -> void:
	for i in 3:
		_line(at + Vector2(-34, -12 + i * 12), at + Vector2(-18 + i * 4, -12 + i * 12), 5.0)


func _draw() -> void:
	var c := Vector2(50, 52)
	match id:
		"sprinter":
			_speed(c + Vector2(-2, 6))
			_boot(c + Vector2(8, 0), 1.0, UI.RED)
		"dasher":
			_bolt(c + Vector2(-10, 0), 1.1, UI.YELLOW)
			_bolt(c + Vector2(16, 6), 0.8, UI.SKY)
		"bunny":
			_poly([c + Vector2(-26, 30), c + Vector2(-26, 10), c + Vector2(-12, 10), c + Vector2(-12, 30)], UI.PINK)
			_poly([c + Vector2(-6, 30), c + Vector2(-6, -6), c + Vector2(8, -6), c + Vector2(8, 30)], UI.PINK)
			_poly([c + Vector2(14, 30), c + Vector2(14, -22), c + Vector2(28, -22), c + Vector2(28, 30)], UI.PINK)
			_poly([c + Vector2(21, -40), c + Vector2(10, -26), c + Vector2(32, -26)], UI.GREEN)
		"tank":
			_heart(c, 2.2, UI.RED)
			var q := c + Vector2(0, -2)
			_poly([q + Vector2(-4, -14), q + Vector2(4, -14), q + Vector2(4, -4), q + Vector2(14, -4), q + Vector2(14, 4), q + Vector2(4, 4),
				q + Vector2(4, 14), q + Vector2(-4, 14), q + Vector2(-4, 4), q + Vector2(-14, 4), q + Vector2(-14, -4), q + Vector2(-4, -4)], UI.PAPER)
		"vampire":
			_poly([c + Vector2(-34, -16), c + Vector2(34, -16), c + Vector2(30, 6), c + Vector2(-30, 6)], UI.PAPER)
			_poly([c + Vector2(-22, 6), c + Vector2(-12, 6), c + Vector2(-17, 26)], UI.PAPER)
			_poly([c + Vector2(12, 6), c + Vector2(22, 6), c + Vector2(17, 26)], UI.PAPER)
			_poly([c + Vector2(26, 26), c + Vector2(32, 38), c + Vector2(26, 44), c + Vector2(20, 38)], UI.RED)
		"trigger":
			for i in 3:
				_bullet(c + Vector2(-20 + i * 20, 4), 1.2, UI.YELLOW)
		"boots":
			_burst_at(c + Vector2(18, 16), 18.0, UI.YELLOW)
			_boot(c + Vector2(-6, -2), 1.0, Color(0.55, 0.58, 0.66))
		"rope":
			_line(c + Vector2(-36, 34), c + Vector2(-20, 18), 6.0, UI.ORANGE)
			_line(c + Vector2(-20, 18), c + Vector2(-8, 26), 6.0, UI.ORANGE)
			_line(c + Vector2(-8, 26), c + Vector2(4, 8), 6.0, UI.ORANGE)
			_line(c + Vector2(4, 8), c + Vector2(4, -30), 8.0, UI.SKY)
			_line(c + Vector2(4, -30), c + Vector2(-14, -16), 7.0, UI.SKY)
			_line(c + Vector2(4, -30), c + Vector2(22, -16), 7.0, UI.SKY)
			_line(c + Vector2(4, -30), c + Vector2(4, -40), 7.0, UI.SKY)
		"pyro":
			_poly([c + Vector2(0, -38), c + Vector2(22, -6), c + Vector2(20, 22), c + Vector2(0, 34), c + Vector2(-20, 22), c + Vector2(-22, -2), c + Vector2(-10, 4)], UI.ORANGE)
			_poly([c + Vector2(0, -6), c + Vector2(10, 14), c + Vector2(0, 26), c + Vector2(-10, 14)], UI.YELLOW)
		"midas":
			_circ(c, 30.0, UI.YELLOW)
			_circ(c, 20.0, UI.ORANGE.lightened(0.3))
			_line(c + Vector2(0, -12), c + Vector2(0, 12), 6.0)
		"shells":
			for i in 3:
				var at := c + Vector2(-22 + i * 22, 0)
				_rect(Rect2(at + Vector2(-8, -24), Vector2(16, 34)), UI.RED)
				_rect(Rect2(at + Vector2(-9, 10), Vector2(18, 12)), UI.YELLOW)
		"shield":
			_poly([c + Vector2(0, -36), c + Vector2(30, -24), c + Vector2(26, 10), c + Vector2(0, 36), c + Vector2(-26, 10), c + Vector2(-30, -24)], UI.SKY)
			_poly([c + Vector2(0, -22), c + Vector2(16, -14), c + Vector2(14, 6), c + Vector2(0, 20), c + Vector2(-14, 6), c + Vector2(-16, -14)], UI.PAPER)
		"boom":
			_burst_at(c + Vector2(8, -8), 26.0, UI.ORANGE)
			_bullet(c + Vector2(-14, 14), 1.3, UI.YELLOW, -0.7)
		"bounce":
			_line(c + Vector2(-30, 20), c + Vector2(0, -20), 4.0, UI.SKY)
			_line(c + Vector2(0, -20), c + Vector2(30, 20), 4.0, UI.SKY)
			_bullet(c + Vector2(-26, 22), 1.0, UI.YELLOW, 0.6)
			_circ(c + Vector2(30, 22), 8.0, UI.RED)
		"slug":
			_bullet(c, 2.0, UI.ORANGE)
		"nuke", "nukes":
			if id == "nukes":
				_bomb(c + Vector2(-20, 14), 0.7)
				_bomb(c + Vector2(22, 14), 0.7)
				_bomb(c + Vector2(0, -10), 0.8)
			else:
				_bomb(c + Vector2(-4, 6), 1.1)
		"slowmo":
			_circ(c, 32.0, UI.PAPER)
			_line(c, c + Vector2(0, -22), 5.0)
			_line(c, c + Vector2(16, 6), 5.0)
			_circ(c, 4.0, UI.RED)
		"life":
			_heart(c + Vector2(0, -4), 2.0, UI.GREEN)
			draw_string(get_theme_default_font(), _t(c + Vector2(-18, 8)), "1UP", HORIZONTAL_ALIGNMENT_LEFT, -1, int(_s(18)), UI.INK)
		"drone":
			_line(c + Vector2(-34, -20), c + Vector2(34, -20), 5.0)
			_line(c + Vector2(0, -20), c + Vector2(0, -8), 5.0)
			_rect(Rect2(c + Vector2(-22, -8), Vector2(44, 26)), UI.PURPLE)
			_circ(c + Vector2(0, 6), 7.0, UI.RED)
			_line(c + Vector2(-10, 18), c + Vector2(-16, 30), 5.0)
			_line(c + Vector2(10, 18), c + Vector2(16, 30), 5.0)
		"gigakick":
			_burst_at(c + Vector2(10, 8), 32.0, UI.RED)
			_boot(c + Vector2(-4, -4), 0.9, UI.YELLOW)
		"chain":
			var pts := [c + Vector2(-34, 20), c + Vector2(-10, -18), c + Vector2(10, 16), c + Vector2(34, -20)]
			for i in 3:
				_line(pts[i], pts[i + 1], 6.0, UI.SKY)
			for p: Vector2 in pts:
				_circ(p, 8.0, UI.YELLOW)
		_:
			_circ(c, 28.0, accent)
