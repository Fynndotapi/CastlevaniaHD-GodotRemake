# Headless test: godot --headless --path godot --script res://tests/survival/survival_score_test.gd
# Survival fix list 6-7 (docs/SURVIVAL.md "Scoring"; roadmap M5/28): the live score table (exe save +0x4bd0, setter 0x82224158) filled by the player-state packets
# (stub partner: two NetSessions over localhost ENet in one SceneTree) and the score sources: Kill Score from every damage number only while the stage timer runs,
# Item Score o12 x 10 of a touched food, nothing from inventory use, no No-Damage / Time Bonus, no loss for dying.
extends SceneTree
var fails := 0
var port := 24890

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
	else:
		print("PASS ", name)

func _wait(cond: Callable, max_s := 4.0) -> bool:
	var t := 0.0
	while not cond.call():
		if t > max_s:
			return false
		await physics_frame
		t += 1.0 / 60.0
	return true

func _node(nm: String) -> NetSession:
	var side := Node2D.new()
	side.name = nm
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), side.get_path())
	var n := NetSession.new()
	n.my_name = nm
	side.add_child(n)
	return n

func _init() -> void:
	SePlayer.enabled = false
	GameInput.setup()
	await process_frame
	SaveData.set_current(SaveData.new())
	# ---- the table (0x82224158): find the id or the first free entry, 6 entries
	var tb := ScoreTable.new()
	_eq("table: empty", tb.entries(), [])
	_eq("table: set id 2 -> first free entry", [tb.set_score(2, 500), tb.ids[0], tb.scores[0]], [true, 2, 500])
	tb.set_score(5, 10)
	tb.set_score(2, 900)
	_eq("table: same id keeps its entry", [tb.entries(), tb.score_of(2)], [[[2, 900], [5, 10]], 900])
	for id in [1, 3, 4, 6]:
		tb.set_score(id, id)
	_eq("table: full at 6 entries, a 7th id is dropped", [tb.set_score(7, 1), tb.has(7)], [false, false])
	_eq("table: id 0 is the free marker", tb.set_score(0, 5), false)
	# ---- score sources on one console (offline session, Survival mode)
	StageSession.play_mode = StageSession.MODE_SURVIVAL
	var s := StageSession.new()
	root.add_child(s)
	var hud := Hud.create([], true)
	root.add_child(hud)
	s.hud = hud
	var pl := Player.new()
	pl.save = null
	root.add_child(pl)
	s.players = [pl]
	s.setup(pl, StageObjects.new(), hud)
	_eq("Survival hud clock 180 s", hud.time_limit, 180.0)
	s.add_kill_score(500)
	_eq("Kill Score stays 0 while the timer has not started (stage flag 0x40)", s.kill, 0)
	SaveData.record_damage(40)
	_eq("a damage number before the timer adds nothing", s.kill, 0)
	hud.timer_started = true
	SaveData.record_damage(40)
	SaveData.record_damage(25)
	_eq("Kill Score += every damage number once the timer runs", s.kill, 65)
	s.add_kill_score(300)
	_eq("Kill Score adder", s.kill, 365)
	var meat := 2376   # Survival's first food (set p0 852023): Meat Strip
	var def := ItemDef.of(meat)
	_eq("food record read (Meat Strip, HP 29)", [def != null, def.use_amount() if def else 0], [true, 29])
	s._on_pickup(meat, pl)
	_eq("Item Score = o12 x 10 of a touched food (Meat Strip 290)", s.item, 290)
	var before := s.item
	var q := Player.new()
	q.hp = 10.0
	q.max_hp = 100.0
	UseItem.apply_effect(q, def)
	_eq("a food used from the inventory adds no score", s.item, before)
	_eq("Total = Kill + Gold + Item (no bonuses yet)", s.total(), 365 + 290)
	s.no_damage = true
	s.end(2)
	_eq("round end: no No-Damage Bonus", s.no_damage_bonus, 0)
	_eq("round end: no Time Bonus", s.time_bonus, 0)
	_eq("Total unchanged by the round end", s.total(), 365 + 290)
	s.free()
	# not Survival: the damage hook is cleared and the bonuses are given again
	StageSession.play_mode = StageSession.MODE_SOLO
	var s2 := StageSession.new()
	root.add_child(s2)
	var h2 := Hud.create([])
	root.add_child(h2)
	s2.setup(pl, StageObjects.new(), h2)
	h2.timer_started = true
	SaveData.record_damage(77)
	_eq("solo: damage numbers are not Kill Score", s2.kill, 0)
	s2.end(1)
	_eq("solo: the clear bonuses still apply", s2.no_damage_bonus, StageSession.NO_DAMAGE)
	for n in [pl, q, s2, hud, h2]:
		n.queue_free()
	await process_frame
	# ---- the live table over the net
	StageSession.play_mode = StageSession.MODE_SOLO
	var t := [_node("H"), _node("C")]
	t[0].char_id = 1
	t[0].host_lobby({"max": 2, "survival": true}, port)
	t[1].char_id = 1
	t[1].join_lobby("127.0.0.1", port)
	await _wait(func(): return t[0].roster.size() == 2 and t[1].in_team)
	t[0].finalize()
	await _wait(func(): return t.all(func(x): return x.state == NetSession.State.FINALIZED))
	for x in t:
		x.set_ready(true)
	await _wait(func(): return t[0].all_ready())
	t[0].try_start()
	await _wait(func(): return t.all(func(x): return x.started))
	var ld := []
	for n in t:
		var specs := []
		for r in n.roster:
			specs.append({"char": int(r[NetSession.R_CHAR]), "color": 0})
		seed(n.start_seed)
		var l := StageLoader.new()
		l.build(n.get_parent(), "00_00", specs, n.local_slot)
		n.attach(l.players, l.objs, l.session, l.chests())
		ld.append(l)
	ld[0].session.kill = 700
	ld[1].session.kill = 1200
	ld[1].session.item = 290
	_eq("host's Total reaches the client's table within a send", await _wait(func(): return ld[1].session.scores.score_of(1, -1) == 700, 2.0), true)
	_eq("client's Total reaches the host's table", await _wait(func(): return ld[0].session.scores.score_of(2, -1) == 1490, 2.0), true)
	_eq("each console also keeps its own Total in its table", [ld[0].session.scores.score_of(1, -1), ld[1].session.scores.score_of(2, -1)], [700, 1490])
	ld[0].session.kill = 900
	_eq("a changed Total follows", await _wait(func(): return ld[1].session.scores.score_of(1, -1) == 900, 2.0), true)
	for n in t:
		n.shutdown()
	StageSession.play_mode = StageSession.MODE_SOLO
	SaveData.damage_hook = Callable()
	quit(1 if fails > 0 else 0)
