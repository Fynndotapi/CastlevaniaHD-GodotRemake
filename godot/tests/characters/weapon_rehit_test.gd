# Headless test: godot --headless --path godot --script res://tests/characters/weapon_rehit_test.gd
# Weapon swings use the target re-hit list (0x8224e4e8 / 0x8224aea0 / 0x8224ae48, ATTACK_AND_CANDLES.md 1c): time = weaponset rec+0x28 byte 0 / 59.94
# (Axe 45 -> 0.751 s), per target, surviving a swing restart. Candles keep their own rule (once per swing).
# A press during a running swing is refused (V, 2026-10-23), so X spam only starts a new swing after the last one ends.
extends SceneTree
class Dummy extends EnemyBase:   # big fixed hurt box: every weapon box of the swing overlaps it
	var rect := Rect2(200, 300, 300, 200)
	func boxes() -> Array:
		return [rect]
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _dummy() -> Dummy:
	var z := Dummy.new()
	var ej = JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/zombi/enemy.json"))
	z.setup("res://assets/enemies/zombi", ej)
	z.visible = true
	z.max_hp = 99999.0
	z.hp = 99999.0
	root.add_child(z)
	return z

# Spam X every 10 frames for n frames; returns the frames (0-based) on which a hit landed.
func _spam(a: SomaAttack, hits: Array, n: int) -> Array:
	var out := []
	var seen: int = hits[0]
	for f in n:
		if f % 10 == 0:
			a.request()
		await physics_frame
		if hits[0] != seen:
			out.append(f)
			seen = hits[0]
	return out

func _init() -> void:
	create_timer(120.0, true, true).timeout.connect(func() -> void:
		print("FAIL watchdog")
		quit(2))
	var h := StageHit.new()
	h.w = 40; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((480 >> 4) * h.w + tx) * 2 + 1] = 3
	var z := _dummy()
	var p := Player.new()
	p.hit = h
	p.use_script = true
	p.fx = 320.0; p.fy = 480.0; p.on_ground = true
	root.add_child(p)
	var a := SomaAttack.new()
	p.add_child(a)
	a.setup_default(p, null)
	a.enemies = [z]
	p.attack = a
	var hits := [0]
	a.hit_enemy.connect(func(e, d): hits[0] += 1)
	await _frames(3)
	_check("Axe re-hit time = 45 / 59.94 = 0.751 s", absf(a.rehit_time - 0.7507) < 0.001, str(a.rehit_time))
	# 1. axe spam on one enemy: first hit, none for 0.751 s (45 frames); the swing (68 ticks) outlasts the entry, so the next hit is the
	#    first box frame of the next accepted swing, one hit per swing
	var f1: Array = await _spam(a, hits, 150)
	print("axe hit frames ", f1)
	_check("axe hits the enemy at the first box frame", f1.size() >= 2 and f1[0] <= 12, str(f1))
	var gap: int = f1[1] - f1[0] if f1.size() >= 2 else -1
	_check("no hit between: second hit >= 46 frames (0.751 s) after the first", gap >= 46, str(gap))
	_check("second hit on the first box frame of the next swing (same offset into the swing, <= 80 frames)", gap >= 0 and gap <= 80 and f1[1] % 10 == f1[0] % 10, str(gap))
	_check("then one hit per swing: 3rd hit the same gap after the 2nd", f1.size() >= 3 and f1[2] - f1[1] == gap, str(f1))
	# 2. held swing: no restart, one hit
	a.cancel()
	await _frames(60)
	hits[0] = 0
	a.request()
	await _frames(70)
	_check("a single un-restarted swing hits once", hits[0] <= 1, str(hits[0]))
	# 3. another weapon, its own time (rec+0x28 byte 0 = 10 -> 0.167 s)
	z.queue_free()
	a.rehit.clear()
	var z2 := _dummy()
	a.enemies = [z2]
	await _frames(70)
	a.rehit_time = 10.0 / 59.94
	hits[0] = 0
	var f2: Array = await _spam(a, hits, 80)
	print("fast weapon hit frames ", f2)
	var gap2: int = f2[1] - f2[0] if f2.size() >= 2 else -1
	_check("short re-hit time (10 / 59.94): second hit comes after >= 11 frames and well before 46", gap2 >= 11 and gap2 < 30, str(gap2))
	# 4. rec+0x28 byte 0 per weapon row: set_weapon, setup record and the default weapon
	var katana := ItemDef.of(63)
	_check("set_weapon takes rec+0x28 byte 0 / 59.94", a.set_weapon(katana) and absf(a.rehit_time - katana.weapon_hit_float()) < 1e-6 and katana.weapon_hit_float() > 0.0, str(a.rehit_time))
	_check("katana time differs from the Axe's", absf(a.rehit_time - 45.0 / 59.94) > 0.001, str(a.rehit_time))
	a.set_default_weapon()
	_check("default weapon = Axe 0.751 s", absf(a.rehit_time - 45.0 / 59.94) < 1e-6)
	_check("clamp: 0.751 s kept", absf(SomaSouls.rehit_clamp(a.rehit_time) - a.rehit_time) < 1e-6)
	# 5. the entry survives a swing restart and counts down while no swing runs
	a.rehit.clear()
	a.rehit[z2] = 0.5
	a.tick_rehit(0.3)
	_check("countdown by dt", absf(a.rehit[z2] - 0.2) < 1e-6)
	a.tick_rehit(0.3)
	_check("entry cleared at <= 0", not a.rehit.has(z2))
	print("FAILS=", fails)
	quit(fails)
