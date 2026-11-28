# Headless test: godot --headless --path godot --script res://tests/characters/candle_contact_soma_weapons_test.gd
# CC-R-1..3 (docs/characters/soma.md "Sonnet fix list (candle contact, weapons, 2026-11-27)"): thrown weapons stop without a spark on a candle (+0x94
# 0x82580eb0), with one on a shield (+0x90) or a wall; firearms the same; the +0x94-blr objects break the candle and are unchanged.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

class PlayerStub extends Node2D:
	var mp := 100.0
	var facing := 1
	var on_ground := true
	var crouching := false
	var soul = null
	func mp_available() -> float:
		return mp
	func spend_mp(c: float) -> void:
		mp -= c
	func target_point() -> Vector2:
		return position + Vector2(0, -20)

class Candle extends Node2D:
	var broken := false
	var rect := Rect2()
	func hurt_rect() -> Rect2: return rect
	func take_hit(_p: float, _by) -> void: broken = true

func _candle(r: Rect2) -> Candle:
	var c := Candle.new()
	c.rect = r
	return c

func _mk(row: int, foes: Array = []) -> Array:
	var world := Node2D.new()
	root.add_child(world)
	var pl := PlayerStub.new()
	pl.position = Vector2(100, 200)
	world.add_child(pl)
	for f in foes:
		world.add_child(f)
	var a := SomaAttack.new()
	pl.add_child(a)
	a.setup(pl, "", {"o1c": 8, "o1e": 8, "o24": 0}, 5.0, foes)
	a.set_weapon(ItemDef.of(51 + row))
	a.stage = StageObjects.new()
	return [world, pl, a]

func _sparks(world: Node) -> int:
	return world.get_children().filter(func(c): return c is HitSpark).size()

