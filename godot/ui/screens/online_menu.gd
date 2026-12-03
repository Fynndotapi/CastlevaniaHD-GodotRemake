# Online menus before the lobby (roadmap M5/20, M5/32): Multiplayer -> Online Play -> Co-op Mode (Match Setup) -> Quick Match / Custom Match /
# Create a Team / Join by Code / Join by IP. Quick Match, Custom Match (filter page = screen 03 without Country, then a result list, layout ours)
# and Join by Code talk to the rendezvous server (NET_SERVER.md); Create a Team gets a Team Type row (Public / Invite Only).
# Page system as in the exe (MENU_REFERENCE.md "Multiplayer lobby from the exe", page factory 0x82417e48): one page id per screen, a generic
# row table per page, back goes up one page. Texts, hints and positions are the exe's (1080p x 2/3); Quick / Custom Match search the
# teams of the chosen mode (server `mode`); the exe's Xbox LIVE Party row, Private Slots and Country are not built. Join by IP and the Port
# row are ours (V 2026-11-07): rows Address / Port / Join, keyboard entry (paste allowed), the last address is remembered (OnlineConfig).
# The six cards are the frame's empty crests. Output: `host_requested(settings)`, `join_requested(ip, port)`.
class_name OnlineMenu extends MenuFrame
signal host_requested(settings: Dictionary)   # {max, hard, chapter, port}
signal join_requested(ip: String, port: int)
signal join_code_requested(code: String)       # Join by Code (internet play)
signal join_online_requested(lobby_id: String, rtc: bool) # a team picked from the Custom Match result list (rtc = a WebRTC team, e.g. hosted in the web demo)
signal quick_requested(settings: Dictionary)   # Quick Match: join the best team or create one (settings as host_requested)
signal join_cancelled
signal to_main_menu
enum Page { ONLINE, MATCH, CREATE, JOIN, CODE, CUSTOM, RESULTS }
const INK := Color(0.1, 0.07, 0.05)
const RED := Color(0.75, 0.05, 0.05)
const ART_DIR := "res://assets/ui/menu/"
const LEFT_X := 548.0          # centre of the left page text (the solo lobby banner uses 553)
const ARROW_ROW_H := 81.0      # create-a-team label pitch: the exe's 122 px x 2/3
const VALUE_X := 1013.0        # centre of the value line (right page centre)
# Texts and hints are the exe's (text ids in MENU_REFERENCE.md); the Join by IP / Port rows and their hints are ours (INFERRED).
const T_TITLE := "Multiplayer"
var page := Page.ONLINE
var left := Control.new()
var values := Control.new()
var art: Array = []
var popup: MenuPopup = null
const WEB_NOTICE := "Join by IP is not available in the browser build. Please use Join by Code."   # ours (the browser has no UDP sockets; internet play is WebRTC, M5/33)
const WEB_RTC_NOTICE := "Online play is not available in the browser build yet. Please use the desktop version."   # ours (M5/33: until WebRTC is switched on)
var web_build := OS.has_feature("web")   # a var so a test can force it
var edit_row := -1            # a text row being typed into
var edit_buf := ""
var edit_old := ""
var busy_text := ""            # "Searching for the team..." while a join is pending (B cancels)
var join_addr := ""
var join_port := NetTransport.PORT
var code_text := ""            # Join by Code
var f_hard := -1               # Custom Match filter: -1 any, 0 Normal, 1 Hard
var f_chapter := 0             # 0 any
var results: Array = []        # Custom Match result list (server rows)
var rv: NetRendezvous = null   # list queries (created on first use)
var _search_gen := 0           # a search that was cancelled (B) must not open its result list
var team_port := NetTransport.PORT
var _last := {}                # page -> cursor row: coming back puts the cursor on the row you came from

