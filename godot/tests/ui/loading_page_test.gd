# Headless test: godot --headless --path godot --script res://tests/ui/loading_page_test.gd
# Loading page fix list MN-loading-1..2 (docs/menus/loading.md): text, no difficulty label, 0.15 s page riffle with SE kind 6, 30 s fallback.
extends SceneTree
var fails := 0

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	SePlayer.played.clear()
	var lp := LoadingPage.new()
	root.add_child(lp)
	await process_frame
	lp.set_process(false)   # the test drives the riffle clock
	lp.elapsed = 0.0
	lp.book.time = 0.0
	lp.riffle.timer = 0.0
	# MN-loading-1: text and frame
	_near("text centre x", LoadingPage.TEXT_AT.x, 544.0)
	_near("text centre y", LoadingPage.TEXT_AT.y, 394.67)
	_eq("font px", LoadingPage.TEXT_PX, 38)
	_eq("no difficulty label", lp.get("diff_label") == null, true)
	_eq("book frame is a MenuFrame", lp is MenuFrame, true)
	_eq("no list, legend or hint", [lp.list.visible, lp.legend.size(), lp.hint_label.text], [false, 0, ""])
	# MN-loading-2 / MN-shared-4: riffle, first leaf at the first period end
	SePlayer.played.clear()
	_eq("t = 0.00: no flip yet", [lp.flip_count, SePlayer.played.count("SE_SYS_PAGE")], [0, 0])
	lp.advance(0.16)
	_eq("t = 0.16: 1 flip, kind 6", [lp.flip_count, SePlayer.played.count("SE_SYS_PAGE")], [1, 1])
	lp.advance(0.15)
	_eq("t = 0.31: 2 flips", [lp.flip_count, SePlayer.played.count("SE_SYS_PAGE")], [2, 2])
	_eq("text hidden while the page's leaf is between t 0.2 and 0.8", lp.text_visible(), false)
	lp.advance(0.15)
	_eq("t = 0.46: 3 flips", [lp.flip_count, SePlayer.played.count("SE_SYS_PAGE")], [3, 3])
	lp.advance(0.05)
	_eq("no flip between periods", lp.flip_count, 3)
	_eq("riffle period 0.15 s", lp.riffle.period(), 0.15)
	lp.advance(1.0)
	_eq("text visible once the first-turn leaf has passed", lp.text_visible(), true)
	# 30 s fallback to page 0x24
	var got := [0]
	lp.fallback.connect(func(): got[0] += 1)
	lp.advance(28.3)
	_eq("not timed out at 29.85 s", [lp.timed_out(), got[0]], [false, 0])
	lp.advance(0.6)
	_eq("timed out after 30 s, once", [lp.timed_out(), got[0]], [true, 1])
	lp.advance(1.0)
	_eq("fallback fires once", got[0], 1)
	print("loading_page_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)

func _near(name: String, got: float, want: float) -> void:
	if absf(got - want) > 0.005:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
