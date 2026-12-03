# The multiplayer lobby (roadmap M5/22): six player cards, host / client left page, the single-player Preparations screens reused.
# A SoloLobby whose LOBBY mode is replaced (hooks _enter_lobby, _lobby_confirm, _lobby_back, _chapter_picked, _char_picked, _draw_lobby_left);
# Select Character, Select a Chapter, Main Menu (Grimoire) and Shop are the solo screens, running inside the lobby with the cards still drawn.
# Pages (exe 0xe / 0xf waiting, 0xc / 0xd Preparations; MENU_REFERENCE.md "Multiplayer lobby from the exe"): `wait` while the team is WAITING,
# `prep` once FINALIZED; host and client have different left lists. Texts, hints, rows and greying follow the exe table, positions are the
# exe's 1080p x 2/3. Ours: the right page of the waiting page shows the host's address and port (A copies them) instead of the friend list.
# Protocol and rules: net/net_session.gd (NetSession "LOBBY"); this class only shows the roster / state and sends the player's actions.
class_name LobbyScreen extends SoloLobby
signal team_left(kind: String)     # "host" (disbanded) -> Create a Team, "client" (left) / "lost" (team gone) -> Co-op Mode (Match Setup)
var net: NetSession = null
var invite_text := ""              # client: the address it joined (the host lists its own addresses)
var cards := LobbyCards.new()
var left_list := MenuList.new()
var focus_right := false
var card_mode := false             # Remove a Member (host, Y): the cursor is on the cards
var popup: MenuPopup = null
var notice := ""                   # "%s has left the team." box (mesframe), 1.5 s each
var notice_t := 0.0
var _notices: Array = []
var _kind := ""                    # page kind of the last build: wait | prep
var _right_index := 0
var _last_roster := 0
var _blink := true
const LEFT_X := 548.0
const NOTICE_TIME := 1.5           # DAT_821c67c8
const T := {   # exe texts (category 16) and hints
	"invite": "Invite to Team", "finalize": "Finalize Team", "disband": "Disband This Team", "leave": "Leave This Team",
	"prep": "Preparations", "ready": "Ready", "start": "Start the Game", "redo": "Redo Preparations",
}

static func create(p_net: NetSession, p_invite := "") -> LobbyScreen:
	var s := LobbyScreen.new()
	s.net = p_net
	s.invite_text = p_invite
	return s

func _ready() -> void:
	super()
	card.visible = false   # the solo card 1 and the frame's static crests give way to LobbyCards
	face.visible = false
	for c in static_cards:
		c.visible = false
	root.add_child(cards)
	root.move_child(cards, 0)
	list.dim_when_inactive = true
	left_list.dim_when_inactive = false
	left_list.visible_rows = 4
	left_list.row_h = 47.0
	left_list.position = Vector2(340, 499)
	left_list.size = Vector2(420, 4 * 47.0)
	left_list.font = font
	left_list.confirmed.connect(_left_confirm)
	left_list.moved.connect(func(i: int) -> void: _hint_of(left_list, i))
	left_list.cancelled.connect(_on_back)
	left_list.button.connect(_on_lobby_button)
	list.button.connect(_on_lobby_button)
	root.add_child(left_list)
	net.roster_changed.connect(_on_roster)
	net.settings_changed.connect(_refresh)
	net.state_changed.connect(func(_s: int) -> void: _refresh())
	net.member_left.connect(_on_member_left)
	net.code_changed.connect(func(_c: String) -> void: left.queue_redraw())
	net.disbanded.connect(_on_disbanded)
	net.start.connect(func(_r: Array, _s: int) -> void: start_game.emit())
	_last_roster = net.roster.size()
	cards.set_roster(net.roster, net.local_slot)
	_enter(Mode.LOBBY)   # rebuild now that every node exists

# ---- the page
func _page_kind() -> String:
	return "wait" if net.state == NetSession.State.WAITING else "prep"

func _me_ready() -> bool:
	return net.local_slot >= 0 and net.local_slot < net.roster.size() and bool(net.roster[net.local_slot][NetSession.R_READY])

func _enter(m: Mode) -> void:
	super(m)
	if left_list != null:
		left_list.visible = m == Mode.LOBBY
	if m != Mode.LOBBY:
		left_list.set_active(false)