func _ready() -> void:
	super()
	join_addr = OnlineConfig.last_address()
	join_port = OnlineConfig.last_port()
	team_port = OnlineConfig.last_port()
	static_max = OnlineConfig.last_max()
	left.set_anchors_preset(Control.PRESET_FULL_RECT)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.draw.connect(_draw_left)
	root.add_child(left)
	values.set_anchors_preset(Control.PRESET_FULL_RECT)
	values.mouse_filter = Control.MOUSE_FILTER_IGNORE
	values.draw.connect(_draw_values)
	root.add_child(values)
	list.confirmed.connect(_on_confirm)
	list.moved.connect(func(_i: int) -> void: values.queue_redraw())
	back.connect(_on_back)
	_enter(page)

# the Create a Team value that persists between visits (the exe keeps it in the session record)
static var static_max := 6
# the Online Play choice (session record +4: 1 Co-op, 0 Survival; default Co-op); the cursor starts on Survival Mode when it is set
static var survival := false

# ---- pages
func _rows(p: Page) -> Array:
	match p:
		Page.ONLINE:   # exe page 2; the Xbox LIVE Party row is not built
			return [
				{"text": "Co-op Mode", "hint": "Join forces online and fight your way through the halls of Castlevania.", "id": "coop"},
				{"text": "Survival Mode", "hint": "Fight online to be the last person standing.", "id": "survival"},   # session +4 = 0 (SURVIVAL.md "Lobby differences")
			]
		Page.MATCH:    # exe page 3 + our Join by IP
			return [
				{"text": "Quick Match", "hint": "Join a Quick Match team.", "id": "quick"},        # server (NET_SERVER.md), teams of this mode only
				{"text": "Custom Match", "hint": "Join a Custom Match team.", "id": "custom"},
				{"text": "Create a Team", "hint": "Create a team.", "id": "create"},
				# {"text": "Join by Code", "hint": "Join a team with its invite code.", "id": "code"},   # ours (internet play) # hidden from the list (V 2026-11-28); page and handlers kept
				# {"text": "Join by IP", "hint": "Join a team by its IP address.", "id": "join"},
				{"text": "Nickname", "hint": "Choose the name other players see.", "id": "nick", "kind": "text"},   # ours: one place for every way in (V 2026-11-17); the name shows on the left page
			]
		Page.CREATE:   # exe page 7: Player Max, [Private Slots, Country: hidden], Difficulty, Chapter, [+ our Port], Create Team
			var rows := [
				{"text": "Player Max", "hint": "Set a maximum number of players for the team.", "id": "max", "kind": "arrow"},
				# {"text": "Private Slots", "hint": "Set the number of private slots.", "id": "private"},   # hidden (V 2026-11-07), maybe task 26
				# {"text": "Country", "hint": "Set which countries you want to play with.", "id": "country"},   # hidden (V 2026-11-07)
				{"text": "Difficulty", "hint": "Select a difficulty.", "id": "diff", "kind": "arrow"},
			]
			if not survival:   # the Chapter row is skipped in Survival (SURVIVAL.md "Lobby differences": the arena is chapter 1's map)
				rows.append({"text": "Chapter", "hint": "Select a chapter to play.", "id": "chapter", "kind": "arrow"})
			rows.insert(1,{"text": "Team Type", "hint": "Public teams are listed for Quick and Custom Match; invite-only teams need the code.", "id": "vis", "kind": "arrow"})
			rows.append_array([
				{"text": "Port", "hint": "Set the UDP port of the team.", "id": "port", "kind": "text"},
				{"text": "Create Team", "hint": "Make a team with these settings.", "id": "create", "gap": 14.0},
			])
			return rows
		Page.CODE:     # Join by Code (ours)
			return [
				{"text": "Invite Code", "hint": "Enter the 6-character code of the team.", "id": "code", "kind": "text"},
				{"text": "Join", "hint": "Join the team with this code.", "id": "joincode", "gap": 100.0},
			]
		Page.CUSTOM:   # screen 03: Difficulty Any / Normal / Hard, Chapter Any / unlocked, Begin Search (Country hidden)
			var crows := [{"text": "Difficulty", "hint": "Select a difficulty.", "id": "diff", "kind": "arrow"}]
			if not survival:   # Survival: no Chapter filter (the arena is chapter 1's map)
				crows.append({"text": "Chapter", "hint": "Select a chapter to play.", "id": "chapter", "kind": "arrow"})
			crows.append({"text": "Begin Search", "hint": "Search with the criteria you specified.", "id": "search", "gap": 100.0})   # 16/579
			return crows
		Page.RESULTS:  # the teams the server found (layout ours)
			var rrows: Array = []
			for i in results.size():
				var r: Dictionary = results[i]
				var nm := str(r.get("name", "?")).substr(0, 11)
				rrows.append({"text": "%s %d/%d" % [nm, int(r.get("players", 1)), int(r.get("max", 6))],
					"hint": ("%s, %s." % [GameText.difficulty(bool(r.get("hard", false))), _age_text(int(r.get("age_s", 0)))]) if survival else
						("Chapter %d, %s, %s." % [int(r.get("chapter", 1)), GameText.difficulty(bool(r.get("hard", false))), _age_text(int(r.get("age_s", 0)))]), "id": "r%d" % i})
			return rrows
		_:             # Join by IP (ours)
			return [
				{"text": "Address", "hint": "Enter the host's IP address.", "id": "addr", "kind": "text"},
				{"text": "Port", "hint": "Enter the host's port.", "id": "port", "kind": "text"},
				{"text": "Join", "hint": "Join the team at this address.", "id": "join", "gap": 176.0},   # below the separator line of the page art
			]

