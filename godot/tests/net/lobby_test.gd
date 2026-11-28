# Headless test: godot --headless --path godot --script res://tests/net/lobby_test.gd
# Lobby protocol (net/net_session.gd "LOBBY", roadmap M5/21): up to 6 peers on localhost, each in its own subtree with its own SceneMultiplayer.
# Checks: 6 peers join and see the same roster / settings, full / closed / version refusals, Finalize (chapter and Hard lowered to the team's
# unlocked mask, requests cleared), ready rules (settings and characters frozen while ready, Start only when everyone is ready, a lone host may
# start), leave / kick / disband / host loss in each state, reopen, the return to the lobby after a stage, ping bars.
extends SceneTree
const NetSessionT := preload("res://net/net_session.gd")
var fails := 0
var port := 24720

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _wait(cond: Callable, max_s := 3.0) -> bool:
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

# host + n clients in a lobby (max players = cap); returns [host, c1, ...]
func _team(n: int, cap := 6, tag := "") -> Array:
	port += 1
	var h := _node("Host" + tag)
	h.char_id = 3
	h.host_lobby({"max": cap, "hard": false, "chapter": 1}, port)
	var out := [h]
	for i in n:
		var c := _node("Client%d%s" % [i + 1, tag])
		c.char_id = 1 + (i % 3)
		c.join_lobby("127.0.0.1", port)
		out.append(c)
		await _wait(func(): return h.roster.size() == out.size())   # one at a time: join order = slot order
	await _wait(func(): return out.all(func(x): return x.roster.size() == n + 1))
	return out

func _down(team: Array) -> void:
	for x in team:
		x.shutdown()
		x.get_parent().queue_free()
	await physics_frame
	await physics_frame

func _init() -> void:
	await process_frame   # the root is in the tree only after the first frame
	await _t_join_and_start()
	await _t_refusals()
	await _t_finalize_masks()
	await _t_leave_kick_disband()
	await _t_reopen_and_return()
	print("lobby_test: ", "OK" if fails == 0 else "FAILED (%d)" % fails)
	quit(fails)

func _t_join_and_start() -> void:
	var t := await _team(5)
	var h: NetSession = t[0]
	_check("6 peers: roster 6 on every console", t.all(func(x): return x.roster.size() == 6))
	_check("slots in join order", t.all(func(x): return x.local_slot == t.find(x)), str(t.map(func(x): return x.local_slot)))
	_check("same names on all", t.all(func(x): return str(x.roster[3][NetSession.R_NAME]) == "Client3"))
	_check("settings reach the clients", t.all(func(x): return int(x.settings.max) == 6 and int(x.settings.chapter) == 1))
	_check("waiting state everywhere", t.all(func(x): return x.state == NetSession.State.WAITING))
	# ready before finalize is ignored
	t[1].set_ready(true)
	_check("a client cannot ready while WAITING", not t[1].set_ready(true) and not h.any_ready())
	_check("start refused while WAITING", not h.try_start())
	_check("finalize works for the host only", not t[2].finalize() and h.finalize())
	await _wait(func(): return t.all(func(x): return x.state == NetSession.State.FINALIZED))
	_check("FINALIZED on every console", t.all(func(x): return x.state == NetSession.State.FINALIZED))
	_check("start refused while nobody is ready", not h.try_start())
	# character change before ready reaches everyone; frozen while ready
	t[2].set_character(2, 5)
	await _wait(func(): return int(h.roster[2][NetSession.R_CHAR]) == 2 and int(t[4].roster[2][NetSession.R_COLOR]) == 5)
	_check("CHAR reaches the host and the others", int(h.roster[2][NetSession.R_CHAR]) == 2 and int(t[4].roster[2][NetSession.R_COLOR]) == 5)
	for i in range(1, 6):
		t[i].set_ready(true)
	await _wait(func(): return h.roster.slice(1).all(func(r): return bool(r[NetSession.R_READY])))
	_check("clients' ready flags on the host", h.roster.slice(1).all(func(r): return bool(r[NetSession.R_READY])))
	_check("not all ready: host is not", not h.all_ready() and not h.try_start())
	_check("settings frozen while anyone is ready", not h.set_settings(6, false, 1))
	t[2].set_character(3, 1)
	await _wait(func(): return false, 0.3)
	_check("character frozen while ready", int(h.roster[2][NetSession.R_CHAR]) == 2)
	_check("host ready", h.set_ready(true))
	await _wait(func(): return t.all(func(x): return x.all_ready()))
	_check("everybody sees all ready", t.all(func(x): return x.all_ready()))
	var seen := []
	for x in t:
		x.start.connect(func(_r, s): seen.append(s))
	_check("host starts", h.try_start())
	await _wait(func(): return t.all(func(x): return x.started))
	_check("START reaches all 6, same seed", t.all(func(x): return x.started and x.start_seed == h.start_seed) and seen.size() == 6, str(seen))
	_check("local slots stay", t.all(func(x): return x.local_slot == t.find(x)))
	_check("start state STARTED", t.all(func(x): return x.state == NetSession.State.STARTED))
	await _down(t)
	# a lone host may start
	var solo := await _team(0, 4, "S")
	solo[0].finalize()
	solo[0].set_ready(true)
	_check("a lone host may start (Co-op)", solo[0].try_start() and solo[0].started)
	await _down(solo)

