# Headless test: godot --headless --path godot --script res://tests/stage/boss_chest_skip_test.gd
# DECISIONS 2026-10-24: no Gergoth in stage00_00; the boss chest is hidden until a player enters its room, opening it clears the stage.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	StageObjects.skip_boss = true   # the old stand-in (bosses are placed by default since 2026-11-13)
	StageObjects.REAL_BOSS_STAGES = []   # this test covers the stand-in path (the real fight: gergoth_arena_test.gd)
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	GameInput.setup()
	var p := Player.new()   # same harness as session_test.gd
	p.hit = hit
	p.position = Vector2(400, 400)
	root.add_child(p)
	p.set_physics_process(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [p])
	var gergoth := 0
	for e in so.static_enemies:
		if e.asset_dir.get_file() == "fafni": gergoth += 1
	_check("no Gergoth placed", gergoth == 0, str(gergoth))
	var c: GimmickChest = so.boss_chest
	_check("boss chest found", c != null)
	if c == null:
		print("DONE fails=", fails)
		quit(1)
		return
	_check("boss room is a room", so.boss_room > 0, str(so.boss_room))
	var pd := PlayerDamage.new()
	p.add_child(pd)
	pd.setup(p, so)
	pd.set_physics_process(false)
	p.damage = pd
	var hud := Hud.create([p])
	root.add_child(hud)
	var session := StageSession.new()
	root.add_child(session)
	session.setup(p, so, hud)
	if c.boss_chest_opened.get_connections().is_empty():   # the tree is not running yet inside _init, so setup skips hook_chests
		session.hook_chests([c])
	await physics_frame
	await physics_frame
	_check("dormant away from the arena", c.dormant and not c.visible)
	_check("arena floors intact before entering", so.fafni_floors.all(func(f): return f.state == GimmickFafniFloor.INTACT))
	_check("cannot open while dormant", not c.try_open(p) and not c.opened)
	p.position = c.position
	p.fx = c.position.x   # movers rewrite position from fx/fy
	p.fy = c.position.y
	await physics_frame
	await physics_frame
	_check("appears in the arena: fading in the air first", c.state == GimmickChest.S_FADE and c.visible and c.falling())
	c.step(2.0)
	for i in 60:
		c.step(0.05)
	_check("then it has landed on its floor", not c.dormant and c.state == GimmickChest.S_CLOSED and c.position.y == c.fall_target, str(c.position))
	var broken := so.fafni_floors.filter(func(f): return f.state != GimmickFafniFloor.INTACT).size()
	var kept: Array = so.fafni_floors.filter(func(f): return f.state == GimmickFafniFloor.INTACT)
	_check("no boss: the 4 floors above the chest break on entering, the chest floor stays", broken == 4 and kept.size() == 1 and absf(kept[0].rect().position.y - c.position.y) <= 16.0, "broken %d" % broken)
	p.position = c.position + Vector2(0, -1)   # the chest has landed: stand on its floor
	_check("opens", c.try_open(p))
	_check("stage clear (result 1)", session.result == 1, str(session.result))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