func _enter(p: Page) -> void:
	page = p
	if p == Page.ONLINE:
		MenuMusic.select_group(1)   # BGM_003 (Online Play, page 2)
	edit_row = -1
	if p == Page.ONLINE and survival and not _last.has(p):
		_last[p] = 1   # the cursor starts on Survival Mode when session +4 is 0
	_set_art(p)
	var arrow := p == Page.CREATE or p == Page.JOIN or p == Page.CODE or p == Page.CUSTOM
	list.row_h = ARROW_ROW_H if arrow else 47.0
	list.text_dy = -22.0 if arrow else 0.0
	list.visible_rows = 6 if p == Page.CREATE or p == Page.MATCH else 5
	list.position = Vector2(798, 151) if arrow else Vector2(798, 226 if p == Page.MATCH else 273)   # Match Setup: six rows (+ Nickname) between the two ornaments
	list.size = Vector2(420, 520)
	set_buttons([["A", "OK"], ["B", "Back"]], "row_left" if arrow else "row_right")
	set_rows(_rows(p))
	if _last.has(p) and int(_last[p]) < list.rows.size() and list.is_enabled(int(_last[p])):
		list.index = int(_last[p])
		list._place_pen()
		_on_moved(list.index)
	_fix_chapter()
	left.queue_redraw()
	values.queue_redraw()

func _set_art(p: Page) -> void:   # page art per page (MENU_REFERENCE "Page art"): [file, position or -1 = the page origin]
	for a in art:
		a.queue_free()
	art.clear()
	var files: Array
	match p:
		Page.ONLINE:   # small ornaments: matching1 right at (1168, 208), matching2 left at (464, 368) and right at (1168, 726) (1080p x 2/3)
			files = [["matching1", Vector2(779, 139)], ["matching2", Vector2(309, 245)], ["matching2", Vector2(779, 484)]]
		Page.MATCH: files = [["matching_l0", PAGE_L], ["mode1_r0", PAGE_R]]
		Page.CREATE: files = [["matching_l0", PAGE_L], ["create0_r0", PAGE_R]]
		Page.RESULTS: files = [["matching_l0", PAGE_L], ["mode1_r0", PAGE_R]]
		_: files = [["matching_l0", PAGE_L], ["create0_r0", PAGE_R]]   # (custom1_r0 is the exe team list; its ornament would cover our Address row)
	for f in files:
		var path: String = ART_DIR + f[0] + ".png"
		if not ResourceLoader.exists(path):
			continue
		var t := TextureRect.new()
		t.texture = load(path)
		t.position = f[1]
		t.scale = Vector2(PAGE_SCALE, PAGE_SCALE)
		root.add_child(t)
		root.move_child(t, list.get_index())
		art.append(t)

