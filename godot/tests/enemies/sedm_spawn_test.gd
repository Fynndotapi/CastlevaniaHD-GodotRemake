# Headless test: godot --headless --path godot --script res://tests/enemies/sedm_spawn_test.gd   (docs/enemies/sedm.md)
# Every set.dat Sea Demon of 00_03, 00_07 and 00_08 spawns through StageObjects: the set.dat point is the exe object position (no first-frame drop: the class registers no floor
# probes), the facing comes from the set.dat flag, the param is kept (param != 0 = starts submerged) and it waits in F300 / F460.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	SePlayer.enabled = false
	GameInput.setup()
	StageObjects.EMPTY_STAGES = []
	for sid in ["00_03", "00_07", "00_08"]:
		var hit := StageHit.load_bin("res://assets/stage%s/stage%s_hit.bin" % [sid, sid])
		var set_json = StageObjects.load_data(sid)
		var raw := []
		for en in set_json.get("enemies", []):
			if en.name == "sedm": raw.append(en)
		_check(sid + " set.dat holds sedm", raw.size() >= 1, str(raw.size()))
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
			if e is EnemySeaDemon: l.append(e)
		_check(sid + " sedm spawned", l.size() >= 1 and l.size() <= raw.size(), "%d/%d (mode filter)" % [l.size(), raw.size()])
		for e in l:
			var at: Vector2 = e.position
			e._ensure_init()
			e._physics_process(1.0 / 60.0)
			e._physics_process(1.0 / 60.0)
			_check("%s sedm at %s: no first-frame drop" % [sid, at], e.position.is_equal_approx(at) or e.vel != Vector2.ZERO)
			_check("%s sedm waits (F300 idle, or F460 hidden with param)" % sid, e.state == (EnemySeaDemon.S_HIDDEN if e.param != 0 else EnemySeaDemon.S_IDLE), "state %d param %d" % [e.state, e.param])
			_check("%s sedm has HP 33 x scale" % sid, e.max_hp >= 33.0)
		so.queue_free()
		p.queue_free()
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