func _enter_lobby() -> void:
	if net == null or not is_instance_valid(left_list):
		return
	_kind = _page_kind()
	if _kind == "prep":
		MenuMusic.select_group(1)   # BGM_003 (host / client Preparations 0xc / 0xd)
	var host := net.is_host()
	if _kind == "wait":
		_set_art(["robby_host_L0" if host else "", "create1_r0"])
	else:
		_set_art(["robby_host_L0" if host else "robby_child_L0", "robby_host_R0" if host else "robby_child_R0"])
	list.row_h = 47.0
	list.text_dy = 0.0
	list.font_size = 38
	list.visible_rows = 4
	list.position = Vector2(798, 273)   # PS3 capture 07: Invite a Friend is the first right-page row (the exe lists the Xbox LIVE Party row above it)
	list.size = Vector2(420, 4 * 47.0)
	list.set_rows(_right_rows())
	list.index = clampi(_right_index, 0, maxi(list.rows.size() - 1, 0))
	list._place_pen()
	_update_rows(true)
	_focus(focus_right if _kind == "prep" or focus_right else false)

func _right_rows() -> Array:
	if _kind == "wait":
		return [{"text": "Invite a Friend", "hint": "Invite a Friend.", "id": "invite"}]
	var host := net.is_host()
	var rows: Array = [{"text": "Change Characters", "hint": "Select a character to play as.", "id": "chars"}]
	if not bool(net.settings.get("survival", false)):   # Survival always plays chapter 1's map: no chapter to choose (INFERRED row removal)
		rows.append({"text": "Select a Chapter", "hint": "Select the chapter you want to take on.", "id": "chapters"} if host
			else {"text": "Request a Chapter", "hint": "Display your preferred chapter.", "id": "chapters"})
	rows.append_array([
		{"text": "Main Menu", "hint": "Change equipment and game options.", "id": "grimoire"},
		{"text": "Shop", "hint": "Purchase weapons, armor, and items.", "id": "shop"},
	])
	return rows

# Left list per role and page; greyed rows follow the exe (ready greys Preparations / Ready / Disband / Leave, Start only when all ready).
func left_rows() -> Array:
	var host := net.is_host()
	var rdy := _me_ready()
	if _kind == "wait":
		if host:
			return [{"text": T.invite, "hint": "Invite to Team", "id": "invite"},
				{"text": T.finalize, "hint": "Proceed with these team members.", "id": "finalize", "enabled": net.roster.size() >= net.min_members()},   # Survival needs 2+ members
				{"text": T.disband, "hint": "Disband this team.", "id": "disband"}]
		return [{"text": T.invite, "hint": "Invite to Team", "id": "invite"}, {"text": T.leave, "hint": "Leave this team.", "id": "leave"}]
	var rows := [{"text": T.prep, "hint": "Make preparations before you go.", "id": "prep", "enabled": not rdy},
		{"text": T.ready, "hint": "Choose this when you're ready to begin.", "id": "ready", "enabled": not rdy}]
	if host:
		var all := net.all_ready()
		rows.append({"text": T.start, "hint": "Begin playing the selected chapter." if (all or not rdy) else "All members are not ready to begin.", "id": "start", "enabled": all and net.roster.size() >= net.min_members()})
		rows.append({"text": T.disband, "hint": "Disband this team.", "id": "disband", "enabled": not rdy})
	else:
		rows.append({"text": T.redo, "hint": "", "id": "redo", "enabled": rdy})
		rows.append({"text": T.leave, "hint": "Leave this team.", "id": "leave", "enabled": not rdy})
	return rows

func _update_rows(rebuild := false) -> void:
	var keep := left_list.index if not rebuild else clampi(_left_cursor, 0, 3)
	var rows := left_rows()
	left_list.set_rows(rows, true)
	left_list.index = clampi(keep, 0, rows.size() - 1)
	if _kind == "prep":   # the cursor follows the ready flow: ready -> Start (host) / Redo (client); un-ready -> Ready
		var want := ""
		if _me_ready():
			want = "start" if net.is_host() else "redo"
		elif _was_ready:
			want = "ready"
		if want != "":
			for i in rows.size():
				if rows[i].id == want and rows[i].get("enabled", true):
					left_list.index = i
	_was_ready = _me_ready()
	if not left_list.is_enabled(left_list.index):
		left_list.index = left_list._step(left_list.index, 1, true)
	left_list._scroll()
	left_list._place_pen()
	left_list.queue_redraw()
	var rrows := _right_rows()
	if _kind == "prep" and not list.rows.is_empty():
		for i in rrows.size():
			list.rows[i]["enabled"] = rrows[i].get("enabled", true)
		list.queue_redraw()
	_hint_of(left_list if not focus_right else list, (left_list if not focus_right else list).index)
	cards.set_roster(net.roster, net.local_slot)
	left.queue_redraw()
	_set_legend()

