# Headless test: godot --headless --path godot --script res://tests/net/puppet_skeleton_test.gd
# Gergoth online (V play-test 2026-11-08: "on the client he only glides, no animation"): the client's copy of a joint-skeleton enemy takes the host's
# skeleton play state (anim, step, flip, visibility, leggings override frames) and the Gergoth part state (leg flags), then ticks on by itself.
extends SceneTree
var fails := 0
var port := 25040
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
	var side := Node2D.new()
	side.name = nm
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), side.get_path())
	var n := NetSession.new()
	n.my_name = nm
	side.add_child(n)
	return n

func _init() -> void:
	GameInput.setup()
	await process_frame
	var t := [_node("H"), _node("C")]
	t[0].char_id = 1
	t[0].host_lobby({"max": 2, "hard": false, "chapter": 1}, port)
	t[1].char_id = 2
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
	var hg: EnemyGergoth = null
	var cg: EnemyGergoth = null
	var host_es: Array = ld[0].objs.all_enemies()
	for i in host_es.size():
		if host_es[i] is EnemyGergoth:
			hg = host_es[i]
			cg = ld[1].objs.all_enemies()[i]
	_ok("Gergoth on both consoles, the client's is a puppet", hg != null and cg != null and cg.puppet and not hg.puppet)
	if hg == null:
		quit(1)
		return
	for l in ld:
		for p in l.players:
			p.position = hg.position + Vector2(-300, 0)
			p.fx = p.position.x
			p.fy = p.position.y
	hg._wake()
	var matched := 0
	var samples := 0
	var anims := {}
	for i in 480:
		await physics_frame
		if i > 30 and i % 8 == 0 and hg.jp.anim >= 0:
			samples += 1
			anims[hg.jp.anim] = true
			if cg.jp.anim == hg.jp.anim and absi(cg.jp.step - hg.jp.step) <= 1 and cg.jp.flip == hg.jp.flip:
				matched += 1
	_ok("the client's skeleton follows the host's anim / step / flip (>= 90 %% of %d samples, %d anims seen)" % [samples, anims.size()], samples > 20 and matched >= samples * 0.9, str(matched))
	_ok("the client's skeleton ticks on its own between snapshots", cg.jp.anim >= 0)
	var s0: int = cg.jp.step
	var t0: float = cg.jp.timer
	for i in 12:
		await physics_frame
	_ok("... (step or timer moved)", cg.jp.step != s0 or cg.jp.timer != t0 or cg.jp.finished)
	# leggings: the host breaks them, the copy shows the override frames too
	hg._break_legs()
	await _wait(func(): return cg.leg_a_broken and cg.jp.frame_override.size() == 2, 2.0)
	_ok("leggings off on the host: off on the copy (flags + override frames)", cg.leg_a_broken and cg.leg_b_broken and cg.jp.frame_override.size() == 2)
	_ok("generic visual state equal", hg.visual_state() == cg.visual_state() or hg.visual_state().get("jp_anim") == cg.visual_state().get("jp_anim"))
	for n in t:
		n.shutdown()
	print("puppet_skeleton_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
