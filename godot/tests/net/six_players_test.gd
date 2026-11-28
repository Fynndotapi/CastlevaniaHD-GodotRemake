# Headless test: godot --headless --path godot --script res://tests/net/six_players_test.gd
# 3..6 players in the stage (roadmap M5/24): 6 peers in one process (lobby -> start -> test level). Checks: slots stable, every console
# sees every other player move (client streams relayed by the host), HP / death of a client reach all consoles, a client hit lowers the
# host enemy's HP everywhere, enemy HP / ATK scale with 6 players, targeting picks the nearest of 6, the HUD draws 5 comrade panels,
# the run ends (-2) only when all 6 are dead. Ends with the per-link send rate at 6 players (bandwidth numbers for COOP.md).
extends SceneTree
var fails := 0
var port := 24830

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
	else:
		print("PASS ", name)

func _ok(name: String, ok: bool, info := "") -> void:
	if not ok:
		fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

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

func _init() -> void:
	GameInput.setup()
	await process_frame
	var t := [_node("H")]
	t[0].char_id = 1
	t[0].host_lobby({"max": 6, "hard": false, "chapter": 1}, port)
	for i in 5:
		var c := _node("C%d" % (i + 1))
		c.char_id = 1 + (i + 1) % 6
		c.join_lobby("127.0.0.1", port)
		t.append(c)
		await _wait(func(): return t[0].roster.size() == t.size() and c.in_team)
	t[0].finalize()
	await _wait(func(): return t.all(func(x): return x.state == NetSession.State.FINALIZED))
	for x in t:
		x.set_ready(true)
	await _wait(func(): return t[0].all_ready())
	_eq("host starts with 6 members", t[0].try_start(), true)
	await _wait(func(): return t.all(func(x): return x.started))
	_eq("slots are stable on every console", t.map(func(x): return x.local_slot), [0, 1, 2, 3, 4, 5])
	var lv := []
	for n in t:
		lv.append(_level(n))
	await _wait(func(): return false, 0.3)
	_eq("every console has 6 players, characters in slot order", lv.all(func(l): return l.players.size() == 6 and l.players[3].def.char_id == int(t[0].roster[3][NetSession.R_CHAR])), true)
	# every player moves; every console sees every other player (clients are relayed by the host)
	for s in 6:
		var me: Player = lv[s].players[s]
		me.position = Vector2(300 + 60 * s, TestLevel.FLOOR_Y - 5 * s)
		me.fx = me.position.x
		me.fy = me.position.y
		me.hp = 100.0 + s
	var seen := func() -> bool:
		for c in 6:
			for s in 6:
				if c == s:
					continue
				var cp: Player = lv[c].players[s]
				if absf(cp.position.x - (300 + 60 * s)) > 1.0 or cp.hp != 100.0 + s:
					return false
		return true
	_ok("all 30 copies follow their owners (position + HP)", await _wait(seen, 3.0))
	# a client dies: every console marks the copy dead, the run goes on while others live
	lv[4].players[4].dead = true
	_ok("death of slot 4 reaches the other five consoles", await _wait(func(): return [0, 1, 2, 3, 5].all(func(c): return lv[c].players[4].dead), 2.0))
	_eq("run goes on with five alive", [lv[0].session.result, lv[0].session.all_dead()], [0, false])
	# scaling and targeting over 6 players
	var hz: EnemyBase = lv[0].zombie
	_eq("enemy scaling count = 6", lv[0].session.scaling_players(), 6)
	var st := CvDamage.enemy_stats(100, 100, 0, false, 6)
	_eq("HP x1.75, ATK x1.4 at 6 players", [st.max_hp, st.atk], [175.0, 140.0])
	var tp: Vector2 = lv[0].players[5].target_point()
	_eq("nearest of 6 is picked by distance", lv[0].session.nearest_player(tp + Vector2(2, 0)), lv[0].players[5])
	# a client hits the host's enemy: HP drops on every console
	_ok("zombie rises", await _wait(func(): return hz.visible and lv[3].zombie.visible, 6.0))
	hz.max_hp = 1000.0
	hz.hp = 1000.0
	_ok("host HP reaches the puppet of slot 3", await _wait(func(): return lv[3].zombie.hp == 1000.0, 2.0))
	lv[3].zombie.receive_hit(40.0, 0)
	_ok("hit from client 3 lowers the host HP and every puppet shows it", await _wait(func(): return hz.hp < 1000.0 and lv.all(func(l): return absf(l.zombie.hp - hz.hp) < 0.01), 2.0), str(hz.hp))
	# HUD: local first, 5 comrade panels
	_eq("HUD of console 2: local player first, 6 gauges", [lv[2].hud.players[0] == lv[2].players[2], lv[2].hud.players.size()], [true, 6])
	_ok("last comrade panel ends left of the clock", Hud.PX + Hud.PS * 4 + 176.0 <= Hud.CX)
	# the last living players die: the host ends the run
	for s in 6:
		if s != 4:
			lv[s].players[s].dead = true
	_ok("all dead -> host result -2", await _wait(func(): return lv[0].session.result == -2, 2.0))
	# bandwidth (payload bytes of the 30 Hz streams, ENet headers not counted): one PLAYER, the stage's ENEMIES list, a VIS sample
	var me0: Player = lv[0].players[0]
	var pm := var_to_bytes([NetSession.PLAYER, 0, me0.position.x, me0.position.y, String(me0.spr.animation), me0.spr.frame, me0.facing, me0.hp, me0.max_hp, me0.dead, me0.mp, me0.max_mp]).size()
	var snaps := []
	for e in lv[0].objs.all_enemies():
		snaps.append(e.net_snapshot())
	var em := var_to_bytes([NetSession.ENEMIES, snaps]).size()
	var vm := var_to_bytes([NetSession.VIS, 0, t[0].vis.collect()]).size()
	print("bandwidth: PLAYER %d B, VIS %d B (idle sample), ENEMIES %d B for %d enemies; host uplink at 6 players = 5 x (%d + %d) x 30 Hz relay + 5 x ENEMIES" % [pm, vm, em, snaps.size(), pm, vm])
	print("six_players_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	for n in t:
		n.shutdown()
	quit(fails)
