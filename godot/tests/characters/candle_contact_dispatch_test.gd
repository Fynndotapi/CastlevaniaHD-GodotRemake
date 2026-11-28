# Headless test: godot --headless --path godot --script res://tests/characters/candle_contact_dispatch_test.gd
# CC-G1 (docs/attacks/shared/subweapon-shot.md 3 "Candle contact, every player shot"): CharacterSpells.candle_contact picks on_candle, then BelmontShot._on_enemy, then on_hit;
# the use-counter hook _on_shot_hit never runs from a candle; a second shot over an already broken candle gets nothing.
extends SceneTree
var fails := 0

class FakeCandle extends Node2D:
	var broken := false
	var hits := 0
	func hurt_rect() -> Rect2: return Rect2(100, 100, 16, 32)
	func take_hit(_p: float, _by) -> void:
		hits += 1
		broken = true

class CandleShot extends Node2D:
	var power := 3.0
	var dead := false
	var got := ""
	func on_candle(_c) -> void: got += "candle;"
	func on_hit(_e) -> void: got += "hit;"

class HitShot extends Node2D:
	var power := 3.0
	var dead := false
	var got := ""
	func on_hit(_e) -> void: got += "hit;"

class PlainShot extends Node2D:
	var power := 3.0
	var dead := false

class Counting extends CharacterSpells:
	var counted := 0
	func _on_shot_hit(_s: Node2D, _e: Node2D) -> void: counted += 1

func _eq(n: String, a, b) -> void:
	if a != b:
		fails += 1
		print("FAIL ", n, ": ", a, " != ", b)

func _init() -> void:
	var sp := Counting.new()
	var box := [Rect2(104, 110, 8, 8)]
	var a := CandleShot.new()
	var c := FakeCandle.new()
	sp.break_candles(a, box, [c])
	_eq("a shot with on_candle gets it instead of on_hit", [c.broken, a.got], [true, "candle;"])
	var b := HitShot.new()
	var c2 := FakeCandle.new()
	sp.break_candles(b, box, [c2])
	_eq("a shot with only on_hit gets on_hit(candle)", [c2.broken, b.got], [true, "hit;"])
	var b2 := HitShot.new()
	sp.break_candles(b2, box, [c2])
	_eq("a second shot over an already broken candle gets nothing", b2.got, "")
	var p := PlainShot.new()
	var c3 := FakeCandle.new()
	sp.break_candles(p, box, [c3])
	_eq("a shot with no reaction still breaks the candle", c3.broken, true)
	var d := CandleShot.new()
	d.dead = true
	var c4 := FakeCandle.new()
	sp.break_candles(d, box, [c4])
	_eq("a dead shot gets no reaction", d.got, "")
	_eq("_on_shot_hit (use counters) is never called from a candle", sp.counted, 0)
	var bs := BelmontShot.new()
	var c5 := FakeCandle.new()
	sp.break_candles(bs, box, [c5])
	_eq("a BelmontShot still gets _on_enemy (base: pierces, stays alive)", [c5.broken, bs.dead], [true, false])
	print("candle_contact_dispatch_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
