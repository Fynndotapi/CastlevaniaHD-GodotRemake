# Boss-chest appear ring: effect class 0x82229310 (vtable 0x821e090c), two per chest (docs/gimmicks/treasureBox.md "Appear ring + glint flag read", fix 10).
# Ring spawner at (x, y - 16), spin +-5.65487 rad/s (+-1.8 pi), 6 children (CONFIRMED values): child i starts at angle i x 2 pi / 6, radius lerp(100, 10, age / 2.6),
# angular speed 2 x spin / 2.6 decelerating linearly to 0 (one spin in total). Each child owns a p_com00 sprite effect (anim 0x25 = ani_kira02, palette 6, layer 5;
# looped for the ring's life: CONFIRMED 2026-12-05, loop byte +0x68 = 1, no life of its own) and a position trail.
# Trail (read 2026-11-16, fix 11, CONFIRMED): history list newest first (push_front, capped at 150 = (1 + trunc(parent +0x80 x 60)) x 50), the drawn strip = the newest <= 50 points, a 1 px
# LINE STRIP (prim 3), vertex i colour = per-byte lerp(i / (n - 1), 0xff9900ff, 0xff330080) as R G B A bytes (low byte alpha: newest opaque orange, oldest dark red alpha 0x80) x ring alpha 1.0.
# Depth 25065.536, layer 5 -> DrawOrder.FRONT. The chest frees the rings at the landing and when it is freed itself.
class_name ChestAppearRing extends Node2D

const COUNT := 6
const START_R := 100.0
const END_R := 10.0
const LIFE := 2.6
const SPIN := 5.65487
const HISTORY_CAP := 150   # parent +0x64
const TRAIL_CAP := 50      # parent +0x84: points drawn
const ANIM := 0x25
const PALETTE := 6
const C_NEW := 0xff9900ff
const C_OLD := 0xff330080

static var _frames: SpriteFrames = null

var centre := Vector2.ZERO
var spin := SPIN
var age := 0.0
var sprites: Array = []
var trails: Array = []    # per child: position history, NEWEST FIRST (index 0), capped at HISTORY_CAP

static func spawn(parent: Node, at: Vector2, spin_: float) -> ChestAppearRing:
	var r := ChestAppearRing.new()
	r.centre = at
	r.spin = spin_
	r.z_index = DrawOrder.FRONT
	parent.add_child(r)
	for i in COUNT:
		r.trails.append([])
		r.sprites.append(r._make_sprite(r.child_pos(i, 0.0)))
	return r

func child_angle(i: int, t: float) -> float:   # start i x 2 pi / 6, speed w0 = 2 spin / life down to 0: angle = a0 + w0 (t - t^2 / (2 life))
	var w0 := 2.0 * spin / LIFE
	t = clampf(t, 0.0, LIFE)
	return fposmod(float(i) * TAU / float(COUNT), TAU) + w0 * (t - t * t / (2.0 * LIFE))

func child_radius(t: float) -> float:
	return lerpf(START_R, END_R, clampf(t / LIFE, 0.0, 1.0))

func child_pos(i: int, t: float) -> Vector2:
	var a := child_angle(i, t)
	return centre + Vector2(cos(a), sin(a)) * child_radius(t)

func _make_sprite(at: Vector2) -> Node:
	if _frames == null:
		if not FileAccess.file_exists(FxSprite.DIR + "/object.json"):
			return null
		_frames = OpdLoader.load_object(FxSprite.DIR)
	var s := FxSprite.spawn_from(self, _frames, Dust.shift_material(PALETTE), ANIM, at, true)
	if s != null:
		s.top_level = true
		s.z_as_relative = false
		s.z_index = DrawOrder.FRONT
		s.position = at
	return s

func step(dt: float) -> void:
	age += dt
	for i in COUNT:
		var p := child_pos(i, age)
		var tr: Array = trails[i]
		tr.push_front(p)
		if tr.size() > HISTORY_CAP:
			tr.pop_back()
		var s = sprites[i]
		if s != null and is_instance_valid(s):
			s.position = p
	if age >= LIFE:
		queue_free()
	else:
		queue_redraw()

func _physics_process(dt: float) -> void:
	step(minf(dt, 0.05))

# The drawn strip of child i: its newest <= TRAIL_CAP history points.
func strip(i: int) -> Array:
	return (trails[i] as Array).slice(0, TRAIL_CAP)

# Vertex colour of point k of n: per-byte lerp(k / (n - 1), C_NEW, C_OLD) = trunc(a + (b - a) x t) per R G B A byte (0x8223c638: fmadds + fctiwz, CONFIRMED 2026-12-05).
static func strip_color(k: int, n: int) -> Color:
	var a := EdgeRibbon.rgba(C_NEW)
	var b := EdgeRibbon.rgba(C_OLD)
	var t := clampf(float(k) / float(maxi(n - 1, 1)), 0.0, 1.0)
	var ab := [a.r8, a.g8, a.b8, a.a8]
	var bb := [b.r8, b.g8, b.b8, b.a8]
	var o := []
	for i in 4:
		o.append(floori(float(ab[i]) + float(bb[i] - ab[i]) * t))
	return Color8(o[0], o[1], o[2], o[3])

func _draw() -> void:
	for i in COUNT:
		var tr := strip(i)
		var n := tr.size()
		if n < 2:
			continue
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for k in n:
			pts.append(tr[k] - position)
			cols.append(strip_color(k, n))
		draw_polyline_colors(pts, cols, 1.0)
