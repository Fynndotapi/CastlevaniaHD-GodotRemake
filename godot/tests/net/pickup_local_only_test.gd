# Headless test: godot --headless --path godot --script res://tests/net/pickup_local_only_test.gd
# M5/34: online, every console drops a candle / break-wall / enemy item for its OWN player, and the collect handler 0x82374ed0 applies to the local player only.
# A pickup under an online StageObjects (net_act set) therefore ignores remote copies: before, a copy walking over it took this console's player's item.
extends SceneTree
var fails := 0

func _ok(name: String, ok: bool, info := "") -> void:
	if not ok:
		fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _pickup(so: StageObjects, at: Vector2) -> Pickup:
	var pk := Pickup.new()
	pk.id = 1   # gold
	pk.flags = 0
	pk.position = at
	pk.players = so.players
	pk.player = so.players[0]
	so.add_child(pk)
	return pk

func _init() -> void:
	SePlayer.enabled = false
	var so := StageObjects.new()
	root.add_child(so)
	var me := Player.new()
	var copy := Player.new()
	so.add_child(me)
	so.add_child(copy)
	me.process_mode = Node.PROCESS_MODE_DISABLED   # stand-ins: only position / col_box are read
	copy.process_mode = Node.PROCESS_MODE_DISABLED
	so.players = [me, copy]
	var ss := StageSession.new()
	ss.local_slot = 0
	so.session = ss
	await process_frame
	me.position = Vector2(1000, 500)
	copy.position = Vector2(200, 500)
	# online
	so.net_act = func(_n, _k, _a): pass
	var pk := _pickup(so, Vector2(200, 500))
	await process_frame
	_ok("online: the pickup finds its StageObjects (local only)", pk.local_only_of == so)
	for i in 10:
		pk.position = Vector2(200, 500)   # no stage hit here: hold it where the players stand
		await physics_frame
	_ok("online: a remote copy standing on it does not take it", is_instance_valid(pk) and not pk.done)
	me.position = Vector2(200, 500)
	for i in 3:
		if is_instance_valid(pk): pk.position = Vector2(200, 500)
		await physics_frame
	_ok("online: the local player takes it", not is_instance_valid(pk) or pk.done)
	# offline (local co-op / solo): any player takes it, as before
	so.net_act = Callable()
	me.position = Vector2(1000, 500)
	var pk2 := _pickup(so, Vector2(200, 500))
	for i in 3:
		if is_instance_valid(pk2): pk2.position = Vector2(200, 500)
		await physics_frame
	_ok("offline: the other local player takes it", not is_instance_valid(pk2) or pk2.done)
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
