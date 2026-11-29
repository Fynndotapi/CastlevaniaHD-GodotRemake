# Internet play client of the rendezvous / relay server (ours, docs/NET_SERVER.md; roadmap M5/32). Matchmaking only: HTTP JSON calls
# (/hdnet/v1), the UDP probe that tells the server a game socket's public address, the host's punch / relay packets, and the client's join
# sequence LAN -> public -> relay. The lobby protocol itself stays in NetSession; this node just finds out *where* the host is.
# Add it to the tree (HTTPRequest children). Every call that talks to the server is a coroutine (await) returning a Dictionary
# {status: int (0 = server unreachable), data: Variant}; `error_reason()` turns a failure into a NetSession.reason_text key.
class_name NetRendezvous extends Node
signal code_changed(code: String)    # host: the lobby is registered (invite code known) or registered again after a server restart
signal public_changed(addr: String)  # host: the server learned the public address of the game socket
signal relay_started(join: String)   # host: a client joined through the relay (tests)
const PUNCH_MAGIC := "HDH1"          # host -> client punch packet (4 bytes; ENet ignores it)
const PROBE_MAGIC := "HDP1"          # + 16 hex token (the server never answers)
const RELAY_MAGIC := "HDR1"          # + relay_token, host -> relay port every second
const HEARTBEAT_S := 10.0
const POLL_S := 0.5
const PUNCH_COUNT := 5
const PUNCH_GAP_S := 0.1
const POLL_WAIT_S := 0.3             # the client waits this long before the first try (host poll interval plus margin)
const LAN_TRY_S := 1.5
const PUBLIC_TRY_S := 3.0
const RELAY_TRY_S := 10.0
const RTC_TRY_S := 20.0              # WebRTC join: ICE (host / STUN / TURN candidates) has this long to connect
const RTC_POLL_S := 0.3              # client signal poll while connecting
const HTTP_TIMEOUT_S := 5.0
const NO_PUBLIC_RETRY_S := 2.0       # heartbeat interval while the server has no public address for us yet

var base := ""                       # ".../hdnet/v1"
var server_host := ""
var probe_port := OnlineConfig.DEFAULT_PROBE_PORT
var version := 1
var transport: NetTransport = null   # host side: its ENet socket sends probe / punch / relay packets
var lobby_info: Callable = Callable()  # host: () -> {name, chapter, hard, players, max, state}
var listed := true                   # host: public (listed for Custom / Quick Match) or invite only (code only)
var lobby_id := ""
var code := ""
var secret := ""
var public_addr := ""
var game_port := NetTransport.PORT
var registered := false
var _hb_t := 0.0
var _poll_t := 0.0
var _busy := false                   # a heartbeat / poll request is in flight
var _dirty := false                  # the lobby changed: send a heartbeat soon
var _seen := {}                      # join id -> true (punch started)
var _relays := {}                    # join id -> {token, addr, t}
var _active := false
var _ip_cache := {}
# WebRTC (docs/NET_SERVER.md "WebRTC"): the transport emits signalling messages, this node posts them to hdnet and polls the answers
var rtc := false                     # host: this lobby is WebRTC (no probe / punch / relay); client: the join in progress is WebRTC
var peer_id := 1                     # signal identity: 1 = host (key = lobby secret), clients get id + key from the join reply
var peer_key := ""
var _sig_q: Array = []               # outgoing messages in order (an answer must not pass its offer)
var _sig_pumping := false
var _sig_busy := false               # host: a signal poll is in flight
var _sig_t := 0.0
# tests, and `--hdnet-relay` on the command line: the client goes straight to the relay (lets two games on one PC test the server's relay)
var force_relay := "--hdnet-relay" in OS.get_cmdline_args() or "--hdnet-relay" in OS.get_cmdline_user_args()

func _init(p_version := 1) -> void:
	version = p_version
	configure(OnlineConfig.api_base(), OnlineConfig.probe_port)

func configure(p_base: String, p_probe_port: int) -> void:
	base = p_base.rstrip("/")
	probe_port = p_probe_port
	var h := base.substr(base.find("://") + 3 if base.contains("://") else 0)
	h = h.split("/")[0]
	if h.begins_with("["):
		h = h.substr(1, h.find("]") - 1)
	elif h.contains(":"):
		h = h.split(":")[0]
	server_host = h

