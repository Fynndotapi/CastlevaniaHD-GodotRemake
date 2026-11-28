## WA-AL09j: the exe's shared target finder (0x82533fa0 registers, 0x82534460 consumes; CONFIRMED 2026-11-20).
## It registers circle query regions of radius 16 i about the point for i = 1..floor(r / 16), plus a last circle of exactly r when r is not a multiple of 16
## (450 -> rings 16..448 then 450), and walks them smallest first; per ring the FIRST pair found wins (rooms first: the centre's room, its neighbours, room 0; inside
## a room the regions in registration = object update order). Godot has no room lists, so the candidate list order stands for "room + update order": the first
## candidate in the list whose hurt box overlaps the ring wins (not the one whose centre is closest).
class_name RingFinder extends RefCounted

## Ring radii for a range.
static func rings(r: float) -> Array:
	var out: Array = []
	var n := int(floor(r / 16.0))
	for i in range(1, n + 1):
		out.append(16.0 * i)
	if absf(r - 16.0 * n) > 0.0001:
		out.append(r)
	return out

## First candidate (list order) whose hurt box overlaps the smallest circle that has one; null when none within `r`.
static func pick(centre: Vector2, r: float, candidates: Array) -> Node2D:
	for ring in rings(r):
		for e in candidates:
			if not is_instance_valid(e) or ("removed" in e and e.removed) or ("hp" in e and e.hp <= 0.0) or ("visible" in e and not e.visible):
				continue
			var boxes: Array = []
			if e.has_method("hurt_shapes"):
				boxes = e.hurt_shapes()
			elif e.has_method("hurt_boxes"):
				boxes = e.hurt_boxes()
			for hb in boxes:
				var rc: Rect2 = hb.bounds() if hb is HitQuad else hb
				var cp := Vector2(clampf(centre.x, rc.position.x, rc.end.x), clampf(centre.y, rc.position.y, rc.end.y))
				if cp.distance_to(centre) <= ring:
					return e
	return null
