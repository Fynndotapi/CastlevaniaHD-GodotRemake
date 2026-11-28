# Headless test: godot --headless --path godot --script res://tests/characters/candle_contact_maria_test.gd
# CC-MA-1 (docs/characters/maria.md): a Hymn note ends (fade, box off) on the candle it breaks; Doves keep going.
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
	var n := MariaHymnNote.new()
	n.setup_note(1, 0, 5.0, Vector2(0, 0), 8, null)
	world.add_child(n)
	var c := FakeCandle.new()
	sp.break_candles(n, box, [c])
	_eq("CC-MA-1 a note breaking a candle fades with the box off", [c.broken, n.fading, n.harmful, n.vel], [true, true, false, Vector2.ZERO])
	var d := MariaDoves.new()
	d.setup_doves(1, 5.0, Vector2(100, 375))
	world.add_child(d)
	var harm: bool = d.harmful
	var v: Vector2 = d.vel
	var c2 := FakeCandle.new()
	sp.break_candles(d, box, [c2])
	_eq("Doves breaking a candle keep going (harmful, velocity unchanged, alive)", [c2.broken, d.harmful == harm, d.vel == v, d.dead], [true, true, true, false])
	print("candle_contact_maria_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