# ---- values
func hard() -> bool:
	return SaveData.sel_hard and SaveData.current().hard_unlocked()

func chapters() -> Array:
	return LevelRegistry.open_numbers(SaveData.current(), hard())

func _fix_chapter() -> void:   # a chapter that is not open on the shown difficulty falls back to the first open one
	SaveData.sel_hard = hard()
	var c := chapters()
	if not c.is_empty() and not (SaveData.sel_chapter in c):
		SaveData.sel_chapter = int(c[0])

func settings() -> Dictionary:
	return {"max": static_max, "hard": hard(), "chapter": 1 if survival else SaveData.sel_chapter, "port": team_port, "survival": survival,
		"online": true, "public": OnlineConfig.public_lobby}   # online = register with the rendezvous server (fails quietly: direct IP still works)

static func _age_text(sec: int) -> String:
	if sec < 90:
		return "%d s ago" % sec
	return "%d min ago" % (sec / 60)

func _filter_value(id: String) -> String:
	if id == "diff":
		return "Any" if f_hard < 0 else GameText.difficulty(f_hard == 1)
	return "Any" if f_chapter == 0 else str(f_chapter)

func _value(id: String) -> String:
	match id:
		"max": return str(static_max)
		"diff": return _filter_value("diff") if page == Page.CUSTOM else GameText.difficulty(hard())
		"chapter": return _filter_value("chapter") if page == Page.CUSTOM else str(SaveData.sel_chapter)
		"vis": return "Public" if OnlineConfig.public_lobby else "Invite Only"
		"code": return code_text
		"port": return str(join_port if page == Page.JOIN else team_port)
		"addr": return join_addr
		"nick": return OnlineConfig.player_name()
	return ""

func change(d: int) -> void:   # left / right on an arrow row (wraps)
	if (page != Page.CREATE and page != Page.CUSTOM) or list.rows.is_empty():
		return
	if page == Page.CUSTOM:
		_change_filter(d)
		return
	match str(list.current().get("id", "")):
		"vis":
			OnlineConfig.public_lobby = not OnlineConfig.public_lobby
		"max":
			static_max = 2 + posmod(static_max - 2 + d, 5)
		"diff":
			if not SaveData.current().hard_unlocked():
				MenuList.sfx(MenuList.SE_NG)
				return
			SaveData.sel_hard = not hard()
			_fix_chapter()
		"chapter":
			var c := chapters()
			if c.size() < 2:
				return
			SaveData.sel_chapter = int(c[posmod(c.find(SaveData.sel_chapter) + d, c.size())])
		_:
			return
	MenuList.sfx(MenuList.SE_MOVE)
	values.queue_redraw()

func _change_filter(d: int) -> void:   # Custom Match: Difficulty Any / Normal / Hard, Chapter Any / the chapters this save has open
	match str(list.current().get("id", "")):
		"diff":
			var opts := [-1, 0, 1] if SaveData.current().hard_unlocked() else [-1, 0]
			f_hard = int(opts[posmod(opts.find(f_hard) + d, opts.size())])
			if f_chapter != 0 and not (f_chapter in LevelRegistry.open_numbers(SaveData.current(), f_hard == 1)):
				f_chapter = 0
		"chapter":
			var c: Array = [0]
			c.append_array(LevelRegistry.open_numbers(SaveData.current(), f_hard == 1))
			f_chapter = int(c[posmod(c.find(f_chapter) + d, c.size())])
		_:
			return
	MenuList.sfx(MenuList.SE_MOVE)
	values.queue_redraw()

