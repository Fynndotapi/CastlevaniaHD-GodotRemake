# Headless test: godot --headless --path godot --script res://tests/net/lobby_stage_test.gd
# Lobby -> stage -> lobby (roadmap M5/23): 3 peers ready up and start, every console builds the test level with the roster in slot order and
# the same seed, a client leaves during the stage (its copy disappears on the others, slots stay), the host drop gives the clients result -4,
# the team returns to the lobby with the remaining members and can start again, leaving a stage player is not a lobby roster change.
extends SceneTree
var fails := 0
var port := 24790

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
	var side := Node.new()
	side.name = nm
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), side.get_path())
	var n := NetSession.new()
	n.my_name = nm
	side.add_child(n)
	return n

func _level(n: NetSession) -> TestLevel:
	var ps: Array = []
	for i in n.roster.size():
		var p := Player.new()
		p.def = CharacterRegistry.kit(int(n.roster[i][NetSession.R_CHAR])).player_def()
		ps.append(p)
	var lvl := TestLevel.new()
	n.get_parent().add_child(lvl)
	lvl.build(ps, false, n.local_slot)
	n.attach(ps, lvl.objs, lvl.session, [lvl.gold_chest, lvl.item_chest, lvl.boss_chest])
	return lvl

func _start(t: Array) -> void:   # finalize, everyone ready, host starts
	t[0].finalize()
	await _wait(func(): return t.all(func(x): return x.state == NetSession.State.FINALIZED))
	for x in t:
		x.set_ready(true)
	await _wait(func(): return t[0].all_ready())
	t[0].try_start()
	await _wait(func(): return t.all(func(x): return x.started))

func _init() -> void:
	GameInput.setup()
	await process_frame
	port += 1
	var t := [_node("H")]
	t[0].char_id = 1
	t[0].host_lobby({"max": 3, "hard": false, "chapter": 1}, port)
	for i in 2:
		var c := _node("C%d" % (i + 1))
		c.char_id = 2 + i
		c.join_lobby("127.0.0.1", port)
		t.append(c)
		await _wait(func(): return t[0].roster.size() == t.size() and c.in_team)
	await _start(t)
	_eq("all three started with the same seed", t.all(func(x): return x.started and x.start_seed == t[0].start_seed), true)
	var lv := []
	for n in t:
		lv.append(_level(n))
	await _wait(func(): return false, 0.3)
	_eq("every console built the level with the players in slot order", lv.all(func(l): return l.players.size() == 3), true)
	_eq("copies carry the roster's characters", [lv[0].players[1].def.char_id, lv[2].players[0].def.char_id], [2, 1])
	# a client leaves during the stage: the slots stay, its copy is hidden on the others
	t[2].shutdown()
	await _wait(func(): return not lv[0].players[2].visible)
	_eq("host: the leaving player's copy is gone", lv[0].players[2].visible, false)
	await _wait(func(): return not lv[1].players[2].visible, 2.0)
	_eq("the other client hides it too", lv[1].players[2].visible, false)
	_eq("slots stay during the stage", [t[0].roster.size(), t[1].roster.size()], [3, 3])
	# the host drops: the client's run ends with result -4
	var ended := []
	lv[1].session.finished.connect(func(code): ended.append(code))
	t[0].shutdown()
	await _wait(func(): return not ended.is_empty(), 6.0)
	_eq("host loss in the stage = result -4", ended.has(-4), true)
	for n in t:
		n.shutdown()
	# the team returns to the lobby after the stage; a stage leaver is dropped from the roster and the rest can start again
	port += 1
	var u := [_node("H2")]
	u[0].host_lobby({"max": 3, "hard": false, "chapter": 1}, port)
	for i in 2:
		var c := _node("D%d" % (i + 1))
		c.join_lobby("127.0.0.1", port)
		u.append(c)
		await _wait(func(): return u[0].roster.size() == u.size() and c.in_team)
	await _start(u)
	u[2].shutdown()
	await _wait(func(): return u[0]._gone.size() == 1)
	u[0].return_to_lobby()
	u[1].return_to_lobby()
	await _wait(func(): return u[1].roster.size() == 2 and u[1].state == NetSession.State.FINALIZED)
	_eq("back in the lobby: the leaver is gone, two remain, nobody ready", [u[0].roster.size(), u[1].roster.size(), u[0].any_ready()], [2, 2, false])
	u[0].set_ready(true)
	u[1].set_ready(true)
	await _wait(func(): return u[0].all_ready())
	_eq("the rest can start again", u[0].try_start(), true)
	for n in u:
		n.shutdown()
	print("lobby_stage_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
