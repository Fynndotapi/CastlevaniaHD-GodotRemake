# Headless test: godot --headless --path godot --script res://tests/net/maiden_boss_event_test.gd
# M5/34: the Puppet Master's maiden call (event 0x211) comes from the boss AI, which runs on the host only. Online it goes through the world-event path
# (StageObjects.act kind "boss", arg = the target's slot) so every console's maiden takes the same player; offline it is applied at once as before.
extends SceneTree
var fails := 0

func _ok(name: String, ok: bool, info := "") -> void:
	if not ok:
		fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	SePlayer.enabled = false
	var so := StageObjects.new()
	root.add_child(so)
	var a := Player.new()
	var b := Player.new()
	for p in [a, b]:
		so.add_child(p)
		p.process_mode = Node.PROCESS_MODE_DISABLED
	so.players = [a, b]
	var m := GimmickIronMaiden.add_to(so, {"x": 100, "y": 200, "params": [0, 1], "index": 7})
	so.nodes_by_index[7] = m
	await process_frame
	var sent := []
	so.net_act = func(n, k, arg): sent.append([n, k, arg])
	m.boss_request_net(b)
	_ok("online: the request becomes a world event (kind boss, target slot 1)", sent.size() == 1 and sent[0][0] == m and sent[0][1] == "boss" and int(sent[0][2]) == 1, str(sent))
	_ok("online: nothing is taken before the event comes back", m.who == null)
	so.apply_world(m, "boss", 1.0, 0)   # what every console does with the WORLD broadcast
	_ok("applied: the maiden takes slot 1's player", m.who == b and m.boss_req and m.pending)
	_ok("world address of the maiden", so.world_id(m) == ["n", 7])
	var m2 := GimmickIronMaiden.add_to(so, {"x": 300, "y": 200, "params": [0, 1], "index": 8})
	so.net_act = Callable()
	m2.boss_request_net(a)
	_ok("offline: taken at once", m2.who == a and m2.boss_req)
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
