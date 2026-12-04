# Headless test: godot --headless --path godot/godot --script res://tests/net/stage_end_wait_test.gd
# Online stage-end wait on page 0x25 (docs/menus/online-results-extras.md, MN-online-results-extras-4): 3 peers; Results only once every member has reported (score, done, ended),
# a member silent for 30 s is dropped by the host, a lost connection ends the wait.
extends SceneTree
var th := TestHarness.new(self)
var port := 24795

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

func _team() -> Array:
	port += 1
	var t := [th.net_node("H%d" % port)]
	t[0].host_lobby({"max": 3, "hard": false, "chapter": 1}, port)
	for i in 2:
		var c := th.net_node("C%d_%d" % [i + 1, port])
		c.join_lobby("127.0.0.1", port)
		t.append(c)
		await th.wait_until(func(): return t[0].roster.size() == t.size() and c.in_team)
	t[0].finalize()
	await th.wait_until(func(): return t.all(func(x): return x.state == NetSession.State.FINALIZED))
	for x in t:
		x.set_ready(true)
	await th.wait_until(func(): return t[0].all_ready())
	t[0].try_start()
	await th.wait_until(func(): return t.all(func(x): return x.started))
	return t

func _init() -> void:
	await th.setup()
	MenuInput.setup()
	SaveData.set_current(SaveData.new())
	await _all_report()
	await _silent_member()
	await _host_lost()
	th.finish()

func _all_report() -> void:
	var t: Array = await _team()
	var s := t.map(func(n): return _level(n).session)
	await th.wait_seconds(0.2)
	th.check_eq("online: every stage session has the wait", s.all(func(x): return x.end_wait != null), true)
	s[1].kill = 70
	s[0]._open_stage_end_page()
	s[1]._open_stage_end_page()
	await th.wait_seconds(1.5)   # past the riffle's own 0.75 s
	th.check_eq("two of three on 0x25: no Results yet", [s[0].results, s[1].results], [null, null])
	th.check_eq("... and they have each other's report with the done bit, not ended", t[0].end_wait.reports.get(1), [70, 1])
	s[2]._open_stage_end_page()
	await th.wait_until(func() -> bool: return s.all(func(x): return x.results != null), 900, "Results on all three")
	th.check_eq("all reported: Results everywhere", s.all(func(x): return x.results != null), true)
	th.check_eq("client to client through the host: score and ended bit", t[2].end_wait.reports.get(1), [70, 3])
	th.check_eq("the wait is closed", t.all(func(x): return not x.end_wait.open), true)
	for n in t:
		n.shutdown()

func _silent_member() -> void:
	var t: Array = await _team()
	var s := t.map(func(n): return _level(n).session)
	await th.wait_seconds(0.2)
	s[0]._open_stage_end_page()
	s[1]._open_stage_end_page()   # C2 stays in the stage and never reports
	await th.wait_seconds(0.2)
	t[0].end_wait.tick(29.0)
	th.check_eq("29 s silent: still in the session", t[0].other_member_slots(), [1, 2])
	await th.wait_seconds(0.8)   # C1 keeps reporting every 500 ms
	t[0].end_wait.tick(2.0)
	th.check_eq("over 30 s: the host drops the silent member only", t[0].other_member_slots(), [1])
	await th.wait_until(func() -> bool: return s[0].results != null and s[1].results != null, 900, "Results without the dropped member")
	th.check_eq("the others turn to Results", [s[0].results != null, s[1].results != null], [true, true])
	for n in t:
		n.shutdown()

func _host_lost() -> void:
	var t: Array = await _team()
	var s := t.map(func(n): return _level(n).session)
	await th.wait_seconds(0.2)
	s[1]._open_stage_end_page()
	await th.wait_seconds(1.0)
	th.check_eq("waiting for the host", s[1].results, null)
	t[0].shutdown()
	await th.wait_until(func() -> bool: return s[1].results != null, 900, "Results after the host loss")
	th.check_eq("a lost connection ends the wait", s[1].results != null, true)
	for n in t:
		n.shutdown()
