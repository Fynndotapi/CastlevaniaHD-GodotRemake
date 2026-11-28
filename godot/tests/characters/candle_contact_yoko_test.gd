# Headless test: godot --headless --path godot --script res://tests/characters/candle_contact_yoko_test.gd
# CC-YO-1 / CC-YO-2 (docs/characters/yoko.md): Blue Splash bounces off the candle it breaks; Holy Flames do nothing; a Holy Lightning bolt flies on.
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
	var box := [Rect2(104, 110, 8, 8)]
	var sp := CharacterSpells.new()
	for row in 3:
		var s := YokoShot.new()
		s.setup_spirit(row, 1, 5.0, Vector2(100, 120), 4, 0)
		world.add_child(s)
		var st0: int = s.state
		var v0: Vector2 = s.vel if "vel" in s else Vector2.ZERO
		var c := FakeCandle.new()
		sp.break_candles(s, box, [c])
		match row:
			0:
				_eq("CC-YO-1 Holy Flames: nothing", [c.broken, s.state == st0, s.dead], [true, true, false])
			1:
				_eq("CC-YO-1 Blue Splash blade: the candle breaks, no crash", c.broken, true)
			2:
				_eq("CC-YO-2 Holy Lightning bolt flies on (state and velocity kept)", [c.broken, s.state == st0, s.vel == v0, s.dead], [true, true, true, false])
	# Blue Splash in state 4 (flying) bounces: same reaction as on an enemy
	var b := YokoShot.new()
	b.setup_spirit(1, 1, 5.0, Vector2(100, 120), 4, 0)
	world.add_child(b)
	b.state = 4
	CharacterSpells.candle_contact(b, FakeCandle.new())
	_eq("CC-YO-1 Blue Splash state 4 -> bounce state", b.state != 4, true)
	print("candle_contact_yoko_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