# ---------------------------------------------------------------- helpers
static func new_token() -> String:
	var c := Crypto.new()
	return c.generate_random_bytes(8).hex_encode()

static func local_ipv4() -> Array:   # private IPv4 addresses (the host / client `lan` list)
	var out := []
	for a in IP.get_local_addresses():
		var s := str(a)
		if s.count(".") != 3 or s.begins_with("127.") or s.begins_with("169.254."):
			continue
		if s.begins_with("192.168.") or s.begins_with("10.") or (s.begins_with("172.") and 16 <= int(s.split(".")[1]) and int(s.split(".")[1]) <= 31):
			out.append(s)
	return out

static func split_addr(a: String) -> Array:   # "ip:port" -> [ip, port] ([] when malformed)
	var i := a.rfind(":")
	if i <= 0 or not a.substr(i + 1).is_valid_int():
		return []
	return [a.substr(0, i), int(a.substr(i + 1))]

# NetSession.reason_text key of a failed call: the server's error codes full | started | version pass through, 404 = code unknown.
static func error_reason(r: Dictionary) -> String:
	if int(r.get("status", 0)) == 0:
		return "server"
	var d = r.get("data", {})
	var e := str(d.get("error", "")) if d is Dictionary else ""
	match e:
		"full", "started", "version", "closed":
			return e
		"rate", "rate_limit":
			return "server"
		"transport":   # the server answered: ENet vs WebRTC team mismatch, not a server problem
			return "unreachable"
		"no_relay", "relay_limit":
			return "relay"
	if int(r.status) == 429:
		return "server"
	if int(r.status) == 404 or e == "not_found" or e == "unknown":
		return "nocode"
	return "server"

func server_ip() -> String:
	if server_host == "":
		return ""
	if server_host.is_valid_ip_address():
		return server_host
	if not _ip_cache.has(server_host):
		_ip_cache[server_host] = IP.resolve_hostname(server_host, IP.TYPE_IPV4)
	return str(_ip_cache[server_host])

# One HTTP call. Returns {status, data}; status 0 when the server cannot be reached.
func request(method: int, path: String, body = null) -> Dictionary:
	var h := HTTPRequest.new()
	h.timeout = HTTP_TIMEOUT_S
	add_child(h)
	# Content-Type only with a body: on a GET it would make the browser send a CORS preflight (OPTIONS) first
	var headers := PackedStringArray(["Content-Type: application/json"]) if body != null else PackedStringArray()
	var e := h.request(base + path, headers, method as HTTPClient.Method, JSON.stringify(body) if body != null else "")
	if e != OK:
		h.queue_free()
		return {"status": 0, "data": {}}
	var res: Array = await h.request_completed
	h.queue_free()
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"status": 0, "data": {}}
	var txt: String = (res[3] as PackedByteArray).get_string_from_utf8()
	var data = JSON.parse_string(txt) if txt != "" else {}
	return {"status": int(res[1]), "data": data if data != null else {}}

func ok(r: Dictionary) -> bool:
	return int(r.status) >= 200 and int(r.status) < 300

# ---------------------------------------------------------------- queries (client / menu)
func list_lobbies(chapter := 0, hard := -1, limit := 20, mode := "coop") -> Dictionary:   # chapter 0 = any, hard -1 = any; mode coop / survival
	var q := "/lobbies?version=%d&limit=%d&mode=%s" % [version, limit, mode]
	if chapter > 0:
		q += "&chapter=%d" % chapter
	if hard >= 0:
		q += "&hard=%s" % ("true" if hard == 1 else "false")
	return await request(HTTPClient.METHOD_GET, q)

func by_code(c: String) -> Dictionary:
	return await request(HTTPClient.METHOD_GET, "/lobbies/by-code/%s?version=%d" % [c.strip_edges().to_upper().uri_encode(), version])

func quickmatch(chapters: Array, hard: bool, mode := "coop") -> Dictionary:
	return await request(HTTPClient.METHOD_POST, "/quickmatch", {"version": version, "chapters": chapters, "hard": hard, "mode": mode})

func health() -> Dictionary:
	return await request(HTTPClient.METHOD_GET, "/health")

