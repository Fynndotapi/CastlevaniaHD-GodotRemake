# Survey (headless): godot --headless --path godot --script res://tests/tools/spittle_bone_survey.gd
# Every Spittle Bone placed in the chapters that have one: spawn, param, start state, and over 1800 frames the state flips, the tile
# types it stood on (0x823c31d8 below / beside the body) and whether it ever stood inside a solid cell. A jitter / path check, not a test.
extends SceneTree
const STAGES := {"00_00": "stage00", "00_01": "stage00_01", "00_02": "stage00_02", "00_05": "stage00_05", "00_07": "stage00_07", "00_09": "stage00_09"}

func _init() -> void:
	SePlayer.enabled = false
	for sid in STAGES:
		var hit := StageHit.load_bin("res://assets/%s/stage%s_hit.bin" % [STAGES[sid], sid])
		if hit == null:
			print(sid, " no hit bin"); continue
		var p := Player.new()
		p.hit = hit
		root.add_child(p)
		p.set_physics_process(false); p.set_process(false); p.set_process_input(false)
		p.position = Vector2(-5000, -5000)
		var so := StageObjects.new()
		root.add_child(so)
		so.setup(hit, sid, [p])
		await physics_frame
		for e in so.static_enemies:
			if not (e is EnemySpittleBone):
				continue
			e._ensure_init()
			var st0: int = e.state
			var p0: Vector2 = e.position
			var flips := 0
			var consec := 0
			var prev := false
			var last: int = e.state
			var types := {}
			var inside := 0
			var seen := {}
			for f in 1800:
				e._think(1.0 / 60.0)
				var fl: bool = e.state != last
				if fl: flips += 1
				if fl and prev:
					consec += 1
					print("  consecutive flip f%d -> state %d at %s dir %s tile below %s" % [f, e.state, e.position, e.dir, "0x%02x" % hit.tile_px(int(e.position.x), int(e.position.y) + 1)])
				prev = fl
				last = e.state
				seen[e.state] = true
				var q: Vector2 = e.position
				types[hit.type_at(int(q.x) >> 4, int(q.y) >> 4)] = true
				var g: Vector2 = e.grav() if e.has_method("grav") else Vector2(0, 1)
				types[hit.type_at(int(q.x + g.x * 2) >> 4, int(q.y + g.y * 2) >> 4)] = true
				if hit.solid(int(q.x), int(q.y)) and (hit.type_at(int(q.x) >> 4, int(q.y) >> 4) & 2) != 0 and not _on_face(hit, q, g):
					inside += 1
			var tl := []
			for t in types: tl.append("0x%02x" % t)
			print("%s spawn %s param 0x%x start %d -> %s flips %d consec %d inside %d states %s types %s" % [sid, e.spawn_pos, e.param, st0, e.position, flips, consec, inside, seen.keys(), tl])
		so.queue_free()
		p.queue_free()
		await physics_frame
	quit(0)

func _on_face(hit: StageHit, q: Vector2, g: Vector2) -> bool:   # the exe keeps the body ON the first solid row / column of its surface
	return not hit.solid(int(q.x - g.x), int(q.y - g.y))
