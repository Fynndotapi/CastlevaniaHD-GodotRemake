# Headless test: godot --headless --path godot --script res://tests/characters/candle_contact_charlotte_test.gd
# CC-CH-1..4 (docs/characters/charlotte.md "Sonnet fix list (candle contact, 2026-11-23)"): what each spell object does with the candle it breaks.
extends SceneTree
var fails := 0
const DT := 1.0 / 60.0

class FakeCandle extends Node2D:
	var broken := false
	var box := Rect2(100, 100, 16, 32)
	func hurt_rect() -> Rect2: return box
	func take_hit(_p: float, _by) -> void: broken = true

func _eq(n: String, a, b) -> void:
	if a != b:
		fails += 1
		print("FAIL ", n, ": ", a, " != ", b)

var handed: Array = []
func _hand(n: Node2D) -> void:
	handed.append(n)
	root.add_child(n)

func _init() -> void:
	await process_frame
	var world := Node2D.new()
	root.add_child(world)
	var sp := CharacterSpells.new()
	var box := [Rect2(104, 110, 8, 8)]
	# CC-CH-1: Fireball ends, Flame Shot ends
	var fb := CharlotteFireball.new()
	fb.setup_spell(1, 5.0, Vector2(100, 120))
	world.add_child(fb)
	fb.state = 1
	var c := FakeCandle.new()
	sp.break_candles(fb, box, [c])
	_eq("CC-CH-1 Fireball breaks the candle and stops (state 2, box off)", [c.broken, fb.state, fb.hit_rects().is_empty()], [true, 2, true])
	var sm := CharlotteSickleMoon.make(1, 10.0, Vector2(100, 120), 0, func(): return Vector2(100, 120))
	world.add_child(sm)
	sm.state = 2
	sp.break_candles(sm, box, [FakeCandle.new()])
	_eq("CC-CH-1 Sickle Moon contact() -> state 3, harmless", [sm.state, sm.harmful], [3, false])
	var po := CharlottePoisonSpores.new()
	world.add_child(po)
	var pv: Vector2 = po.vel
	CharacterSpells.candle_contact(po, FakeCandle.new())
	_eq("CC-CH-1 Poison Spores: harmless, velocity untouched (no push)", [po.harmful, po.vel == pv], [false, true])
	# CC-CH-2: Energy Flow ends on a candle / enemy / guard contact, removed the update after
	for how in ["candle", "enemy", "guard"]:
		var ef := CharlotteEnergyFlow.make(1, 5.0, Vector2(100, 120), func() -> Array: return [])
		world.add_child(ef)
		match how:
			"candle":
				var cc := FakeCandle.new()
				sp.break_candles(ef, box, [cc])
				_eq("CC-CH-2 the orb breaks the candle", cc.broken, true)
			"enemy":
				ef.on_hit(Node2D.new())
			"guard":
				ef._on_solid()
		_eq("CC-CH-2 orb after %s: box off at once, not yet removed" % how, [ef.hit_rects().is_empty(), ef.dead], [true, false])
		ef.step(DT)
		_eq("CC-CH-2 orb after %s: removed on the next update" % how, ef.dead, true)
	# CC-CH-3: R. Fireball level 9: only the child over the candle ends; the R. Summon Skeleton bone flies on
	handed.clear()
	var dfb := CharlotteDlcShot.make_fireball(1, 10.0, Vector2(300, 300), 8, Callable(self, "_hand"))
	world.add_child(dfb)
	for i in 45:
		await physics_frame
	if handed.is_empty() or dfb.fireballs.size() != 5:
		_eq("CC-CH-3 setup: 5 fireballs and a companion", [handed.size() > 0, dfb.fireballs.size()], [true, 5])
	else:
		var fk: CharlotteDlcShot.Kids = handed[0]
		var target: DllShotFireball = dfb.fireballs[3]
		var r: Rect2 = target.hit_rects()[0]
		var cd := FakeCandle.new()
		cd.box = Rect2(r.get_center() - Vector2(1, 1), Vector2(2, 2))
		CharacterSpells.candle_contact(fk, cd)
		var live := dfb.fireballs.filter(func(f) -> bool: return is_instance_valid(f) and not f.dead and f.harmful).size()
		var ended: bool = not (is_instance_valid(target) and not target.dead and target.harmful)
		_eq("CC-CH-3 R. Fireball: only the child over the candle ends", [ended, live], [true, 4])
	handed.clear()
	var sk := CharlotteDlcShot.make_skeleton(1, 10.0, Vector2(300, 300), 8, Callable(self, "_hand"))
	world.add_child(sk)
	for i in 70:
		sk.step(DT)
	var before: int = sk.hit_rects().size()
	var cs := FakeCandle.new()
	cs.box = (sk.hit_rects()[0] as Rect2)
	CharacterSpells.candle_contact(sk, cs)
	_eq("CC-CH-3 R. Summon Skeleton bone flies on", sk.hit_rects().size(), before)
	# CC-CH-4: no reaction
	var ig := CharlotteIceFang.new()
	world.add_child(ig)
	var s0: int = ig.state
	CharacterSpells.candle_contact(ig, FakeCandle.new())
	_eq("CC-CH-4 Ice Fang: unchanged", [ig.state == s0, ig.dead], [true, false])
	var tb := CharlotteThunderbolt.new()
	world.add_child(tb)
	tb.state = 3
	CharacterSpells.candle_contact(tb, FakeCandle.new())
	_eq("CC-CH-4 Thunderbolt: a candle (no take_player_hit) does not end it", tb.state, 3)
	var gc := CharlotteGhostChaser.new()
	world.add_child(gc)
	var gs: int = gc.state
	CharacterSpells.candle_contact(gc, FakeCandle.new())
	_eq("CC-CH-4 Ghost Chaser: unchanged", gc.state, gs)
	print("candle_contact_charlotte_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
