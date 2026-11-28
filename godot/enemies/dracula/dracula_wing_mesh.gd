# Dracula form 3 wing mesh (docs/enemies/DRA3.md "RE pass 3": wing mesh 0x822899d0 and the state 0 grow-in mesh 0x8228b070). DRA3_wing.dds (256 x 192, a left wing) is cut into 6
# triangles per wing (a 4-triangle fan about C = (48, 160) and a 2-triangle strip), points in texture pixels with y up, position (s x, y), UV (1 - x / A, 1 - y / B)
# (wing 0 = left, s = -1; wing 1 = right, s = +1, mirrored). The two sway oscillators (+0xf68c / +0xf698) fold the fan and roll the whole wing about P; vertex colours are grey
# for the folded vertices. The node sits at P (y up in the exe, the screen y is -y'). Layer 3, behind the body parts, normal blend.
# Grey vertices (RE pass 7 W, CONFIRMED, listing 0x8228a1xx..0x8228a7dc): g = clamp(255 - 800 |sway1|, 0, 255); triangle 0's 3rd vertex; closing side (w 0: a < 0, w 1: a > 0) triangles 1..3 2nd + 3rd;
# opening side triangle 1's 2nd only, triangles 2 / 3 all white; C and the strip white. The 3 / 3.75 factor is radians (0x8228e308 = vector sin / cos, 2/pi range reduction).
class_name DraculaWingMesh extends Node2D

const A := 256.0
const B := 192.0
const D10 := 0.1745329
const D5 := 0.0872665
const SRC := [Vector2(48, 0), Vector2(160, 0), Vector2(A, 48), Vector2(A, B), Vector2(48, B)]   # fan outline points (texture px, y up)

var tex: Texture2D = null
var sway1 := 0.0          # +0xf68c: folds the membrane
var sway2 := 0.0          # +0xf698: rolls the whole wing
var growing := false      # state 0 (0x8228b070)
var k1 := 0.0             # +0xf6a8
var k2 := 0.0             # +0xf6ac

func _ready() -> void:
	tex = DraculaFx.tex("dra3_wing")
	z_index = 0

static func _rot(p: Vector2, c: Vector2, a: float) -> Vector2:   # counter-clockwise in y-up
	var d := p - c
	var cs := cos(a)
	var sn := sin(a)
	return c + Vector2(d.x * cs - d.y * sn, d.x * sn + d.y * cs)

static func _pos(p: Vector2, s: float) -> Vector2:
	return Vector2(s * p.x, p.y)

static func _uv(p: Vector2) -> Vector2:
	return Vector2(1.0 - p.x / A, 1.0 - p.y / B)

## The six triangles of wing w as [[p0, p1, p2], [c0, c1, c2], [uv0, uv1, uv2]] (y-up positions about P, before the whole-wing roll).
func triangles(w: int, sw: float) -> Array:
	var s := -1.0 if w == 0 else 1.0
	var out := []
	var cs := Vector2(48, B - 32.0)
	var c := _pos(cs, s)
	var white := Color.WHITE
	var g := clampf(255.0 - 800.0 * absf(sw), 0.0, 255.0) / 255.0
	var grey := Color(g, g, g, 1.0)
	if growing:
		var kk := k1 * k2
		out.append([[c * k1, _pos(SRC[0], s) * kk, _pos(SRC[1], s) * kk], [white, white, white], [_uv(cs), _uv(SRC[0]), _uv(SRC[1])]])
		out.append([[c * k1, _pos(SRC[1], s) * kk, _pos(SRC[2], s) * kk], [white, white, white], [_uv(cs), _uv(SRC[1]), _uv(SRC[2])]])
		out.append([[c * k1, _pos(SRC[2], s) * kk, _pos(SRC[3], s) * kk], [white, white, white], [_uv(cs), _uv(SRC[2]), _uv(SRC[3])]])
		out.append([[c * k1, _pos(SRC[3], s) * kk, _pos(SRC[4], s) * kk], [white, white, white], [_uv(cs), _uv(SRC[3]), _uv(SRC[4])]])
	else:
		var a := -s * sw
		if w == 0 and a > 0.0:
			a += absf(sw) * D10
		elif w == 1 and a < 0.0:
			a -= absf(sw) * D10
		var prev := _pos(SRC[0], s)
		var v := _rot(_pos(SRC[1], s), c, a)
		out.append([[c, prev, v], [white, white, grey], [_uv(cs), _uv(SRC[0]), _uv(SRC[1])]])
		var sp := 1.0 if w == 0 else -1.0
		for k in range(1, 4):
			var second := v
			var opening := (w == 0 and a >= 0.0) or (w == 1 and a <= 0.0)
			if opening:
				a += sp * absf(2.0 * sw) * D10
				if k == 1:
					a += sp * absf(2.0 * sw) * D5
			var m := 3.75 if k == 2 else 3.0
			v = _rot(_pos(SRC[k + 1], s), c, a)
			v = _rot(v, Vector2.ZERO, m * s * sw)
			v = Vector2(roundf(v.x), roundf(v.y))
			# RE pass 7 W (CONFIRMED): closing side tri 1..3 = 2nd + 3rd vertex grey; opening side tri 1 = 2nd grey only (it is triangle 0's grey 3rd vertex), tri 2 / 3 all white
			var cols := [white, grey, grey]
			if opening:
				cols = [white, grey, white] if k == 1 else [white, white, white]
			out.append([[c, second, v], cols, [_uv(cs), _uv(SRC[k]), _uv(SRC[k + 1])]])
	var k1_ := k1 if growing else 1.0
	var s0 := Vector2(0, B)
	var s1 := Vector2(0, 0)
	var s2 := Vector2(48, 0)
	var s3 := Vector2(48, B)
	out.append([[_pos(s0, s) * k1_, _pos(s1, s) * k1_, _pos(s2, s) * k1_], [white, white, white], [_uv(s0), _uv(s1), _uv(s2)]])
	out.append([[_pos(s0, s) * k1_, _pos(s2, s) * k1_, _pos(s3, s) * k1_], [white, white, white], [_uv(s0), _uv(s2), _uv(s3)]])
	return out

func _draw() -> void:
	if tex == null:
		return
	for w in 2:
		var s := -1.0 if w == 0 else 1.0
		var roll := 0.0 if growing else s * sway2
		for t in triangles(w, sway1):
			var pts := PackedVector2Array()
			for p in t[0]:
				var q: Vector2 = _rot(p, Vector2.ZERO, roll) if roll != 0.0 else p
				pts.append(Vector2(q.x, -q.y))
			if _area(pts) == 0.0:
				continue
			draw_polygon(pts, PackedColorArray(t[1]), PackedVector2Array(t[2]), tex)

static func _area(p: PackedVector2Array) -> float:
	return (p[1] - p[0]).cross(p[2] - p[0])
