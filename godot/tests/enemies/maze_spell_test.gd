# Headless test: godot --headless --path godot --script res://tests/enemies/maze_spell_test.gd   (docs/enemies/maze.md "Spell object")
# Aliorumnas's spell object 0x82230150: decision ~0.8 s after the cast, result 4 without an absorber, the absorb flight (result 3 in
# <= 2.7 s), the learn roll, the abort (particles home in 0.2 s, then the cast), the maze losing a taken spell, and every effect
# (triangle, streaks, ring, the object) freeing itself.
extends SceneTree
var fails := 0

const STUB := """extends Node2D
var on := true
var lck := 0.0
var got := []
var save = self
func absorbs_glyphs() -> bool: return on
func target_point() -> Vector2: return global_position + Vector2(0, -20.5)
func acquire(id: int, d: int) -> void: got.append(id)
"""

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _wait(n: int) -> void:
	for i in n: await physics_frame

func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(s * 1000.0):
		await physics_frame

func _init() -> void:
	SePlayer.enabled = false
	var stage := Node2D.new()
	root.add_child(stage)
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	var pl: Node2D = gs.new()
	pl.position = Vector2(300, 300)
	stage.add_child(pl)
	# 1. nobody absorbs: result 4 after the triangle's grow (~0.8 s), then removed on remove()
	var s := EnemyMazeSpell.spawn(stage, Vector2(100, 280), 1, false, 1234)
	await process_frame   # the deferred add_child of the streaks lands at the end of the frame
	_check("the streak implosion is made at creation (0x82231808; its add_child used to fail inside the spell's _ready)", stage.get_children().any(func(c): return c is EnemyMazeSpell.MazeSpellStreaks), str(stage.get_children()))
	var t0 := Time.get_ticks_msec()
	while s.result == 1 and Time.get_ticks_msec() - t0 < 3000:
		await physics_frame
	var dt := (Time.get_ticks_msec() - t0) / 1000.0
	_check("no absorber: result 4 at ~0.8 s", s.result == 4 and dt > 0.6 and dt < 1.2, "%d %.2f s" % [s.result, dt])
	s.remove()
	await _wait(3)
	_check("removed after the kill flag", not is_instance_valid(s))
	await _secs(1.0)
	_check("triangle and streaks freed themselves", stage.get_child_count() == 1, str(stage.get_children()))
	# 2. absorbed: result 2 at the decision, 3 once all 25 arrived (<= 2.7 s), learn item 2061 + kind with a low seed
	s = EnemyMazeSpell.spawn(stage, Vector2(100, 280), 2, true, 3)   # seed 3 % 10000 < 60 % -> learns
	while s.state < 2:
		s.set_target(pl)
		await physics_frame
	s.set_target(pl)
	await physics_frame
	_check("absorbing: result 2, goal = body centre - 12", s.result == 2 and s.goal.is_equal_approx(Vector2(300, 300 - 20.5 - 12)), "%d %s" % [s.result, s.goal])
	t0 = Time.get_ticks_msec()
	while s.result == 2 and Time.get_ticks_msec() - t0 < 4000:
		s.set_target(pl)
		await physics_frame
	dt = (Time.get_ticks_msec() - t0) / 1000.0
	_check("all 25 arrive within 2.7 s: result 3", s.result == 3 and dt < 2.9, "%d %.2f s" % [s.result, dt])
	_check("every particle on the goal", s.parts.all(func(p): return (s.position + p.off).distance_to(s.goal) < 0.01))
	await _secs(0.7)
	_check("learned Fulgur (item 2063), object gone after the 0.5 s fade", pl.got == [2063] and not is_instance_valid(s), str(pl.got))
	await _secs(0.8)
	_check("ring, triangle, streaks freed", stage.get_child_count() == 1, str(stage.get_children()))
	# 3. abort: the player lets go mid-flight -> home in 0.2 s, then result 4
	s = EnemyMazeSpell.spawn(stage, Vector2(100, 280), 0, false, 9999)
	while s.result != 2:
		s.set_target(pl)
		await physics_frame
	await _secs(0.3)
	pl.on = false
	s.set_target(null)
	await physics_frame
	_check("let go mid-absorb: abort, particles return", s.state == 4 or s.abort, str(s.state))
	t0 = Time.get_ticks_msec()
	while s.result == 2 and Time.get_ticks_msec() - t0 < 2000:
		s.set_target(null)
		await physics_frame
	_check("after the return: result 4 (the maze casts)", s.result == 4 and s.parts.all(func(p): return p.off == p.home), str(s.result))
	s.remove()
	# 4. the maze: a taken spell is lost
	pl.on = true
	var m := EnemyAliorumnas.new()
	m.position = Vector2(200, 300)
	m.facing = 1
	stage.add_child(m)
	m.setup("res://assets/enemies/maze", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/maze/enemy.json")), pl)
	await _wait(3)
	m.spell = 1
	m.state = EnemyAliorumnas.S_CAST
	m.sub = 2
	m.spr.stop()
	t0 = Time.get_ticks_msec()
	while m.spells[1] and Time.get_ticks_msec() - t0 < 5000:
		await physics_frame
	_check("maze: a Shanoa holding Up takes Grando, the maze loses it", not m.spells[1] and m.spells[0] and m.spells[2], str(m.spells))
	# Triangle afterimage 0x82233d28(0.4, 1.0, 0.16): two ghosts at 0.16 / 0.32 s back, colour x 0.6 / 0.2, recorded angle; the trail goes with the triangle.
	var tri := EnemyMazeSpell.MazeSpellTriangle.spawn(stage, Vector2(600, 200), false, 0)
	await _secs(0.5)
	var gh: Array = tri.ghosts()
	var trail_ok := stage.get_children().any(func(c): return c is EnemyMazeSpell.MazeSpellTriangleTrail)
	_check("triangle afterimage: 2 ghosts, f 0.6 / 0.2, older angle", gh.size() == 2 and absf(gh[0].f - 0.6) < 0.06 and absf(gh[1].f - 0.2) < 0.06 and absf(angle_difference(gh[0].rot, tri.rotation)) > 0.3 and trail_ok, str(gh))
	tri.set_mode(2)
	await _secs(1.0)
	_check("triangle and its trail freed", not is_instance_valid(tri) and not stage.get_children().any(func(c): return c is EnemyMazeSpell.MazeSpellTriangleTrail))
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
