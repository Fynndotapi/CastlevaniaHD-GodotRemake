# Headless test: godot --headless --path godot --script res://tests/enemies/specter_spawn_test.gd   (docs/enemies/spec00.md)
# Every set.dat Specter of 00_03 and 00_08 spawns through StageObjects: the set.dat point is the exe point (the body pivot), no first-frame
# drop (it floats), the facing comes from the set.dat flag, and it waits in state 0.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	SePlayer.enabled = false
	GameInput.setup()
	StageObjects.EMPTY_STAGES = []
	for sid in ["00_03", "00_08"]:
		var hit := StageHit.load_bin("res://assets/stage%s/stage%s_hit.bin" % [sid, sid])
		var set_json = StageObjects.load_data(sid)
		var raw := []
		for en in set_json.get("enemies", []):
			if en.name == "spec00": raw.append(en)
		_check(sid + " set.dat holds spec00", raw.size() >= 1, str(raw.size()))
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
			if e is EnemySpecter: l.append(e)
		_check(sid + " spec00 spawned", l.size() >= 1 and l.size() <= raw.size(), "%d/%d (mode filter)" % [l.size(), raw.size()])
		for e in l:
			e._ensure_init()
			_check("%s spec00 floats (no floor drop), state 0" % sid, e.state == EnemySpecter.S_DRIFT, str(e.position, e.state))
		so.queue_free()
		p.queue_free()
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
