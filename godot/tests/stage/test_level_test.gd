# Headless test: godot --headless --path godot --script res://tests/stage/test_level_test.gd
# Multiplayer test level (stage/test_level.gd): respawning enemy, gold chest, item chest, boss chest ends the level.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	GameInput.setup()
	var ps: Array = []
	for i in 2:
		var p := Player.new()
		ps.append(p)
	var lvl := TestLevel.new()
	root.add_child(lvl)
	lvl.build(ps, false)
	for p in ps:
		p.set_physics_process(false)
	var so := lvl.objs
	var s := lvl.session
	_check("two players in one coop session", s.coop and s.players.size() == 2)
	_check("one zombie in the zone", lvl.zombie != null and so.zones.size() == 1)
	var z: EnemyBase = lvl.zombie
	if z == null:
		print("DONE fails=", fails)
		quit(1)
		return
	z.set_physics_process(false)
	so.set_physics_process(false)
	# --- respawn
	var dt0 := 1.0 / 60.0
	z._physics_process(dt0)   # first tick runs the init (state hidden) before the kill
	z.kill()
	var t := 0.0
	var dt := 1.0 / 60.0
	while not z.removed and t < 30.0:
		z._physics_process(dt)
		t += dt
	_check("enemy dies and is removed", z.removed, "%.1fs" % t)
	var t2 := 0.0
	while z.removed and t2 < 10.0:
		so._physics_process(dt)
		t2 += dt
	_check("enemy respawns 3..5 s after removal", not z.removed and t2 >= 2.9 and t2 <= 5.2, "%.2fs" % t2)
	_check("respawned inside the zone", z.position.x >= 760 and z.position.x <= 1000, str(z.position))
	# --- gold chest
	var p: Player = ps[0]
	var gold0: int = p.gold
	p.position = lvl.gold_chest.position + Vector2(0, -1)
	_check("gold chest opens", lvl.gold_chest.try_open(p))
	lvl.gold_chest.step(5.0)   # the item comes at the end of the open anim
	_check("gold chest gives 500 gold", p.gold == gold0 + 500 and lvl.gold_chest.item == 5, str(p.gold - gold0))
	# --- item chest
	p.position = lvl.item_chest.position + Vector2(0, -1)
	var n0: int = p.save.count(7321)
	_check("item chest opens", lvl.item_chest.try_open(p))
	_check("item chest rolled the set item", lvl.item_chest.item == 7321, str(lvl.item_chest.item))
	lvl.item_chest.step(5.0)
	_check("item is in the opener's save", p.save.count(7321) == n0 + 1, str(p.save.count(7321)))
	# --- boss chest
	_check("level running before the boss chest", s.result == 0)
	p.position = lvl.boss_chest.position + Vector2(0, -1)
	_check("boss chest opens", lvl.boss_chest.try_open(p))
	_check("boss chest ends the level (result 1)", s.result == 1, str(s.result))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