func _t_refusals() -> void:
	var t := await _team(1, 2, "R")   # max 2: full after one client
	var h: NetSession = t[0]
	var late := _node("Late")
	var why := []
	late.refused.connect(func(r): why.append(r))
	late.join_lobby("127.0.0.1", port)
	await _wait(func(): return not why.is_empty())
	_check("full team refuses", why == ["full"], str(why))
	_check("host roster unchanged", h.roster.size() == 2)
	# version mismatch: a legacy HELLO (no protocol field) is refused
	var old := _node("Old")
	var got := []
	old.join("127.0.0.1", port)   # legacy: lobby = false, sends [HELLO, char]
	old.net.packet.connect(func(_f, m): got.append(m))
	await _wait(func(): return not got.is_empty())
	_check("version mismatch refused", got.size() > 0 and int(got[0][0]) == NetSession.REFUSE and got[0][1] == "version", str(got))
	# closed after finalize
	h.set_settings(3, false, 1)
	await physics_frame
	h.finalize()
	var c2 := _node("Closed")
	var why2 := []
	c2.refused.connect(func(r): why2.append(r))
	c2.join_lobby("127.0.0.1", port)
	await _wait(func(): return not why2.is_empty())
	_check("finalized team is closed", why2 == ["closed"], str(why2))
	# started
	h.set_ready(true)
	t[1].set_ready(true)
	await _wait(func(): return h.all_ready())
	h.try_start()
	var c3 := _node("Started")
	var why3 := []
	c3.refused.connect(func(r): why3.append(r))
	c3.join_lobby("127.0.0.1", port)
	await _wait(func(): return not why3.is_empty())
	_check("started game refuses", why3 == ["started"], str(why3))
	_check("reason texts", NetSession.reason_text("disbanded") == "The team has been disbanded." and NetSession.reason_text("unreachable") == "Unable to join the team.")
	await _down(t + [late, old, c2, c3])

func _t_finalize_masks() -> void:
	port += 1
	var h := _node("MHost")
	h.my_mask = (1 << 6) - 1 | (1 << 32)          # chapters 1-6 Normal, chapter 1 Hard
	h.host_lobby({"max": 3, "hard": true, "chapter": 5}, port)
	var c := _node("MClient")
	c.my_mask = 0b111                               # chapters 1-3 Normal, no Hard
	c.join_lobby("127.0.0.1", port)
	await _wait(func(): return h.roster.size() == 2 and c.in_team)
	h.finalize()
	await _wait(func(): return c.state == NetSession.State.FINALIZED)
	_check("Hard -> Normal and chapter lowered to what everybody has", not bool(h.settings.hard) and int(h.settings.chapter) == 3, str(h.settings))
	_check("the client sees the lowered settings", not bool(c.settings.hard) and int(c.settings.chapter) == 3, str(c.settings))
	# a requested chapter is shown to everyone and cleared by the start
	c.request_chapter(2, false)
	await _wait(func(): return int(h.roster[1][NetSession.R_REQ_CH]) == 2)
	_check("request reaches the host", int(h.roster[1][NetSession.R_REQ_CH]) == 2)
	await _wait(func(): return int(c.roster[1][NetSession.R_REQ_CH]) == 2)
	h.set_ready(true)
	c.set_ready(true)
	await _wait(func(): return h.all_ready())
	h.try_start()
	_check("start clears every request", int(h.roster[1][NetSession.R_REQ_CH]) == 0)
	_check("mask helpers", NetSession.mask_open(h.my_mask, 1, true) and not NetSession.mask_open(h.my_mask, 2, true) and NetSession.ping_bars(0) == 5 and NetSession.ping_bars(61) == 4 and NetSession.ping_bars(900) == 0)
	await _down([h, c])