# ---------------------------------------------------------------- probe
# Host: from the ENet socket (the server learns that socket's public ip:port). Client: from a fresh socket on local port L, then closed so
# ENet can bind L (same NAT mapping). Both: the server never replies.
func probe_host(token: String) -> bool:
	var ip := server_ip()
	if transport == null or ip == "":
		return false
	return transport.socket_send(ip, probe_port, (PROBE_MAGIC + token).to_ascii_buffer())

# Returns the chosen local port L (> 0), or 0 when no socket could be bound.
func probe_client(token: String) -> int:
	var ip := server_ip()
	if ip == "":
		return 0
	var u := PacketPeerUDP.new()
	if u.bind(0) != OK:
		return 0
	var lp := u.get_local_port()
	u.set_dest_address(ip, probe_port)
	u.put_packet((PROBE_MAGIC + token).to_ascii_buffer())
	u.close()
	return lp

# ---------------------------------------------------------------- host
func _info() -> Dictionary:
	return lobby_info.call() if lobby_info.is_valid() else {"name": "", "chapter": 1, "hard": false, "players": 1, "max": 6, "state": "waiting"}

func start_host(p_transport: NetTransport, p_info: Callable, p_listed: bool, p_port: int, p_rtc := false) -> void:
	transport = p_transport
	lobby_info = p_info
	listed = p_listed
	game_port = p_port
	rtc = p_rtc
	peer_id = 1
	if rtc:
		transport.signal_out.connect(_queue_signal)
	_active = true
	_register()

func _lan_list(port: int) -> Array:
	return local_ipv4().map(func(a): return "%s:%d" % [a, port])

func _register() -> void:
	if _busy:
		return
	_busy = true
	var token := new_token()
	if not rtc:
		probe_host(token)   # WebRTC lobbies have no probe (the token is only a required field)
	var i := _info()
	var body := {"version": version, "name": i.name, "chapter": i.chapter, "hard": i.hard, "players": i.players, "max": i.max,
		"state": i.state, "token": token, "lan": _lan_list(game_port), "listed": listed, "mode": str(i.get("mode", "coop")), "rtc": rtc}
	var r := await request(HTTPClient.METHOD_POST, "/lobbies", body)
	_busy = false
	if not _active:
		return
	if ok(r) and r.data is Dictionary and r.data.has("id"):
		lobby_id = str(r.data.id)
		secret = str(r.data.secret)
		registered = true
		_seen.clear()
		_set_public(r.data.get("public"))
		if rtc and transport != null:
			transport.set_ice(r.data.get("ice", []))
		if str(r.data.code) != code:
			code = str(r.data.code)
			code_changed.emit(code)

func _set_public(p) -> void:
	var s := str(p) if p != null else ""
	if s != public_addr:
		public_addr = s
		public_changed.emit(s)

func mark_dirty() -> void:
	_dirty = true

func _process(dt: float) -> void:
	if not _active:
		return
	_hb_t += dt
	_poll_t += dt
	if rtc and registered and not _sig_busy:
		_sig_t += dt
		if _sig_t >= (POLL_S if str(_info().state) == "waiting" else 2.0):
			_sig_t = 0.0
			_poll_signal()
	# punch / relay packets that are queued (kept here so a freed node stops them)
	for j in _relays.keys():
		var rl: Dictionary = _relays[j]
		rl.t += dt
		rl.send_t = float(rl.get("send_t", 1.0)) + dt
		if rl.send_t >= 1.0:
			rl.send_t = 0.0
			var ad := split_addr(str(rl.addr))
			if not ad.is_empty() and transport != null:
				transport.socket_send(str(ad[0]), int(ad[1]), (RELAY_MAGIC + str(rl.token)).to_ascii_buffer())
		if rl.t > 30.0:
			_relays.erase(j)
	if _busy:
		return
	if not registered:
		if _hb_t >= NO_PUBLIC_RETRY_S:
			_hb_t = 0.0
			_register()
		return
	var wait := HEARTBEAT_S if public_addr != "" or rtc else NO_PUBLIC_RETRY_S
	if _dirty or _hb_t >= wait:
		_hb_t = 0.0
		_poll_t = 0.0
		_dirty = false
		_heartbeat()
	elif _poll_t >= POLL_S and str(_info().state) == "waiting" and not rtc:
		_poll_t = 0.0
		_poll()

