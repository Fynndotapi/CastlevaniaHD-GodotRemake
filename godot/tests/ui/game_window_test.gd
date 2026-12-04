# The game window (docs/menus/window-settings.md "The game window", MN-window-settings-9..11): layout worked example, placement modes, screen
# clamp, 0.2 s open / close scale, part frames of both types; ActionPrompt size / glyph / confirm gate / close on leave; PhraseBubble lines.
extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	await th.setup()
	SaveData.set_current(SaveData.new_game())
	_layout()
	_state_machine()
	_frames()
	await _prompt()
	await _bubble()
	th.finish()

func _layout() -> void:
	var l := GameWindow.layout(Vector2i(100, 36), 0, Vector2(100, 100), Vector2(175, 150))
	th.check_eq("(a) top-left, tail below, R", [l.pos, l.below, l.right], [Vector2i(100, 100), true, true])
	th.check_eq("(a) n, L, R', m0, m2, m1", [l.n, l.l, l.r, l.m0, l.m2, l.m1], [22, 2.75, 1.5, 30, 60, 80])
	var f := GameWindow.frames_for(GameWindow.TYPE_SELECTION, l.below, l.right)
	th.check_eq("(a) R tail frames: part 11 = 40, part 24 = 30", [f[11], f[24]], [40, 30])
	var wh := Vector2i(100, 40)
	var ref := Vector2(500, 500)
	var got := []
	for m in range(1, 9):
		got.append(GameWindow.place(wh, m, Vector2(10, -20), ref))
	th.check_eq("(b) placement modes 1..8", got, [Vector2i(510, 480), Vector2i(410, 480), Vector2i(510, 440), Vector2i(410, 440),
		Vector2i(460, 480), Vector2i(460, 440), Vector2i(510, 460), Vector2i(410, 460)])
	th.check_eq("(b) an unknown mode places as 1", GameWindow.place(wh, 9, Vector2(10, -20), ref), Vector2i(510, 480))
	th.check_eq("(c) right edge clamps to 1912, top to 8", GameWindow.place(wh, 0, Vector2(1900, -30), ref), Vector2i(1812, 8))
	th.check_eq("(c) left and bottom clamps", GameWindow.place(wh, 0, Vector2(-50, 2000), ref), Vector2i(8, 1032))
	var top := GameWindow.layout(wh, 1, Vector2(-60, 48), ref)
	th.check_eq("below the point: tail on top, window left of it flagged R", [top.below, top.right], [false, true])
	var lay := GameWindow.layout(Vector2i(100, 36), 0, Vector2(100, 100), Vector2(175, 150))
	var geo := GameWindow.part_geometry(Vector2i(100, 36), lay)
	th.check_eq("25 parts; frame parts repeat the BG points", [geo.size(), geo[13][0], geo[24][0], geo[12][0]], [25, geo[0][0], geo[11][0], Vector2i(150, 118)])
	th.check_eq("segment scales and stretch", [geo[4][1], geo[5][1], geo[6][1], geo[12][1]], [Vector2(2.75, 1), Vector2(1.5, 1), Vector2(1, 1.25), Vector2(5.25, 1.25)])
	th.check_eq("pivot = tail tip under the window", GameWindow.pivot_of(Vector2i(100, 36), lay), Vector2(160, 152))