func _t_leave_kick_disband() -> void:
	# client leaves while WAITING: slot freed, roster compacts, the others get the notice
	var t := await _team(3, 6, "L")
	var h: NetSession = t[0]
	var notes := []
	h.member_left.connect(func(n): notes.append(n))
	t[3].member_left.connect(func(n): notes.append("c3:" + n))
	t[1].leave()
	await _wait(func(): return h.roster.size() == 3 and t[3].roster.size() == 3)
	_check("leave frees the slot and compacts", h.roster.size() == 3 and str(h.roster[1][NetSession.R_NAME]) == "Client2L" and t[3].local_slot == 2, str(h.roster.map(func(r): return r[NetSession.R_NAME])))
	_check("notice reaches the others", "Client1L" in notes and "c3:Client1L" in notes, str(notes))
	# kick: refused while the host is ready; the kicked client is told
	h.finalize()
	await _wait(func(): return t[2].state == NetSession.State.FINALIZED)
	var kicked := []
	t[2].disbanded.connect(func(r): kicked.append(r))
	h.set_ready(true)
	_check("no kick while ready", not h.kick_member(1))
	h.set_ready(false)
	_check("kick member 1", h.kick_member(1))
	await _wait(func(): return not kicked.is_empty())
	_check("kicked client gets the reason", kicked == ["kicked"], str(kicked))
	await _wait(func(): return h.roster.size() == 2)
	_check("roster after the kick", h.roster.size() == 2)
	# disband while FINALIZED: the clients are told
	var gone := []
	t[3].disbanded.connect(func(r): gone.append(r))
	h.disband()
	await _wait(func(): return not gone.is_empty())
	_check("disband reaches the clients", gone == ["disbanded"], str(gone))
	await _down(t)
	# host loss (the host process dies): every client is disbanded
	var t2 := await _team(2, 6, "H")
	var lost := []
	t2[1].disbanded.connect(func(r): lost.append(r))
	t2[2].disbanded.connect(func(r): lost.append(r))
	t2[0].shutdown()
	await _wait(func(): return lost.size() == 2, 6.0)
	_check("host loss disbands every client", lost.size() == 2 and lost[0] == "disconnected", str(lost))
	await _down(t2)
	# a client dropping in WAITING without LEAVE frees its slot too
	var t3 := await _team(2, 6, "D")
	t3[2].shutdown()
	await _wait(func(): return t3[0].roster.size() == 2, 6.0)
	_check("a dropped client frees its slot", t3[0].roster.size() == 2)
	await _down(t3)

func _t_reopen_and_return() -> void:
	var t := await _team(2, 3, "O")
	var h: NetSession = t[0]
	h.finalize()
	await _wait(func(): return t[1].state == NetSession.State.FINALIZED)
	_check("full team cannot search for more members", not h.reopen())
	h.set_settings(3, false, 1)
	t[2].leave()
	await _wait(func(): return h.roster.size() == 2)
	_check("reopen with a free slot", h.reopen())
	await _wait(func(): return t[1].state == NetSession.State.WAITING)
	_check("the client follows to WAITING", t[1].state == NetSession.State.WAITING)
	h.finalize()
	await _wait(func(): return t[1].state == NetSession.State.FINALIZED)
	h.set_ready(true)
	t[1].set_ready(true)
	await _wait(func(): return h.all_ready())
	h.try_start()
	await _wait(func(): return t[1].started)
	# after the stage: back in the lobby, nobody ready, team intact
	h.return_to_lobby()
	t[1].return_to_lobby()
	await _wait(func(): return not t[1].started and not bool(t[1].roster[0][NetSession.R_READY]))
	_check("back in the lobby: FINALIZED, nobody ready, same roster", h.state == NetSession.State.FINALIZED and not h.any_ready() and h.roster.size() == 2 and t[1].roster.size() == 2 and not t[1].started)
	_check("it can start again", h.set_ready(true) and t[1].set_ready(true))
	await _wait(func(): return h.all_ready())
	_check("second start", h.try_start())
	await _down(t)
