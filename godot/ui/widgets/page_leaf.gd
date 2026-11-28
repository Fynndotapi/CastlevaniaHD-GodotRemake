# Page-flip object ("leaf", exe ctor 0x823d8a48, points 0x823d8e40, direction change 0x823d8cf0, advance 0x823d9758; docs/menus/shared-widgets.md section 1).
# t 0..1, dir 0 / 1; tau = t (dir 1) or 1 - t (dir 0) is the turn progress, tau 1 = rest (dir 0 flat left, dir 1 flat right). A turn lasts 0.8 s (1.25 / s).
# The 5 curve points (page-width units, mirrored for dir 0) move 0.4 of the way to their targets every 60 Hz frame; targets come from tables A / B
# (HD layout, flag [0x8291d94e] != 0: the layout V's captures show), one cubic Bezier of 4 keys per point.
class_name PageLeaf extends RefCounted
const SPEED := 1.25
const FOLLOW := 0.4
const FPS := 60.0
const A: Array = [
	[Vector2(-1, 0), Vector2(-0.3, 0.15), Vector2(0.4, 0.3), Vector2(0.6, 0.3)],
	[Vector2(-0.8, 0), Vector2(0, 0.25), Vector2(0.6, 0.2), Vector2(0.7, 0.15)],
	[Vector2(-0.5, 0.05), Vector2(0.3, 0.2), Vector2(0.4, 0.1), Vector2(0.5, 0.1)],
	[Vector2(-0.1, 0.1), Vector2(0.1, 0.1), Vector2(0.1, 0.15), Vector2(0.1, 0.1)],
	[Vector2(0, 0.05), Vector2(0, 0.05), Vector2(0, 0.05), Vector2(0, 0.05)],
]
const B: Array = [
	[Vector2(0.6, 0.3), Vector2(0.9, 0.2), Vector2(1, 0.1), Vector2(1, 0)],
	[Vector2(0.7, 0.15), Vector2(0.8, 0.1), Vector2(0.8, 0.05), Vector2(0.8, 0)],
	[Vector2(0.5, 0.1), Vector2(0.5, 0.05), Vector2(0.5, 0), Vector2(0.5, 0.05)],
	[Vector2(0.1, 0.1), Vector2(0.1, 0.1), Vector2(0.1, 0.1), Vector2(0.1, 0.1)],
	[Vector2(0, 0.05), Vector2(0, 0.05), Vector2(0, 0.05), Vector2(0, 0.05)],
]
static var _arc: Array = []   # 17 curve parameters (built once from table A at s = 0)
var t := 0.0
var dir := 0
var pts: Array = []           # the 5 current points

func _init(side := 0) -> void:
	dir = side
	t = float(side)
	snap()

func tau() -> float:
	return t if dir == 1 else 1.0 - t

# at rest: dir 0 with t == 0 (flat left) or dir 1 with t == 1 (flat right)
func at_rest() -> bool:
	return t <= 0.0 or t >= 1.0

static func _cubic(k: Array, s: float) -> Vector2:
	var u := 1.0 - s
	return k[0] * (u * u * u) + k[1] * (3.0 * u * u * s) + k[2] * (3.0 * u * s * s) + k[3] * (s * s * s)

# the 5 target points for a tau (HD tables); mirrored for dir 0
static func targets(tau_v: float, mirrored: bool) -> Array:
	var tab := A
	var s := 4.0 * tau_v
	if tau_v >= 0.25:
		tab = B
		s = (tau_v - 0.25) * 4.0 / 3.0
	s = clampf(s, 0.0, 1.0)
	var out: Array = []
	for i in 5:
		var p: Vector2 = _cubic(tab[i], s)
		if mirrored:
			p.x = -p.x
		out.append(p)
	return out

func snap() -> void:
	pts = targets(tau(), dir == 0)

# 0x823d8e40(obj, 0): every point moves 0.4 of the way (per 60 Hz frame; dt scales the step as 1 - 0.6^(60 dt))
func follow(dt: float) -> void:
	var k := 1.0 - pow(1.0 - FOLLOW, dt * FPS)
	var tg := targets(tau(), dir == 0)
	for i in 5:
		pts[i] = pts[i].lerp(tg[i], k)

# advance 0x823d9758: t moves 1.25 / s towards its end; the points follow
func advance(dt: float) -> void:
	if dir == 0:
		t = maxf(t - SPEED * dt, 0.0)
	else:
		t = minf(t + SPEED * dt, 1.0)
	follow(dt)

# direction change 0x823d8cf0: from dir 1 to 0 or 0 to 1 the leaf restarts near its rest position; otherwise only the direction is stored
func change_dir(d: int) -> void:
	if dir == 1 and d == 0:
		t = 1.0 - _remap(1.0 - t)
	elif dir == 0 and d == 1:
		t = _remap(t)
	dir = d

static func _remap(u: float) -> float:
	if u < 0.7:
		return 0.01
	if u < 0.75:
		return u - 0.7
	if u < 0.9:
		return u / 3.0 - 0.2
	if u < 0.95:
		return 3.0 * u - 2.6
	return u - 0.7

# ---- curve (Bezier of the 5 points then (0, 0) = the spine, degree 5) and the 17 arc-length sample parameters
static func bezier(p: Array, u: float) -> Vector2:
	var n := p.size() - 1
	var out := Vector2.ZERO
	for i in n + 1:
		var c := 1.0
		for j in i:
			c = c * float(n - j) / float(j + 1)
		out += p[i] * (c * pow(u, i) * pow(1.0 - u, n - i))
	return out

static func arc_params() -> Array:
	if not _arc.is_empty():
		return _arc
	var p: Array = []
	for i in 5:
		p.append(A[i][0])
	p.append(Vector2.ZERO)
	var cum: Array = [0.0]
	var prev := bezier(p, 0.0)
	for k in range(1, 257):
		var q := bezier(p, float(k) / 256.0)
		cum.append(cum[k - 1] + prev.distance_to(q))
		prev = q
	var total: float = cum[256]
	_arc = [0.0]
	var k := 0
	for j in range(1, 16):
		var goal := total * float(j) / 16.0
		while k < 256 and cum[k] < goal:
			k += 1
		var lo: float = cum[k - 1]
		var hi: float = cum[k]
		var f := 0.0 if hi <= lo else (goal - lo) / (hi - lo)
		_arc.append((float(k - 1) + f) / 256.0)
	_arc.append(1.0)
	return _arc

# the 17 curve samples (sample 0 = free edge, 16 = spine) in page-width units
func curve() -> Array:
	var p: Array = pts.duplicate()
	p.append(Vector2.ZERO)
	var ap := arc_params()
	var out: Array = []
	for i in 17:
		out.append(bezier(p, ap[i]))
	return out
