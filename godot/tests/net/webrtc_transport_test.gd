# Headless test: godot --headless --path godot --script res://tests/net/webrtc_transport_test.gd
# WebRTC transport (roadmap M5/33, docs/NET_SERVER.md "WebRTC"): two NetTransports in one process connect through a local hdnet
# (`server/hdnet.mjs`, started with OS.create_process; needs tools_ext/node-v22.11.0-win-x64 and the webrtc-native extension, tools/fetch_webrtc.mjs).
# Covers: signalling (offer / answer / ICE through hdnet), reliable and unreliable-ordered messages both ways, the own ping / pong (never emitted
# as `packet`), peer ids from hdnet, a second client, peer left, kick, host close = `lost`, a failed join (host gone) leaves the transport offline.
extends SceneTree
const HTTP_PORT := 24890
const PROBE_PORT := 24891
var fails := 0
var pid := -1
var _n := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _wait(cond: Callable, max_s := 10.0) -> bool:
	var t := Time.get_ticks_msec()
	while not await cond.call():
		if Time.get_ticks_msec() - t > int(max_s * 1000.0):
			return false
		await physics_frame
	return true

class End extends RefCounted:
	var node: Node
	var t: NetTransport
	var rv: NetRendezvous
	var got: Array = []        # [from, msg]
	var joined: Array = []
	var left: Array = []
	var lost_n := 0
	var connected_n := 0

func _end(nm: String) -> End:
	var s := End.new()
	s.node = Node.new()
	s.node.name = nm
	root.add_child(s.node)
	set_multiplayer(SceneMultiplayer.new(), s.node.get_path())
	s.t = NetTransport.new(s.node.multiplayer as SceneMultiplayer)
	s.t.packet.connect(func(from: int, m: Array) -> void: s.got.append([from, m]))
	s.t.peer_joined.connect(func(id: int) -> void: s.joined.append(id))
	s.t.peer_left.connect(func(id: int) -> void: s.left.append(id))
	s.t.lost.connect(func() -> void: s.lost_n += 1)
	s.t.connected.connect(func() -> void: s.connected_n += 1)
	s.rv = NetRendezvous.new(1)
	s.node.add_child(s.rv)
	return s

func _tick(sides: Array, dt: float) -> void:
	for s in sides:
		s.t.tick(dt)

