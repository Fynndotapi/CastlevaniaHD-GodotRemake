# Headless test: godot --headless --path godot --script res://tests/net/kill_credit_test.gd
# Online kill credit and the Results player list (roadmap M5/25, docs/COOP.md "Stage clock and scores"), both [fan] values (Unity `ownATKHitted`, `SendScore` / `ReciveScore`):
# 3 peers. A kill's points and kill counters go only to the player whose own attack hit the enemy; at the stage end every console sends its total to the others and the
# Results screen lists them.
extends SceneTree
var fails := 0
var port := 24850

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

# 3 peers -> started stage; returns [nodes, levels]
func _round(p: int) -> Array:
	var t := [_node("H%d" % p)]
	t[0].char_id = 1
	t[0].host_lobby({"max": 3, "hard": false, "chapter": 1}, p)
	for i in 2:
		var c := _node("C%d_%d" % [p, i])
		c.char_id = 2 + i
		c.join_lobby("127.0.0.1", p)
		t.append(c)
		await _wait(func(): return t[0].roster.size() == t.size() and c.in_team)
	t[0].finalize()
	await _wait(func(): return t.all(func(x): return x.state == NetSession.State.FINALIZED))
	for x in t:
		x.set_ready(true)
	await _wait(func(): return t[0].all_ready())
	t[0].try_start()
	await _wait(func(): return t.all(func(x): return x.started))
	var lv := []
	for n in t:
		lv.append(_level(n))
	return [t, lv]

func _init() -> void:
	GameInput.setup()
	await process_frame
	var r: Array = await _round(port)
	var t: Array = r[0]
	var lv: Array = r[1]
	var z: Array = []
	for i in 3:
		z.append(lv[i].zombie)
	_ok("every console has the zone's zombie, three consoles are co-op", z.all(func(e): return e != null) and lv.all(func(l): return l.session.coop))
	# a remote player's hit reaches the host through HIT but is not the host's own hit
	z[1].receive_hit(5.0, 0)   # client 1's own attack on its puppet
	_ok("client 1's attack marks its own copy", z[1].own_hit and not z[2].own_hit)
	await _wait(func(): return false, 0.5)
	_ok("the host applied it but its own_hit stays false (a remote attack)", not z[0].own_hit)
	# the death replays on every console; only the attacker is credited
	var pts: int = EnemyBase._s32(z[0].stats.get("record", {}), "o18", "o1a")
	for i in 3:
		z[i].kill()
	_ok("the zombie is worth points", pts > 0, str(pts))
	_eq("kill score: client 1 (hit it) gets it, host and client 2 do not", [lv[0].session.kill, lv[1].session.kill, lv[2].session.kill], [0, pts, 0])
	# the host's own hit credits the host
	var z2: EnemyBase = lv[0].zombie
	z2.removed = false
	z2.hp = z2.max_hp
	z2.receive_hit(1.0, 0)
	_ok("host's own attack marks the host's copy", z2.own_hit)
	lv[0].session._on_enemy_died(z2)
	_eq("host kill score after its own hit", lv[0].session.kill, pts)
	# stage end: every console sends its total; every console lists the others
	lv[1].session.gold = 70
	lv[2].session.item = 500
	lv[0].session.end(1)
	_ok("every console got the other two players' totals", await _wait(func(): return lv.all(func(l): return l.session.other_scores.size() == 2), 3.0), str(lv.map(func(l): return l.session.other_scores.size())))
	var s1: StageSession = lv[1].session
	_eq("client 1 sees the host's total", int(s1.other_scores[0].total), lv[0].session.total())
	_eq("client 1 sees client 2's total (relayed by the host)", int(s1.other_scores[2].total), lv[2].session.total())
	_ok("names come from the roster", str(s1.other_scores[2].name).begins_with("C"), str(s1.other_scores[2]))
	var rs := ResultsScreen.create(s1)
	_eq("Results lists the two other players in slot order", rs.others.map(func(o): return int(o.total)), [lv[0].session.total(), lv[2].session.total()])
	root.add_child(rs)
	await process_frame
	_ok("Results ranks all three members online (Team Ranking, MN-results-5)", rs.online and rs.members.size() == 3 and rs.text_of("Team Ranking") != "" and rs.widget("name2").size() > 0 and rs.text_of("rank0") == "1", str(rs.members))
	rs.queue_free()
	var solo := StageSession.new()
	root.add_child(solo)
	_ok("solo Results has no player list", ResultsScreen.create(solo).others.is_empty())
	solo.queue_free()
	for n in t:
		n.shutdown()
	for s in root.get_children():
		if s.name.begins_with("H") or s.name.begins_with("C"):
			s.queue_free()
	await process_frame
	print("kill_credit_test: ", "OK" if fails == 0 else "FAILED %d" % fails)
	quit(1 if fails > 0 else 0)
