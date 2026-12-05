# Headless test: godot --headless --path godot --script res://tests/enemies/enemy_fall_test.gd
# Task 65 regression: every ground walker of stage00_00 is lifted DROP px above its set.dat floor (as after a knock-back or a walk off a
# ledge) and must land ON the floor surface (solid at feet, free 2 px above) at its original floor y: no tunnelling, no embedding.
# Before task 65: skeletons landed 2.5 px inside the floor, axe knights up to 65 px below it (fell through), zombies likewise.
extends SceneTree
const WALKERS := ["ya_skl", "axe_am", "mino_hd", "zombi", "nirus"]
const DROPS := [48, 200, 600]
var th := TestHarness.new(self)
var hit: StageHit

func _init() -> void:
	for drop in DROPS:
		hit = StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")   # fresh map: movers of the previous run are freed
		var p := Node2D.new()
		var stand_in := GDScript.new()   # gimmicks read the player's body_rect(): a bare Node2D raised SCRIPT ERRORs
		stand_in.source_code = "extends Node2D\nfunc body_rect() -> Rect2:\n\treturn Rect2(position + Vector2(-4, -39), Vector2(8, 39))\n"
		stand_in.reload()
		p.set_script(stand_in)
		p.position = Vector2(-5000, -5000)
		root.add_child(p)
		var so := StageObjects.new()
		root.add_child(so)
		so.setup(hit, "00_00", [p])
		for z in so.zones:
			for e in z.members: e.visible = true
		for f in so.fafni_floors: f.message(0, f.position)   # intact fafniFloor rows are solid tiles in the 600 px drop columns (task 60): break them so the fall path is free
		await physics_frame
		await physics_frame
		var start := {}
		for e in so.all_enemies():
			var n: String = e.asset_dir.get_file()
			if e.removed or not WALKERS.has(n) or not e.visible: continue
			if n == "nirus" and e.state != EnemyFleaman.S_HOP and e.state != EnemyFleaman.S_CHASE: continue
			
			var y := int(e.position.y)
			if not (hit.solid(int(e.position.x), y) or hit.solid(int(e.position.x), y + 1)): continue   # only enemies standing now
			if n == "nirus" and e.airborne: continue
			var free := true   # lift only where the column above is free (a real fall path)
			for i in range(1, drop + 48):
				if hit.solid(int(e.position.x), y - i): free = false; break
			if not free: continue
			start[e] = y
			e.position.y -= drop
			e.vel = Vector2.ZERO
		var low := {}   # feet y at the first landing (deepest y while still falling): must be the floor it started on
		for f in 240:
			await physics_frame
			for e in start:
				if low.has(e) and low[e] < 0.0: continue   # landed (stored negated)
				var y: float = e.position.y
				if BodyProbe.on_floor(hit.point, e.position) and y > start[e] - drop + 1.0: low[e] = -y
				else: low[e] = maxf(low.get(e, -1e9), y)
		for e in low: low[e] = absf(low[e])
		var bad := []
		for e in start:
			var x := int(e.position.x)
			var y := int(e.position.y)
			var nm: String = e.asset_dir.get_file()
			var surf: bool = (hit.solid(x, y) or hit.solid(x, y + 1)) and not hit.solid(x, y - 2)
			surf = surf or (e.exe_terrain != null and not e.exe_terrain.in_air)   # the base collision also stands on one-way / plate tiles (type 0x35 ...) that solid() does not report
			# the Fleaman lands through the exe resolve 0x82243ea8 (EnemyTerrain, commit 83b938e1): foot probe 0 adds dy + 1 and the integer floor_ofs snap keeps
			# the fraction, so a landing frame can sit one row + a fraction below its resting row (1504 -> 1505.75); the other walkers keep the task-65 1 px rule
			var tol := 2.0 if nm == "nirus" or e.exe_terrain != null else 1.0   # EnemyBase.exe_terrain classes (BT-2) land through the same exe resolve
			if low[e] >= start[e] + tol: bad.append("%s %s fell to y %.1f past floor %d" % [nm, e.position, low[e], start[e]])
			elif nm == "nirus" or nm == "zombi":   # keep hopping / walking: only the no-pass rule and a surface when at rest
				if not surf and not (nm == "nirus" and e.airborne): bad.append("%s %s not on a surface" % [nm, e.position])
			elif not surf and e.vel.y <= 0.0: bad.append("%s %s not on a surface after landing at %.1f" % [nm, e.position, low[e]])   # walkers patrol on afterwards (may walk off a ledge / lose a moving floor and be falling at the end)
		th.check("drop %d px: %d walkers land on the floor surface" % [drop, start.size()], bad.is_empty() and start.size() > 0, str(bad))
		so.queue_free()
		p.queue_free()
		await physics_frame
	th.finish()