func _heartbeat() -> void:
	_busy = true
	var i := _info()
	var body := {"secret": secret, "players": i.players, "max": i.max, "state": i.state, "chapter": i.chapter, "hard": i.hard}
	if public_addr == "" and not rtc:
		var tk := new_token()
		probe_host(tk)
		body["token"] = tk
	var r := await request(HTTPClient.METHOD_POST, "/lobbies/%s/heartbeat" % lobby_id, body)
	_busy = false
	_after_poll(r)

func _poll() -> void:
	_busy = true
	var r := await request(HTTPClient.METHOD_GET, "/lobbies/%s/joins?secret=%s" % [lobby_id, secret])
	_busy = false
	_after_poll(r)

func _after_poll(r: Dictionary) -> void:
	if not _active:
		return
	if int(r.status) == 404:   # the server forgot the lobby (restart / expiry): register again
		registered = false
		_hb_t = NO_PUBLIC_RETRY_S
		return
	if not ok(r) or not (r.data is Dictionary):
		return
	_set_public(r.data.get("public", public_addr if public_addr != "" else null))
	for j in r.data.get("joins", []):
		if not (j is Dictionary):
			continue
		var jid := str(j.get("join", ""))
		if jid == "":
			continue
		if not _seen.has(jid):
			_seen[jid] = true
			_punch(j)
		var rel = j.get("relay")
		if rel != null and str(rel) != "" and not _relays.has(jid):
			var tok := str(j.get("relay_token", ""))
			if tok != "":
				_relays[jid] = {"token": tok, "addr": str(rel), "t": 0.0, "send_t": 1.0}
				relay_started.emit(jid)

# 5 packets, 100 ms apart, from the ENet socket to the client's public and LAN addresses.
func _punch(j: Dictionary) -> void:
	var targets := []
	if j.get("client_public") != null and str(j.client_public) != "":
		targets.append(str(j.client_public))
	for l in j.get("client_lan", []):
		targets.append(str(l))
	for n in PUNCH_COUNT:
		if not _active or transport == null or not is_inside_tree():
			return
		for t in targets:
			var ad := split_addr(t)
			if not ad.is_empty():
				transport.socket_send(str(ad[0]), int(ad[1]), PUNCH_MAGIC.to_ascii_buffer())
		await get_tree().create_timer(PUNCH_GAP_S).timeout

# ---------------------------------------------------------------- WebRTC signalling
func _queue_signal(to: int, kind: String, data) -> void:
	_sig_q.append({"to": to, "kind": kind, "data": data})
	if not _sig_pumping:
		_pump_signals()

func _pump_signals() -> void:
	_sig_pumping = true
	while not _sig_q.is_empty() and is_inside_tree():
		var m: Dictionary = _sig_q.pop_front()
		var key := secret if peer_id == 1 else peer_key
		var r := await request(HTTPClient.METHOD_POST, "/lobbies/%s/signal" % lobby_id, {"from": peer_id, "key": key, "to": m.to, "kind": m.kind, "data": m.data})
		if not ok(r):
			print("net: signal %s to %d not sent (%d)" % [m.kind, int(m.to), int(r.status)])   # the join times out on its own
	_sig_pumping = false

# Drains this peer's queue on hdnet into the transport. Returns false when the call failed (status in `last_status`).
var last_status := 0
func _fetch_signals() -> bool:
	var key := secret if peer_id == 1 else peer_key
	var r := await request(HTTPClient.METHOD_GET, "/lobbies/%s/signal?peer=%d&key=%s" % [lobby_id, peer_id, key])
	last_status = int(r.status)
	if not ok(r) or not (r.data is Dictionary) or transport == null:
		return false
	for m in r.data.get("messages", []):
		if m is Dictionary:
			transport.feed_signal(int(m.get("from", 0)), str(m.get("kind", "")), m.get("data"))
	return true

func _poll_signal() -> void:   # host
	_sig_busy = true
	await _fetch_signals()
	_sig_busy = false
	if _active and last_status == 404:   # the server forgot the lobby: register again (clients joining meanwhile start over)
		registered = false
		_hb_t = NO_PUBLIC_RETRY_S

# Closes the lobby on the server (DELETE) and stops everything. Safe to call twice.
func stop() -> void:
	if not _active:
		return
	_active = false
	if registered and is_inside_tree():
		var h := HTTPRequest.new()   # on the root so the call finishes after this node is gone
		h.timeout = HTTP_TIMEOUT_S
		get_tree().root.add_child(h)
		h.request_completed.connect(func(_a, _b, _c, _d) -> void: h.queue_free())
		if h.request("%s/lobbies/%s?secret=%s" % [base, lobby_id, secret], [], HTTPClient.METHOD_DELETE) != OK:
			h.queue_free()
	registered = false