func _state_machine() -> void:
	th.check_eq("(d) open 0.05 s -> 0.25, 0.2 s -> 1", [GameWindow.open_scale(0.05, -1.0, false), GameWindow.open_scale(0.2, -1.0, false)], [0.25, 1.0])
	th.check_eq("(d) closing mirrors it", [GameWindow.open_scale(0.2, 0.15, true), GameWindow.open_scale(0.2, 0.2, true)], [0.25, 0.0])
	var w := GameWindow.new()
	root.add_child(w)
	w.open()
	w.step(1.0 / 60.0)
	th.check_eq("open request: opening at time 0", [w.state, w.open_t], [GameWindow.State.OPENING, 0.0])
	w.close()
	for i in 11:
		w.step(1.0 / 60.0)
	th.check_eq("a close request waits while opening", [w.state, w.content.visible], [GameWindow.State.OPENING, false])
	w.step(1.0 / 60.0)
	th.check_eq("0.2 s: fully open", [w.is_fully_open(), w.current_scale(), w.content.visible], [true, 1.0, true])
	w.step(1.0 / 60.0)
	th.check_eq("then it acts: closing, content hidden", [w.state, w.content.visible], [GameWindow.State.CLOSING, false])
	SaveData.current()._w32(SaveData.O_WINDOW_COLORS + 4, 0x010203ff)
	w.open()
	for i in 12:
		w.step(1.0 / 60.0)
	th.check_eq("closed after 0.2 s, the open request pending", w.state, GameWindow.State.CLOSED)
	w.step(1.0 / 60.0)
	th.check_eq("reopens with the colours re-read", [w.state, w.bg], [GameWindow.State.OPENING, Color8(1, 2, 3, 255)])
	w.free()
	SaveData.set_current(SaveData.new_game())

func _frames() -> void:
	th.check_eq("(e) display frames, tail below L", GameWindow.frames_for(0, true, false),
		[10, 11, 12, 13, 14, 14, 15, 16, 17, 17, 14, 18, 20, 0, 1, 2, 3, 4, 4, 5, 6, 7, 7, 4, 8])
	th.check_eq("(e) display frames, tail on top R", GameWindow.frames_for(0, false, true),
		[10, 11, 12, 13, 14, 14, 15, 16, 17, 17, 45, 17, 20, 0, 1, 2, 3, 4, 4, 5, 6, 7, 7, 43, 7])
	th.check_eq("(e) selection frames, tail below L", GameWindow.frames_for(1, true, false),
		[31, 32, 33, 34, 35, 35, 36, 37, 38, 38, 35, 39, 41, 21, 22, 23, 24, 25, 25, 26, 27, 28, 28, 25, 29])
	th.check_eq("(e) selection frames, tail on top L", GameWindow.frames_for(1, false, false),
		[31, 32, 33, 34, 35, 35, 36, 37, 38, 38, 48, 38, 41, 21, 22, 23, 24, 25, 25, 26, 27, 28, 28, 46, 28])
	var d := GameWindow.new(GameWindow.TYPE_DISPLAY)
	var s := GameWindow.new(GameWindow.TYPE_SELECTION)
	var sv := SaveData.current()
	th.check_eq("words: display 3 / 2, selection 1 / 0", [d.bg, d.edge, s.bg, s.edge], [sv.window_color(3), sv.window_color(2), sv.window_color(1), sv.window_color(0)])
	d.free()
	s.free()

