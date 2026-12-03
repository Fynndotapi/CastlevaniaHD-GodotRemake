# Riffle pages 0x1b (back) / 0x1c (forward) of the Monster Compendium (`0x823fa5a8`; docs/menus/monster-compendium.md "Riffle"): the generic riffle (PageRiffle, factor 0.8:
# period 0.1 s, SE kind 6 at every period end, stop request at page time >= 0.75 s) with its own draw-prep: only the 8 corner vines are drawn into the page target, so the
# turning leaves show blank vine pages. `done` fires when the riffle asks for its next page; the owner then opens that page and removes this one.
class_name CompendiumRiffle extends MenuFrame
signal done
var riffle := PageRiffle.new()
var backward := false
var art := Control.new()

func _ready() -> void:
	super()
	layer = 32
	list.visible = false
	list.set_active(false)
	set_buttons([])
	hint_label.text = ""
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(art)
	GuidFrame.add_vines(art)
	book.auto_step = true
	riffle.direction = 1 if backward else 0
	riffle.se.connect(func(_k: int): MenuList.sfx(MenuList.SE_PAGE))
	riffle.finished.connect(func(_next: int, _back: bool): done.emit())
	book.riffle = riffle
	book.riffle_tex = vp.get_texture()
