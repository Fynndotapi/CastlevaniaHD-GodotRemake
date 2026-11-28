# Headless test: godot --headless --path godot --script res://tests/ui/menu_popup_flat_test.gd
# MenuPopup under a MenuFrame is drawn flat above the book (child of the frame, not in the page SubViewport), the page gets no input
# while it is open, and it is freed with its owner page.
extends SceneTree
var fails := 0

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	SaveData.set_current(SaveData.new_game())
	var f := MenuFrame.new()
	root.add_child(f)
	f.set_rows([{"text": "One"}, {"text": "Two"}])
	await process_frame
	var p := MenuPopup.ask(f.root, "Hi", f.list)
	await process_frame
	_eq("popup child of frame, not of the page viewport", [p.get_parent() == f, f.vp.is_ancestor_of(p), p.get_index() > f.book.get_index()], [true, false, true])
	_eq("frame reports popup", f.has_popup(), true)
	var ev := InputEventAction.new()
	ev.action = "menu_down"
	ev.pressed = true
	var before := f.list.index
	f._input(ev)
	_eq("page gets no input while popup open", [f.list.index, f.vp.is_input_handled()], [before, false])
	p.list.handle("menu_cancel")
	await process_frame
	_eq("popup freed on answer", [is_instance_valid(p), f.has_popup()], [false, false])
	var p2 := MenuPopup.ask(f.root, "Hi", f.list, true)
	await process_frame
	f.root.queue_free()
	await process_frame
	await process_frame
	_eq("popup freed with owner page", is_instance_valid(p2), false)
	quit(1 if fails else 0)

func _eq(name: String, got, want) -> void:
	if got == want:
		print("PASS ", name)
	else:
		fails += 1
		print("FAIL ", name, " got ", got, " want ", want)
