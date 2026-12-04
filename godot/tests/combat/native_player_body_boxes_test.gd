# TU2 DLL vtable +0x290 constants independently read from all 11 character DLLs.
# Covers default standing/low collision boxes, not attack frames or special overrides.
extends SceneTree
var th := TestHarness.new(self)
const REFERENCE := {
	1: [Rect2(-4, -40, 8, 39), Rect2(-4, -16, 8, 15)],
	2: [Rect2(-4, -44, 8, 43), Rect2(-4, -16, 8, 15)],
	3: [Rect2(-4, -43, 8, 42), Rect2(-4, -16, 8, 15)],
	4: [Rect2(-4, -40, 8, 39), Rect2(-4, -16, 8, 15)],
	5: [Rect2(-4, -44, 8, 43), Rect2(-4, -15, 8, 14)],
	6: [Rect2(-4, -43, 8, 42), Rect2(-4, -16, 8, 15)],
	7: [Rect2(-4, -40, 8, 39), Rect2(-4, -16, 8, 15)],
	8: [Rect2(-4, -40, 8, 39), Rect2(-4, -16, 8, 15)],
	9: [Rect2(-4, -32, 8, 31), Rect2(-4, -15, 8, 14)],
	10: [Rect2(-4, -30, 8, 29), Rect2(-4, -16, 8, 15)],
	11: [Rect2(-4, -30, 8, 29), Rect2(-4, -16, 8, 15)],
}
func _init() -> void:
	for id in REFERENCE:
		var p := Player.new()
		p.def = CharacterRegistry.kit(id).player_def()
		p.position = Vector2(100, 200)
		for low in [false, true]:
			p.crouching = low
			var expected: Rect2 = REFERENCE[id][int(low)]
			th.check(p.def.key + " default collision low=" + str(low), p.col_box() == expected, str(p.col_box()))
			th.check(p.def.key + " fallback hurt box low=" + str(low), p.body_rect() == Rect2(p.position + expected.position, expected.size))
		p.spr.free(); p.free()
	th.finish()
