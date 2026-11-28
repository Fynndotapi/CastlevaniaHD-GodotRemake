# Headless test: godot --headless --path godot --script res://tests/enemies/enemy_grounding_test.gd
# stage00_00 set.dat + zone enemies run 4 s with the real hit map; every grounded walker must have solid ground at feet (y or y+1),
# and a Fleaman may only start a hop (or rest) while standing on solid ground (V playtest: walking/hopping in mid-air, landing above floor).
extends SceneTree
const GROUNDED := ["ya_skl", "axe_am", "mino_hd", "honeb", "zombi", "fm68"]
var fails := 0
var hit: StageHit

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _grounded(p: Vector2) -> bool:
	return hit.solid(int(p.x), int(p.y)) or hit.solid(int(p.x), int(p.y) + 1)

func _init() -> void:
	hit = StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var p := Node2D.new()
	p.position = Vector2(-5000, -5000)   # far away: enemies stay in their idle/patrol states
	root.add_child(p)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [p])
	for z in so.zones:   # activate zone pools too (zombie)
		for e in z.members: e.visible = true
	var flea_air_hops := 0
	var flea_rest_bad := 0
	var flea_was_air := {}
	var flea_in_wall := 0
	var flea_prev_bad := {}
	for f in 240:
		await physics_frame
		for e in so.static_enemies:
			if e.removed or e.asset_dir.get_file() != "nirus": continue
			var air: bool = e.airborne
			if e.state != EnemyFleaman.S_HOP and e.state != EnemyFleaman.S_CHASE: continue   # mode 1 crouch / mode 2 drop wait where placed (nirus.md)
			var rest_bad := not air and not _grounded(e.position)   # one frame allowed: setup snap found no floor -> falls next frame
			if rest_bad and flea_prev_bad.get(e, false) and f >= 20: flea_rest_bad += 1   # mode 2 starts where set.dat put it and hops from there (nirus.md "Mode 2"); the exe mover (EnemyTerrain, 0x82243ea8) settles within a few frames
			flea_prev_bad[e] = rest_bad
			if air and e.vel.y < 0.0 and not flea_was_air.get(e, false) and not _grounded(e.position - e.vel / 60.0): flea_air_hops += 1
			flea_was_air[e] = air
			if hit.solid(int(e.position.x), int(e.position.y) - 6): flea_in_wall += 1   # the registered rect (-3, -7, 5, 11) puts the head probe at y - 6; the old y - 20 was the sprite top, not a collision point
	var bad := {}
	var seen := {}
	for e in so.all_enemies():
		var n: String = e.asset_dir.get_file()
		if e.removed or not GROUNDED.has(n): continue
		if n == "zombi" and not e.visible: continue
		if n == "honeb" and e.below != null: continue   # upper skulls stand on the skull below
		if n == "fm68" and e.is_water.is_valid() and e.is_water.call(e.position): continue   # swimming
		seen[n] = seen.get(n, 0) + 1
		if not _grounded(e.position) and e.vel.y <= 0.0:   # standing (not falling) on nothing
			bad[n] = bad.get(n, []) + [e.position]
		var bx: Array = e.boxes()   # art anchor: the body box must end at the feet (canvas-origin OPDs need origin_shift)
		if not bx.is_empty() and absf(bx.map(func(r): return r.end.y).max() - e.position.y) > 8.0:
			bad[n] = bad.get(n, []) + ["box bottom %.0f vs feet %.0f" % [bx.map(func(r): return r.end.y).max(), e.position.y]]
	for n in GROUNDED:
		if seen.has(n):
			_check(n + " on ground (" + str(seen[n]) + ")", not bad.has(n), str(bad.get(n, "")))
	_check("fleaman never rests in mid-air", flea_rest_bad == 0, str(flea_rest_bad))
	_check("fleaman never starts a hop in mid-air", flea_air_hops == 0, str(flea_air_hops))
	_check("fleaman body never inside walls or floors", flea_in_wall == 0, str(flea_in_wall))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
