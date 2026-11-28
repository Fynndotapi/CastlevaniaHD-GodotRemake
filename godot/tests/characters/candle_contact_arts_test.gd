# Headless test: godot --headless --path godot --script res://tests/characters/candle_contact_arts_test.gd
# AL-I-1 (docs/characters/alucard.md "Sonnet fix list (INFERRED sweep + art candle contact, 2026-11-27)"): a candle an Alucard weapon art object breaks
# gets the object's message-2 slot through WeaponCasts.hits -> CharacterSpells.candle_contact (Daybreak units / shots, Tulkas fireball); Moon Rod and Agni fly on.
extends SceneTree
const FLOOR := 480
const WB := 51
var fails := 0
var p: Player
var arts: WeaponArts
var atk: AlucardAttack
var floor_hit: StageHit
var world: Node2D
var st: StageObjects

class Candle extends Node2D:
	var broken := false
	var hits := 0
	var rect := Rect2()
	func hurt_rect() -> Rect2: return rect
	func take_hit(_p: float, _by) -> void:
		hits += 1
		broken = true

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

## A candle on the object's first box; one frame breaks it; returns the candle.
func _candle_on(o: Node2D) -> Candle:
	var bs: Array = o.hit_rects()
	var c := Candle.new()
	if not bs.is_empty():
		var r: Rect2 = bs[0]
		c.rect = Rect2(r.get_center() - Vector2(4, 4), Vector2(8, 8))
	world.add_child(c)
	st.candles = [c]
	return c

func _init() -> void:
	create_timer(120.0, true, true).timeout.connect(func() -> void:
		print("FAIL watchdog")
		quit(2))
	SePlayer.enabled = false
	var h := StageHit.new()
	floor_hit = h
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	world = Node2D.new()
	root.add_child(world)
	p = Player.new()
	p.def = load("res://characters/alucard/alucard.tres")
	p.hit = h
	p.use_script = true
	p.fx = 320.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(320, FLOOR)
	world.add_child(p)
	atk = AlucardAttack.new()
	p.add_child(atk)
	atk.setup_alucard(p, null, p.def)
	p.attack = atk
	arts = WeaponArts.new()
	p.add_child(arts)
	arts.setup_weapon_arts(p, SaveData.new(), null)
	st = StageObjects.new()
	await _frames(3)
	atk.set_hands(ItemDef.of(WB + 85), null)
	atk.stage = st
	await _cases()
	print("candle_contact_arts_test: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)

func _cases() -> void:
	# walker unit (class 0): ends (fading)
	var u := DaybreakSoldier.new()
	u.setup_unit(1, Vector2(200, FLOOR - 1), 0, 0, Callable())
	u.terrain = floor_hit
	u.spawner = Callable(arts, "register")
	arts.register(u)
	await _frames(2)
	var c := _candle_on(u)
	await _frames(1)
	_check("walker unit breaks the candle and ends (fading)", c.broken and u.fading, str([c.broken, u.fading]))
	await _frames(1)
	_check("walker: candle broken once", c.hits == 1)
	u.finish()
	# archer arrow: stop (state 2, v 0)
	var ar := DaybreakShot.new()
	ar.setup_shot(DaybreakShot.ARROW, 1, Vector2(300, FLOOR - 60), Callable())
	ar.terrain = floor_hit
	arts.register(ar)
	await _frames(2)
	c = _candle_on(ar)
	await _frames(1)
	_check("arrow breaks the candle: state 2 fade, velocity 0, hit off", c.broken and ar.state == 2 and ar.vel == Vector2.ZERO and not ar.hit_on, str([c.broken, ar.state, ar.vel]))
	var s0 := ar.state
	await _frames(1)
	_check("arrow: the next frame changes nothing", c.hits == 1 and ar.state == s0)
	# wizard spell: stops (state 3)
	var sp := DaybreakShot.new()
	sp.setup_shot(DaybreakShot.SPELL, 1, Vector2(300, FLOOR - 80), Callable())
	sp.terrain = floor_hit
	arts.register(sp)
	await _frames(2)
	c = _candle_on(sp)
	await _frames(1)
	_check("wizard spell breaks the candle and stops (state 3, v 0)", c.broken and sp.state == 3 and sp.vel == Vector2.ZERO, str([c.broken, sp.state]))
	await _frames(1)
	_check("spell: candle broken once", c.hits == 1 and sp.state == 3)
	# witch fire after launch: ends (state 3)
	var fi := DaybreakShot.new()
	fi.setup_shot(DaybreakShot.FIRE, 1, Vector2(300, FLOOR - 80), Callable())
	fi.terrain = floor_hit
	arts.register(fi)
	await _frames(2)
	fi.launch()
	await _frames(1)
	c = _candle_on(fi)
	await _frames(1)
	_check("witch fire after launch breaks the candle and ends (state 3)", c.broken and fi.state == 3 and not fi.hit_on, str([c.broken, fi.state]))
	await _frames(1)
	_check("fire: candle broken once", c.hits == 1 and fi.state == 3)
	# Tulkas fireball: ending
	var tf := TulkasFireballArt.new()
	tf.setup_art(1, Callable(), Vector2(300, FLOOR - 40))
	arts.register(tf)
	await _frames(2)
	c = _candle_on(tf)
	await _frames(1)
	_check("Tulkas fireball breaks the candle and ends (ending)", c.broken and (not is_instance_valid(tf) or tf.ending or tf.dead), str(c.broken))
	await _frames(1)
	_check("Tulkas: candle broken once", c.hits == 1)
	# Moon Rod crescent in state 3: flies on
	var mr := MoonRodArt.new()
	mr.setup_art(1, Callable(), Vector2(200, FLOOR - 100))
	arts.register(mr)
	await _frames(80)
	var m: Dictionary = mr.moons[0]
	_check("Moon Rod: crescent 0 reached state 3", m.state == 3, str(m.state))
	c = _candle_on(mr)
	await _frames(1)
	_check("Moon Rod crescent breaks the candle and flies on (state 3)", c.broken and m.state == 3 and not mr.dead, str([c.broken, m.state]))
	await _frames(1)
	_check("Moon Rod: candle broken once", c.hits == 1 and m.state == 3)
	mr.finish()
	# Agni flame ring: flies on
	var ag := AgniFlameArt.new()
	ag.setup_art(1, Callable(), Vector2(300, FLOOR - 40))
	arts.register(ag)
	await _frames(2)
	c = _candle_on(ag)
	var ph := ag.phase
	await _frames(1)
	_check("Agni flame breaks the candle and goes on", c.broken and not ag.dead and ag.phase == ph, str([c.broken, ag.phase]))
	await _frames(1)
	_check("Agni: candle broken once", c.hits == 1)
	st.candles = []
