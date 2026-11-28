# Headless test: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot/godot --script res://tests/ui/menu_repeat_test.gd
# Menu hold repeat (docs/menus/shared-widgets.md "Hold repeat", exe 0x825c3670 / 0x82416fc8 / 0x82417208): press, then 500 ms, then every
# 100 ms with the book open / 20 ms without; stick edge; MenuList gets the repeat as a held (not fresh) move; OS key echo ignored.
extends SceneTree
var fails := 0
var held := {}

func _eq(name: String, got, want) -> void:
	var ok = got == want
	if not ok:
		fails += 1
	print("PASS " if ok else "FAIL ", name, "" if ok else "  got %s want %s" % [str(got), str(want)])

# ms of every repeat while `a` is held for `ms` at 60 frames/s
func _fires(a: String, ms: float, rate: float) -> Array:
	MenuInput.reset_repeat()
	held = {a: true}
	var out := []
	var t := 0.0
	var dt := 1000.0 / 60.0
	while t < ms:
		t += dt
		if a in MenuInput.repeat_step(dt, rate):
			out.append(roundi(t))
	held = {}
	MenuInput.repeat_step(dt, rate)
	return out

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	MenuInput.pressed_of = func(a): return held.get(a, false)
	# book open: 500, then about every 100 ms (frame-quantised, remainder kept)
	_eq("book rate: repeats in 1 s", _fires("menu_down", 1000.0, 100.0), [500, 600, 700, 800, 900, 1000])
	var play := _fires("menu_down", 600.0, 20.0)
	_eq("play rate: first repeat at 500 ms", play[0], 500)
	_eq("play rate: 5 repeats in the 100 ms after it", play.filter(func(x): return x > 500 and x <= 600).size(), 5)
	_eq("no repeat before 500 ms", _fires("menu_up", 480.0, 100.0), [])
	_eq("A never repeats", _fires("menu_ok", 2000.0, 100.0), [])
	# release resets the count: a second hold waits 500 ms again
	MenuInput.reset_repeat()
	held = {"menu_left": true}
	for i in 40:
		MenuInput.repeat_step(1000.0 / 60.0, 100.0)
	held = {}
	MenuInput.repeat_step(1000.0 / 60.0, 100.0)
	held = {"menu_left": true}
	var again := 0
	for i in 29:
		again += MenuInput.repeat_step(1000.0 / 60.0, 100.0).size()
	_eq("re-press waits the delay again", again, 0)
	held = {}
	MenuInput.reset_repeat()
	# rate follows the book
	_eq("no book: 20 ms", MenuInput.rate_ms(), 20.0)
	var frame := MenuFrame.new()
	root.add_child(frame)
	await process_frame
	_eq("book open: 100 ms", MenuInput.rate_ms(), 100.0)
	frame.queue_free()
	await process_frame
	await process_frame
	_eq("book closed: 20 ms again", MenuInput.rate_ms(), 20.0)
	# stick: only the edge past the dead zone is a press
	var m := InputEventJoypadMotion.new()
	m.axis = JOY_AXIS_LEFT_Y
	m.axis_value = 0.8
	_eq("stick down: press", MenuInput.action_of(m), "menu_down")
	m.axis_value = 0.9
	_eq("stick still down: no new press", MenuInput.action_of(m), "")
	m.axis_value = 0.0
	_eq("stick back: nothing", MenuInput.action_of(m), "")
	m.axis_value = -0.8
	_eq("stick up after: press", MenuInput.action_of(m), "menu_up")
	m.axis_value = 0.8
	_eq("stick straight to down: press", MenuInput.action_of(m), "menu_down")
	# OS key echo is not a menu action any more
	var k := InputEventKey.new()
	k.physical_keycode = KEY_DOWN
	k.pressed = true
	k.echo = true
	_eq("key echo ignored", MenuInput.action_of(k), "")
	k.echo = false
	_eq("key press", MenuInput.action_of(k), "menu_down")
	# MenuList: the pushed repeat moves as a held move (no wrap with wrap_fresh_only)
	var list := MenuList.new()
	list.wrap_fresh_only = true
	root.add_child(list)
	list.set_rows([{"text": "a"}, {"text": "b"}, {"text": "c"}])
	await process_frame
	var ev := InputEventAction.new()
	ev.action = "menu_down"
	ev.pressed = true
	_eq("action event maps", MenuInput.action_of(ev), "menu_down")
	for i in 3:
		MenuInput.repeating = true
		root.push_input(ev)
		MenuInput.repeating = false
	_eq("held repeats stop at the last row", list.index, 2)
	root.push_input(ev)
	_eq("a fresh press wraps", list.index, 0)
	list.queue_free()
	await process_frame
	MenuInput.pressed_of = Callable()   # a static lambda bound to this script crashes Godot at quit (exit 139)
	MenuInput.reset_repeat()
	print("menu_repeat_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
