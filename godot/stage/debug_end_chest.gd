# Debug end chest spot (V 2026-11-13): a boss chest placed before the boss arena, so a stage can be ended without killing the boss.
# NOT in the original: a debug tool like F3 / F4 (roadmap "Hide the debug tools"). The spot is searched on the collision grid:
# a walk / fall / jump flood fill from start point 0 over standable cells; the first reached cell inside the boss room (the room id
# of the boss, hit.room_at) ends the search, the chest stands 3 cells back along the path on the last floor outside that room.
# INFERRED: jump reach (JUMP_UP rows, JUMP_DX columns) is a loose bound, not the player's physics; V checks the spot in play.
class_name DebugEndChest extends RefCounted
const JUMP_UP := 5   # double jump rises about 6.6 rows (apex 72.5 px first jump, FACTS.md), 5 kept as margin
const JUMP_DX := 6
const BACK := 3

# standing cell: the cell (tx, ty) is free with two free cells above, and the cell below has a floor bit (0x01, one-way ledges included)
static func standable(hit: StageHit, tx: int, ty: int) -> bool:
	if tx < 0 or ty < 2 or tx >= hit.w or ty + 1 >= hit.h:
		return false
	for k in 3:
		if _blocks(hit, tx, ty - k):
			return false
	return _blocks(hit, tx, ty + 1) or _oneway(hit, tx, ty + 1)

static func _blocks(hit: StageHit, tx: int, ty: int) -> bool:
	return hit.solid(tx * 16 + 8, ty * 16 + 8)

static func _oneway(hit: StageHit, tx: int, ty: int) -> bool:
	var t := hit.type_at(tx, ty)
	return t & 1 != 0 and t & 2 == 0

# {"pos": Vector2 (x, floor y px), "reached": bool, "path": Array[Vector2i]} ; pos = Vector2.INF when nothing is found
# seeds: floor points the player stands on by design (start points, set.dat treasure boxes): the gimmick routes (lifts, switches, doors) between them
# are not modelled, so every seed counts as reached (INFERRED).
# anchor: a boss door near the boss (the chest stands outside it: farther from the boss than the door), else the boss itself.
static func find(hit: StageHit, seeds: Array, target: Vector2, anchor := Vector2.INF) -> Dictionary:
	if anchor == Vector2.INF:
		anchor = target
	var door_d := anchor.distance_to(target)
	var parent := {}
	var queue: Array = []
	for s in seeds:
		var sx := int(s.x) >> 4
		for dy in [0, -1, 1, -2, 2, 3, 4, 5, 6, 7, 8]:
			var c := Vector2i(sx, ((int(s.y) - 1) >> 4) + dy)
			if standable(hit, c.x, c.y):
				if not parent.has(c):
					parent[c] = Vector2i(-1, -1)
					queue.append(c)
				break
	var room := hit.room_at(int(target.x) >> 4, int(target.y) >> 4)
	var qi := 0
	var found := Vector2i(-1, -1)
	while qi < queue.size():
		var c: Vector2i = queue[qi]
		qi += 1
		if hit.room_at(c.x, c.y) == room and absf(c.x * 16.0 - target.x) < 640.0:
			found = c
			break
		for n in _neighbours(hit, c):
			if not parent.has(n):
				parent[n] = c
				queue.append(n)
	if found.x < 0:   # not reached: stand 160 px from the target on the spawn side, on the nearest reached floor
		var best := Vector2i(-1, -1)
		var bd := 1e18
		for c in parent:
			var cp := Vector2(c.x * 16.0 + 8.0, (c.y + 1) * 16.0)
			var d := cp.distance_to(anchor)
			if hit.room_at(c.x, c.y) == room:
				d += 400.0   # prefer a floor outside the boss room
			if cp.distance_to(target) >= maxf(160.0, door_d) and d >= 48.0 and d < bd:
				bd = d
				best = c
		if best.x < 0:
			return {"pos": Vector2.INF, "reached": false, "path": []}
		return {"pos": Vector2(best.x * 16 + 8, (best.y + 1) * 16), "reached": false, "path": [], "n": parent.size()}
	var path: Array = []
	var cur := found
	while cur.x >= 0:
		path.push_front(cur)
		cur = parent[cur]
	var idx := path.size() - 1
	while idx > 0 and hit.room_at(path[idx].x, path[idx].y) == room:
		idx -= 1
	idx = maxi(0, idx - BACK + 1)
	var cell: Vector2i = path[idx]
	return {"pos": Vector2(cell.x * 16 + 8, (cell.y + 1) * 16), "reached": true, "path": path}

static func _neighbours(hit: StageHit, c: Vector2i) -> Array:
	var out: Array = []
	for dx in [-1, 1]:
		var x: int = c.x + dx
		for dy in [0, -1, 1]:   # walk, one-row step up / down (slopes, stairs)
			if standable(hit, x, c.y + dy):
				out.append(Vector2i(x, c.y + dy))
				break
		if not _blocks(hit, x, c.y) and not standable(hit, x, c.y):   # walk off a ledge: fall to the first floor below
			for k in range(1, 40):
				if _blocks(hit, x, c.y + k):
					break
				if standable(hit, x, c.y + k):
					out.append(Vector2i(x, c.y + k))
					break
	var head := 0   # free rows above the origin cell (the jump needs the rows it rises through)
	while head < JUMP_UP + 2 and not _blocks(hit, c.x, c.y - 3 - head):
		head += 1
	for dy in range(1, mini(JUMP_UP, head + 2) + 1):   # jump onto a floor up to JUMP_UP rows above within JUMP_DX columns
		for dx in range(-JUMP_DX, JUMP_DX + 1):
			var n := Vector2i(c.x + dx, c.y - dy)
			if dx != 0 and standable(hit, n.x, n.y):
				out.append(n)
	return out