func _init() -> void:
	await process_frame
	_check("webrtc available (extension loaded)", NetTransport.webrtc_available())
	_check("ping tags are negative (NetSession tags start at 1)", NetTransport.PING < 0 and NetTransport.PONG < 0 and NetSession.HELLO >= 1)
	if not NetTransport.webrtc_available() or not _start_server():
		print("SKIP: extension or server missing")
		quit(fails)
		return
	await _run()
	if pid > 0:
		OS.kill(pid)
	print("webrtc_transport_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

func _start_server() -> bool:
	if OS.get_environment("HDNET_URL") != "":   # smoke run against a running server (e.g. the live one); no local process
		OnlineConfig.server_url = OS.get_environment("HDNET_URL")
		return true
	var proj := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	var node_exe := proj.path_join("tools_ext/node-v22.11.0-win-x64/node.exe")
	var script := proj.path_join("server/hdnet.mjs")
	if not FileAccess.file_exists(node_exe) or not FileAccess.file_exists(script):
		return false
	pid = OS.create_process(node_exe, [script, "--http=%d" % HTTP_PORT, "--probe=%d" % PROBE_PORT, "--relay-min=24900", "--relay-max=24905", "--rate-n=100000"])
	OnlineConfig.server_url = "http://127.0.0.1:%d" % HTTP_PORT
	OnlineConfig.probe_port = PROBE_PORT
	return true

func _server_up() -> bool:
	var s := _end("Probe")
	var up := false
	for i in 40:
		if s.rv.ok(await s.rv.health()):
			up = true
			break
		await create_timer(0.25).timeout
	s.node.queue_free()
	return up

func _run() -> void:
	_check("server up", await _server_up())
	var h := _end("Host")
	_check("host_webrtc", h.t.host_webrtc() == OK and h.t.is_host() and h.t.my_id() == 1)
	var info := func() -> Dictionary: return {"name": "H", "chapter": 1, "hard": false, "players": 1, "max": 6, "state": "waiting", "mode": "coop"}
	h.rv.start_host(h.t, info, true, 0, true)
	_check("host registers", await _wait(func(): return h.rv.registered and h.rv.code != ""))
	var c := _end("Client")
	var r: Dictionary = await c.rv.client_join(h.rv.lobby_id, c.t, Callable(), true)
	_check("client joins through hdnet signalling", bool(r.ok) and r.get("via") == "webrtc", str(r))
	_check("client got a peer id in 2 .. 2^31-1", c.t.my_id() >= 2 and c.t.my_id() <= 2147483647, str(c.t.my_id()))
	_check("host sees the client (peer_joined, same id)", await _wait(func(): return h.joined == [c.t.my_id()]), str(h.joined))
	_check("client `connected` fired once", await _wait(func(): return c.connected_n == 1))
	var cid := c.t.my_id()
	# messages: reliable and unreliable-ordered, both ways
	c.t.send(1, [7, "reliable up", 1], true)
	c.t.send(1, [8, "unreliable up"], false)
	h.t.send(cid, [9, "reliable down"], true)
	h.t.send(0, [10, "unreliable broadcast"], false)
	_check("host receives both from the client", await _wait(func(): return h.got.size() == 2), str(h.got))
	_check("...with the sender id and contents", h.got.size() == 2 and h.got[0][0] == cid and h.got[0][1] == [7, "reliable up", 1] and h.got[1][1] == [8, "unreliable up"])
	_check("client receives both from the host", await _wait(func(): return c.got.size() == 2), str(c.got))
	_check("...from peer 1", c.got.size() == 2 and c.got[0][0] == 1 and c.got[0][1] == [9, "reliable down"] and c.got[1][1] == [10, "unreliable broadcast"])
	# a burst of the 30 Hz kind arrives in order
	for i in 30:
		c.t.send(1, [20, i], false)
	await _wait(func(): return h.got.size() >= 32)
	var seq := []
	for g in h.got:
		if g[1][0] == 20: seq.append(g[1][1])
	_check("unreliable-ordered burst arrives in order", seq.size() > 0 and seq == seq.duplicate() and _sorted(seq), "%d of 30" % seq.size())
	# own ping: ticks for 2.5 s (two rounds), the tags never reach `packet`
	var n_before_h := h.got.size()
	var n_before_c := c.got.size()
	for i in 150:
		_tick([h, c], 1.0 / 60.0)
		await physics_frame
	_check("host measured a ping to the client", h.t._rtt.has(cid) and h.t.ping_ms(cid) >= 0 and h.t.ping_ms(cid) < 1000, str(h.t._rtt))
	_check("client measured a ping to the host", c.t._rtt.has(1) and c.t.ping_ms(1) < 1000, str(c.t._rtt))
	_check("ping / pong are not emitted as packets", h.got.size() == n_before_h and c.got.size() == n_before_c)
	_check("NetTransport.ping_ms of an unknown peer is 0", h.t.ping_ms(12345) == 0)
	# a spoofed reserved message from a peer does not reach the session either
	c.t.mp.send_bytes(var_to_bytes([-5, 1]), 1, MultiplayerPeer.TRANSFER_MODE_RELIABLE)
	c.t.mp.send_bytes(var_to_bytes([-1]), 1, MultiplayerPeer.TRANSFER_MODE_RELIABLE)
	for i in 20:
		await physics_frame
	_check("unknown / malformed reserved tags are dropped", h.got.size() == n_before_h)
	# second client, then the first one leaves
	var d := _end("Client2")
	var r2: Dictionary = await d.rv.client_join(h.rv.lobby_id, d.t, Callable(), true)
	_check("second client joins", bool(r2.ok) and await _wait(func(): return h.joined.size() == 2), str(h.joined))
	_check("peer ids are different", d.t.my_id() != cid and d.t.my_id() >= 2)
	_check("host sees two peers", h.t.mp.get_peers().size() == 2)
	c.t.close()
	_check("peer left reaches the host", await _wait(func(): return h.left == [cid]), str(h.left))
	_check("the other client is still connected", d.t.rtc_connected() and h.t.mp.get_peers().size() == 1)
	h.t.send(d.t.my_id(), [11, "still there"], true)
	_check("...and still receives", await _wait(func(): return d.got.size() >= 1 and d.got.back()[1] == [11, "still there"]))
	# kick
	var did := d.t.my_id()
	h.t.kick(did)
	_check("kick: the client loses the connection (lost)", await _wait(func(): return d.lost_n == 1))
	_check("kick: the host sees peer_left", await _wait(func(): return h.left.has(did)), str(h.left))
	h.t.kick(did)   # kicking a peer that is gone is not an error
	# host close = lost for a client
	var e := _end("Client3")
	var r3: Dictionary = await e.rv.client_join(h.rv.lobby_id, e.t, Callable(), true)
	_check("third client joins", bool(r3.ok))
	h.t.close()
	h.rv.stop()
	_check("host close: the client gets lost", await _wait(func(): return e.lost_n == 1))
	_check("host close: transport offline", h.t.mp.multiplayer_peer is OfflineMultiplayerPeer and not h.t.rtc)
	# a join to a lobby that is gone fails cleanly
	var f := _end("Client4")
	var r4: Dictionary = await f.rv.client_join(h.rv.lobby_id, f.t, Callable(), true)
	_check("join of a closed lobby fails (nocode)", not bool(r4.ok) and r4.reason == "nocode", str(r4))
	# a join that never completes (host registered but not answering) times out into the offline peer
	var g := _end("Host2")
	g.t.host_webrtc()
	g.rv.start_host(g.t, info, true, 0, true)
	await _wait(func(): return g.rv.registered)
	g.rv.set_process(false)   # the host stops polling: nobody answers the offer
	var h2_id: String = g.rv.lobby_id
	var f2 := _end("Client5")
	var t0 := Time.get_ticks_msec()
	var cancel := [false]
	var job := func() -> void:
		await create_timer(1.5).timeout
		cancel[0] = true
	job.call()
	var r5: Dictionary = await f2.rv.client_join(h2_id, f2.t, func() -> bool: return cancel[0], true)
	_check("a cancelled join returns cancelled and leaves the transport offline", not bool(r5.ok) and r5.reason == "cancelled" and f2.t.mp.multiplayer_peer is OfflineMultiplayerPeer, str(r5))
	_check("...within the poll gap", Time.get_ticks_msec() - t0 < 5000)
	g.rv.stop()
	for s in [h, c, d, e, f, g, f2]:
		s.t.close()
		s.node.queue_free()
	await physics_frame

func _sorted(a: Array) -> bool:
	for i in range(1, a.size()):
		if int(a[i]) < int(a[i - 1]):
			return false
	return true
