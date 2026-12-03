# Headless test: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot/godot --script res://tests/ui/network_error_test.gd
# Network error pages 0x2b / 0x2c / 0x10 (docs/menus/network-error.md, MN-network-error-1..3): riffle to the notice after 0.8 s, OK only after 0.3 s, SE 8 then 6, the leave
# page lasts >= 0.56 s and ends, a second request is ignored; the reason table (exe 0x82442670) per key and per HRESULT; the widget table with its static-init x.
extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	await th.setup()
	MenuInput.setup()
	_text_tests()
	await _page_tests()
	th.finish()

func _text_tests() -> void:
	var codes := {0x800705b4: "Timed out.", 0x800704ca: "The team has been disbanded.", 0x800704cd: "You have been disconnected\nfrom Xbox LIVE.", 0x800704d0: "Unable to join the team.",
		0x800704d3: "Timed out.", 0x800704dd: "You cannot select this mode because\nyou are not signed in.", 0x80070555: "You have been disconnected\nfrom Xbox LIVE.",
		0x80070651: "You have been kicked off the team.", 0x800710e0: "Unable to join the team.", 0x80155202: "Unable to join the team.", 0x80155209: "You have been disconnected\nfrom Xbox LIVE.",
		0x80155201: "You cannot choose this mode\nbecause you are not authorized\nfor multiplayer.", 0x12345678: "Network error.", 0: "Network error."}
	for c in codes:
		th.check_eq("code 0x%x" % c, NetSession.code_text(c), codes[c])
	var keys := {"disbanded": "The team has been disbanded.", "kicked": "You have been kicked off the team.", "unreachable": "Unable to join the team.", "timeout": "Timed out.",
		"disconnected": "You have been disconnected\nfrom Xbox LIVE.", "unsigned": "You cannot select this mode because\nyou are not signed in.", "other": "Network error."}
	for k in keys:
		th.check_eq("reason '%s'" % k, NetSession.reason_text(k), keys[k])
	th.check("our own reasons keep their texts (no exe case)", ["full", "started", "closed", "version", "server", "nocode", "relay"].all(func(k): return NetSession.reason_text(k) != "Network error."))
	var t := MenuWidgetTable.load_page(NetworkNotice.TABLE_PAGE)
	th.check_eq("widget table: 4 widgets, x of 2 / 3 from the static init", [t.count(), NetworkNotice.widget_x(t, 0), NetworkNotice.widget_x(t, 1), NetworkNotice.widget_x(t, 2), NetworkNotice.widget_x(t, 3)], [4, 960.0, 528.0, 1232.0, 816.0])
	th.check_eq("widget 3 text is Back", t.text(3), "Back")

func _page_tests() -> void:
	MenuList.record = true
	var host := Node.new()
	root.add_child(host)
	var n := NetworkNotice.request(host, "Timed out.")
	th.check("a notice opens", n != null)
	th.check("a second request while one is up is ignored", NetworkNotice.request(host, "Network error.") == null)
	await process_frame
	th.check_eq("0x2b: a forward riffle page, SE on", [n.page is RifflePage, (n.page as RifflePage).backward, (n.page as RifflePage).se_on], [true, false, true])
	var seen := [0.0]   # the riffle page's own time as last seen (the first frame's delta carries the load time, so wall time proves nothing)
	await th.wait_until(func():
		if n.page is RifflePage:
			seen[0] = (n.page as RifflePage).book.time
		return n.phase == NetworkNotice.Phase.NOTICE, 240, "0x2c notice")
	th.check("the notice appears once the riffle page has run 0.75 s (ready) and a period ended", seen[0] >= 0.7 and seen[0] < 1.0, str(seen[0]))
	th.check_eq("0x2c: a lobby popup type 1 with the reason", [n.popup.lobby_type, n.popup.message], [LobbyPopup.TYPE_A, "Timed out."])
	MenuList.recorded.clear()
	n.popup.press("menu_ok")
	th.check_eq("A before 0.3 s: nothing", [n.phase, MenuList.recorded], [NetworkNotice.Phase.NOTICE, []])
	await th.wait_seconds(0.35)
	var t1 := Time.get_ticks_msec()
	n.popup.press("menu_ok")
	th.check_eq("A after 0.3 s: SE 8 then 6, the leave page", [MenuList.recorded, n.phase], [[8, 6], NetworkNotice.Phase.LEAVE])
	th.check("the leave page is a backward riffle", n.page is RifflePage and (n.page as RifflePage).backward)
	var done := [false]
	n.finished.connect(func(): done[0] = true)
	await th.wait_until(func(): return done[0], 240, "leave page ends")
	th.check("the leave page lasts at least 0.56 s", float(Time.get_ticks_msec() - t1) / 1000.0 >= 0.56)
	n.queue_free()
	await process_frame
	th.check("after it ends a new request is accepted", NetworkNotice.request(host, "x") != null)
	MenuList.record = false
