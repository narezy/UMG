extends Control

const MOVE := Color(0.45, 0.8, 1.0)
const COMBAT := Color(1.0, 0.5, 0.4)
const TOOL := Color(1.0, 0.85, 0.3)
const OTHER := Color(0.78, 0.76, 0.95)
const BODY := Color(0.2, 0.21, 0.26)
const KEYS := {
	"W": ["forward", MOVE], "A": ["left", MOVE], "S": ["back", MOVE], "D": ["right", MOVE],
	"Space": ["jump", MOVE], "Ctrl": ["slide", MOVE], "C": ["slide", MOVE], "Shift": ["dash", MOVE],
	"Q": ["hook L", TOOL], "E": ["hook R", TOOL], "G": ["coin", TOOL],
	"F": ["kick", COMBAT], "1": ["gun", COMBAT], "2": ["hands", COMBAT], "3": ["grav gun", COMBAT],
	"R": ["inspect", OTHER], "X": ["item", TOOL], "V": ["camera", OTHER], "Tab": ["umod", OTHER], "Esc": ["pause", OTHER], "F11": ["fullscreen", OTHER],
}
const ROWS := [
	[["Esc", 1.0], ["", 0.5], ["1", 1.0], ["2", 1.0], ["3", 1.0], ["4", 1.0], ["5", 1.0], ["", 0.5], ["F11", 1.0]],
	[["Tab", 1.5], ["Q", 1.0], ["W", 1.0], ["E", 1.0], ["R", 1.0], ["T", 1.0], ["Y", 1.0], ["U", 1.0]],
	[["Caps", 1.75], ["A", 1.0], ["S", 1.0], ["D", 1.0], ["F", 1.0], ["G", 1.0], ["H", 1.0], ["J", 1.0]],
	[["Shift", 2.25], ["Z", 1.0], ["X", 1.0], ["C", 1.0], ["V", 1.0], ["B", 1.0], ["N", 1.0]],
	[["Ctrl", 1.5], ["Alt", 1.25], ["Space", 5.25]],
]
const U := 60.0
const GAP := 6.0

var pad := false
var font: Font


func _ready() -> void:
	custom_minimum_size = Vector2(1060, 430)
	font = get_theme_default_font()


func _draw() -> void:
	if pad:
		_gamepad()
	else:
		_keyboard()
	_legend()


func _text(pos: Vector2, text: String, size: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos, text, align, width, size, c)


