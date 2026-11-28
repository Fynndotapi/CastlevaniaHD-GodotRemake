# Headless test: godot --headless --path godot --script res://tests/enemies/buer_spawn_test.gd   (docs/enemies/buer.md)
# Every set.dat Buer of 00_04, 00_07 and 00_08 spawns through StageObjects: the ball centre is the exe point, the 100 px ray + probe (0, 22) of the first-frame drop
# puts it on the ground (or it falls when no floor is within 100 px), it waits in state 0 and faces the way its set.dat flag says (flag 0 left, flag 1 right).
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
	for pair in [["00_04", -1], ["00_07", -1], ["00_08", -1]]:
		var sid: String = pair[0]
		var hit := StageHit.load_bin("res://assets/stage%s/stage%s_hit.bin" % [sid, sid])
		var set_json = StageObjects.load_data(sid)
		var raw := []
		for en in set_json.get("enemies", []):
			if en.name == "buer": raw.append(en)
		_check(sid + " set.dat holds buer", raw.size() >= 1, str(raw.size()))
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
			if e is EnemyBuer: dw.append(e)
		_check(sid + " buer spawned", dw.size() >= 1 and dw.size() <= raw.size(), "%d/%d (normal / hard filter)" % [dw.size(), raw.size()])
		for e in dw:
			e._ensure_init()
			var feet := int(e.position.y + EnemyBuer.FEET)
			var g := _gap(hit, int(e.position.x), feet)
			e._physics_process(1.0 / 60.0)
			e._physics_process(1.0 / 60.0)
			_check("%s buer at %s: ball bottom on the ground, or falling when no floor is within the 100 px ray (+0x125)" % [sid, e.position], g == 0 or g == 1 or e.vel.y > 0.0, "gap=%d vel.y=%s" % [g, e.vel.y])
			_check("%s buer waits (state 0), dir %d" % [sid, int(e.dir)], e.state == EnemyBuer.S_WAIT and e.dir == float(e.facing), str(e.vel))
		so.queue_free()
		p.queue_free()
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
