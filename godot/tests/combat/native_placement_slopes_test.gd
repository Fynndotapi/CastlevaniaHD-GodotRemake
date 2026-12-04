# Floor slopes in original 0x823c2d80 use both high kind bits, including 1:2 slopes.
extends SceneTree
var th := TestHarness.new(self)
func _init() -> void:
	for tile in [0x41, 0x81, 0xa1, 0xc1, 0xe1]:
		var h := StageHit.new()
		h.w = 12; h.h = 12; h.data.resize(h.w * h.h * 2)
		h.set_grid_type(4, 4, tile)
		var x := 70
		var expected := float(64 + StageHit.slope_row(tile, x))
		var result := BodyProbe.exe_place(h, Vector2(x, 32), 100)
		th.check("placement on slope 0x%x" % tile, result == Vector2(x, expected), "%s expected y %s" % [result, expected])
	th.finish()
