# Exact hit-region tests for the Dracula form 3 shots (the exe's polygon / circle / box regions against the player's body rect; the damage loop asks `hits_rect(rect)`).
class_name DraculaGeo extends RefCounted

static func rect_corners(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])

## Convex polygon (any winding) against an axis-aligned rect: separating axis test.
static func poly_hits_rect(poly: PackedVector2Array, r: Rect2) -> bool:
	if poly.size() < 3:
		return false
	var bb := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		bb = bb.expand(p)
	if not bb.intersects(r, true):   # broad phase of a polygon: inclusive, a zero-width bounding box (HC-E2 note: not HitCheck.overlap, which refuses empty rects) stays testable
		return false
	var rc := rect_corners(r)
	for pass_i in 2:
		var a := poly if pass_i == 0 else rc
		var b := rc if pass_i == 0 else poly
		for i in a.size():
			var e := a[(i + 1) % a.size()] - a[i]
			if e.length_squared() < 0.000001:
				continue
			var n := Vector2(-e.y, e.x)
			var amin := INF
			var amax := -INF
			for p in a:
				var d := n.dot(p)
				amin = minf(amin, d)
				amax = maxf(amax, d)
			var bmin := INF
			var bmax := -INF
			for p in b:
				var d := n.dot(p)
				bmin = minf(bmin, d)
				bmax = maxf(bmax, d)
			if amax < bmin or bmax < amin:
				return false
	return true

static func circle_hits_rect(c: Vector2, rad: float, r: Rect2) -> bool:
	if rad <= 0.0:
		return false
	var q := Vector2(clampf(c.x, r.position.x, r.end.x), clampf(c.y, r.position.y, r.end.y))
	return q.distance_squared_to(c) <= rad * rad

## A thin segment (half width hw) against a rect.
static func seg_hits_rect(a: Vector2, b: Vector2, hw: float, r: Rect2) -> bool:
	var d := b - a
	if d.length() < 0.001:
		return HitCheck.overlap(Rect2(a - Vector2(hw, hw), Vector2(hw, hw) * 2.0), r)
	var n := Vector2(-d.y, d.x).normalized() * hw
	return poly_hits_rect(PackedVector2Array([a + n, b + n, b - n, a - n]), r)
