# Headless test: godot --headless --path godot --script res://tests/net/rendezvous_test.gd
# Internet play client (roadmap M5/32, docs/NET_SERVER.md) against the real server (`server/hdnet.mjs`, started with OS.create_process on test
# ports; needs tools_ext/node-v22.11.0-win-x64). Covers: unit helpers, host registers (invite code, public address from the probe), join by code
# (direct path on localhost), list filters, quickmatch (join the waiting team / create one), a forced relay join, finalize / start leave the list,
# disband deletes the lobby, errors (unknown code, started, full), and that ENet ignores HDH1 / HDR1OK packets while the host socket can send them.
# Internet play is WebRTC (M5/33): everything above runs on that path; "_t_enet_path" covers the old ENet path (probe address, hole punch, relay),
# which stays for hosts without the webrtc-native extension (OnlineConfig.webrtc = false forces it).
extends SceneTree
const NetSessionT := preload("res://net/net_session.gd")
const HTTP_PORT := 24790
const PROBE_PORT := 24791
const RELAY_MIN := 24800
const RELAY_MAX := 24809
var fails := 0
var port := 24830
var pid := -1

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _wait(cond: Callable, max_s := 6.0) -> bool:
	var t := Time.get_ticks_msec()
	while not await cond.call():
		if Time.get_ticks_msec() - t > int(max_s * 1000.0):
			return false
		await physics_frame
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

func _down(list: Array) -> void:
	for x in list:
		x.shutdown()
		x.get_parent().queue_free()
	await physics_frame
	await physics_frame

func _client_rv() -> NetRendezvous:   # a plain HTTP client for the checks
	var side := Node.new()
	root.add_child(side)
	var r := NetRendezvous.new(NetSession.PROTOCOL)
	side.add_child(r)
	return r

