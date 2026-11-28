# Quad hit region: the exe's region class 0x821e1948 (type 3, four corners). The overlap test 0x823c4410 checks the quad as two triangles
# (p0 p1 p2) and (p2 p3 p0) (0x825ffc58); for the convex quads enemies register (a frame box turned by the body angle, Spittle Bone vt+0x9c
# 0x822f9c18) that is the convex polygon itself, tested here by separating axes against an axis-aligned Rect2. Like Rect2.intersects,
# edges that only touch do not count. Enemies hand these out from hurt_shapes() / contact_shapes() (EnemyBase); HitCheck accepts them.
class_name HitQuad extends RefCounted
var pts := PackedVector2Array()

func _init(p: PackedVector2Array = PackedVector2Array()) -> void:
	pts = p

func bounds() -> Rect2:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in pts:
		lo = lo.min(p)
		hi = hi.max(p)
	return Rect2(lo, hi - lo)

func get_center() -> Vector2:
	var c := Vector2.ZERO
	for p in pts:
		c += p
	return c / maxf(1.0, pts.size())

func intersects(r: Rect2) -> bool:
	var b := bounds()
	if b.end.x <= r.position.x or r.end.x <= b.position.x or b.end.y <= r.position.y or r.end.y <= b.position.y:
		return false   # the rect's own axes
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in pts.size():
		var e := pts[(i + 1) % pts.size()] - pts[i]
		var n := Vector2(-e.y, e.x)
		if n.length_squared() < 1e-12:
			continue
		var qa := INF
		var qb := -INF
		for p in pts:
			var d := n.dot(p)
			qa = minf(qa, d)
			qb = maxf(qb, d)
		var ra := INF
		var rb := -INF
		for c in corners:
			var d := n.dot(c)
			ra = minf(ra, d)
			rb = maxf(rb, d)
		if qb <= ra or rb <= qa:
			return false
	return true
