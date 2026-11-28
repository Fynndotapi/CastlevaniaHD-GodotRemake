# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fuhannya_test.gd   (docs/enemies/DLL_FuHannya.md)
# Values from the DLL (0x89011xxx): patrol 120 / Hard 160, turn at the room edge (param 0), step down param x 16 and back up (param != 0), column trigger, dive, rush 1.5 s, return, pause, death effect.
extends SceneTree
const DIR := "res://assets/enemies_dlc/03/dll_hannya/hannya"
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _head(pos: Vector2, facing: int, target: Node2D, param := 0, hard := false) -> EnemyDllFuHannya:
	var h := EnemyDllFuHannya.new()
	h.position = pos
	h.facing = facing
	h.param = param
	h.room_at = func(p: Vector2) -> int: return 1 if (p.x >= 0.0 and p.x < 400.0 and p.y < 1000.0) else 2   # room 1 = x 0..400
	root.add_child(h)
	h.setup(DIR, {"stats": StageObjects._dlc_stats("DLL_FuHannya")}, target, hard)
	return h

func _step(b: EnemyBase, n: int) -> void:
	for i in n:
		b._physics_process(1.0 / 60.0)

func _init() -> void:
	var t := Node2D.new()
	root.add_child(t)
	t.position = Vector2(5000, 5000)
	# 1. patrol at 120 px/s toward the facing; Hard 160
	var h := _head(Vector2(200, 100), 1, t)
	_step(h, 2)
	_check("patrol right at 120", h.state == EnemyDllFuHannya.S_PATROL and h.vel.x == 120.0 and h.dir == 1.0, str(h.vel))
	var hh := _head(Vector2(200, 100), -1, t, 0, true)
	_step(hh, 2)
	_check("Hard patrol left at 160", hh.vel.x == -160.0, str(hh.vel))
	_check("art faces left: right facing = mirrored, one box 18 x 18", h.boxes().size() == 1 and h.boxes()[0].size == Vector2(18, 18))
	# 2. param 0: turn when the room 64 px ahead differs (x + 64 >= 400 -> x >= 336)
	var guard := 0
	while h.dir > 0.0 and guard < 400:
		_step(h, 1)
		guard += 1
	_check("turns near the room edge (x + 64 >= 400)", h.dir == -1.0 and h.position.x > 330.0 and h.position.x < 342.0 and h.vel.x == -120.0, str(h.position))
	# 3. param 2: at the edge steps down 32 px, then patrols back (direction reversed), next edge steps up to y0
	var p := _head(Vector2(300, 100), 1, t, 2)
	guard = 0
	while p.state != EnemyDllFuHannya.S_STEP and guard < 400:
		_step(p, 1)
		guard += 1
	_check("edge with param 2: state step, y0 100, y1 132", p.state == EnemyDllFuHannya.S_STEP and p.y0 == 100.0 and p.y1 == 132.0, str(p.y1))
	_step(p, 2)
	_check("step: down at 120, turned around", p.vel.y == 120.0 and p.vel.x == 0.0 and p.dir == -1.0, str(p.vel))
	guard = 0
	while p.state == EnemyDllFuHannya.S_STEP and guard < 400:
		_step(p, 1)
		guard += 1
	_check("stopped on y1, back to patrol toward the left", p.position.y == 132.0 and p.state == EnemyDllFuHannya.S_PATROL and p.vel.y == 0.0)
	_step(p, 3)
	_check("patrol left at 120", p.vel.x == -120.0)
	# 4. column trigger (mode A): player in the same room, |dx| < 64, |dy| < 512
	var c := _head(Vector2(200, 100), 1, t)
	c.mode_b = false
	_step(c, 2)
	c.rng.seed = 1
	c.entered = true
	c.mode_b = false
	t.position = Vector2(200 + 63, 100 + 300)
	_step(c, 1)
	_check("dive: column entered", c.state == EnemyDllFuHannya.S_DIVE)
	_step(c, 1)
	_check("dive: falls toward the player's height at 120", c.vel.y == 120.0 and c.vel.x == 0.0, str(c.vel))
	guard = 0
	while c.sub == 0 and guard < 400:
		_step(c, 1)
		guard += 1
	_check("rush toward the player's side", c.sub == 1 and c.vel.x == 120.0 and absf(c.position.y - 400.0) < 3.0, str(c.position))
	var x0 := c.position.x
	_step(c, 60)
	_check("rushes 1 s at 120", absf(c.position.x - x0 - 120.0) < 3.0 and c.sub == 1, str(c.position.x - x0))
	guard = 0
	while c.state == EnemyDllFuHannya.S_DIVE and guard < 600:
		_step(c, 1)
		guard += 1
	_check("returned to y0, pause flag set, patrol", c.state == EnemyDllFuHannya.S_PATROL and c.position.y == 100.0 and c.pause)
	# 5. pause: no new dive for 1.5 s although the player stays in the column
	t.position = Vector2(c.position.x, 300)
	_step(c, 1)
	c.mode_b = false   # the mode is rolled at every patrol entry
	for i in 79:
		t.position.x = c.position.x
		_step(c, 1)
	_check("pause 1.5 s: still patrolling", c.state == EnemyDllFuHannya.S_PATROL)
	for i in 20:
		t.position.x = c.position.x
		_step(c, 1)
	_check("after the pause: dives again", c.state == EnemyDllFuHannya.S_DIVE, str(c.state))
	# 6. column needs the same room
	var r := _head(Vector2(380, 100), -1, t)
	r.mode_b = false
	_step(r, 1)
	t.position = Vector2(450, 150)
	_check("other room: no column", not r._column())
	# 7. death: hidden, effect spawned as a stage child, freed by itself, enemy removed
	t.position = Vector2(5000, 5000)
	var d := _head(Vector2(100, 100), 1, t)
	_step(d, 2)
	d.kill()
	var before := root.get_child_count()
	_step(d, 1)
	_check("death: hidden, removed, effect spawned", not d.spr.visible and d.removed and root.get_child_count() == before + 1)
	_check("no boxes after death", d.boxes().is_empty())
	var fx: Node = root.get_child(root.get_child_count() - 1)
	for i in 60:
		await physics_frame
	_check("effect frees itself", not is_instance_valid(fx) or fx.is_queued_for_deletion())
	print("fails: ", fails)
	quit(fails)
