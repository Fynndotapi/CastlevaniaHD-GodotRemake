## Weapon art row 8, Agni's Flame ring (docs/attacks/art/weapon-art-alucard.md row 8, flame ctor 0x825543e0, update 0x82554ad8, boxes 0x82554f00): six p_ub11 anim 1 flames on a circle around
## cast + (5 f, -26): for 0.5 s the radius closes from 48 to 6 px (r = 48 (1 - k) + 6 k, k = clamp(2 t, 0, 1)) while each flame turns 2.0944 rad/s; a glow fades over 0.25 s after.
## Part offset = (cos(a + pi/2) r s, cos(a) r), s = -1 facing left. 6 boxes 16 x 16 on the parts (the +-8 px extent is the doc's lane reading; centred on the part: INFERRED). SE 0x36.
## The charge visual (Enter push p5 = 1) is a skeleton in the doc: SKIPPED.
class_name AgniFlameArt extends AlucardCastObject

const PHASE0 := 0.5
const PHASE1 := 0.25
const TURN := 2.0944

var angles: Array = []
var radius := 48.0
var parts: Array = []
var phase := 0
var phase_t := 0.0

func setup_art(facing: int, point: Callable, cast_point: Vector2) -> void:
	setup_cast(facing, point, cast_point + Vector2(5.0 * (-1 if facing < 0 else 1), -26.0))
	for i in 6:
		angles.append(float(i) * TAU / 6.0)

func _ready() -> void:
	Player.attack_se(self, 0x36, position)
	z_index = DrawOrder.layer_depth(5, 25000.001)   # AL-P5-2: layer 5 depth 25000.001 (0x8292e448) = DrawOrder.FRONT
	for i in 6:
		var pt := WeaponArtPart.new()
		pt.blend = OpdLoader.BLEND_ADD   # additive, row 0 (0x82554860)
		pt.play(self, WeaponArtPart.UB, "ub11", 1, dir, true)
		if pt.pivot != null:
			pt.pivot.z_index = 0
		parts.append(pt)
	_place()

func _offset(i: int) -> Vector2:
	var a: float = angles[i]
	return Vector2(cos(a + PI / 2.0) * radius * dir, cos(a) * radius)

func _place() -> void:
	for i in parts.size():
		var pt: WeaponArtPart = parts[i]
		if pt.pivot != null:
			pt.pivot.position = _offset(i)
			pt.pivot.visible = phase == 0

func _update(dt: float) -> void:
	_follow()
	if phase == 0:
		var k := clampf(2.0 * age, 0.0, 1.0)
		radius = 48.0 * (1.0 - k) + 6.0 * k
		for i in angles.size():
			angles[i] += TURN * dt
		for pt in parts:
			pt.advance(dt)
		if age >= PHASE0:
			phase = 1
			phase_t = 0.0
	else:
		phase_t += dt
		if phase_t >= PHASE1:
			finish()
			return
	_place()

func hit_rects() -> Array:
	if dead or phase != 0:
		return []
	var out := []
	for i in 6:
		out.append(Rect2(position + _offset(i) - Vector2(8, 8), Vector2(16, 16)))
	return out

func finish() -> void:
	for pt in parts:
		pt.free_part()
	super.finish()
