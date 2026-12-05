# The Final Guard dome (SO-B2-6, docs/attacks/soul/final-guard.md): a translucent additive dome (radius 24, 32 rings over a quarter arc a_i = pi/2 - (i + 1) pi/64, ring alpha
# max(0, 255 sin((i + 1) 3 pi/128 + pi/2)), vertical scale 0.5, tilted 70 deg toward the facing) at Soma's body centre + (12 d, -10), plus a hittable rect without damage
# (x - 20 .. x + 14 facing right, mirrored left; y +-24): an enemy body or attack touching it starts a ripple (a bright ring index running 0 -> 31 in 0.4 s) and SE 0x30,
# cooldown 0.5 s. Freed when the state ends (`finish`). Rule 9: the rect is HITTABLE by design (it is a guard region: nothing of Soma's own breaks it); it deals no damage.
class_name SomaSoulFinalGuard extends Node2D
const RADIUS := 24.0
const RINGS := 32
const OFFSET := Vector2(12.0, -10.0)
const RECT_X := Vector2(-20.0, 14.0)
const RECT_HALF_Y := 24.0
const RIPPLE_TIME := 0.4
const COOLDOWN := 0.5
const SE_RIPPLE := 0x30
const GROUP := &"final_guard"   # the neutral-list region the SearchLight contact test can find first (docs SearchLight.md Pass 3)
const TILT := 1.2217305   # 70 degrees

var body_centre := Callable()
var facing := Callable()
var targets := Callable()
var stage: StageObjects = null
var dir := 1
var ripple_t := -1.0               # < 0: no ripple
var cooldown := 0.0
var ripples := 0
var dead := false

func _ready() -> void:
	add_to_group(GROUP)
	z_index = DrawOrder.ENEMY_FIRE
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	_place()

func _place() -> void:
	if facing.is_valid():
		dir = -1 if int(facing.call()) < 0 else 1
	if body_centre.is_valid():
		position = (body_centre.call() as Vector2) + Vector2(OFFSET.x * dir, OFFSET.y)

func guard_rect() -> Rect2:
	var x0 := RECT_X.x if dir > 0 else -RECT_X.y
	return Rect2(position + Vector2(x0, -RECT_HALF_Y), Vector2(RECT_X.y - RECT_X.x, RECT_HALF_Y * 2.0))

func hit_rects() -> Array:   # a region without damage: no attack box
	return []

func ring_alpha(i: int) -> float:
	return maxf(0.0, 255.0 * sin(float(i + 1) * 3.0 * PI / 128.0 + PI * 0.5)) / 255.0

func ring_index() -> int:   # the bright ring of the running ripple, -1 when none
	return clampi(int(ripple_t / RIPPLE_TIME * float(RINGS)), 0, RINGS - 1) if ripple_t >= 0.0 else -1

func _touching() -> bool:
	var r := guard_rect()
	for e in (targets.call() if targets.is_valid() else []):
		if not is_instance_valid(e) or e.removed or not e.visible or e.hp <= 0.0:
			continue
		if HitCheck.first_hurt([r], e.hurt_shapes() if e.has_method("hurt_shapes") else e.hurt_boxes()) >= 0:
			return true
	if stage != null:
		for b in stage.bones:   # enemy shots / attacks
			if is_instance_valid(b) and b.has_method("hit_rects") and not ("dead" in b and b.dead):
				for hr in b.hit_rects():
					if hr is Rect2 and HitCheck.overlap(r, hr):
						return true
	return false

func step(dt: float) -> void:
	if dead:
		return
	_place()
	cooldown = maxf(cooldown - dt, 0.0)
	if ripple_t >= 0.0:
		ripple_t += dt
		if ripple_t >= RIPPLE_TIME:
			ripple_t = -1.0
	if cooldown <= 0.0 and _touching():
		ripples += 1
		ripple_t = 0.0
		cooldown = COOLDOWN
		Player.attack_se(self, SE_RIPPLE, position)
	if ring_index() != _drawn_bright or dir != _drawn_dir:   # the strips only change with the lit ring / the facing
		queue_redraw()

func finish() -> void:
	dead = true
	queue_free()

func _physics_process(dt: float) -> void:
	step(minf(dt, Player.DT_MAX))

## SO-G15: the exe's vertices (draw 0x825237f0, final-guard.md step 8). Ring i (0..31): table point (r.x, r.y) = (sin theta, cos theta), theta = (i + 1) pi / 64 (a_i = pi / 2 - theta,
## (cos a_i, sin(theta + pi / 2))); column j (0..32): phi = 2 pi j / 32. Local (x, y, z) = (R r.x cos phi, -R r.x sin phi, 0.5 R r.y); RotationY(t) with t = dir x 70 deg, row vectors:
## x' = x cos t + z sin t, y' = y. The screen offset from the dome centre is (x', -y') (z dropped, no perspective); the camera zoom is the world's own scale.
func dome_vertex(i: int, j: int) -> Vector2:
	var th := float(i + 1) * PI / 64.0
	var rx := sin(th)
	var ry := cos(th)
	var phi := TAU * float(j) / 32.0
	var x := RADIUS * rx * cos(phi)
	var y := -RADIUS * rx * sin(phi)
	var z := 0.5 * RADIUS * ry
	var t := float(dir) * TILT
	return Vector2(x * cos(t) + z * sin(t), -y)

## SO-P5-10 (final-guard.md "+0x24 draw", 0x825237f0): vertex colour of ring i = (255 - 2i, 255 - 2i, 255, alpha_i) / 255; a ripple-lit ring with alpha_i <= 128 gets alpha 128 (brighter ones keep theirs).
func ring_color(i: int, bright: int) -> Color:
	var a := roundf(ring_alpha(i) * 255.0)
	if i == bright and a <= 128.0:
		a = 128.0
	var c := (255.0 - 2.0 * float(i)) / 255.0
	return Color(c, c, 1.0, a / 255.0)

var _drawn_bright := -2
var _drawn_dir := 0

func _draw() -> void:
	var bright := ring_index()
	_drawn_bright = bright
	_drawn_dir = dir
	# one strip per column j (sides k = column j and j + 1) over the 32 rings; the vertex alpha is the ring's, the lit ring brighter (ripple)
	for j in 32:
		for i in RINGS - 1:
			var c0 := ring_color(i, bright)
			var c1 := ring_color(i + 1, bright)
			if c0.a <= 0.0 and c1.a <= 0.0:
				continue
			var first := Color.WHITE if i == 0 else c0   # the strip's first vertex is 0xffffffff
			draw_polygon(PackedVector2Array([dome_vertex(i, j), dome_vertex(i, j + 1), dome_vertex(i + 1, j + 1), dome_vertex(i + 1, j)]), PackedColorArray([first, c0, c1, c1]))