var _left_cursor := 0
var _mesframe: Texture2D = null
var _was_ready := false

func _hint_of(l: MenuList, i: int) -> void:
	if i >= 0 and i < l.rows.size():
		hint_label.text = str(l.rows[i].get("hint", ""))
	if net != null and _kind == "prep" and l == left_list and l.index >= 0 and l.index < l.rows.size() and str(l.rows[l.index].id) == "start" and _me_ready() and not net.all_ready():
		hint_label.text = "All members are not ready to begin."
	if l == left_list and l.index >= 0:
		_left_cursor = l.index

func _focus(right: bool) -> void:
	focus_right = right
	list.set_active(right)
	left_list.set_active(not right and not card_mode)
	list._place_pen()
	left_list._place_pen()
	_hint_of(list if right else left_list, (list if right else left_list).index)
	_set_legend()
	left.queue_redraw()

func _set_legend() -> void:
	if mode != Mode.LOBBY:
		return
	if _kind == "wait":
		set_buttons([["A", "OK"], ["B", "Back"]], "row_right")
	elif not focus_right and not _me_ready() and net.is_host():
		set_buttons([["A", "OK"], ["X", "Search for more members"]], "stack")   # X = action 0xf (CONFIRMED by capture 08)
	else:
		set_buttons([["A", "OK"], ["B", "Back"]], "stack")

func _refresh() -> void:
	if not is_inside_tree() or net == null:
		return
	if _page_kind() != _kind:   # waiting <-> Preparations (Finalize Team, Search for more members, the host's state)
		focus_right = false
		_left_cursor = 0   # a new page starts on its first row (Invite to Team / Preparations)
		_was_ready = false
		if mode == Mode.LOBBY:
			_enter(Mode.LOBBY)
		return   # inside a sub screen the page is rebuilt when it returns to the lobby
	_update_rows()

func _on_roster() -> void:
	if net.roster.size() > _last_roster:
		MenuList.sfx(MenuList.SE_KINDS.size() - 1)   # a member joining plays kind 9 (NET_LOGON)
	_last_roster = net.roster.size()
	if card_mode and net.roster.size() < 2:
		_card_mode_off()
	_refresh()

func _on_member_left(nm: String) -> void:
	_notices.append("%s has left the team." % nm)   # 16/372
	left.queue_redraw()

func _on_disbanded(reason: String) -> void:
	popup = MenuPopup.ask(root, NetSession.reason_text(reason), _active_list(), true, LobbyPopup.TYPE_BACK)   # reason notices: type 3 (0x8240a758 / 0x824061e0 -> helper (text, 3))
	popup.answered.connect(func(_y: bool) -> void:
		popup = null
		team_left.emit("lost"))

func _active_list() -> MenuList:
	return list if focus_right else left_list

# ---- input
func _left_confirm(i: int) -> void:
	var id := str(left_list.rows[i].id)
	match id:
		"invite":
			_focus(true)
		"finalize":
			if not net.finalize():
				MenuList.sfx(MenuList.SE_NG)
		"disband":
			_ask("Break up this team?", func() -> void:
				net.disband()
				team_left.emit("host"))
		"leave":
			_ask("Leave this team?", func() -> void:
				net.leave()
				team_left.emit("client"))
		"prep":
			_right_index = 0
			list.index = 0
			list._place_pen()
			_focus(true)
		"ready":
			if LevelRegistry.stage_of(int(net.settings.chapter)) == "":
				popup = MenuPopup.ask(root, "No chapter has been selected.", left_list, true, LobbyPopup.TYPE_BACK)   # 16/97, type 3 (0x824077b8)
				popup.answered.connect(func(_y: bool) -> void: popup = null)
			else:
				net.set_ready(true)
		"start":
			if not net.try_start():
				MenuList.sfx(MenuList.SE_NG)
		"redo":
			net.set_ready(false)

