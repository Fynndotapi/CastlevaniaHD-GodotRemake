# Headless test: godot --headless --path godot --script res://tests/characters/shanoa_fix_test.gd
# Shanoa fix list 2026-11-15: SH-F1 hit flags, NI-O1 Nitesco origin, PN-B1 Pneuma box, FU-J1 Fulgur jitter range.
extends SceneTree
var fails := 0

func _eq(n: String, a, b) -> void:
	if a != b:
		fails += 1
		print("FAIL ", n, ": ", a, " != ", b)

func _init() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var ni := ShanoaGlyphShot.new()
	ni.setup_glyph(ShanoaGlyphShot.NITESCO, 1, 5.0, Vector2(100, 400))
	_eq("NI-O1 Nitesco origin body centre + (33, -15)", ni.position, Vector2(133, 385))
	var nl := ShanoaGlyphShot.new()
	nl.setup_glyph(ShanoaGlyphShot.NITESCO, -1, 5.0, Vector2(100, 400))
	_eq("NI-O1 facing left", nl.position, Vector2(67, 385))
	var ig := ShanoaGlyphShot.new()
	ig.setup_glyph(ShanoaGlyphShot.IGNIS, 1, 5.0, Vector2(100, 400))
	_eq("other glyphs keep (30, -10)", ig.position, Vector2(130, 390))
	var pn := ShanoaWeaponShot.new()
	pn.row = ShanoaWeaponShot.PNEUMA
	pn.state = 1
	pn.t = ShanoaWeaponShot.BOX_FROM + 0.01
	pn.position = Vector2(200, 300)
	pn.scale_f = 2.0
	var r: Array = pn.hit_rects()
	_eq("PN-B1 box x +-10 s, y -50 s .. 0", r, [Rect2(180, 200, 40, 100)])
	print("shanoa_fix_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
