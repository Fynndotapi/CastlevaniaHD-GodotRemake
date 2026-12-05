# Shared OPD frame-box lookup and box overlap tests (task 65; the only copy). Box roles: PLAYER_PHYSICS.md "Hitboxes",
# EnemyBase.hurt_boxes/contact_boxes (hurt_shapes / contact_shapes may hold HitQuad regions, exe 0x821e1948); overlap is the exe pair test 0x826005e8: INCLUSIVE
# (boxes that only share an edge hit, HC-E1), except that a rect with no area never hits (Rect2() = "no box"); or HitQuad.intersects.
class_name HitCheck

# OPD boxes [{x, y, w, h}, ...] of a step of a baked anim (opd_loader metas "steps"/"frames"); [] when the anim has no OPD steps.
static func frame_boxes(sf: SpriteFrames, anim: StringName, step: int) -> Array:
	if sf == null or not sf.has_meta("steps"):
		return []
	var steps: Dictionary = sf.get_meta("steps")
	if not steps.has(anim) or step < 0 or step >= steps[anim].size():
		return []
	return sf.get_meta("frames")[int(steps[anim][step])].boxes

# The hit rect list of a candle-list entry (candle: the static rect list of 0x82382268, several rects; break walls / switches / cells: the one hurt_rect()).
static func rects_of(c: Object) -> Array:
	return c.hurt_rects() if c.has_method("hurt_rects") else [c.hurt_rect()]

static func any_of(boxes: Array, rs: Array) -> bool:   # some box overlaps some rect of the list
	for r in rs:
		if any(boxes, r):
			return true
	return false

static func any(boxes: Array, r) -> bool:   # some box of the list overlaps r (Rect2 or HitQuad)
	return first(boxes, r) != null

static func overlap(a, b) -> bool:   # Rect2 / HitQuad / HitCircle pair (two quads: bounding rect of one, not needed by any caller yet)
	if a is HitCircle and b is HitCircle:
		# Native pair dispatcher 0x823c5528: do not substitute one circle's bounds.
		var radius: float = a.radius + b.radius
		return a.center.distance_squared_to(b.center) <= radius * radius
	if a is HitCircle:
		return a.intersects(b if b is Rect2 else b.bounds())
	if b is HitCircle:
		return b.intersects(a if a is Rect2 else a.bounds())
	if a is HitQuad:
		return a.intersects(b if b is Rect2 else b.bounds())
	if b is HitQuad:
		return b.intersects(a)
	if a.size.x <= 0.0 or a.size.y <= 0.0 or b.size.x <= 0.0 or b.size.y <= 0.0:
		return false   # HC-E1: a frame without boxes registers none; with borders included an empty rect at a shared point would start to hit
	return a.intersects(b, true)

# Index of the first enemy hurt box that `test` (Callable(Rect2) -> bool) accepts, -1 when none. Every damage source finds the box this way and
# passes it on with mark_part() before receive_hit(), so the part rules of multi-part enemies (Gergoth legs) apply to all of them.
static func first_hurt_by(hurt: Array, test: Callable) -> int:
	for i in hurt.size():
		if test.call(hurt[i]):
			return i
	return -1

static func first_hurt(rects: Array, hurt: Array) -> int:   # first hurt box any of the attack rects overlaps
	return first_hurt_by(hurt, func(hb) -> bool: return any(rects, hb))

static func mark_part(e: Object, index: int) -> void:   # tells the enemy which box the coming hit landed on (EnemyGergoth.hit_part)
	if index >= 0 and "hit_part" in e:
		e.hit_part = index

# The attacker data the enemy hit handler 0x82246df0 stores per hit (+0x1b4 direction source, +0x1cc = the attack object's +0x18 knock speed): the attacker's box centre and knock speed, for
# enemies that read them (DLL_FcDracula hit_from / hit_knock: head fling octant and speed). `knock_vec` = the attacking region's own +0x20 vector (region call 0x823c4c40 last arg):
# weapon swings / body attacks (0x8244a450) pass the character DLL vt+0x3e0 output = (held x latched at the press, 0), else (+-facing, 0); shots pass their velocity +0x44; (0, 0) = none
# (then +0x1b4 = unit(victim centre - attacker centre)). Enemies with `hit_vec` receive it.
static func mark_attack(e: Object, from_center: Vector2, knock_speed: float, knock_vec := Vector2.ZERO, attacker: Node2D = null) -> void:
	if "hit_attacker" in e:
		e.hit_attacker = attacker   # the attacking player (the attacker's owner): hit hooks like 0x8231c6f8 / 0x8232a690 take it as the new target
	if "hit_knock" in e:
		e.hit_from = from_center
		e.hit_knock = knock_speed
	if "hit_vec" in e:
		e.hit_vec = knock_vec

static func first(boxes: Array, r) -> Variant:   # first box overlapping r, or null
	for b in boxes:
		if overlap(b, r):
			return b
	return null
