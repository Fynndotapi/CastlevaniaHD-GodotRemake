# Headless test: godot --headless --path godot --script res://tests/survival/survival_round_test.gd
# Survival fix list 12-13 (docs/SURVIVAL.md "Round end and result", roadmap M5/28): Win / Draw / Lose from the score table at 180 s (every player tied at the top with a
# non-zero score wins, Draw only when nobody scored, a player that left counts -1), Failed when fewer than 2 members remain while the timer runs, the 10.0 s state-12 rule
# (no own result: You Win; connection lost: the same), the host's message 7 only releases the clients which then keep their OWN result, no records, the Results list.
extends SceneTree
var th := TestHarness.new(self)
var port := 24910

func _sess(my_total: int, others: Dictionary, gone := []) -> StageSession:   # an offline Survival session; others = {table id: score}
	var s := StageSession.new()
	root.add_child(s)
	s.players = [Player.new(), Player.new(), Player.new()]
	s.local_slot = 0
	s.kill = my_total
	for id in others:
		s.scores.set_score(int(id), int(others[id]))
	s.in_session_fn = func(id: int) -> bool: return not gone.has(id)
	return s

func _round(p: int, n: int) -> Array:
	var t := [th.net_node("H%d" % p)]
	t[0].char_id = 1
	t[0].host_lobby({"max": n, "survival": true}, p)
	for i in n - 1:
		var c := th.net_node("C%d_%d" % [p, i])
		c.char_id = 1
		c.join_lobby("127.0.0.1", p)
		t.append(c)
		await th.wait_until(func(): return t[0].roster.size() == t.size() and c.in_team)
	t[0].finalize()
	await th.wait_until(func(): return t.all(func(x): return x.state == NetSession.State.FINALIZED))
	for x in t:
		x.set_ready(true)
	await th.wait_until(func(): return t[0].all_ready())
	t[0].try_start()
	await th.wait_until(func(): return t.all(func(x): return x.started))
	var ld := []
	for x in t:
		var specs := []
		for r in x.roster:
			specs.append({"char": int(r[NetSession.R_CHAR]), "color": 0})
		seed(x.start_seed)
		StageSession.play_mode = x.play_mode()
		var l := StageLoader.new()
		l.build(x.get_parent(), "00_00", specs, x.local_slot)
		x.attach(l.players, l.objs, l.session, l.chests())
		ld.append(l)
	return [t, ld]

