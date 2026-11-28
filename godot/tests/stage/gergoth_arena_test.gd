# Headless test: godot --headless --path godot --script res://tests/stage/gergoth_arena_test.gd   (roadmap M7/01)
# stage00_00 spawns the real Gergoth (set.dat `fafni`); the boss chest stays dormant until his death finishes, then opens and clears the stage.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	GameInput.setup()
	var p := Player.new()
	p.hit = hit
	p.position = Vector2(400, 400)
	root.add_child(p)
	p.set_physics_process(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [p])
	var g: EnemyGergoth = so.boss as EnemyGergoth
	_check("Gergoth placed from set.dat", g != null and so.static_enemies.has(g))
	var c: GimmickChest = so.boss_chest
	_check("boss chest found, not skipped", c != null and not so.boss_skipped)
	if g == null or c == null:
		print("DONE fails=", fails)
		quit(1)
		return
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
	if c.boss_chest_opened.get_connections().is_empty():
		session.hook_chests([c])
	var bgm := BgmPlayer.create("00_00")
	root.add_child(bgm)
	bgm.play_stage()
	bgm.watch(so.all_enemies())
	await physics_frame
	await physics_frame
	_check("stage music before the fight", bgm.slot == -1)
	_check("Gergoth asleep, chest dormant", g.state == EnemyGergoth.S_ASLEEP and c.dormant and not c.visible)
	# A player in the arena rooms must not break the floors (only Gergoth does) nor wake the chest.
	p.position = c.position
	p.fx = c.position.x
	p.fy = c.position.y
	await physics_frame
	await physics_frame
	_check("arena floors stay intact (Gergoth breaks them)", so.fafni_floors.all(func(f): return f.state == GimmickFafniFloor.INTACT))
	_check("chest still dormant with Gergoth alive", c.dormant and not c.try_open(p))
	# Fight start: a hit wakes him and the boss cue plays.
	g.receive_hit(1.0)
	_check("hit wakes him, boss music starts", g.state == EnemyGergoth.S_WAKE and bgm.slot == 0)
	# Kill: past the floor break the phase clamp is off; the chest waits for the end of the death state.
	g.broken = true
	g._fire_beam()   # closing pass 4: the laser goes into its fade (still hurting), the tongues live on
	g._spit()
	var shots: Array = g._shots.duplicate()
	for i in 36:   # into the hold (the beam's 0.5 s grow does not hurt, docs/enemies/gergoth.md "Beam object")
		shots[0]._physics_process(1.0 / 60.0)
	var died_n := [0]
	g.died.connect(func(_x) -> void: died_n[0] += 1)
	var kill0 := session.kill
	g.receive_hit(1.0e7)
	g.receive_hit(1.0e7)   # a corpse takes no second kill
	shots[0]._physics_process(1.0 / 60.0)
	_check("death stops the laser into its fade (still hurting) and leaves the tongue alone", shots.size() == 2 and shots[0] is EnemyGergothBeam and shots[0].stop_age >= 0.0 and shots[0].harmful and not shots[0].hit_rects().is_empty() and not shots[1].dead)
	_check("kill counted once, boss score added", died_n[0] == 1 and session.kill > kill0, "kill=%d died=%d" % [session.kill, died_n[0]])
	_check("dead: death state, chest still dormant", g.state == EnemyGergoth.S_DEATH and not g.removed and c.dormant)
	var n := 0
	while not g.finished and n < 1200:   # the death anim 0x19 plays out (213 ticks); the skeleton also ticks in _process, so extra ticks only shorten it
		g.jp.tick()
		await physics_frame
		n += 1
	await physics_frame
	await physics_frame
	_check("death anim 0x19 played out, then the chest appears", g.jp.anim == EnemyGergoth.A_DEATH and g.jp.finished and g.finished and not g.removed and g.visible and c.state == GimmickChest.S_FADE and c.visible, "after %d frames" % n)
	for i in 600:   # fade 2 s, then the fall to the shaft bottom (the node is stepped by hand here)
		c.step(1.0 / 60.0)
	_check("the chest has landed", c.state == GimmickChest.S_CLOSED and not c.dormant, str(c.position))
	p.position = c.position + Vector2(8, 0)   # standing beside it (the test player settles 1 px into the floor)
	_check("opens", c.try_open(p))
	_check("stage clear (result 1)", session.result == 1, str(session.result))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
