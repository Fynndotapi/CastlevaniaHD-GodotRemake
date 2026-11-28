# Soma's White Dragon soul (RB toggle, soulset local 0x2b, class 5; SO-B2-5, docs/attacks/soul/white-dragon.md): a 16-bone dragon on a quadratic curve over Soma.
# Each frame C = Soma's body centre, d = facing sign. Rest curve P0 = C, P1 = C + (-64 d, -32), P2 = C + (0, -80); head = bez(t), bone i (0..15) = bez(t i / 16).
# States: rise (t += dt to 1), hover (t = 1, sway: phase += 4 dt, head.y += 8 sin(phase), bone i .y += 8 (i / 16) sin(phase - 0.1 (16 - i))), bite when Soma's weapon attack
# starts (clock < 0.5 s: k = min(2 clock, 1), P1' = k (C + (0, -80)) + (1 - k)(C + (64 d, -32)), P2' = C + (80 d, 0), points lerp(current, target, k) per frame
# [the blend lanes are NOT read: white-dragon.md "Not read"], head frame min(int(10 clock), 3), boxes on; 0.5 .. 1.5 s back to the rest curve with weight clock - 0.5,
# head frame clamp(int((1.5 - 2 clock) 10), 0, 3), no boxes; then hover). RB off / MP out (only acted on in hover) or Soma dead -> t -= dt to 0, then freed.
# Turn: P1 swings from the old side to the new over 0.25 s (k = min(4 clock, 1)), the head flips at k > 0.25.
# Draw: p_es02 frame 5 at each bone (later bones in front), head frame 0..3 on top, head flip h when facing right. Boxes (bite < 0.5 s only): the frame boxes of bones
# 1, 3, .., 15 + the head frame boxes. Power / flags 0x80020022 / knock 200 from the soul row. No SE.
# Rule 9: BREAKABLE NO (flags 0x80020022 bit 3 clear, no hurt box, no HP).
class_name SomaSoulWhiteDragon extends Node2D
const DIR := "res://assets/fx/skill/es/es02"
const BONES := 16
const BONE_FRAME := 5
const FLAGS := 0x80020022
const KNOCK := 200.0
const BITE_OUT := 0.5
const BITE_END := 1.5

var power := 0.0
var dead := false
var released := false
var state := 0                   # 0 rise, 1 hover, 2 bite, 3 return
var t := 0.0                     # curve parameter
var clock := 0.0                 # bite clock
var phase := 0.0                 # sway
var facing := 1
var p1x := -64.0                 # rest P1 x offset (turns with the facing)
var turn_from := -64.0
var turn_clock := 1.0
var flip_from := false
var head_flip := false
var head_frame := 0
var pts: Array = []              # 17 points: head, then bones 0..15
var owner_point := Callable()
var owner_facing := Callable()
var owner_gone := Callable()
var attack_flag := Callable()    # () -> true once when Soma's weapon attack starts (consumed)
var dead_flag := Callable()      # () -> true when Soma is dead (the dragon returns)
var spr_head: Sprite2D = null
var spr_bones: Array = []

func setup_dragon(p_facing: int, dmg: float) -> void:
	power = dmg
	facing = -1 if p_facing < 0 else 1
	p1x = -64.0 * facing
	turn_from = p1x
	head_flip = facing > 0
	set_meta("hit_flags", FLAGS)
	set_meta("knock_speed", KNOCK)

static func bez(u: float, p0: Vector2, p1: Vector2, p2: Vector2) -> Vector2:
	var a := p0.lerp(p1, u)
	var b := p1.lerp(p2, u)
	return a.lerp(b, u)

func _ready() -> void:
	z_index = DrawOrder.ENEMY_FIRE
	for i in BONES:
		var s := SomaSoulFx.frame_sprite(DIR, BONE_FRAME, head_flip)
		if s != null:
			add_child(s)
		spr_bones.append(s)
	spr_head = SomaSoulFx.frame_sprite(DIR, 0, head_flip)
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

