# Headless test: godot --headless --path godot --script res://tests/characters/candle_contact_souls_test.gd
# CC-SO-1..6 (docs/characters/soma.md "Sonnet fix list (candle contact, 2026-11-23)"), CC-SO-4 via the Energy Flow orb (charlotte test covers the class).
extends SceneTree
var fails := 0

class FakeCandle extends Node2D:
	var broken := false
	var box := Rect2(100, 100, 16, 32)
	func hurt_rect() -> Rect2: return box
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
	# CC-SO-1: Skeleton Gunman bullet ends through its existing on_hit
	var gm := SomaSoulGunman.new()
	gm.setup_soul(1, 1, 5.0)
	world.add_child(gm)
	gm.state = 2
	var c := FakeCandle.new()
	sp.break_candles(gm, box, [c])
	_eq("CC-SO-1 Gunman bullet breaks the candle and ends its flight", [c.broken, gm.state != 2 or gm.dead], [true, true])
	# CC-SO-2: Decapiclops skulls
	var sk := DllShotFumaDokugan.make({"pos": Vector2(100, 120), "mode": 4, "power": 5.0, "player_owner": true})
	world.add_child(sk)
	sk.harmful = true
	var c2 := FakeCandle.new()
	sp.break_candles(sk, box, [c2])
	_eq("CC-SO-2 a mode-4 rain skull stops on a candle (once)", [c2.broken, sk.hit_once, sk.harmful], [true, true, false])
	var fl := DllShotFumaDokugan.make({"pos": Vector2(100, 120), "mode": 1, "vel": Vector2(1, 0), "power": 5.0, "player_owner": true})
	world.add_child(fl)
	fl.harmful = true
	CharacterSpells.candle_contact(fl, FakeCandle.new())
	_eq("CC-SO-2 a mode-1 ball flies on", [fl.hit_once, fl.harmful], [false, true])
	# CC-SO-3: Merman water removed on contact (candle and enemy)
	for how in ["candle", "enemy"]:
		var w := SomaSoulMerman.SoulWater.new()
		world.add_child(w)
		if how == "candle":
			var cw := FakeCandle.new()
			sp.break_candles(w, [Rect2(104, 110, 8, 8)], [cw]) if not w.hit_rects().is_empty() else CharacterSpells.candle_contact(w, cw)
		else:
			w.on_hit(Node2D.new())
		_eq("CC-SO-3 water shot removed after a %s contact" % how, w.dead, true)
	# CC-SO-5: Brauner: the blob that breaks the candle pops, the others stay
	var br := SomaSoulBrauner.new()
	br.setup_painter(5.0)
	world.add_child(br)
	for k in 3:
		br.blobs[k] = {"pos": Vector2(108 + 100 * k, 116), "rot": 0.0, "scale": 1.0, "age": 0.0, "state": 0, "spr": null}
	var c5 := FakeCandle.new()
	br.last = Vector2(0, 0)
	sp.break_candles(br, br.hit_rects(), [c5])
	_eq("CC-SO-5 Brauner: the candle breaks, exactly the blob over it shrinks", [c5.broken, br.blobs[0].state, br.blobs[1].state, br.blobs[2].state], [true, 1, 0, 0])
	# CC-SO-6: a shot with no reaction keeps its state (Gurkha has an on_hit that does nothing)
	var gk := SomaSoulGurkha.new()
	world.add_child(gk)
	var st: int = gk.state if "state" in gk else 0
	CharacterSpells.candle_contact(gk, FakeCandle.new())
	_eq("CC-SO-6 Gurkha Master: unchanged", [gk.dead, (gk.state if "state" in gk else 0) == st], [false, true])
	print("candle_contact_souls_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
