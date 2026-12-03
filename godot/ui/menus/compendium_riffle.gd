# Riffle pages 0x1b (back) / 0x1c (forward) of the Monster Compendium (`0x823fa5a8`; docs/menus/monster-compendium.md "Riffle"): the generic riffle (RifflePage, factor 0.8:
# period 0.1 s, SE kind 6 at every period end, stop request at page time >= 0.75 s) with its own draw-prep: only the 8 corner vines are drawn into the page target, so
# the turning leaves show blank vine pages. `done` fires when the riffle asks for its next page; the owner then opens that page and removes this one.
class_name CompendiumRiffle extends RifflePage

func _init() -> void:
	vines = true