# ---- input
func _unhandled_input(e: InputEvent) -> void:
	if popup != null:
		return
	var a := MenuInput.action_of(e)
	if busy_text != "":
		if a == "menu_cancel":
			busy_text = ""
			_search_gen += 1
			list.set_active(true)
			left.queue_redraw()
			join_cancelled.emit()
			get_viewport().set_input_as_handled()
		return
	if a == "menu_left" or a == "menu_right":
		change(-1 if a == "menu_left" else 1)
		get_viewport().set_input_as_handled()

func _input(e: InputEvent) -> void:   # typing into an Address / Port row (before the menu actions see the keys)
	if edit_row < 0 or not (e is InputEventKey) or not e.pressed:
		super(e)   # MenuFrame._input pushes the event into the book page (the list lives there); without it the menu ignores every key / pad button
		return
	var k := e as InputEventKey
	match k.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			edit_commit()
		KEY_ESCAPE:
			edit_cancel()
		KEY_BACKSPACE:
			edit_buf = edit_buf.substr(0, edit_buf.length() - 1)
		KEY_V:
			if k.ctrl_pressed or k.meta_pressed:
				edit_text(DisplayServer.clipboard_get())
			elif k.unicode >= 32:
				edit_text(char(k.unicode))
		_:
			if k.unicode >= 32:
				edit_text(char(k.unicode))
	get_viewport().set_input_as_handled()
	values.queue_redraw()
	_refresh_nick()

func edit_text(s: String) -> void:   # typed or pasted characters (also used by the tests)
	var id := str(list.rows[edit_row].get("id", ""))
	if id == "code":
		for ch in s.strip_edges().to_upper():
			if ch in "ABCDEFGHJKLMNPQRSTUVWXYZ23456789" and edit_buf.length() < 6:
				edit_buf += ch
		values.queue_redraw()
		return
	for ch in (s if id == "nick" else s.strip_edges()):   # a nickname may contain spaces
		if id == "port":
			if ch >= "0" and ch <= "9" and edit_buf.length() < 5:
				edit_buf += ch
		elif id == "nick":
			if ch.unicode_at(0) >= 32 and edit_buf.length() < OnlineConfig.NAME_MAX:
				edit_buf += ch
		elif edit_buf.length() < 64 and (ch.unicode_at(0) > 32 and ch.unicode_at(0) < 127):
			edit_buf += ch
	values.queue_redraw()
	_refresh_nick()

func _edit_start(row: int) -> void:
	edit_row = row
	edit_old = _value(str(list.rows[row].id))
	edit_buf = ""
	list.set_active(false)
	values.queue_redraw()
	_refresh_nick()

# Match Setup's Nickname row is a one-line row; the name (or the text being typed) is drawn on the left page under "Match Setup".
func nick_editing() -> bool:
	return page == Page.MATCH and edit_row >= 0 and edit_row < list.rows.size() and str(list.rows[edit_row].get("id", "")) == "nick"

func nick_text() -> String:
	return edit_buf + "_" if nick_editing() else OnlineConfig.player_name()

func _refresh_nick() -> void:
	if page == Page.MATCH:
		left.queue_redraw()

func edit_commit() -> void:
	if edit_row < 0:
		return
	var id := str(list.rows[edit_row].id)
	var txt := edit_buf
	edit_row = -1
	list.set_active(true)
	if id == "port":
		if txt != "":
			if page == Page.JOIN:
				join_port = clampi(int(txt), 1, 65535)
			else:
				team_port = clampi(int(txt), 1, 65535)
	elif id == "nick":
		OnlineConfig.set_player_name(txt)
	elif id == "code":
		if txt != "":
			code_text = txt
	elif txt != "":
		var pa := parse_address(txt)   # "host:port" pasted in one go
		join_addr = pa[0]
		if int(pa[1]) > 0:
			join_port = int(pa[1])
	values.queue_redraw()
	_refresh_nick()

