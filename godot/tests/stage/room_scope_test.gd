# Headless test: godot --headless --path godot --script res://tests/stage/room_scope_test.gd
# Room scope of the box search 0x823c4e00 (docs/stages/00_00.md fix 5): a query in room q sees the regions of room q, q's .hit2 list and room 0.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var h := StageHit.new()
	h.w = 40
	h.h = 4
	h.data.resize(40 * 4 * 2)
	for y in 4:
		for x in 40:
			h.data[(y * 40 + x) * 2] = 1 if x < 10 else (2 if x < 20 else (3 if x < 30 else 0))
	_check("no list data: everything in scope", h.scope_sees(1, 3) and h.scope_sees_px(Vector2(8, 8), Vector2(400, 8)))
	h.hit2 = {1: [2], 2: [3], 3: [2]}   # 2 lists 3 but 1 / 3 do not touch; 1 -> 2 is one-way
	_check("hit_rooms(1) = own room + list + room 0", h.hit_rooms(1) == [1, 2, 0], str(h.hit_rooms(1)))
	_check("touching rooms see each other (1 -> 2, 3 -> 2)", h.scope_sees(1, 2) and h.scope_sees(3, 2))
	_check("non-touching rooms do not (1 -> 3, 3 -> 1)", not h.scope_sees(1, 3) and not h.scope_sees(3, 1))
	_check("one-way pair: 2 lists 3 but 2 does not list 1", h.scope_sees(2, 3) and not h.scope_sees(2, 1))
	_check("room 0 boxes are seen from everywhere (stage-wide)", h.scope_sees(1, 0) and h.scope_sees(2, 0) and h.scope_sees(3, 0))
	_check("a query in room 0 only sees room 0 regions", h.scope_sees(0, 0) and not h.scope_sees(0, 1))
	_check("own room always in scope", h.scope_sees(1, 1) and h.scope_sees(3, 3))
	_check("from pixels: (8, 8) room 1 vs (170, 8) room 2 yes, vs (330, 8) room 3 no, vs (500, 8) room 0 yes", h.scope_sees_px(Vector2(8, 8), Vector2(170, 8)) and not h.scope_sees_px(Vector2(8, 8), Vector2(330, 8)) and h.scope_sees_px(Vector2(8, 8), Vector2(500, 8)))
	# the player attack walk
	var so := StageObjects.new()
	so.hit = h
	var ca := CharacterAttack.new()
	ca.stage = so
	_check("CharacterAttack.in_room_scope follows the hit map", ca.in_room_scope(Vector2(8, 8), Vector2(170, 8)) and not ca.in_room_scope(Vector2(8, 8), Vector2(330, 8)) and ca.in_room_scope(Vector2(8, 8), Vector2(500, 8)))
	var ca2 := CharacterAttack.new()
	_check("no stage: in scope", ca2.in_room_scope(Vector2.ZERO, Vector2(1e5, 1e5)))
	# the enemy-attack-vs-player walk
	var pd := PlayerDamage.new()
	pd.stage = so
	_check("PlayerDamage._in_scope: enemy in a touching room yes, non-touching no, room 0 yes", pd._in_scope(Rect2(4, 4, 8, 8), Vector2(170, 8)) and not pd._in_scope(Rect2(4, 4, 8, 8), Vector2(330, 8)) and pd._in_scope(Rect2(4, 4, 8, 8), Vector2(500, 8)))
	var pd2 := PlayerDamage.new()
	_check("PlayerDamage._in_scope without a stage: in scope", pd2._in_scope(Rect2(), Vector2(1e5, 1e5)))
	# the real lists (hit2bin.mjs writes <stage>_rooms.json)
	var r := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var sym := true
	for a in r.hit2:
		for b in r.hit2[a]:
			sym = sym and int(a) in r.hit_rooms(int(b))
	_check("00_00: 50 room lists loaded, symmetric (every listed room lists back)", r.hit2.size() == 50 and sym, str(r.hit2.size()))
	var any_room := -1
	for k in r.hit2:
		if not r.hit2[k].is_empty():
			any_room = k
			break
	_check("00_00: a room sees its neighbours, not a far room", any_room > 0 and r.scope_sees(any_room, int(r.hit2[any_room][0])) and not r.scope_sees(any_room, 49 if any_room != 49 and not (49 in r.hit2[any_room]) else 48))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
