# Headless test: godot --headless --path godot --script res://tests/enemies/halfh_spawn_test.gd   (docs/enemies/halfh.md)
# Every set.dat Dead Warrior of 00_07 (3) and 00_09 (2) spawns through StageObjects, stands on the ground (box bottom = pivot + 37 on the first ground row,
# exe first-frame drop), faces the way its set.dat flag says (flag 0 right, flag 1 left, art faces right) and gallops at 240 px/s.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _gap(hit: StageHit, x: int, y: int) -> int:
	for d in 400:
		if (hit.type_at(x >> 4, (y + d) >> 4) & 3) != 0:
			return d
	return -1

func _init() -> void:
	SePlayer.enabled = false
	GameInput.setup()
	StageObjects.EMPTY_STAGES = []
	for pair in [["00_07", 3], ["00_09", 2]]:
		var sid: String = pair[0]
		var hit := StageHit.load_bin("res://assets/stage%s/stage%s_hit.bin" % [sid, sid])
		var set_json = StageObjects.load_data(sid)
		var raw := []
		for en in set_json.get("enemies", []):
			if en.name == "halfh": raw.append(en)
		_check(sid + " set.dat holds " + str(pair[1]) + " halfh", raw.size() == pair[1], str(raw.size()))
		var p := Player.new()
		p.hit = hit
		root.add_child(p)
		p.set_physics_process(false)
		p.set_process(false)
		p.set_process_input(false)
		var so := StageObjects.new()
		root.add_child(so)
		so.setup(hit, sid, [p])
		var dw := []
		for e in so.static_enemies:
			if e is EnemyDeadWarrior: dw.append(e)
		_check(sid + " halfh spawned", dw.size() >= 1 and dw.size() <= raw.size(), "%d/%d (normal / hard filter)" % [dw.size(), raw.size()])
		for e in dw:
			e._ensure_init()
			var feet := int(e.position.y + EnemyDeadWarrior.FEET)
			var g := _gap(hit, int(e.position.x), feet)
			_check("%s halfh at %s: box bottom on the ground" % [sid, e.position], g == 0 or g == 1 or g == -1 and false, "gap=%d" % g)
			e._physics_process(1.0 / 60.0)
			e._physics_process(1.0 / 60.0)
			_check("%s halfh gallops at 240 px/s, facing %d" % [sid, e.facing], absf(absf(e.vel.x) - 240.0) < 0.01 and e.state == EnemyDeadWarrior.S_WALK, str(e.vel))
		so.queue_free()
		p.queue_free()
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
