# Headless: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/characters/weapon_thrown_test.gd
# Throwing Sickle (0x43) and Chakram (0x45) cast objects (docs/ATTACK_AND_CANDLES.md 3b): one projectile at the cast point + (5 dir, -8 / -3 low), 300 px/s,
# box +-6 / +-3, weapon ATK power, stops on the first contact (enemy or terrain), 1.0 s cooldown, no body swing.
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

class Dummy extends Node2D:
	var hp := 1000.0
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
	for row in [0x43, 0x45]:
		_run(row)
		await _texture(row)
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)

func _run(row: int) -> void:
	var nm := "Sickle" if row == 0x43 else "Chakram"
	var half := 6.0 if row == 0x43 else 3.0
	var world := Node2D.new()
	root.add_child(world)
	var pl := PlayerStub.new()
	pl.position = Vector2(100, 200)
	world.add_child(pl)
	var d := Dummy.new()
	d.position = Vector2(220, 200)
	world.add_child(d)
	var a := SomaAttack.new()
	pl.add_child(a)
	a.setup(pl, "", {"o1c": 8, "o1e": 8, "o24": 3}, 5.0, [d])
	_check(nm + " equip", a.set_weapon(ItemDef.of(51 + row)) and a.no_swing and a.weapon_row == row)
	a.mp_cost = 3.0
	a.rehit_time = 0.25
	var mp0 := pl.mp
	_check(nm + " X accepted, MP spent, no swing", a.request() and not a.attacking and absf(mp0 - pl.mp - 3.0) < 0.001)
	_check(nm + " one projectile", a.thrown.size() == 1)
	var o: WeaponThrown = a.thrown[0]
	_check(nm + " at cast point + (5, -8)", o.position.is_equal_approx(Vector2(105, 172)), str(o.position))
	_check(nm + " box +-%d" % int(half), o.hit_rects().size() == 1 and o.hit_rects()[0].is_equal_approx(Rect2(105 - half, 172 - half, half * 2, half * 2)), str(o.hit_rects()))
	_check(nm + " cooldown 1.0 s refuses a second press", not a.request() and absf(a.cooldown - 1.0) < 0.001)
	o.step(1.0 / 60.0)
	_check(nm + " 300 px/s", absf(o.position.x - 110.0) < 0.001, str(o.position))
	if row == 0x43:
		_check("Sickle spins", absf(o.rot) > 0.0 and o.rot < 0.0)
	else:
		_check("Chakram does not spin", o.rot == 0.0)
	# hit the dummy: damage once, then stopped, removed next update
	for f in 60:
		a._physics_process(1.0 / 60.0)
		for s in a.thrown:
			if is_instance_valid(s):
				s.step(1.0 / 60.0)
		if o.state == 1:
			break
	_check(nm + " hit once with weapon ATK, then stopped", d.got.size() == 1 and absf(d.got[0] - a.power()) < 0.001 and o.state == 1 and o.hit_rects().is_empty(), str(d.got))
	o.step(1.0 / 60.0)
	_check(nm + " removed the update after the stop", o.dead)
	# crouch spawn height, left facing
	pl.crouching = true
	pl.facing = -1
	a.cooldown = 0.0
	a.thrown.clear()
	a.request()
	var o2: WeaponThrown = a.thrown[0]
	_check(nm + " low posture y -3, left: x -5, flies left", o2.position.is_equal_approx(Vector2(95, 177)), str(o2.position))
	o2.step(0.1)
	_check(nm + " left flight", absf(o2.position.x - 65.0) < 0.001, str(o2.position))
	# terrain: solid at the probe stops it with no damage
	var o3 := WeaponThrown.new()
	o3.setup(row, 1)
	o3.position = Vector2(0, 0)
	o3.is_solid = func(p: Vector2) -> bool: return p.x >= 40.0
	world.add_child(o3)
	for f in 20:
		o3.step(1.0 / 60.0)
	_check(nm + " stops at a wall", o3.state == 1 or o3.dead)
	# lifetime 60 s
	var o4 := WeaponThrown.new()
	o4.setup(row, 1)
	world.add_child(o4)
	o4.step(59.9)
	_check(nm + " alive at 59.9 s", not o4.dead and o4.state == 0)
	o4.step(0.2)
	_check(nm + " removed after 60 s", o4.dead)
	world.queue_free()

# WT-F1: the Sickle shows wp65 static frame 2, the Chakram frames 3..5 (exe 0x8258c2e0 / 0x82483918(p_wp65, n): frame index)
func _texture(row: int) -> void:
	var o := WeaponThrown.new()
	o.setup(row, 1)
	root.add_child(o)
	await process_frame
	var path: String = o.spr.texture.resource_path if o.spr != null else ""
	var want := "frames/002.png" if row == 0x43 else "frames/00[345].png"   # the Chakram cycles frames 3..5
	var ok := path.ends_with(want) if row == 0x43 else (path.ends_with("003.png") or path.ends_with("004.png") or path.ends_with("005.png"))
	_check("row %x texture %s" % [row, want], ok, path)
	o.queue_free()
