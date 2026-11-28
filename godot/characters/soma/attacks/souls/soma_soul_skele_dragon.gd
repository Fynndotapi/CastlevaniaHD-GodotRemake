# Soma's R. Skele-Dragon soul (RB toggle, DLC local 0x48, class 14; SO-B2-26, docs/attacks/soul/r-skele-dragon.md): `dllshotSoulFCwhitedra`, the DLL form of the White Dragon neck
# (SomaSoulWhiteDragon) with its own timings. C = Soma's body centre each frame, d = facing sign. bez(t, P0, P1, P2) quadratic; head = bez(t), bone i (0..15) = bez(t x 0.06535947 i).
# Rest curve P0 = C, P1 = C + (-64 d, -32), P2 = C + (0, -80). State 0 rise: t += dt to 1; state 1 hover: rest curve + sway (phase += 4 dt; head.y += 8 sin(phase); bone i .y += 8 (i / 16)
# sin(phase - 0.1 (16 - i))); Soma's weapon attack in the hover -> state 2 bite: clock += dt, D = 0.75 - 0.05 (level - 1), E = 1.5 - 0.1 (level - 1); clock < D: boxes ON, k = clock / D,
# P1 = (1 - k)(C + (-64 d, -32)) + k (C + (32 d, -64)), P2 = (1 - k)(C + (0, -80)) + k (C + (80 d, -40)), head and bones on that curve at full length, head frame 1 ("open") when
# k > 0.5 else 0; D <= clock < E: k' = 1 - (clock - D) / (E - D) back along the same blend, head frame 0, boxes off; then d = the facing (a pending turn) and the hover again.
# Release (RB off / MP out) in the hover -> state 3: t -= dt to 0 on the rest curve, then removed; Soma gone -> removed at once. Turn (states other than the bite): the facing differs
# from d -> a timer; k = min(4 timer, 1): P1.x = k (C.x - 64 f) + (1 - k)(C.x + 64 f) (f = the new facing), the parts flip at k > 0.25, d = f after 0.25 s.
# Draw (first base-library layout: the "anim" arguments are OPD ENTRY indices): head frame 0 / 1 of p_FCwhitedra, 16 bones = frame 2, flip x when facing right (art faces left).
# Boxes: the frame boxes of the 17 parts during the bite out-phase. Power `soul_damage` (8 .. 64), flags 0x80020042, knock 200, re-hit 0.75 - 0.05 (level - 1) s (meta rehit_time).
# Rule 9: BREAKABLE NO (no hurt record). Part depths (SO-G16 b, CONFIRMED): layer 3, bones 10000 + 0.003 (k - 1), head 10000.096; no SE.
class_name SomaSoulSkeleDragon extends Node2D
const DIR := "res://assets/enemies_dlc/02/dll_fcwhitedra/fcwhitedra"
const BONES := 16
const BONE_FRAME := 2
const BONE_K := 0.06535947
const FLAGS := 0x80020042
const KNOCK := 200.0

var power := 0.0
var level := 1
var dead := false
var released := false
var state := 0                   # 0 rise, 1 hover, 2 bite, 3 return
var t := 0.0
var clock := 0.0                 # bite clock
var phase := 0.0
var d := 1                      # +0x32c: the curve side
var turn_t := 0.0
var flip := false
var head_frame := 0
var pts: Array = []              # 17 points: head, then bones 0..15
var boxes_on := false
var owner_point := Callable()
var owner_facing := Callable()
var owner_gone := Callable()
var attack_flag := Callable()
var dead_flag := Callable()
var spr_head: Sprite2D = null
var spr_bones: Array = []

func setup_dragon(facing: int, dmg: float, lv: int) -> void:
	power = dmg
	level = lv
	d = -1 if facing < 0 else 1
	flip = d > 0
	set_meta("hit_flags", FLAGS)
	set_meta("knock_speed", KNOCK)
	set_meta("rehit_time", rehit_s())

func rehit_s() -> float:
	return 0.75 - 0.05 * float(level - 1)

func out_time() -> float:   # D
	return 0.75 - 0.05 * float(level - 1)

func end_time() -> float:   # E
	return 1.5 - 0.1 * float(level - 1)

func _ready() -> void:
	z_index = DrawOrder.layer_depth(3, 10000.0)   # SO-G16 (b): layer 3, bones k = 1..16 at 10000 + 0.003 (k - 1), head at 10000.096: child order = depth order (bones first, head last)
	for i in BONES:
		var s := SomaSoulFx.frame_sprite(DIR, BONE_FRAME, flip)
		if s != null:
			add_child(s)
		spr_bones.append(s)
	spr_head = SomaSoulFx.frame_sprite(DIR, 0, flip)
	if spr_head != null:
		add_child(spr_head)
	pts.resize(BONES + 1)
	for i in BONES + 1:
		pts[i] = Vector2.ZERO

