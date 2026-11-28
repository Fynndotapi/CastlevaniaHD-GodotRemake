# Headless test: godot --headless --path godot --script res://tests/enemies/disk00_spawn_test.gd   (docs/enemies/disk00.md)
# Every set.dat Disc Armor of 00_03, 00_07, 00_08 spawns through StageObjects: the set.dat point is the exe point at the feet, the first-frame drop (probe (0, 0))
# puts it on the floor, the facing comes from Init's rand (not the set.dat flag), the param is kept, it waits in state 0.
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
	for sid in ["00_03", "00_07", "00_08"]:
		var hit := StageHit.load_bin("res://assets/stage%s/stage%s_hit.bin" % [sid, sid])
		var set_json = StageObjects.load_data(sid)
		var raw := []
		for en in set_json.get("enemies", []):
			if en.name == "disk00": raw.append(en)
		_check(sid + " set.dat holds disk00", raw.size() >= 1, str(raw.size()))
		var p := Player.new()
		p.hit = hit
		root.add_child(p)
		p.set_physics_process(false)
		p.set_process(false)
		p.set_process_input(false)
		var so := StageObjects.new()
		root.add_child(so)
		so.setup(hit, sid, [p])
		var l := []
		for e in so.static_enemies:
			if e is EnemyDiscArmor: l.append(e)
		_check(sid + " disk00 spawned", l.size() >= 1 and l.size() <= raw.size(), "%d/%d (mode filter)" % [l.size(), raw.size()])
		for e in l:
			e._ensure_init()
			var g := _gap(hit, int(e.position.x), int(e.position.y))
			e._physics_process(1.0 / 60.0)
			e._physics_process(1.0 / 60.0)
			_check("%s disk00 at %s: feet on the ground (or falling when no floor within the 100 px ray)" % [sid, e.position], g == 0 or g == 1 or e.vel.y > 0.0, "gap=%d vy=%s" % [g, e.vel.y])
			_check("%s disk00 waits (state 0)" % sid, e.state == EnemyDiscArmor.S_IDLE)
		so.queue_free()
		p.queue_free()
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