# The rest-curve points (head, bones) for curve parameter u and centre C, with the sway only while hovering.
func rest_points(c: Vector2, u: float, sway: bool) -> Array:
	var p0 := c
	var p1 := c + Vector2(p1x, -32.0)
	var p2 := c + Vector2(0.0, -80.0)
	var out: Array = [bez(u, p0, p1, p2)]
	for i in BONES:
		out.append(bez(u * float(i) / float(BONES), p0, p1, p2))
	if sway:
		out[0].y += 8.0 * sin(phase)
		for i in BONES:
			out[i + 1].y += 8.0 * (float(i) / float(BONES)) * sin(phase - 0.1 * float(BONES - i))
	return out

## SO-G16 (CONFIRMED, white-dragon.md "Blend form of the bite"): the bite target of one update. Curve B(u) = bez(u, C, P1, P2), P1 = k (C + (0, -80)) + (1 - k)(C + (64 d, -32)),
## P2 = C + (80 d, 0); the head target is B(k) and bone i's is B(i k / 16) (the parameter is scaled by k: the neck unrolls with the blend).
func bite_points(c: Vector2, k: float) -> Array:
	var d := float(facing)
	var p1 := (c + Vector2(0.0, -80.0)) * k + (c + Vector2(64.0 * d, -32.0)) * (1.0 - k)
	var p2 := c + Vector2(80.0 * d, 0.0)
	var out: Array = [bez(k, c, p1, p2)]
	for i in BONES:
		out.append(bez(float(i) * k / float(BONES), c, p1, p2))
	return out

func hit_rects() -> Array:
	var out: Array = []
	if dead or state != 2 or clock >= BITE_OUT:
		return out
	for i in range(1, BONES, 2):
		out.append_array(SomaSoulFx.frame_rects(DIR, BONE_FRAME, pts[i + 1], head_flip))
	out.append_array(SomaSoulFx.frame_rects(DIR, head_frame, pts[0], head_flip))
	return out

func step(dt: float) -> void:
	if dead:
		return
	if owner_gone.is_valid() and owner_gone.call():
		dead = true
		queue_free()
		return
	var c := _centre()
	phase += 4.0 * dt
	# turn
	if owner_facing.is_valid():
		var nf := -1 if int(owner_facing.call()) < 0 else 1
		if nf != facing:
			turn_from = p1x
			flip_from = head_flip
			turn_clock = 0.0
			facing = nf
	if turn_clock < 1.0:
		turn_clock += dt
		var k := minf(4.0 * turn_clock, 1.0)
		p1x = lerpf(turn_from, -64.0 * facing, k)
		head_flip = (facing > 0) if k > 0.25 else flip_from
	if dead_flag.is_valid() and dead_flag.call():
		released = true
	var take_attack: bool = attack_flag.is_valid() and attack_flag.call()
	match state:
		0:
			t = minf(t + dt, 1.0)
			pts = rest_points(c, t, false)
			if t >= 1.0:
				state = 1
		1:
			pts = rest_points(c, 1.0, true)
			if released:
				state = 3
			elif take_attack:
				state = 2
				clock = 0.0
		2:
			clock += dt
			if clock < BITE_OUT:
				var k2 := minf(2.0 * clock, 1.0)   # point = (1 - k) point + k B(...), once per update (not dt-scaled)
				var tg := bite_points(c, k2)
				for i in pts.size():
					pts[i] = (pts[i] as Vector2) * (1.0 - k2) + (tg[i] as Vector2) * k2
				head_frame = mini(int(10.0 * clock), 3)
			elif clock < BITE_END:
				var w := maxf(0.0, BITE_END - clock)   # point = w point + (1 - w) B'(i / 16), B' = the rest curve: slowly at first, fully by 1.5 s
				var tg2 := rest_points(c, 1.0, false)
				for i in pts.size():
					pts[i] = (pts[i] as Vector2) * w + (tg2[i] as Vector2) * (1.0 - w)
				head_frame = clampi(int((1.5 - 2.0 * clock) * 10.0), 0, 3)
			else:
				state = 1
				head_frame = 0
		3:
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
			SomaSoulFx.set_frame(s, DIR, BONE_FRAME, head_flip)
	spr_head.position = pts[0] - position
	SomaSoulFx.set_frame(spr_head, DIR, head_frame, head_flip)
