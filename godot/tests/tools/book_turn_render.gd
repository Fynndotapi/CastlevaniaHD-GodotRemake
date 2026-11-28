# Debug render (not headless): godot --path godot --script res://tests/tools/book_turn_render.gd -- <out_dir>
# Page turn of the book compositor (MN-shared-1..3): the Shop opened fresh (forward turn) captured at t = 0, 0.15, 0.3, 0.45, 0.6, 0.75, 1.0 s;
# then a stacked Grimoire-style change (Shop over Shop) and its backward turn, and the Loading riffle.
extends SceneTree
var frames := 0
var sh: Shop
var sh2: Shop
var lp: LoadingPage
var out := "user://"
const TS := [0.15, 0.15, 0.15, 0.15, 0.15, 0.25]

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	var s := SaveData.new_game()
	s.set_gold(12345)
	sh = Shop.create(s, 1)
	sh.book.auto_step = false
	root.add_child(sh)
	sh.book.set_process(false)
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0] + "/"

func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(out + "book_" + n + ".png")

func _process(_d: float) -> bool:
	frames += 1
	match frames:
		5: _shot("a0_fresh_t0.00")
		6: sh.book.step(0.15)
		9: _shot("a1_t0.15")
		10: sh.book.step(0.15)
		13: _shot("a2_t0.30")
		14: sh.book.step(0.15)
		17: _shot("a3_t0.45")
		18: sh.book.step(0.15)
		21: _shot("a4_t0.60")
		22: sh.book.step(0.15)
		25: _shot("a5_t0.75")
		26: sh.book.step(0.4)
		29: _shot("a6_rest")
		30:
			sh2 = Shop.create(SaveData.new_game(), 1)
			sh2.book.auto_step = false
			root.add_child(sh2)
			sh2.book.set_process(false)
		34: _shot("b0_stacked_t0")
		35: sh2.book.step(0.25)
		38: _shot("b1_stacked_t0.25")
		39: sh2.book.step(0.25)
		42: _shot("b2_stacked_t0.50")
		43: sh2.book.step(0.6)
		46:
			sh.book.auto_step = false
			sh.book.set_process(false)
			sh2.queue_free()
		50: _shot("c0_back_t0")
		51: sh.book.step(0.3)
		54: _shot("c1_back_t0.30")
		55: sh.book.step(0.3)
		58: _shot("c2_back_t0.60")
		59: sh.book.step(0.6)
		62: _shot("c3_back_rest")
		63:
			sh.queue_free()
			lp = LoadingPage.new()
			root.add_child(lp)
			lp.set_process(false)
		67: lp.advance(0.55)
		70: _shot("d0_loading_0.55")
		71: lp.advance(0.1)
		74: _shot("d1_loading_0.65")
		75: lp.advance(0.1)
		78: _shot("d2_loading_0.75")
		80: quit()
	return false