func edit_cancel() -> void:
	edit_row = -1
	list.set_active(true)
	values.queue_redraw()
	_refresh_nick()

static func parse_address(text: String) -> Array:   # "ip", "ip:port", "[::1]:port" -> [host, port or -1]
	var t := text.strip_edges()
	if t.begins_with("["):
		var close := t.find("]")
		if close > 0:
			var rest := t.substr(close + 1)
			return [t.substr(1, close - 1), int(rest.substr(1)) if rest.begins_with(":") and rest.length() > 1 else -1]
	if t.count(":") == 1:
		var parts := t.split(":")
		return [parts[0], int(parts[1]) if parts[1].is_valid_int() else -1]
	return [t, -1]

func _on_confirm(i: int) -> void:
	var row: Dictionary = list.rows[i]
	_last[page] = i
	match page:
		Page.ONLINE:
			if row.id == "coop" or row.id == "survival":
				survival = row.id == "survival"   # A sets session +4 and opens Match Setup
				_enter(Page.MATCH)
		Page.MATCH:
			if web_build and row.id == "join":   # direct IP is ENet (UDP): not possible in a browser
				show_notice(WEB_NOTICE)
				return
			if web_build and not OnlineConfig.use_webrtc() and row.id in ["quick", "custom", "create", "code"]:   # internet play needs WebRTC in a browser (off until M5/33 phase 6)
				show_notice(WEB_RTC_NOTICE)
				return
			match row.id:
				"quick":
					OnlineConfig.remember()
					quick_requested.emit(settings())
				"custom": _enter(Page.CUSTOM)
				"create": _enter(Page.CREATE)
				"code": _enter(Page.CODE)
				"join": _enter(Page.JOIN)
				"nick": _edit_start(i)
		Page.CREATE:
			if row.get("kind", "") == "text":
				_edit_start(i)
			elif row.id == "create":
				OnlineConfig.remember("", team_port, static_max)
				host_requested.emit(settings())
		Page.JOIN:
			if row.get("kind", "") == "text":
				_edit_start(i)
			elif row.id == "join":
				_try_join()
		Page.CODE:
			if row.get("kind", "") == "text":
				_edit_start(i)
			elif row.id == "joincode":
				if code_text.length() != 6:
					show_notice(NetSession.reason_text("nocode"))
				else:
					join_code_requested.emit(code_text)
		Page.CUSTOM:
			if row.id == "search":
				_begin_search()
		Page.RESULTS:
			var k := int(str(row.id).substr(1))
			if k < results.size():
				join_online_requested.emit(str(results[k].get("id", "")), bool(results[k].get("rtc", false)))

func _begin_search() -> void:   # Custom Match: ask the server for the waiting teams that match the filter
	if rv == null:
		rv = NetRendezvous.new(NetSession.PROTOCOL)
		add_child(rv)
	_search_gen += 1
	var gen := _search_gen
	set_busy("Searching for a team...")
	var r := await rv.list_lobbies(0 if survival else f_chapter, f_hard, 20, "survival" if survival else "coop")
	if gen != _search_gen or not is_inside_tree():
		return
	set_busy("")
	if not rv.ok(r) or not (r.data is Array):
		show_notice(NetSession.reason_text(NetRendezvous.error_reason(r)))
		return
	results = r.data
	if results.is_empty():
		show_notice("No teams were found.")   # ours
		return
	_enter(Page.RESULTS)

func _try_join() -> void:
	if join_addr == "":
		show_notice("Unable to join the team.")   # exe 16/582; no address typed
		return
	OnlineConfig.remember(join_addr, join_port)
	join_requested.emit(join_addr, join_port)

func set_busy(text: String) -> void:   # the join is pending
	busy_text = text
	list.set_active(text == "")
	left.queue_redraw()

