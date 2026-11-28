# Headless test: godot --headless --path godot --script res://tests/characters/candle_contact_shanoa_test.gd
# CC-SH-1..3 (docs/characters/shanoa.md): glyph / weapon-glyph / DLC reactions to the candle a shot breaks.
extends SceneTree
var fails := 0

class FakeCandle extends Node2D:
	var broken := false
	func hurt_rect() -> Rect2: return Rect2(100, 100, 16, 32)
	func take_hit(_p: float, _by) -> void: broken = true

func _eq(n: String, a, b) -> void:
	if a != b:
		fails += 1
		print("FAIL ", n, ": ", a, " != ", b)

func _init() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var sp := CharacterSpells.new()
	var box := [Rect2(104, 110, 8, 8)]
	# CC-SH-1
	for g in [ShanoaGlyphShot.IGNIS, ShanoaGlyphShot.GRANDO, ShanoaGlyphShot.FULGUR, ShanoaGlyphShot.NITESCO]:
		var s := ShanoaGlyphShot.new()
		s.setup_glyph(g, 1, 5.0, Vector2(100, 120))
		world.add_child(s)
		s.state = 2 if g != ShanoaGlyphShot.NITESCO else 1
		if g == ShanoaGlyphShot.GRANDO and s.sf == null:
			print("SKIP Grando shatter: ram02 sprite data not loadable in this checkout")
			continue
		var c := FakeCandle.new()
		sp.break_candles(s, box, [c])
		var ends: bool = g == ShanoaGlyphShot.IGNIS or g == ShanoaGlyphShot.GRANDO
		_eq("CC-SH-1 glyph %d: candle breaks, shot %s" % [g, "ends" if ends else "unchanged"], [c.broken, s.spent, s.state], [true, ends, 3 if ends else (2 if g != ShanoaGlyphShot.NITESCO else 1)])
	# CC-SH-2
	var pn := ShanoaWeaponShot.new()
	pn.row = ShanoaWeaponShot.PNEUMA
	pn.state = 1
	CharacterSpells.candle_contact(pn, FakeCandle.new())
	_eq("CC-SH-2 Pneuma counts the candle as a hit and stops", [pn.hits, pn.ended], [1, true])
	var la := ShanoaWeaponShot.new()
	la.row = ShanoaWeaponShot.LAPISTE
	la.state = 1
	CharacterSpells.candle_contact(la, FakeCandle.new())
	_eq("CC-SH-2 Lapiste: nothing", [la.hits, la.ended], [0, false])
	# CC-SH-3
	var ac := ShanoaAcerbatus.new()
	ac.state = 1
	ac.vx = 100.0
	CharacterSpells.candle_contact(ac, FakeCandle.new())
	_eq("CC-SH-3 Acerbatus hit stop", [ac.stops, ac.vx], [1, 0.0])
	for cls in [ShanoaGlobus, ShanoaLuminatio]:
		var d = cls.new()
		d.state = 1
		CharacterSpells.candle_contact(d, FakeCandle.new())
		_eq("CC-SH-3 Globus / Luminatio: nothing", d.state, 1)
	print("candle_contact_shanoa_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
