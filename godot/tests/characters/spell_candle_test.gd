# Headless test: godot --headless --path godot --script res://tests/characters/spell_candle_test.gd
# Every spell / Doves shot box breaks candles (CharacterSpells.break_candles); V 2026-10-31: spells did not.
extends SceneTree
var fails := 0

class FakeCandle extends Node2D:
	var broken := false
	var hits := 0
	func hurt_rect() -> Rect2: return Rect2(100, 100, 16, 32)
	func take_hit(_p: float, _by) -> void:
		hits += 1
		broken = true

class FakeShot extends Node2D:
	var power := 7.0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var sp := CharacterSpells.new()
	var shot := FakeShot.new()
	var near := FakeCandle.new()
	var far := FakeCandle.new()
	far.position = Vector2(500, 0)
	var far_box := [Rect2(0, 0, 10, 10)]
	sp.break_candles(shot, far_box, [far])
	_check("a shot box away from the candle leaves it", far.hits == 0)
	sp.break_candles(shot, [Rect2(104, 110, 8, 8)], [near])
	_check("a shot box on the candle breaks it", near.hits == 1 and near.broken)
	sp.break_candles(shot, [Rect2(104, 110, 8, 8)], [near])
	_check("a broken candle is not hit again", near.hits == 1)
	print("DONE fails=", fails)
	quit(1 if fails else 0)