func _knight(target: Node2D, at: Vector2) -> EnemyAxeKnight:
	var k := EnemyAxeKnight.new()
	k.position = at
	k.facing = -1
	k.on_ground = func() -> bool: return true
	k.is_solid = func(p: Vector2) -> bool: return p.y >= at.y
	k.spawn_bone = func(_b) -> void: pass
	k.on_se = func(_id: int, _p: Vector2) -> void: pass
	root.add_child(k)
	k.setup("res://assets/enemies/axe_am", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/axe_am/enemy.json")), target)
	k.active = false
	k._ensure_init()
	k._think(1.0 / 60.0)
	return k

func _thrown(row: int) -> Node2D:
	var o: Node2D
	if row == 0x47:
		var t := WeaponTomahawk.new()
		t.setup(1)
		o = t
	else:
		var w := WeaponThrown.new()
		w.setup(row, 1)
		o = w
	return o

# One hit-walk of the object `o` (it is placed by the caller and not stepped).
func _walk(a: SomaAttack, o: Node2D) -> void:
	o.set_meta("snap", {"kind": a.kind, "power": a.power(), "flags": a.flags, "rehit_time": 0.25})
	if o is WeaponThrown:
		a.thrown = [o]
		WeaponThrown.hits(a)
	else:
		a.set_meta("casts", [o])
		WeaponCasts.hits(a)

func _init() -> void:
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/weaponset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	SePlayer.enabled = false
	GameInput.setup()
	await _thrown_cases()
	await _wall()
	await _firearms()
	await _no_reaction()
	print("candle_contact_soma_weapons_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)

# CC-R-1
func _thrown_cases() -> void:
	for row in [0x45, 0x43, 0x47]:
		var nm := "row %x" % row
		var r := _mk(row)
		var world: Node2D = r[0]
		var a: SomaAttack = r[2]
		var o := _thrown(row)
		o.position = Vector2(300, 170)
		world.add_child(o)
		o.set_physics_process(false)
		var c := _candle(Rect2(o.position - Vector2(4, 4), Vector2(8, 8)))
		world.add_child(c)
		a.stage.candles = [c]
		_walk(a, o)
		_check(nm + " candle: broken, object ended, no spark", c.broken and o.state == 1 and _sparks(world) == 0, str([c.broken, o.state, _sparks(world)]))
		o.step(1.0 / 60.0)
		_check(nm + " candle: freed on the next update", o.dead)
		world.queue_free()
		# against a raised Axe Knight shield
		var target := Node2D.new()
		target.position = Vector2(100, 400)
		root.add_child(target)
		var k := _knight(target, Vector2(300, 400))
		var r2 := _mk(row, [])
		var w2: Node2D = r2[0]
		var a2: SomaAttack = r2[2]
		a2.enemies = [k]
		var o2 := _thrown(row)
		o2.position = k.shield_rect().get_center()
		w2.add_child(o2)
		o2.set_physics_process(false)
		_check(nm + " the knight's shield is up and first", k.shield_up() and k.hurt_shapes()[0] == k.shield_rect())
		_walk(a2, o2)
		_check(nm + " shield: ended with one spark", o2.state == 1 and _sparks(w2) == 1, str([o2.state, _sparks(w2)]))
		w2.queue_free()
		k.queue_free()
		target.queue_free()
		await physics_frame

func _wall() -> void:
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for ty in h.h:
		h.data[(ty * h.w + 20) * 2 + 1] = 3
	var r := _mk(0x47)
	var world: Node2D = r[0]
	var o := _thrown(0x47) as WeaponTomahawk
	o.position = Vector2(300, 170)
	o.terrain = h
	world.add_child(o)
	o.set_physics_process(false)
	for i in 20:
		if o.state != 0:
			break
		o.step(1.0 / 60.0)
	_check("Tomahawk into a wall: ended with one spark", o.state == 1 and _sparks(world) == 1, str([o.state, _sparks(world), o.position]))
	world.queue_free()
	await physics_frame

# CC-R-2
func _firearms() -> void:
	var r := _mk(0x42)
	var world: Node2D = r[0]
	var a: SomaAttack = r[2]
	var s := WeaponGunShot.new()
	s.setup(1, Vector2(100, 200), false)
	world.add_child(s)
	s.set_physics_process(false)
	WeaponFirearm.add(a, s)
	var c := _candle(Rect2(s.position - Vector2(4, 4), Vector2(8, 8)))
	world.add_child(c)
	a.stage.candles = [c]
	WeaponFirearm.hits(a)
	_check("gun bullet: candle broken, ended, no spark", c.broken and s.state == 1 and _sparks(world) == 0, str([c.broken, s.state, _sparks(world)]))
	world.queue_free()
	var r2 := _mk(0x44)
	var w2: Node2D = r2[0]
	var a2: SomaAttack = r2[2]
	var rk := WeaponRocket.new()
	rk.setup(1, Vector2(100, 200), false)
	rk.spawner = func(o: Node2D) -> void: WeaponFirearm.add(a2, o)
	w2.add_child(rk)
	rk.set_physics_process(false)
	WeaponFirearm.add(a2, rk)
	var c2 := _candle(Rect2(rk.position - Vector2(4, 4), Vector2(8, 8)))
	w2.add_child(c2)
	a2.stage.candles = [c2]
	WeaponFirearm.hits(a2)
	_check("rocket: candle broken, explosion pending", c2.broken and rk.state == 1, str([c2.broken, rk.state]))
	rk.step(1.0 / 60.0)
	_check("rocket: main burst built", rk.bursts.size() == 1 + WeaponRocketBurst.EXTRA and (rk.bursts[0] as WeaponRocketBurst).delay == 0.0)
	var main: WeaponRocketBurst = rk.bursts[0]
	for b in rk.bursts:
		b.set_physics_process(false)
	main.step(1.0 / 60.0)
	var c3 := _candle(Rect2(main.position - Vector2(4, 4), Vector2(8, 8)))
	w2.add_child(c3)
	a2.stage.candles = [c3]
	a2.set_meta("fshots", [main])
	WeaponFirearm.hits(a2)
	_check("burst: second candle broken, burst stays alive", c3.broken and not main.dead and main.state == 1, str([c3.broken, main.state]))
	w2.queue_free()
	await physics_frame

# CC-R-3: +0x94 blr
func _no_reaction() -> void:
	var box := Rect2(104, 110, 8, 8)
	for pair in [["ClaimhSolaisArt", ClaimhSolaisArt], ["GungnerArt", GungnerArt], ["DeathScytheArt", DeathScytheArt], ["IaiFlashArt", IaiFlashArt],
			["MasamuneArt", MasamuneArt], ["WeaponSlash", WeaponSlash], ["WeaponNunchaku", WeaponNunchaku], ["WeaponNebula", WeaponNebula]]:
		var o: Node2D = pair[1].new()
		_check(pair[0] + " has no contact slot", not (o.has_method("on_candle") or o.has_method("on_hit") or o.has_method("struck")))
		o.position = Vector2(108, 114)
		var before := [o.get("dead"), o.get("state"), o.get("phase"), o.get("vx"), o.position]
		var c := _candle(box)
		c.take_hit(1.0, null)   # the walk breaks it; then the object gets its message-2 slot (CharacterSpells.candle_contact)
		CharacterSpells.candle_contact(o, c)
		_check(pair[0] + " breaks the candle and is unchanged", c.broken and before == [o.get("dead"), o.get("state"), o.get("phase"), o.get("vx"), o.position])
		o.free()
		c.free()
	await physics_frame