func _ask(text: String, yes: Callable) -> void:   # Yes / No popup (exe lobby popups: err_card0, A Yes B No)
	popup = MenuPopup.ask(root, text, _active_list(), false, LobbyPopup.TYPE_YES_NO)
	popup.answered.connect(func(y: bool) -> void:
		popup = null
		if y:
			yes.call())

func _lobby_confirm(i: int) -> void:   # right list
	_right_index = i
	match str(list.rows[i].id):
		"invite":
			DisplayServer.clipboard_set(net.invite_code if net.is_host() and net.invite_code != "" else address_text())   # copy the invite code (internet play) or the address
		"chapters":
			if net.is_host() and net.any_ready():   # the team settings are frozen while anybody is ready
				MenuList.sfx(MenuList.SE_NG)
			else:
				_enter(Mode.CHAPTERS)
		_: super(i)

func _lobby_back() -> void:
	if card_mode:
		_card_mode_off()
	elif focus_right:
		_focus(false)
	elif _kind == "prep" and _me_ready():
		net.set_ready(false)   # B while ready = un-ready (host: back to Ready; client: Redo Preparations does the same)
	# the waiting page and an un-ready Preparations page: B does nothing on the left list

func _on_back() -> void:
	if popup != null:
		return
	super()

func _chapter_picked(ch: int) -> void:
	if net.is_host():
		net.set_settings(int(net.settings.max), SaveData.sel_hard, ch)
	else:
		net.request_chapter(ch, SaveData.sel_hard)
	SaveData.sel_chapter = ch
	_enter(Mode.LOBBY)

func _char_picked() -> void:
	net.set_character(SaveData.sel_char, SaveData.current().char_color(SaveData.sel_char))
	_enter(Mode.LOBBY)

func _on_lobby_button(action: String) -> void:
	if mode != Mode.LOBBY or popup != null:
		return
	if action == "menu_x" and net.is_host() and _kind == "prep" and not focus_right and not _me_ready():
		if not net.reopen():   # Search for more members: refused (NG) when the team is full
			MenuList.sfx(MenuList.SE_NG)
	elif action == "menu_y" and net.is_host() and not _me_ready() and net.roster.size() > 1 and not card_mode:
		card_mode = true   # Remove a Member
		left_list.set_active(false)
		list.set_active(false)
		cards.selected = 1
		MenuList.sfx(MenuList.SE_MOVE)

func _card_mode_off() -> void:
	card_mode = false
	cards.selected = -1
	_focus(focus_right)

func _unhandled_input(e: InputEvent) -> void:
	if card_mode and popup == null:
		var a := MenuInput.action_of(e)
		var n := net.roster.size()
		match a:
			"menu_up", "menu_down":
				cards.selected = 1 + posmod(cards.selected - 1 + (1 if a == "menu_down" else -1), maxi(n - 1, 1))   # skips the own card (slot 0)
				MenuList.sfx(MenuList.SE_MOVE)
			"menu_ok":
				var slot := cards.selected
				if slot > 0 and slot < n:
					_ask("Remove this member from the team?", func() -> void:   # 16/531
						net.kick_member(slot)
						_card_mode_off())
			"menu_cancel":
				MenuList.sfx(MenuList.SE_CANCEL)
				_card_mode_off()
		if a != "":
			get_viewport().set_input_as_handled()
		return
	super(e)

func _process(dt: float) -> void:
	super(dt)
	if notice == "" and not _notices.is_empty():
		notice = _notices.pop_front()
		notice_t = NOTICE_TIME
		left.queue_redraw()
	elif notice != "":
		notice_t -= dt
		if notice_t <= 0.0:
			notice = ""
			left.queue_redraw()
	var b := int(Time.get_ticks_msec() / 1000) % 2 == 0   # "Seeking additional members..." blinks 1 s on / 1 s off
	if b != _blink:
		_blink = b
		left.queue_redraw()

# ---- drawing
static func local_addresses() -> Array:   # IPv4 addresses worth sharing: private ranges first
	var priv := []
	var other := []
	for a in IP.get_local_addresses():
		var s := str(a)
		if s.count(".") != 3 or s.begins_with("127.") or s.begins_with("169.254."):
			continue
		if s.begins_with("192.168.") or s.begins_with("10.") or s.begins_with("172."):
			priv.append(s)
		else:
			other.append(s)
	return priv + other