func _prompt() -> void:
	var f := MenuWidgetTable.font_of(0)
	var tw := ceili(f.get_string_size("Open chest", HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x)
	var hh := ceili(f.get_height(38))
	th.check_eq("prompt size from the text", ActionPrompt.size_for("Open chest"), Vector2i((tw + 42 + 1) & ~1, (maxi(hh, 36) + 1) & ~1))
	th.check_eq("icon only: 42 x 36", ActionPrompt.size_for(""), Vector2i(42, 36))
	th.check_eq("text white on a dark BG word, black on a light one", [ActionPrompt.text_color(Color8(0, 0x33, 0xff, 0x99)), ActionPrompt.text_color(Color.WHITE)], [Color.WHITE, Color.BLACK])
	var host := Node2D.new()
	root.add_child(host)
	var pl := Node2D.new()
	pl.position = Vector2(400, 400)
	host.add_child(pl)
	var ap := ActionPrompt.new("Open chest")
	ap.visible = false
	host.add_child(ap)
	ap.set_physics_process(false)
	ap.step(1.0 / 60.0)
	th.check_eq("hidden prompt stays closed", ap.window.state, GameWindow.State.CLOSED)
	ap.show_to(pl)
	ap.step(1.0 / 60.0)
	for i in 11:
		ap.step(1.0 / 60.0)
	th.check_eq("no confirm before 0.2 s", ap.can_confirm(), false)
	ap.step(1.0 / 60.0)
	th.check_eq("confirm once fully open", ap.can_confirm(), true)
	th.check_eq("mode 3, offset (20, -48) from 36 px above the hurtbox", [ap.window.mode, ap.window.offset, ap.window.reference],
		[3, Vector2(20, -48), GameWindow.screen_point(ap, Vector2(400, 400 - 40 - 36))])
	th.check_eq("default confirm button RT: frame 6, white", [ap.glyph.texture.resource_path.get_file() if ap.glyph.texture != null else "", ap.glyph.modulate], ["006.png", Color.WHITE])
	for c in [[0, "000.png", 0x68a838ff], [1, "001.png", 0xc81830ff], [2, "002.png", 0x3828f8ff], [3, "003.png", 0xf8c018ff], [4, "007.png", 0xffffffff], [8, "011.png", 0xffffffff]]:
		SaveData.current().block[SaveData.O_BUTTONS + 7] = c[0]
		ap._apply_content()
		th.check_eq("button code %d: frame and tint" % c[0], [ap.glyph.texture.resource_path.get_file() if ap.glyph.texture != null else "", ap.glyph.modulate], [c[1], WindowSettings.word_color(c[2])])
	ap.visible = false
	ap.step(1.0 / 60.0)
	th.check_eq("leaving the range closes the window", [ap.window.state, ap.can_confirm()], [GameWindow.State.CLOSING, false])
	for i in 12:
		ap.step(1.0 / 60.0)
	th.check_eq("closed after 0.2 s", ap.window.state, GameWindow.State.CLOSED)
	SaveData.set_current(SaveData.new_game())
	host.queue_free()
	await process_frame

func _bubble() -> void:
	var host := Node2D.new()
	root.add_child(host)
	var pl := Node2D.new()
	pl.position = Vector2(400, 400)
	host.add_child(pl)
	var a := PhraseBubble.show_for(pl, "Hello")
	a.set_physics_process(false)
	for i in 13:
		a.step(1.0 / 60.0)
	th.check_eq("bubble: display window, mode 4, offset (-20, -48)", [a.window.type, a.window.mode, a.window.offset, a.window.is_fully_open()], [0, 4, Vector2(-20, -48), true])
	var one := PhraseBubble.size_of(a.lines)
	th.check_eq("one line: 6 + width", [a.window.size, one.x], [one, maxi(36, 6 + PhraseBubble.line_width(a.lines[0]))])
	var b := PhraseBubble.show_for(pl, "Good work")
	th.check_eq("one bubble per player, two lines stack", [b == a, a.lines.size(), PhraseBubble.size_of(a.lines).y], [true, 2, one.y * 2])
	a.step(0.05)
	th.check_eq("the size eases over 0.1 s", a.window.size.y > one.y and a.window.size.y < one.y * 2, true)
	a.step(0.05)
	th.check_eq("eased", a.window.size, PhraseBubble.size_of(a.lines))
	PhraseBubble.show_for(pl, "3")
	PhraseBubble.show_for(pl, "4")
	th.check_eq("ring of 3 lines", a.lines.map(func(l): return l.text), ["Good work", "3", "4"])
	a.step(PhraseBubble.LIFE - 0.01)
	th.check_eq("open until the last line expires", [a.lines.size(), a.window.is_fully_open()], [2, true])
	a.step(0.02)
	th.check_eq("last line gone: closing, no fade", [a.lines.size(), a.window.state, a.modulate.a], [0, GameWindow.State.CLOSING, 1.0])
	for i in 13:
		a.step(1.0 / 60.0)
	await process_frame
	th.check_eq("freed once closed", is_instance_valid(a), false)
	var icon := PlaceholderTexture2D.new()
	var with_icon := [{"text": "x", "icon": icon, "t": 0.0}]
	th.check_eq("a line with an icon: width + 48, height at least 48", [PhraseBubble.size_of(with_icon).x, PhraseBubble.line_height(with_icon[0]) >= 48],
		[maxi(36, 6 + PhraseBubble.line_width({"text": "x", "icon": null}) + 48), true])
	var c := PhraseBubble.show_for(pl, "bye")
	pl.free()
	c.step(0.01)
	await process_frame
	th.check_eq("freed when its player is gone", is_instance_valid(c), false)
	host.queue_free()
	await process_frame
