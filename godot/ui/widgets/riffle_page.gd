# A riffle page (exe base 0x823db4c0, docs/menus/shared-widgets.md section 1 "Riffle page"): a book page that only runs the generic riffle (PageRiffle: 8 leaves of its own
# picture, one starts every period = factor x 0.125 s, SE kind 6 at every period end) and asks for its next page once the owner's "ready" test says so (vt+0x1c) at the next
# period end. Default ready test: page time >= 0.75 s. `done` fires when the riffle asks for its next page; the owner then opens that page and removes this one
# (the next page links to the riffle first, so its exit turns nothing back). Used by the notices (0x29 / 0x2b), the staff roll (0x3e), the compendium (CompendiumRiffle).
# `vines` = the Monster Compendium's draw-prep (only the 8 corner vines in the page target); `se_on` = false for the silent riffles (0x3e end, the SE flag +0x3d8).
class_name RifflePage extends MenuFrame
signal done
var riffle := PageRiffle.new()
var backward := false
var factor := 0.8
var se_on := true
var vines := false
var ready_test := Callable()   # owner's ready test () -> bool; invalid = page time >= 0.75 s
var art := Control.new()

func _ready() -> void:
	super()
	layer = 32
	list.visible = false
	list.set_active(false)
	set_buttons([])
	hint_label.text = ""
	if vines:
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(art)
		GuidFrame.add_vines(art)
	book.auto_step = true
	riffle.factor = factor
	riffle.se_on = se_on
	riffle.direction = 1 if backward else 0
	riffle.se.connect(func(_k: int): MenuList.sfx(MenuList.SE_PAGE))
	riffle.finished.connect(func(_next: int, _back: bool): done.emit())
	book.riffle = riffle
	book.riffle_tex = vp.get_texture()
	if ready_test.is_valid():
		book.ready_fn = ready_test
