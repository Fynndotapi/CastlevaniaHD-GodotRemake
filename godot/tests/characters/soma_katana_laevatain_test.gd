# Headless: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/characters/soma_katana_laevatain_test.gd
# KA-1 / SW-1 (docs/attacks/weapon-type/katana.md, sword.md): Soma's swing start of katana rows 6 / 7 / 10 and Laevatain 0x19 also pushes the wave / flame stream with Soma
# as owner, in the stand, crouch and air swing; one per swing; the Laevatain stream is never angled; rows without the cast (Katana 0xc) push nothing; freed with the owner.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

class PlayerStub extends Node2D:
	var facing := 1
	var on_ground := true
	var crouching := false
	var soul = null
	func mp_available() -> float:
		return 100.0
	func spend_mp(_c: float) -> void:
		pass
	func target_point() -> Vector2:
		return position + Vector2(0, -20)

class Dummy extends Node2D:
	var hp := 100000.0
	var removed := false
	var got: Array = []
	func hurt_boxes() -> Array:
		return [Rect2(position + Vector2(-8, -40), Vector2(16, 40))]
	func receive_hit(power: float, _flags := 0) -> float:
		got.append(power)
		return power

func _init() -> void:
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/weaponset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	GameInput.setup()
	for row in [6, 7, 10]:
		for stance in ["stand", "crouch", "air"]:
			_wave(row, stance)
	_wave_none(12)
	for stance in ["stand", "crouch", "air"]:
		_stream(stance)
	await _owner_removed()
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)

func _mk(row: int, stance: String, foes: Array = []) -> Array:
	var world := Node2D.new()
	root.add_child(world)
	var pl := PlayerStub.new()
	pl.position = Vector2(100, 200)
	pl.crouching = stance == "crouch"
	pl.on_ground = stance != "air"
	world.add_child(pl)
	for f in foes:
		world.add_child(f)
	var a := SomaAttack.new()
	pl.add_child(a)
	a.setup(pl, "", {"o1c": 8, "o1e": 8, "o24": 0}, 5.0, foes)
	a.set_weapon(ItemDef.of(51 + row))
	return [world, pl, a]

func _count(world: Node, cls) -> int:
	var n := 0
	for c in world.get_children():
		if is_instance_valid(c) and not c.is_queued_for_deletion() and is_instance_of(c, cls):
			n += 1
	return n

func _wave(row: int, stance: String) -> void:
	var r := _mk(row, stance)
	var world: Node2D = r[0]
	var a: SomaAttack = r[2]
	var nm := "katana %d %s" % [row, stance]
	_check(nm + " swing accepted", a.request() and a.attacking)
	_check(nm + " wave pushed at the swing start", _count(world, AlucardKatanaWave) == 1)
	var w: AlucardKatanaWave = WeaponCasts.live(a)[0]
	_check(nm + " wave at the cast point + (30, -8)", w.position.is_equal_approx(a._cast_point() + Vector2(30, -8)), str(w.position))
	_check(nm + " palette row by weapon row", w.palette == AlucardKatanaWave.palette_of(row))
	_check(nm + " weapon snapshot of the hand", float(w.get_meta("snap").power) == a.power())
	for i in 10:
		a._physics_process(1.0 / 60.0)
		w.step(1.0 / 60.0)
	_check(nm + " one wave per swing", _count(world, AlucardKatanaWave) == 1 and WeaponCasts.live(a).size() == 1)
	_check(nm + " wave box 60 x 60 after 0.05 s", w.hit_rects().size() == 1 and w.hit_rects()[0].size == Vector2(60, 60))
	for i in 10:
		w.step(1.0 / 60.0)
	_check(nm + " wave freed after 0.25 s", w.dead)

func _wave_none(row: int) -> void:
	var r := _mk(row, "stand")
	r[2].request()
	_check("katana row %d (no wave row): nothing pushed" % row, _count(r[0], AlucardKatanaWave) == 0)

func _stream(stance: String) -> void:
	var foe := Dummy.new()
	foe.position = Vector2(180, 200)
	var r := _mk(0x19, stance, [foe])
	var world: Node2D = r[0]
	var a: SomaAttack = r[2]
	var nm := "Laevatain " + stance
	_check(nm + " swing accepted", a.request() and a.attacking)
	_check(nm + " stream pushed at the swing start", _count(world, AlucardStream) == 1)
	var s: AlucardStream = WeaponCasts.live(a)[0]
	_check(nm + " straight (angle 0), at the cast point + (15, -15)", s.angle == 0.0 and s.position.is_equal_approx(a._cast_point() + Vector2(15, -15)), str(s.position))
	for i in 12:
		a._physics_process(1.0 / 60.0)
		for c in WeaponCasts.live(a):
			if is_instance_valid(c):
				c.step(1.0 / 60.0)
	_check(nm + " children queued, one stream", _count(world, AlucardStreamChild) >= 1 and _count(world, AlucardStream) == 1, str(_count(world, AlucardStreamChild)))

func _owner_removed() -> void:
	var r := _mk(0x19, "stand")
	var world: Node2D = r[0]
	r[2].request()
	for i in 20:
		for c in WeaponCasts.live(r[2]):
			if is_instance_valid(c):
				c.step(1.0 / 60.0)
	r[1].queue_free()
	await process_frame
	for i in 60:
		for c in world.get_children():
			if c is AlucardCastObject:
				c.step(1.0 / 60.0)
	await process_frame
	var left := 0
	for c in world.get_children():
		if c is AlucardCastObject and not c.is_queued_for_deletion():
			left += 1
	_check("Laevatain stream and children free themselves with the owner removed", left == 0, str(left))
