# Headless test: godot --headless --path godot --script res://tests/enemies/axe_knight_ledge_test.gd
# Ledge edges from the exe (0x822f4ea8, docs/enemies/axe_am.md): the knight has no hop routine. A 5 px ray down from part 0 + (2 s, 25) that misses
# (or a wall within 15 px at part 0) turns the patrol around and stops the approach; the charge slide (state 4 sub 3, vx x 0.95 per frame)
# does not carry him over either (the Think start resets vx = dir.x x +0xf400 = 0 before the decay). V reported (Xenia 2026-10-26) that he jumps down off ledges:
# roadmap M1/18 "Questions for V". Grid: floor (type 3) at row 10 for columns 0..9, a lower floor at row 16.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _grid() -> StageHit:
	var h := StageHit.new()
	h.w = 40
	h.h = 24
	h.data.resize(h.w * h.h * 2)
	for ty in h.h:
		for tx in h.w:
			var t := 0
			if ty == 10 and tx < 10: t = 3
			if ty >= 16: t = 3
			h.data[(ty * h.w + tx) * 2 + 1] = t
	return h

func _knight(hit: StageHit, x: float, facing: int, target: Node2D, param := 0) -> EnemyAxeKnight:
	var k := EnemyAxeKnight.new()
	k.param = param
	k.position = Vector2(x, 160)
	k.facing = facing
	k.hit = hit
	k.land_sweep = true
	k.is_solid = hit.point
	k.on_ground = func() -> bool: return BodyProbe.on_floor(hit.point, k.position)
	root.add_child(k)
	k.setup("res://assets/enemies/axe_am", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/axe_am/enemy.json")), target)
	k.position = Vector2(x, 160)
	return k

func _init() -> void:
	SePlayer.enabled = false
	var target := Node2D.new()
	target.position = Vector2(5000, 160)   # far away: patrol only
	root.add_child(target)
	var hit := _grid()
	var k := _knight(hit, 140.0, 1, target)
	var max_x := 0.0
	var turned := false
	for i in 60 * 8:
		await physics_frame
		max_x = maxf(max_x, k.position.x)
		if k.dir.x < 0.0: turned = true
	_check("patrol turns at the ledge edge (never steps off)", turned and k.position.y == 160.0 and max_x < 160.0 - 2.0 + 1.0, "max x %.1f y %.1f" % [max_x, k.position.y])
	k.queue_free()
	var k2 := _knight(hit, 140.0, 1, target, 16)
	await physics_frame
	k2.dir = Vector2(1, 0)
	_check("edge probe (mode 3, +0xf3e9 = 1) sees the lip 2 px ahead", not k2.can_go() == (k2.position.x + 2.0 >= 160.0), "x %.1f" % k2.position.x)
	k2.position.x = 158.5
	_check("can_go false at the lip", not k2.can_go())
	# charge toward the lip: sub 2 dashes, the probe fails -> sub 3, which stops dead at the edge
	k2.position.x = 140.0
	k2.dir = Vector2(1, 0)
	k2.speed = 0.0
	k2.state = EnemyAxeKnight.S_CHARGE
	k2.sub = 2
	k2.at = 0.0
	k2._play_from(4, 0.0, false)
	var stopped_sub3 := false
	for i in 30:
		await physics_frame
		if k2.sub == 3: stopped_sub3 = true
	_check("the charge stops at the lip (sub 3), never leaves the ledge", stopped_sub3 and k2.position.y == 160.0 and k2.position.x < 164.0, "pos %s" % k2.position)
	print("axe_knight_ledge_test: ", "OK" if fails == 0 else "FAILED %d" % fails)
	quit(1 if fails else 0)