func address_text() -> String:
	if invite_text != "":
		return invite_text
	var a := local_addresses()
	return "%s:%d" % [a[0] if not a.is_empty() else "127.0.0.1", OnlineConfig.last_port()]

func _draw_lobby_left(c: Control, f: Font) -> void:
	c.draw_string(f, Vector2(LEFT_X - 200, 175), "Multiplayer", HORIZONTAL_ALIGNMENT_CENTER, 400, 46, INK)
	var surv := bool(net.settings.get("survival", false))
	c.draw_string(f, Vector2(LEFT_X - 200, 226), "Survival Mode" if surv else "Co-op Mode", HORIZONTAL_ALIGNMENT_CENTER, 400, 34, INK)   # 16/138 / 16/133 from session +4
	var host := net.is_host()
	if _kind == "wait" and host:
		c.draw_string(f, Vector2(LEFT_X - 200, 246), "Looking for members...", HORIZONTAL_ALIGNMENT_CENTER, 400, 24, INK)   # 16/303
	elif _kind == "prep" and not host and not net.is_full() and _blink:
		c.draw_string(f, Vector2(LEFT_X - 200, 246), "Seeking additional members...", HORIZONTAL_ALIGNMENT_CENTER, 400, 24, INK)   # 16/644
	if (host or _kind == "prep"):   # banner: the host's difficulty / chapter (host waiting, both Preparations pages)
		var cx := 553.0
		var ch := int(net.settings.chapter)
		c.draw_string(f, Vector2(cx - 150, 326), GameText.difficulty(bool(net.settings.hard)), HORIZONTAL_ALIGNMENT_CENTER, 300, 30, INK)
		if not surv:   # Survival has no chapter (INFERRED: the banner shows the difficulty only)
			c.draw_string(f, Vector2(cx - 150, 358), "Chapter %d" % ch, HORIZONTAL_ALIGNMENT_CENTER, 300, 30, INK)
			c.draw_multiline_string(f, Vector2(cx - 120, 404), LevelRegistry.title_of(ch), HORIZONTAL_ALIGNMENT_CENTER, 240, 30, 2, INK)
	if _kind == "wait":   # right page: where to join (ours; the exe lists friends here)
		var y0 := 360.0
		if host and net.invite_code != "":   # internet play: the 6-character invite code (NET_SERVER.md), the addresses move down
			c.draw_string(f, Vector2(800, y0), "Invite Code", HORIZONTAL_ALIGNMENT_CENTER, 440, 26, INK)
			c.draw_string(f, Vector2(800, y0 + 44), net.invite_code, HORIZONTAL_ALIGNMENT_CENTER, 440, 44, Color(0.75, 0.05, 0.05))
			y0 += 92.0
		c.draw_string(f, Vector2(800, y0), "Address", HORIZONTAL_ALIGNMENT_CENTER, 440, 26, INK)
		c.draw_string(f, Vector2(800, y0 + 36), address_text(), HORIZONTAL_ALIGNMENT_CENTER, 440, 30, Color(0.75, 0.05, 0.05))
		if host and net.invite_code == "":
			var more := local_addresses().slice(1, 3)
			for k in more.size():
				c.draw_string(f, Vector2(800, y0 + 68 + 28 * k), "%s:%d" % [more[k], OnlineConfig.last_port()], HORIZONTAL_ALIGNMENT_CENTER, 440, 24, INK)
	if notice != "":   # mesframe box (608 x 144 x 2/3) at (1216, 808) x 2/3
		var r := Rect2(811 - 203, 539 - 48, 405, 96)
		if _mesframe == null and ResourceLoader.exists(ART_DIR + "mesframe.png"):
			_mesframe = load(ART_DIR + "mesframe.png")   # kept referenced (a texture loaded inside a draw callback is freed after it)
		if _mesframe != null:
			c.draw_texture_rect(_mesframe, r, false)
		c.draw_string(f, Vector2(r.position.x, r.position.y + 58), notice, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26, INK)
	if card_mode:
		c.draw_string(f, Vector2(100, 86), "Remove a Member", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.95, 0.9, 0.8))
	elif host and not _me_ready() and net.roster.size() > 1:
		c.draw_string(f, Vector2(100, 86), "Remove a Member", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.95, 0.9, 0.8, 0.8))   # legend of Y (exe: legend text at (150, 129))
