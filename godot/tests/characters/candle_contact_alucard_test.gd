# Headless test: godot --headless --path godot --script res://tests/characters/candle_contact_alucard_test.gd
# CC-AL-1..3 (docs/characters/alucard.md "Sonnet fix list (candle contact, 2026-11-23)").
extends SceneTree
var fails := 0

class FakeCandle extends Node2D:
	var broken := false
	func hurt_rect() -> Rect2: return Rect2(100, 100, 16, 32)
	func take_hit(_p: float, _by) -> void: broken = true

class Foe extends Node2D:
	var hp := 100.0
	var removed := false
	func hurt_boxes() -> Array: return [Rect2(position + Vector2(-8, -24), Vector2(16, 24))]

func _eq(n: String, a, b) -> void:
	if a != b:
		fails += 1
		print("FAIL ", n, ": ", a, " != ", b)

func _init() -> void:
	var world := Node2D.new()
	root.add_child(world)
	var sp := CharacterSpells.new()
	var box := [Rect2(104, 110, 8, 8)]
	# CC-AL-1: Hellfire bursts the frame it breaks a candle, and on an enemy hit
	var hf := AlucardHellfire.new()
	hf.setup_spell(1, 5.0, Vector2(100, 120))
	world.add_child(hf)
	hf.started = true
	hf.applied = 1.0
	hf.vel = Vector2(200, 0)
	var c := FakeCandle.new()
	sp.break_candles(hf, box, [c])
	_eq("CC-AL-1 Hellfire breaks the candle and bursts (velocity 0, hit box off)", [c.broken, hf.exploded, hf.vel, hf.hit_rects().is_empty()], [true, true, Vector2.ZERO, true])
	var hf2 := AlucardHellfire.new()
	hf2.setup_spell(1, 5.0, Vector2(100, 120))
	world.add_child(hf2)
	hf2.started = true
	hf2.on_hit(Foe.new())
	_eq("CC-AL-1 Hellfire bursts on its first enemy hit too", hf2.exploded, true)
	# CC-AL-2: Spirit drops its target and flies on
	var foe := Foe.new()
	foe.position = Vector2(150, 150)
	world.add_child(foe)
	var spirit := AlucardSpirit.new()
	spirit.setup_spell(0, 1, 5.0, Vector2(100, 170))
	spirit.targets = func() -> Array: return [foe]
	world.add_child(spirit)
	spirit.target = foe
	var v0 := spirit.vel
	var c2 := FakeCandle.new()
	sp.break_candles(spirit, [Rect2(spirit.position - Vector2(4, 4), Vector2(8, 8))].map(func(_r): return Rect2(104, 110, 8, 8)), [c2])
	_eq("CC-AL-2 a locked spirit breaking a candle is unlocked and keeps flying", [c2.broken, spirit.target, spirit.dead, spirit.vel == v0], [true, null, false, true])
	spirit._physics_process(1.0 / 60.0)
	_eq("CC-AL-2 the next update locks again (the nearest enemy)", spirit.target, foe)
	# CC-AL-3: Soul Steal makes no particle from a candle
	var ss := AlucardSoulSteal.new()
	ss.setup_spell(5.0, Vector2(100, 120), Node2D.new())
	world.add_child(ss)
	var c3 := FakeCandle.new()
	CharacterSpells.candle_contact(ss, c3)
	_eq("CC-AL-3 Soul Steal: no soul particle from a candle", ss.particles.size(), 0)
	print("candle_contact_alucard_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