func release() -> void:
	released = true

func _centre() -> Vector2:
	var c = owner_point.call() if owner_point.is_valid() else null
	return position if c == null else c

static func curve_points(c: Vector2, tt: float, p1: Vector2, p2: Vector2) -> Array:
	var out: Array = [SomaSoulWhiteDragon.bez(tt, c, p1, p2)]
	for i in BONES:
		out.append(SomaSoulWhiteDragon.bez(tt * BONE_K * float(i), c, p1, p2))
	return out

func rest_p1(c: Vector2) -> Vector2:
	return c + Vector2(-64.0 * float(d), -32.0)

func rest_points(c: Vector2, tt: float, sway: bool) -> Array:
	var p1 := rest_p1(c)
	if turn_t > 0.0:   # turn: P1.x swings from the old side to the new
		var f := _facing()
		var k := minf(4.0 * turn_t, 1.0)
		p1.x = k * (c.x - 64.0 * float(f)) + (1.0 - k) * (c.x + 64.0 * float(f))
	var out := curve_points(c, tt, p1, c + Vector2(0, -80))
	if sway:
		out[0].y += 8.0 * sin(phase)
		for i in BONES:
			out[i + 1].y += 8.0 * (float(i) / float(BONES)) * sin(phase - 0.1 * float(BONES - i))
	return out

func bite_points(c: Vector2, k: float) -> Array:
	var df := float(d)
	var p1 := (c + Vector2(-64.0 * df, -32.0)) * (1.0 - k) + (c + Vector2(32.0 * df, -64.0)) * k
	var p2 := (c + Vector2(0, -80)) * (1.0 - k) + (c + Vector2(80.0 * df, -40.0)) * k
	return curve_points(c, 1.0, p1, p2)

func _facing() -> int:
	return -1 if owner_facing.is_valid() and int(owner_facing.call()) < 0 else (1 if owner_facing.is_valid() else d)

func hit_rects() -> Array:
	var out: Array = []
	if dead or not boxes_on:
		return out
	for i in BONES:
		out.append_array(SomaSoulFx.frame_rects(DIR, BONE_FRAME, pts[i + 1], flip))
	out.append_array(SomaSoulFx.frame_rects(DIR, head_frame, pts[0], flip))
	return out

func _turn_step(dt: float) -> void:   # 0x84192320 (states other than the bite)
	var f := _facing()
	if f == d:
		turn_t = 0.0
		flip = d > 0
		return
	turn_t += dt
	if turn_t > 0.25:
		d = f
		turn_t = 0.5
	if minf(4.0 * turn_t, 1.0) > 0.25:
		flip = f > 0

func step(dt: float) -> void:
	if dead:
		return
	if owner_gone.is_valid() and owner_gone.call():
		dead = true
		queue_free()
		return
	var c := _centre()
	phase += 4.0 * dt
	if dead_flag.is_valid() and dead_flag.call():
		released = true
	var take_attack: bool = attack_flag.is_valid() and attack_flag.call()
	boxes_on = false
	match state:
		0:
			_turn_step(dt)
			t = minf(t + dt, 1.0)
			pts = rest_points(c, t, false)
			if t >= 1.0:
				state = 1
		1:
			_turn_step(dt)
			pts = rest_points(c, 1.0, true)
			if released:
				state = 3
			elif take_attack:
				state = 2
				clock = 0.0
				turn_t = 0.0
		2:
			clock += dt
			var dd := out_time()
			var ee := end_time()
			if clock < dd:
				var k := clock / dd
				pts = bite_points(c, k)
				head_frame = 1 if k > 0.5 else 0
				boxes_on = true
			elif clock < ee:
				var k2 := 1.0 - (clock - dd) / (ee - dd)
				pts = bite_points(c, k2)
				head_frame = 0
			else:
				var f := _facing()
				d = f
				flip = d > 0
				clock = 0.0
				turn_t = 0.0
				head_frame = 0
				state = 1
				pts = rest_points(c, 1.0, true)
		3:
			_turn_step(dt)
			t -= dt
			if t <= 0.0:
				dead = true
				queue_free()
				return
			pts = rest_points(c, t, false)
	_draw_parts()

func _draw_parts() -> void:
	if spr_head == null:
		return
	for i in BONES:
		var s: Sprite2D = spr_bones[i]
		if s != null:
			s.position = pts[i + 1] - position
			SomaSoulFx.set_frame(s, DIR, BONE_FRAME, flip)
	spr_head.position = pts[0] - position
	SomaSoulFx.set_frame(spr_head, DIR, head_frame, flip)