func _init() -> void:
	await th.setup()
	SaveData.set_current(SaveData.new())
	StageSession.play_mode = StageSession.MODE_SURVIVAL
	# ---- the result rule (offline)
	th.check_eq("highest alone: You Win", _sess(500, {2: 300, 3: 100}).survival_result(), StageSession.RESULT_WIN)
	th.check_eq("tied at the top with a score: both win", _sess(500, {2: 500, 3: 100}).survival_result(), StageSession.RESULT_WIN)
	th.check_eq("beaten: You Lose", _sess(300, {2: 500, 3: 100}).survival_result(), StageSession.RESULT_LOSE)
	th.check_eq("nobody scored: Draw", _sess(0, {2: 0, 3: 0}).survival_result(), StageSession.RESULT_DRAW)
	th.check_eq("zero while another scored: You Lose", _sess(0, {2: 40}).survival_result(), StageSession.RESULT_LOSE)
	th.check_eq("the leader left the session (counts -1): I win with less", _sess(100, {2: 900, 3: 50}, [2]).survival_result(), StageSession.RESULT_WIN)
	th.check_eq("alone in the table with a score: You Win", _sess(70, {}).survival_result(), StageSession.RESULT_WIN)
	# the time-up path through the Hud
	var s := _sess(500, {2: 100})
	var hud := Hud.create([], true)
	root.add_child(hud)
	s.hud = hud
	s.setup(Player.new(), StageObjects.new(), hud)
	s.players = [Player.new(), Player.new()]
	s.kill = 500
	s.scores.set_score(2, 100)
	hud.timer_started = true
	hud.elapsed = 179.99
	await process_frame
	await process_frame
	th.check_eq("the 180 s clock ends the round: You Win, no bonuses", [s.result, s.time_bonus, s.no_damage_bonus], [StageSession.RESULT_WIN, 0, 0])
	th.check_eq("Results list the other player from the table", s.other_scores.has(1) and int(s.other_scores[1].total) == 100, true)
	th.check_eq("no records in Survival, records elsewhere", [StageSession.records_allowed(), (func():
		StageSession.play_mode = StageSession.MODE_COOP
		var r := StageSession.records_allowed()
		StageSession.play_mode = StageSession.MODE_SURVIVAL
		return r).call()], [false, true])
	# ---- fewer than 2 members while the timer runs: Failed (-1)
	var s2 := _sess(0, {})
	var h2 := Hud.create([], true)
	root.add_child(h2)
	s2.hud = h2
	h2.timer_started = true
	s2.members_fn = func() -> int: return 1
	s2._physics_process(0.016)
	th.check_eq("1 member left: result -1 (Failed)", s2.result, -1)
	var s2b := _sess(0, {})
	var h2b := Hud.create([], true)
	root.add_child(h2b)
	s2b.hud = h2b
	s2b.members_fn = func() -> int: return 1
	s2b._physics_process(0.016)
	th.check_eq("the member rule waits for the timer", s2b.result, 0)
	# ---- state 12: connection lost / no own result for 10 s -> You Win
	var s3 := _sess(0, {2: 400})
	var h3 := Hud.create([], true)
	root.add_child(h3)
	s3.hud = h3
	s3.members_fn = func() -> int: return 2
	s3.survival_connection_lost()
	for i in 590:
		s3._physics_process(1.0 / 60.0)
	th.check_eq("connection lost: still waiting at 9.8 s", s3.result, 0)
	for i in 20:
		s3._physics_process(1.0 / 60.0)
	th.check_eq("connection lost: 10.0 s without an own result -> You Win", s3.result, StageSession.RESULT_WIN)
	# ---- online: 3 consoles, the host ends, the clients keep their OWN result after message 7
	var r1: Array = await _round(port, 3)
	var t: Array = r1[0]
	var ld: Array = r1[1]
	for l in ld:
		l.hud.timer_started = true
	ld[0].session.kill = 300
	ld[1].session.kill = 300
	ld[2].session.kill = 100
	await th.wait_until(func(): return ld.all(func(l): return l.session.scores.entries().size() == 3 and l.session.scores.score_of(1) == 300 and l.session.scores.score_of(3) == 100), 180)
	th.check_eq("every console's table holds the three totals", ld.map(func(l): return l.session.scores.entries().size()), [3, 3, 3])
	ld[0].hud.elapsed = 179.0
	await th.wait_until(func(): return ld[1].hud.elapsed >= 179.0 and ld[2].hud.elapsed >= 179.0, 180)   # the clients follow the host's CLOCK message
	ld[0].hud.elapsed = 179.99   # the host reaches 180 s first; the clients' own clocks follow within a second
	th.check_eq("host: You Win (tied top)", await th.wait_for(func(): return ld[0].session.result == StageSession.RESULT_WIN, 180), true)
	th.check_eq("client B (tied top): You Win", await th.wait_for(func(): return ld[1].session.result == StageSession.RESULT_WIN, 240), true)
	th.check_eq("client C: You Lose (its OWN result, not the host's)", await th.wait_for(func(): return ld[2].session.result == StageSession.RESULT_LOSE, 240), true)
	th.check_eq("message 7 released the clients' flow", await th.wait_for(func(): return ld[1].session._phase >= 1 and ld[2].session._phase >= 1, 180), true)
	for x in t:
		x.shutdown()
	await th.wait_seconds(0.3)
	# ---- the host's session loses its members: Failed
	var r2: Array = await _round(port + 1, 3)
	var t2: Array = r2[0]
	var ld2: Array = r2[1]
	for l in ld2:
		l.hud.timer_started = true
	t2[1].shutdown()
	t2[2].shutdown()
	StageSession.play_mode = StageSession.MODE_SURVIVAL   # one process holds three consoles; a real console resets it only when it leaves
	th.check_eq("host: both clients left -> Failed (-1)", await th.wait_for(func(): return ld2[0].session.result == -1, 240), true)
	for x in t2:
		x.shutdown()
	StageSession.play_mode = StageSession.MODE_SOLO
	th.finish()