func _init() -> void:
	await process_frame
	_unit()
	if not await _start_server():
		print("SKIP e2e: server could not be started")
		quit(fails)
		return
	OnlineConfig.webrtc = true   # the default; set explicitly, this test covers the WebRTC path
	await _t_host_and_code()
	await _t_filters_and_quick()
	await _t_enet_path()
	await _t_errors_and_lifecycle()
	await _t_enet_ignores()
	if pid > 0:
		OS.kill(pid)
	print("rendezvous_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

func _unit() -> void:
	_check("split_addr", [NetRendezvous.split_addr("1.2.3.4:99"), NetRendezvous.split_addr("bad"), NetRendezvous.split_addr("x:y")] == [["1.2.3.4", 99], [], []])
	_check("error_reason", [NetRendezvous.error_reason({"status": 0}), NetRendezvous.error_reason({"status": 409, "data": {"error": "full"}}),
		NetRendezvous.error_reason({"status": 409, "data": {"error": "version"}}), NetRendezvous.error_reason({"status": 404, "data": {"error": "not_found"}}),
		NetRendezvous.error_reason({"status": 429, "data": {"error": "rate_limited"}})] == ["server", "full", "version", "nocode", "server"])
	OnlineConfig.server_url = "https://example.org/x"
	_check("api_base", OnlineConfig.api_base() == "https://example.org/x/hdnet/v1")
	OnlineConfig.server_url = "https://example.org/hdnet/v1/"
	_check("api_base keeps an existing suffix", OnlineConfig.api_base() == "https://example.org/hdnet/v1")
	var r := NetRendezvous.new()
	r.configure("https://host.example:8443/hdnet/v1", 1)
	_check("server host parsed", r.server_host == "host.example")
	r.configure("http://127.0.0.1:24790/hdnet/v1", 1)
	_check("server host with port parsed", r.server_host == "127.0.0.1")
	r.free()
	for a in NetRendezvous.local_ipv4():
		_check("local_ipv4 is private IPv4: " + str(a), str(a).count(".") == 3 and not str(a).begins_with("127."))
	_check("OnlineConfig default URL is V's server over HTTPS", OnlineConfig.DEFAULT_SERVER_URL == "https://hdnet.vhascometo.online/hdnet/v1")

func _start_server() -> bool:
	var proj := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	var node_exe := proj.path_join("tools_ext/node-v22.11.0-win-x64/node.exe")
	var script := proj.path_join("server/hdnet.mjs")
	if not FileAccess.file_exists(node_exe) or not FileAccess.file_exists(script):
		return false
	pid = OS.create_process(node_exe, [script, "--http=%d" % HTTP_PORT, "--probe=%d" % PROBE_PORT, "--relay-min=%d" % RELAY_MIN, "--relay-max=%d" % RELAY_MAX, "--rate-n=10000"])   # every test client is 127.0.0.1
	OnlineConfig.server_url = "http://127.0.0.1:%d" % HTTP_PORT
	OnlineConfig.probe_port = PROBE_PORT
	var rv := _client_rv()
	var up := false
	for i in 40:
		var h := await rv.health()
		if rv.ok(h):
			up = true
			break
		await create_timer(0.25).timeout
	_check("server up", up)
	return up

func _health() -> Dictionary:
	var rv := _client_rv()
	var h := await rv.health()
	rv.get_parent().queue_free()
	return h.data

func _host(nm: String, settings: Dictionary) -> NetSession:
	port += 1
	var h := _node(nm)
	h.char_id = 3
	var s := {"max": 3, "hard": false, "chapter": 1, "online": true, "public": true}
	s.merge(settings, true)
	_check("%s hosts" % nm, h.host_lobby(s, port) == OK)
	return h

func _t_host_and_code() -> void:
	var h := _host("Host", {})
	_check("host gets an invite code", await _wait(func(): return h.invite_code.length() == 6), h.invite_code)
	_check("code uses the allowed alphabet", h.invite_code.length() == 6 and h.invite_code.to_upper() == h.invite_code and not ("0" in h.invite_code or "O" in h.invite_code or "1" in h.invite_code or "I" in h.invite_code))
	_check("host is a WebRTC peer, no probe (public address stays empty)", h.net.rtc and h.rv.rtc and h.rv.public_addr == "", h.rv.public_addr)
	_check("server holds the lobby", int((await _health()).get("lobbies", -1)) == 1)
	var c := _node("Client")
	c.char_id = 1
	c.join_code(h.invite_code.to_lower())   # the lookup is case-insensitive on our side too (the menu upper-cases, the server does too)
	_check("client joins by code", await _wait(func(): return h.roster.size() == 2 and c.in_team), "roster %d" % h.roster.size())
	_check("path is webrtc", await _wait(func(): return c.join_via != "") and c.join_via == "webrtc" and c.net.rtc, c.join_via)
	_check("client sees the same settings", int(c.settings.max) == 3 and int(c.settings.chapter) == 1)
	_check("roster count reaches the server list entry (heartbeat)", await _wait(func(): return await _list_players("Host") == 2), str(await _list_players("Host")))
	await _down([c, h])
	_check("closing the host deletes the lobby", await _wait(func(): return int((await _health()).get("lobbies", -1)) == 0))

func _list_players(name: String, extra := "") -> int:   # players of the named lobby in the public list (-1 when not listed)
	var rv := _client_rv()
	var r := await rv.list_lobbies()
	rv.get_parent().queue_free()
	if not (r.data is Array):
		return -2
	for e in r.data:
		if str(e.name) == name:
			return int(e.players)
	return -1

func _t_filters_and_quick() -> void:
	var h := _host("Hostq", {"chapter": 2, "max": 3})
	await _wait(func(): return h.invite_code.length() == 6)
	await _wait(func(): return h.rv.registered)
	var rv := _client_rv()
	var r := await rv.list_lobbies(2, 0)
	_check("list: chapter 2 / Normal finds it", rv.ok(r) and r.data is Array and r.data.size() == 1 and str(r.data[0].name) == "Hostq", str(r.data))
	_check("list entry fields", r.data.size() == 1 and int(r.data[0].players) == 1 and int(r.data[0].max) == 3 and int(r.data[0].chapter) == 2 and r.data[0].has("age_s"))
	r = await rv.list_lobbies(3, -1)
	_check("list: other chapter finds nothing", r.data is Array and r.data.is_empty())
	r = await rv.list_lobbies(2, 1)
	_check("list: Hard filter excludes a Normal team", r.data is Array and r.data.is_empty())
	r = await rv.list_lobbies(0, -1)
	_check("list: no filter finds it", r.data is Array and r.data.size() == 1)
	r = await rv.quickmatch([1, 3], false)
	_check("quickmatch: chapter not unlocked -> none", rv.ok(r) and r.data.get("id") == null)
	r = await rv.quickmatch([1, 2], false)
	_check("quickmatch: finds the team", rv.ok(r) and r.data.get("id") != null, str(r.data))
	r = await rv.list_lobbies(0, -1, 20, "survival")
	_check("list: a Co-op team is not in the Survival list", r.data is Array and r.data.is_empty())
	var hi := _host("Hidden", {"chapter": 2, "public": false})
	var hs := _host("Surv", {"survival": true})
	await _wait(func(): return hi.rv.registered and hs.rv.registered)
	r = await rv.list_lobbies(0, -1)
	_check("list: an invite-only team is not listed", r.data is Array and r.data.size() == 1 and str(r.data[0].name) == "Hostq", str(r.data))
	r = await rv.by_code(hi.invite_code)
	_check("code still finds the invite-only team", rv.ok(r) and str(r.data.get("name", "")) == "Hidden", str(r.data))
	r = await rv.list_lobbies(0, -1, 20, "survival")
	_check("list: the Survival team is in the Survival list", r.data is Array and r.data.size() == 1 and str(r.data[0].name) == "Surv", str(r.data))
	r = await rv.quickmatch([], false, "survival")
	_check("quickmatch Survival finds it (chapter not matched)", rv.ok(r) and r.data.get("id") != null, str(r.data))
	await _down([hi, hs])
	SaveData.set_current(SaveData.new())
	var q := _node("Quick1")
	q.quick_match({"hard": false, "chapter": 1, "max": 6}, port + 50)
	_check("Quick Match joins the waiting team", await _wait(func(): return h.roster.size() == 2 and q.in_team), "roster %d" % h.roster.size())
	var q2 := _node("Quick2")
	q2.quick_match({"hard": false, "chapter": 1, "max": 6}, port + 51)
	_check("a second Quick Match joins too (team of 3)", await _wait(func(): return h.roster.size() == 3 and q2.in_team))
	_check("full team leaves the list (heartbeat)", await _wait(func(): return await _list_players("Hostq") == -1))
	# nobody waiting any more: Quick Match creates a public team
	var done := []
	var q3 := _node("Quick3")
	q3.quick_done.connect(func(hosting): done.append(hosting))
	q3.quick_match({"hard": false, "chapter": 1, "max": 4}, port + 52)
	_check("Quick Match with no team creates one", await _wait(func(): return not done.is_empty() and q3.invite_code.length() == 6), str(done))
	_check("...and that team is listed", done == [true] and await _wait(func(): return await _list_players("Quick3") == 1))
	rv.get_parent().queue_free()
	await _down([q3, q2, q, h])

func _t_enet_path() -> void:
	OnlineConfig.webrtc = false
	var h0 := _host("HostE", {})
	await _wait(func(): return h0.invite_code.length() == 6)
	_check("ENet path: server learns the public address (probe from the ENet socket)", await _wait(func(): return h0.rv.public_addr != ""), h0.rv.public_addr)
	_check("ENet path: public address carries the game port", h0.rv.public_addr.ends_with(":%d" % port), h0.rv.public_addr)
	var c0 := _node("ClientD")
	c0.join_code(h0.invite_code)
	_check("ENet path: join is direct on localhost", await _wait(func(): return h0.roster.size() == 2 and c0.in_team) and c0.join_via == "direct", c0.join_via)
	await _down([c0, h0])
	var h := _host("Hostr", {})
	await _wait(func(): return h.invite_code.length() == 6)
	var c := _node("ClientR")
	c.lobby = true
	var rvc := c._rendezvous()
	rvc.force_relay = true
	c.join_code(h.invite_code)
	_check("forced relay join works", await _wait(func(): return h.roster.size() == 2 and c.in_team, 20.0), "roster %d via %s" % [h.roster.size(), c.join_via])
	_check("it went through the relay", c.join_via == "relay", c.join_via)
	_check("host answered the relay (ENet peer is the relay address)", h.net != null and h.net.mp.get_peers().size() == 1)
	_check("server counts a relay", int((await _health()).get("relays", 0)) >= 1)
	# traffic works both ways through the relay: the roster / settings change reaches the client
	h.set_settings(3, false, 3)
	_check("lobby traffic crosses the relay", await _wait(func(): return int(c.settings.chapter) == 3))
	await _down([c, h])
	OnlineConfig.webrtc = true

func _t_errors_and_lifecycle() -> void:
	var rv := _client_rv()
	var r := await rv.by_code("ZZZZZZ")
	_check("unknown code -> nocode", NetRendezvous.error_reason(r) == "nocode", str(r))
	var h := _host("Hoste", {"max": 2})
	await _wait(func(): return h.invite_code.length() == 6)
	var c := _node("ClientE")
	c.join_code(h.invite_code)
	await _wait(func(): return h.roster.size() == 2 and c.in_team)
	# full
	var why := []
	var c2 := _node("ClientE2")
	c2.refused.connect(func(w): why.append(w))
	await _wait(func(): return await _list_players("Hoste") == -1)   # full: leaves the list
	c2.join_code(h.invite_code)
	_check("join a full team -> refused(full)", await _wait(func(): return not why.is_empty()) and why == ["full"], str(why))
	# finalize / start: the lobby leaves the list and the code says started
	var h2 := _host("Hostf", {"max": 4})
	await _wait(func(): return h2.invite_code.length() == 6)
	_check("waiting team is listed", await _wait(func(): return await _list_players("Hostf") == 1))
	_check("finalize works", h2.finalize())
	_check("finalized team leaves the list", await _wait(func(): return await _list_players("Hostf") == -1))
	var why2 := []
	var c3 := _node("ClientE3")
	c3.refused.connect(func(w): why2.append(w))
	c3.join_code(h2.invite_code)
	_check("code of a finalized team -> refused(started)", await _wait(func(): return not why2.is_empty()) and why2 == ["started"], str(why2))
	# disband deletes the lobby
	var code := h2.invite_code
	h2.disband()
	_check("disband deletes the lobby", await _wait(func(): return NetRendezvous.error_reason(await rv.by_code(code)) == "nocode"))
	# server unreachable
	var save_url := OnlineConfig.server_url
	OnlineConfig.server_url = "http://127.0.0.1:1"
	var why3 := []
	var c4 := _node("ClientE4")
	c4.refused.connect(func(w): why3.append(w))
	c4.join_code("ABCDEF")
	_check("server unreachable -> refused(server)", await _wait(func(): return not why3.is_empty(), 10.0) and why3 == ["server"], str(why3))
	OnlineConfig.server_url = save_url
	_check("reason texts exist", NetSession.reason_text("server") != "Network error." and NetSession.reason_text("nocode") != "Network error." and NetSession.reason_text("relay") != "Network error.")
	rv.get_parent().queue_free()
	await _down([c4, c3, c2, c, h, h2])

# ENet must ignore HDH1 / HDR1OK / probe packets that reach its socket, and the host's socket must be able to send them.
func _t_enet_ignores() -> void:
	var h := _node("HostU")
	port += 1
	h.host_lobby({"max": 3, "hard": false, "chapter": 1}, port)   # plain lobby, no server involved
	var raw := PacketPeerUDP.new()
	raw.bind(0)
	raw.set_dest_address("127.0.0.1", port)
	for pkt in ["HDH1", "HDR1OK", "HDP1" + "0123456789abcdef", "HDR1" + "0123456789abcdef"]:
		raw.put_packet(pkt.to_ascii_buffer())
	for i in 20:
		await physics_frame
	_check("ENet host ignores HDH1 / HDR1OK / probe packets (no peer, still hosting)", h.net.mp.get_peers().is_empty() and h.net.mp.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED)
	var got := []
	raw.set_dest_address("127.0.0.1", port)
	# host -> raw socket through socket_send (punch / probe / relay hello are sent this way)
	_check("host socket_send works", h.net.socket_send("127.0.0.1", raw.get_local_port(), "HDH1".to_ascii_buffer()))
	await _wait(func(): return raw.get_available_packet_count() > 0, 2.0)
	if raw.get_available_packet_count() > 0:
		got.append(raw.get_packet().get_string_from_ascii())
	_check("raw socket received the punch packet from the ENet socket", got == ["HDH1"], str(got))
	# a normal client still connects after the junk
	var c := _node("ClientU")
	c.join_lobby("127.0.0.1", port)
	_check("a client still joins after the junk packets", await _wait(func(): return h.roster.size() == 2 and c.in_team))
	# client ENet ignores a stray HDR1OK on its own socket too
	var cp: ENetMultiplayerPeer = c.net.mp.multiplayer_peer
	var lp := cp.host.get_local_port() if cp.host != null else 0
	if lp > 0:
		raw.set_dest_address("127.0.0.1", lp)
		raw.put_packet("HDR1OK".to_ascii_buffer())
		raw.put_packet("HDH1".to_ascii_buffer())
	for i in 20:
		await physics_frame
	_check("client connection survives stray HDH1 / HDR1OK", c.net.mp.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and c.in_team)
	raw.close()
	await _down([c, h])