func _exit_tree() -> void:
	stop()

# ---------------------------------------------------------------- client: the join sequence
# Returns {"ok": true} (the transport is connected; NetSession's own `connected` has fired) or {"ok": false, "reason": key}.
# `cancelled` is polled between steps (the caller's session may be dropped while the join runs).
func client_join(id: String, t: NetTransport, cancelled := Callable(), p_rtc := false) -> Dictionary:
	if p_rtc:
		return await _client_join_rtc(id, t, cancelled)
	var token := new_token()
	var lp := probe_client(token)
	if lp == 0:
		return {"ok": false, "reason": "server"}
	var lan := local_ipv4().map(func(a): return "%s:%d" % [a, lp])
	var r := await request(HTTPClient.METHOD_POST, "/lobbies/%s/join" % id, {"version": version, "token": token, "lan": lan})
	if not ok(r) or not (r.data is Dictionary):
		return {"ok": false, "reason": error_reason(r)}
	var join_id := str(r.data.get("join", ""))
	await get_tree().create_timer(POLL_WAIT_S).timeout
	var tries := []
	for l in r.data.get("host_lan", []):
		tries.append([str(l), LAN_TRY_S])
	if r.data.get("host_public") != null:
		tries.append([str(r.data.host_public), PUBLIC_TRY_S])
	if force_relay:   # tests: skip the direct tries
		tries = []
	for tr in tries:
		if cancelled.is_valid() and cancelled.call():
			return {"ok": false, "reason": "cancelled"}
		var ad := split_addr(tr[0])
		if ad.is_empty():
			continue
		if await t.try_join(str(ad[0]), int(ad[1]), lp, float(tr[1]), get_tree()) == "ok":
			return {"ok": true, "via": "direct", "addr": tr[0]}
	if cancelled.is_valid() and cancelled.call():
		return {"ok": false, "reason": "cancelled"}
	var rr := await request(HTTPClient.METHOD_POST, "/joins/%s/relay" % join_id, {})
	if not ok(rr) or not (rr.data is Dictionary) or rr.data.get("relay") == null:
		return {"ok": false, "reason": "relay"}
	var ra := split_addr(str(rr.data.relay))
	if ra.is_empty():
		return {"ok": false, "reason": "relay"}
	if await t.try_join(str(ra[0]), int(ra[1]), 0, RELAY_TRY_S, get_tree()) == "ok":
		return {"ok": true, "via": "relay", "addr": str(rr.data.relay)}
	return {"ok": false, "reason": "relay"}

# WebRTC join (the lobby is `rtc`): hdnet hands out the peer id, the transport makes the offer, then the signal queue is polled until the data
# channels open (ICE does LAN -> STUN -> TURN by itself). {"ok": true, "via": "webrtc"} or {"ok": false, "reason": key}.
func _client_join_rtc(id: String, t: NetTransport, cancelled: Callable) -> Dictionary:
	var r := await request(HTTPClient.METHOD_POST, "/lobbies/%s/join" % id, {"version": version, "rtc": true})
	if not ok(r) or not (r.data is Dictionary) or not r.data.has("peer"):
		return {"ok": false, "reason": error_reason(r)}
	rtc = true
	transport = t
	lobby_id = id
	peer_id = int(r.data.peer)
	peer_key = str(r.data.get("peer_key", ""))
	t.signal_out.connect(_queue_signal)
	var up := false
	var why := "relay"
	if t.join_webrtc(peer_id, r.data.get("ice", [])) == OK:
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < int(RTC_TRY_S * 1000.0):
			if cancelled.is_valid() and cancelled.call():
				why = "cancelled"
				break
			if t.rtc_connected():
				up = true
				break
			if t.rtc_failed() or not is_inside_tree():
				break
			await _fetch_signals()
			await get_tree().create_timer(RTC_POLL_S).timeout
	if t.signal_out.is_connected(_queue_signal):
		t.signal_out.disconnect(_queue_signal)
	if not up:
		t.abort_join()
		return {"ok": false, "reason": why}
	return {"ok": true, "via": "webrtc", "addr": ""}
