# Headless test: godot --headless --path godot --script res://tests/net/world_sync_test.gd
# World events online (roadmap M5/29): 3 peers on a real stage (00_01). A client's attack on a candle, the host's attack, and a client's lever press
# reach every console through StageObjects.act; each console runs the same gimmick code (the lever toggles once everywhere, shutters follow) and
# every console drops the candle's item for its OWN player.
extends SceneTree
var fails := 0
var port := 24870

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

func _free_all(t: Array) -> void:
	for n in t:
		n.shutdown()
		n.get_parent().queue_free()

func _init() -> void:
	GameInput.setup()
	await process_frame
	var t := [_node("H")]
	t[0].char_id = 1
	t[0].host_lobby({"max": 3, "hard": false, "chapter": 2}, port)
	for i in 2:
		var c := _node("C%d" % i)
		c.char_id = 2 + i
		c.join_lobby("127.0.0.1", port)
		t.append(c)
		await _wait(func(): return t[0].roster.size() == t.size() and c.in_team)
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
		l.build(n.get_parent(), "00_01", specs, n.local_slot)
		n.attach(l.players, l.objs, l.session, l.chests())
		ld.append(l)
	var real := []   # indexes of plain candles (the list also holds break walls and attack switches)
	for i in ld[0].objs.candles.size():
		if ld[0].objs.candles[i] is StageObjects.Candle:
			real.append(i)
	var c1: int = real[3]
	var c2: int = real[5]
	_ok("world address round trip", ld[0].objs.world_node(ld[0].objs.world_id(ld[0].objs.candles[c1])) == ld[0].objs.candles[c1])
	# a client's attack on a candle: not applied locally, broken everywhere, every console drops for its own player
	var pk0 := ld.map(func(l): return l.objs.pickups.size())
	var cd := func(i: int, k: int): return ld[k].objs.candles[i]
	ld[1].objs.hit_candle(cd.call(c1, 1), 10.0, ld[1].players[1])
	_ok("client: the candle is not broken before the host answered", not cd.call(c1, 1).broken)
	_ok("client hit: candle A broken on all three consoles", await _wait(func(): return [0, 1, 2].all(func(k): return cd.call(c1, k).broken), 2.0))
	_ok("every console dropped an item for its own player", [0, 1, 2].all(func(k): return ld[k].objs.pickups.size() == pk0[k] + 1 and ld[k].objs.pickups[pk0[k]].player == ld[k].players[k]))
	# the host's attack
	ld[0].objs.hit_candle(cd.call(c2, 0), 10.0, ld[0].players[0])
	_ok("host hit: candle B broken on all consoles", await _wait(func(): return [0, 1, 2].all(func(k): return cd.call(c2, k).broken), 2.0))
	# a hit on an already broken candle changes nothing
	ld[2].objs.hit_candle(cd.call(c2, 2), 10.0, ld[2].players[2])
	await _wait(func(): return false, 0.3)
	_ok("a second hit on a broken candle drops nothing more", [0, 1, 2].all(func(k): return ld[k].objs.pickups.size() == pk0[k] + 2))
	# lever press by client 2 (its own player in the box, its own press): toggles once on every console
	var lever_idx := -1
	for k in ld[0].objs.nodes_by_index:
		var n = ld[0].objs.nodes_by_index[k]
		if n is LeverSwitch and n.half_w > 0:
			lever_idx = int(k)
			break
	_ok("the stage has a pressable lever", lever_idx >= 0)
	var lev := func(k: int) -> LeverSwitch: return ld[k].objs.nodes_by_index[lever_idx]
	var toggles := [0, 0, 0]
	for k in 3:
		lev.call(k).toggled.connect(func(_on): toggles[k] += 1)
	var was: bool = lev.call(0).current
	var p2: Player = ld[2].players[2]
	var lv: LeverSwitch = lev.call(2)
	p2.position = lv.position + Vector2(0, 0)
	p2.fx = p2.position.x
	p2.fy = p2.position.y
	lv.use_pressed = func(): return true   # this console's player presses interact
	await _wait(func(): return false, 0.1)
	lv.use_pressed = Callable()
	_ok("lever toggled once on every console", await _wait(func(): return [0, 1, 2].all(func(k): return lev.call(k).current != was), 2.0))
	await _wait(func(): return false, 1.0)
	_eq_arr("one toggle per console", toggles, [1, 1, 1])
	# a press by a console whose player is NOT near the lever does nothing
	var lv1: LeverSwitch = lev.call(1)
	lv1.use_pressed = func(): return true
	await _wait(func(): return false, 0.3)
	lv1.use_pressed = Callable()
	_eq_arr("a far player's press changes nothing", toggles, [1, 1, 1])
	for n in t:
		n.shutdown()
	print("world_sync_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

func _eq_arr(name: String, got: Array, want: Array) -> void:
	_ok(name, got == want, str(got))