func _center_text(center: Vector2, text: String, size: int, c: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_text(center + Vector2(-w * 0.5, size * 0.35), text, size, c)


func _box(r: Rect2, c: Color, radius: int, border := Color(0, 0, 0, 0), bw := 0) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	if bw > 0:
		s.border_color = border
		s.set_border_width_all(bw)
	draw_style_box(s, r)


func _key(r: Rect2, label: String) -> void:
	var used: bool = KEYS.has(label)
	var c: Color = KEYS[label][1] if used else Color(1, 1, 1)
	_box(Rect2(r.position + Vector2(0, 5), r.size), Color(0, 0, 0, 0.45), 9)
	if used:
		_box(r, c.darkened(0.62), 9, c, 2)
		_center_text(r.position + Vector2(r.size.x * 0.5, 20), label, 19 if label.length() < 4 else 15, Color.WHITE)
		_center_text(r.position + Vector2(r.size.x * 0.5, r.size.y - 14), KEYS[label][0], 12, c.lightened(0.25))
	else:
		_box(r, Color(1, 1, 1, 0.06), 9, Color(1, 1, 1, 0.1), 1)
		_center_text(r.get_center(), label, 15, Color(1, 1, 1, 0.22))


func _keyboard() -> void:
	var y := 10.0
	for row: Array in ROWS:
		var x := 10.0
		for k: Array in row:
			var w: float = U * float(k[1]) + GAP * (float(k[1]) - 1.0)
			if k[0] != "":
				_key(Rect2(x, y, w, U - 4.0), k[0])
			x += w + GAP
		y += U + GAP
	_mouse(Vector2(620, 40))


func _mouse(o: Vector2) -> void:
	var body := Rect2(o, Vector2(150, 230))
	_box(Rect2(o + Vector2(0, 6), body.size), Color(0, 0, 0, 0.45), 75)
	_box(body, BODY, 75, Color(1, 1, 1, 0.18), 2)
	var lmb := Rect2(o + Vector2(8, 8), Vector2(62, 96))
	var rmb := Rect2(o + Vector2(80, 8), Vector2(62, 96))
	_box(lmb, COMBAT.darkened(0.6), 40, COMBAT, 2)
	_box(rmb, COMBAT.darkened(0.6), 40, COMBAT, 2)
	_center_text(lmb.get_center(), "L", 20, Color.WHITE)
	_center_text(rmb.get_center(), "R", 20, Color.WHITE)
	var wheel := Rect2(o + Vector2(66, 30), Vector2(18, 44))
	_box(wheel, TOOL.darkened(0.55), 8, TOOL, 2)
	var side1 := Rect2(o + Vector2(-8, 120), Vector2(12, 34))
	var side2 := Rect2(o + Vector2(-8, 160), Vector2(12, 34))
	_box(side1, TOOL.darkened(0.55), 4, TOOL, 2)
	_box(side2, COMBAT.darkened(0.55), 4, COMBAT, 2)
	var lx := o.x + 190.0
	_callout(Vector2(lmb.get_center().x, lmb.position.y), Vector2(lx, o.y - 24), "left click", "shoot · punch", COMBAT, true)
	_callout(Vector2(rmb.end.x, rmb.get_center().y), Vector2(lx, rmb.get_center().y), "right click", "shotgun · punch", COMBAT)
	_callout(Vector2(wheel.get_center().x, wheel.end.y), Vector2(lx, o.y + 118), "wheel", "switch weapon · click: coin", TOOL, true)
	_callout(Vector2(side1.end.x, side1.get_center().y), Vector2(lx, side1.get_center().y + 22), "side button 1", "hook R", TOOL)
	_callout(Vector2(side2.end.x, side2.get_center().y), Vector2(lx, side2.get_center().y + 42), "side button 2", "kick", COMBAT)


func _callout(from: Vector2, at: Vector2, head: String, body: String, c: Color, vert := false) -> void:
	var left := at.x < from.x
	var anchor := at + Vector2(-8.0 if not left else 8.0, 0.0)
	var pts: PackedVector2Array
	if vert:
		pts = PackedVector2Array([from, Vector2(from.x, anchor.y), anchor])
	else:
		var mid := Vector2(from.x + (anchor.x - from.x) * 0.5, from.y)
		pts = PackedVector2Array([from, mid, Vector2(mid.x, anchor.y), anchor])
	draw_polyline(pts, Color(c.r, c.g, c.b, 0.6), 2.0)
	draw_circle(from, 3.0, c)
	if left:
		var hw := font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var bw := font.get_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		_text(Vector2(at.x - hw, at.y - 4), head, 15, Color(1, 1, 1, 0.55))
		_text(Vector2(at.x - bw, at.y + 16), body, 17, c.lightened(0.2))
	else:
		_text(Vector2(at.x, at.y - 4), head, 15, Color(1, 1, 1, 0.55))
		_text(Vector2(at.x, at.y + 16), body, 17, c.lightened(0.2))


func _gamepad() -> void:
	var c := Vector2(size.x * 0.5, 215)
	for g: Vector2 in [c + Vector2(-150, 55), c + Vector2(150, 55)]:
		draw_circle(g + Vector2(0, 6), 92.0, Color(0, 0, 0, 0.4))
		draw_circle(g, 92.0, BODY)
	_box(Rect2(c + Vector2(-210, -85), Vector2(420, 160)), BODY, 70)
	var lt := Rect2(c + Vector2(-185, -150), Vector2(64, 34))
	var rt := Rect2(c + Vector2(121, -150), Vector2(64, 34))
	var lb := Rect2(c + Vector2(-200, -108), Vector2(110, 20))
	var rb := Rect2(c + Vector2(90, -108), Vector2(110, 20))
	_box(lt, TOOL.darkened(0.55), 10, TOOL, 2)
	_box(rt, COMBAT.darkened(0.55), 10, COMBAT, 2)
	_box(lb, TOOL.darkened(0.55), 8, TOOL, 2)
	_box(rb, COMBAT.darkened(0.55), 8, COMBAT, 2)
	_center_text(lt.get_center(), "LT", 15, Color.WHITE)
	_center_text(rt.get_center(), "RT", 15, Color.WHITE)
	_center_text(lb.get_center(), "LB", 13, Color.WHITE)
	_center_text(rb.get_center(), "RB", 13, Color.WHITE)
	var ls := c + Vector2(-125, -20)
	var rs := c + Vector2(65, 50)
	for s: Vector2 in [ls, rs]:
		draw_circle(s, 32.0, Color(0.1, 0.1, 0.13))
		draw_circle(s, 24.0, MOVE.darkened(0.5) if s == ls else COMBAT.darkened(0.5))
		draw_arc(s, 24.0, 0.0, TAU, 32, MOVE if s == ls else COMBAT, 2.0)
	var dp := c + Vector2(-65, 50)
	_box(Rect2(dp + Vector2(-30, -10), Vector2(60, 20)), Color(0.1, 0.1, 0.13), 4, TOOL, 2)
	_box(Rect2(dp + Vector2(-10, -30), Vector2(20, 60)), Color(0.1, 0.1, 0.13), 4, TOOL, 2)
	var fb := c + Vector2(125, -20)
	var faces := [["Y", Vector2(0, -30), Color(1.0, 0.85, 0.25)], ["B", Vector2(30, 0), Color(1.0, 0.35, 0.3)],
		["A", Vector2(0, 30), Color(0.4, 0.9, 0.4)], ["X", Vector2(-30, 0), Color(0.35, 0.6, 1.0)]]
	for f: Array in faces:
		var p: Vector2 = fb + (f[1] as Vector2)
		draw_circle(p, 15.0, (f[2] as Color).darkened(0.45))
		draw_arc(p, 15.0, 0.0, TAU, 24, f[2], 2.0)
		_center_text(p, f[0], 15, Color.WHITE)
	var back := c + Vector2(-32, -35)
	var start := c + Vector2(32, -35)
	draw_circle(back, 9.0, OTHER.darkened(0.5))
	draw_circle(start, 9.0, OTHER.darkened(0.5))
	var lx := c.x - 330.0
	var rx := c.x + 330.0
	_callout(Vector2(lt.position.x, lt.get_center().y), Vector2(lx, c.y - 150), "LT", "hook R", TOOL)
	_callout(Vector2(lb.position.x, lb.get_center().y), Vector2(lx, c.y - 100), "LB", "hook L", TOOL)
	_callout(back, Vector2(lx, c.y - 50), "back", "umod menu", OTHER)
	_callout(ls, Vector2(lx, c.y), "left stick", "move · click: item", MOVE)
	_callout(dp, Vector2(lx, c.y + 50), "d-pad", "up coin · down inspect", TOOL)
	_callout(dp + Vector2(0, 20), Vector2(lx, c.y + 100), "d-pad", "left gun · right hands", COMBAT)
	_callout(Vector2(rt.end.x, rt.get_center().y), Vector2(rx, c.y - 150), "RT", "shoot · punch", COMBAT)
	_callout(Vector2(rb.end.x, rb.get_center().y), Vector2(rx, c.y - 108), "RB", "shotgun · punch", COMBAT)
	_callout(start + Vector2(0, -9), Vector2(rx, c.y - 66), "start", "pause", OTHER, true)
	_callout(fb + Vector2(15, -30), Vector2(rx, c.y - 28), "Y", "camera", OTHER)
	_callout(fb + Vector2(45, 0), Vector2(rx, c.y + 10), "B", "slide", MOVE)
	_callout(fb + Vector2(15, 30), Vector2(rx, c.y + 48), "A", "jump", MOVE)
	_callout(fb + Vector2(-30, 15), Vector2(rx, c.y + 86), "X", "dash", MOVE, true)
	_callout(rs + Vector2(32, 0), Vector2(rx, c.y + 124), "right stick", "look · click: kick", COMBAT)


func _legend() -> void:
	var x := 14.0
	var y := size.y - 14.0
	for it: Array in [["movement", MOVE], ["combat", COMBAT], ["hook and coins", TOOL], ["other", OTHER]]:
		_box(Rect2(x, y - 14, 16, 16), (it[1] as Color).darkened(0.5), 4, it[1], 2)
		_text(Vector2(x + 24, y), it[0], 16, Color(1, 1, 1, 0.7))
		x += 32.0 + font.get_string_size(it[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 20.0
