# Headless: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/characters/weapon_casts_test.gd
# Tomahawk (row 0x47) and Nunchakus (row 0x4c) cast objects (docs/ATTACK_AND_CANDLES.md 3b): X queues a cast with the row's cooldown, no body swing.
# Tomahawk: starts at cast point + (5 dir, -8), flies 300 px/s, spins, box +-6, vanishes on its first hit. Nunchakus: follows Soma at (-4 dir, +16), life 0.65 s,
# frame boxes, passes through and hits again by the re-hit time.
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

func _frames(a: SomaAttack, n: int) -> void:
	for i in n:
		a._physics_process(1.0 / 60.0)
		for o in WeaponCasts.live(a):
			if is_instance_valid(o):
				o.step(1.0 / 60.0)

func _init() -> void:
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/weaponset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	var world := Node2D.new()
	root.add_child(world)
	var pl := PlayerStub.new()
	pl.position = Vector2(100, 200)
	world.add_child(pl)
	var d := Dummy.new()
	d.position = Vector2(400, 200)
	world.add_child(d)
	var a := SomaAttack.new()
	pl.add_child(a)
	a.setup(pl, "", {"o1c": 8, "o1e": 8, "o24": 3}, 5.0, [d])
	# ---- Tomahawk
	_check("equip Tomahawk", a.set_weapon(ItemDef.of(51 + 0x47)) and a.no_swing and a.weapon_row == 0x47)
	a.mp_cost = 3.0
	a.rehit_time = 0.25
	_check("X accepted, no swing", a.request() and not a.attacking)
	_check("cooldown 1 s refuses a second press", not a.request() and absf(a.cooldown - 1.0) < 0.001)
	var live := WeaponCasts.live(a)
	var t: WeaponTomahawk = live[0]
	_check("start at cast point + (5, -8)", t.position.is_equal_approx(Vector2(105, 172)), str(t.position))
	var r := t.hit_rects()
	_check("box +-6 around the position", r.size() == 1 and r[0].is_equal_approx(Rect2(99, 166, 12, 12)), str(r))
	var x0 := t.position.x
	_frames(a, 30)
	_check("flies 300 px/s straight ahead", absf(t.position.x - x0 - 150.0) < 0.01 and absf(t.position.y - 172.0) < 0.001, str(t.position))
	_check("spins 4 turns/s (0.5 s = 2 turns)", absf(absf(t.angle) - 4.0 * TAU * 0.5) < 0.01, str(t.angle))
	_frames(a, 60)
	_check("hits the enemy with weapon ATK and vanishes", d.got.size() == 1 and absf(d.got[0] - a.power()) < 0.001 and t.state == 1, str(d.got) + " " + str(t.state))
	_frames(a, 2)
	_check("removed", t.dead)
	# WT-F2: the Tomahawk shows wp65 static frame 1
	var tw := WeaponTomahawk.new()
	tw.setup(1)
	root.add_child(tw)
	await process_frame
	var tspr := tw.find_children("*", "Sprite2D", true, false)
	_check("Tomahawk texture = wp65 frame 1 (WT-F2)", tspr.size() == 1 and tspr[0].texture.resource_path.ends_with("frames/001.png"))
	tw.queue_free()
	# facing left
	pl.facing = -1
	a.cooldown = 0.0
	a.request()
	var tl: WeaponTomahawk = WeaponCasts.live(a).back()
	_check("left throw starts at x - 5", tl.dir == -1 and tl.position.is_equal_approx(Vector2(95, 172)), str(tl.position))
	var xl := tl.position.x
	tl.step(0.1)
	_check("flies left", absf(xl - tl.position.x - 30.0) < 0.01)
	# crouch start -3
	pl.facing = 1
	pl.crouching = true
	a.cooldown = 0.0
	a.request()
	var tc: WeaponTomahawk = WeaponCasts.live(a).back()
	_check("crouch throw y -3", is_equal_approx(tc.position.y, 177.0), str(tc.position))
	pl.crouching = false
	# ---- Nunchakus
	for o in WeaponCasts.live(a):
		if is_instance_valid(o):
			o.queue_free()
	a.set_meta("casts", [])
	d.got.clear()
	d.position = Vector2(110, 200)
	_check("equip Nunchakus", a.set_weapon(ItemDef.of(51 + 0x4c)) and a.no_swing and a.weapon_row == 0x4c)
	a.mp_cost = 3.0
	a.rehit_time = 0.25
	a.cooldown = 0.0
	_check("X accepted", a.request() and not a.attacking)
	_check("cooldown 0.5 s", absf(a.cooldown - 0.5) < 0.001, str(a.cooldown))
	var n: WeaponNunchaku = WeaponCasts.live(a)[0]
	_check("follows Soma at (-4 dir, +16)", n.position.is_equal_approx(Vector2(96, 196)), str(n.position))
	pl.position.x += 40.0
	_frames(a, 1)
	_check("keeps following", is_equal_approx(n.position.x, 136.0), str(n.position))
	_check("frame boxes at the first frame", n.hit_rects().is_empty(), str(n.hit_rects()))
	pl.position.x -= 40.0
	d.position = Vector2(96 + 20, 200)
	_frames(a, 20)
	_check("hit by the frame boxes with ATK, re-hit gated", d.got.size() >= 1 and d.got.size() <= 3 and absf(d.got[0] - a.power()) < 0.001, str(d.got))
	_frames(a, 25)
	_check("alive until 0.65 s", not n.dead and n.state == 0 or n.state == 1, str(n.age))
	_frames(a, 2)
	_check("removed after 0.65 s", n.dead)
	var m := WeaponNunchaku.new()
	m.setup(-1, pl)
	_check("left facing mirrors the offset", m.position.is_equal_approx(Vector2(104, 196)), str(m.position))
	world.queue_free()
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