func show_notice(text: String) -> void:   # parchment OK popup (the lobby popups of the exe; err_card0 look: MenuPopup)
	set_busy("")
	popup = MenuPopup.ask(root, text, list, true, LobbyPopup.TYPE_BACK)   # every lobby notice of the exe is type 3 (B Back): 16/70, reasons, 16/97, 16/288
	popup.answered.connect(func(_yes: bool) -> void: popup = null)

func _on_back() -> void:
	if popup != null or busy_text != "" or edit_row >= 0:
		return
	_last[page] = list.index
	match page:
		Page.ONLINE: to_main_menu.emit()
		Page.MATCH: _enter(Page.ONLINE)
		Page.RESULTS: _enter(Page.CUSTOM)
		_: _enter(Page.MATCH)

# ---- drawing
func _draw_left() -> void:
	var f: Font = font if font else ThemeDB.fallback_font
	left.draw_string(f, Vector2(LEFT_X - 200, 175), T_TITLE, HORIZONTAL_ALIGNMENT_CENTER, 400, 46, INK)
	left.draw_string(f, Vector2(LEFT_X - 200, 226), "Survival Mode" if survival else "Co-op Mode", HORIZONTAL_ALIGNMENT_CENTER, 400, 34, INK)   # 16/138 / 16/133 from session +4
	var sub := ""
	match page:
		Page.ONLINE: sub = "Select a game mode."
		Page.MATCH: sub = "Match Setup"
		Page.CREATE: sub = "Create a Team"
		Page.CODE: sub = "Join by Code"
		Page.CUSTOM, Page.RESULTS: sub = "Custom Match"
		_: sub = "Join by IP"
	left.draw_string(f, Vector2(LEFT_X - 200, 412), sub, HORIZONTAL_ALIGNMENT_CENTER, 400, 30, INK)
	if page == Page.MATCH and busy_text == "":   # the player's name (ours, V 2026-11-17), red while it is being typed
		left.draw_string(f, Vector2(LEFT_X - 200, 545), "Nickname", HORIZONTAL_ALIGNMENT_CENTER, 400, 24, INK)
		left.draw_string(f, Vector2(LEFT_X - 200, 585), nick_text(), HORIZONTAL_ALIGNMENT_CENTER, 400, 30, RED if nick_editing() else INK)
	if busy_text != "":
		left.draw_string(f, Vector2(LEFT_X - 200, 470), busy_text, HORIZONTAL_ALIGNMENT_CENTER, 400, 26, RED)

func _draw_values() -> void:   # the value line under each label of the arrow / text rows, between two triangle arrows
	if page != Page.CREATE and page != Page.JOIN and page != Page.CODE and page != Page.CUSTOM:
		return
	var f: Font = font if font else ThemeDB.fallback_font
	for k in list.visible_rows:
		var i := list.top + k
		if i >= list.rows.size():
			break
		var row: Dictionary = list.rows[i]
		var kind := str(row.get("kind", ""))
		if kind == "":
			continue
		var y := list.position.y + list.row_y(i) + 58.0
		var txt := _value(str(row.id))
		if edit_row == i:
			txt = edit_buf + "_"
		var col := RED if i == list.index else INK
		if kind == "text" and txt == "" and edit_row != i:
			txt = "-"
		values.draw_string(f, Vector2(VALUE_X - 160, y), txt, HORIZONTAL_ALIGNMENT_CENTER, 320, 30, col)
		if kind == "arrow":
			values.draw_colored_polygon(PackedVector2Array([Vector2(VALUE_X - 70, y - 11), Vector2(VALUE_X - 56, y - 19), Vector2(VALUE_X - 56, y - 3)]), col)
			values.draw_colored_polygon(PackedVector2Array([Vector2(VALUE_X + 70, y - 11), Vector2(VALUE_X + 56, y - 19), Vector2(VALUE_X + 56, y - 3)]), col)
