# Headless test: godot --headless --path godot --script res://tests/characters/alucard_fix_1122_test.gd
# Alucard fix list 2026-11-22: WA-G4 host attached-object slots (WeaponArts slots, FistFlurryArt.host_remove), AL-T2 EnemyAimPoint (aim_box, frozen while dead).
extends SceneTree
var fails := 0

class Fake extends Node2D:
	var boxes: Array = []
	var hp := 10.0
	func hurt_boxes() -> Array:
		return boxes

class TwoPart extends Fake:
	func aim_box() -> Rect2:
		return Rect2(0, -80, 20, 40)   # part 0 box 0: mid-y -60 (world rect)

class Stub extends Node2D:
	var removed := false
	func host_remove() -> void:
		removed = true

class Old extends Node2D:
	var stopped := false
	func stop() -> void:
		stopped = true

func _eq(name: String, got, want) -> void:
	var ok: bool = got == want
	print(("PASS " if ok else "FAIL ") + name + ("" if ok else "  got %s want %s" % [str(got), str(want)]))
	if not ok:
		fails += 1

func _init() -> void:
	# --- AL-T2
	var e := TwoPart.new()
	root.add_child(e)
	e.global_position = Vector2(100, 200)
	e.boxes = [Rect2(0, 10, 10, 10)]   # part 1's box listed first by hurt_boxes()
	_eq("AL-T2 (a) aim_box of the first part wins over hurt_boxes()[0]", EnemyAimPoint.of(e), Vector2(100, -60))
	var f := Fake.new()
	root.add_child(f)
	f.global_position = Vector2(50, 100)
	f.boxes = [Rect2(40, 60, 20, 20)]
	_eq("AL-T2 single part: hurt_boxes()[0] mid-y", EnemyAimPoint.of(f), Vector2(50, 70))
	f.hp = 0.0
	f.global_position = Vector2(50, 300)   # the dying sprite falls
	f.boxes = [Rect2(40, 260, 20, 20)]
	_eq("AL-T2 (b) frozen while dead: last value kept", EnemyAimPoint.of(f), Vector2(50, 70))
	# --- WA-G4 slots
	var w := WeaponArts.new()
	var s1 := Stub.new()
	var s3 := Stub.new()
	var s0 := Old.new()
	w.slots = {1: {"obj": s1, "t": 0.0, "time": 0.0}, 3: {"obj": s3, "t": 0.0, "time": 1.0}}
	w.objects = [s1, s3, s0]
	w._tick_slots(0.9)
	_eq("WA-G4 slot 3 timer below the time: kept", [s1.removed, s3.removed], [false, false])
	w._tick_slots(0.11)
	_eq("WA-G4 slot 3 removed when the timer reaches 1.0 s, slot 1 stays", [s1.removed, s3.removed, w.slots.has(3)], [false, true, false])
	w._stop_objects()
	_eq("WA-G4 state end: slot 1 removed by the host, slot 0 object left alone (AL-P2-1)", [s1.removed, s0.stopped, w.slots.is_empty()], [true, false, true])
	_eq("WA-G4 Rapier spec: push 0.0834 s, slot 3, 1.0 s timer", [WeaponArts.ALUCARD_SPEC[23].push, WeaponArts.ALUCARD_SPEC[23].slot_time], [[[0.0834, 0, 3]], 1.0])
	var k := FistFlurryArt.new()
	k.setup_art(1, func(): return Vector2.ZERO, Vector2.ZERO, false)
	root.add_child(k)
	k.host_remove()
	_eq("WA-G4 flurry host_remove: dead at once", k.dead, true)
	await _p2_tests()
	print("alucard_fix_1122_test: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)

func _p2_tests() -> void:
	# --- AL-P2-1 per-class host reaction
	var w := WeaponArts.new()
	var sw := AlucardSwordArt.new()
	sw.setup_art(1, func(): return Vector2.ZERO, Vector2.ZERO)
	var gs := GreatSwordWaveArt.new()
	gs.setup_art(1, func(): return Vector2.ZERO, Vector2.ZERO)
	var ma := MasamuneArt.new()
	ma.setup_art(1, func(): return Vector2.ZERO, Vector2.ZERO)
	var charges: Array = []
	for kd in [ArtCharge.AGNI, ArtCharge.INDRA, ArtCharge.RAHAB, ArtCharge.LAEVATAIN]:
		var c := ArtCharge.new()
		c.setup_art(1, func(): return Vector2.ZERO, Vector2.ZERO, kd, Callable())
		charges.append(c)
	var dm := AlucardDarkMeta.new()
	dm.state = 2
	var objs: Array = [sw, gs, ma] + charges + [dm]
	for i in objs.size():
		w.slots[i + 10] = {"obj": objs[i], "t": 0.0, "time": 0.0}   # arbitrary keys: slot 2 is the aura's own slot (AL-P4-5), the state end leaves it
	w._stop_objects()
	_eq("AL-P2-1 state end: sword double / Great Sword / Masamune freed", [sw.dead, gs.dead, ma.dead], [true, true, true])
	_eq("AL-P2-1 state end: Agni freed, Indra / Rahab / Laevatain ignore it", [charges[0].dead, charges[1].dead, charges[2].dead, charges[3].dead], [true, false, false, false])
	_eq("AL-P2-1 state end: Dainslef aura enters its fade (state 3), alive", [dm.state, dm.dead], [3, false])
	# blocked state: every slot object gone the next frame, the aura without a fade
	var w2 := WeaponArts.new()
	var ind := ArtCharge.new()
	ind.setup_art(1, func(): return Vector2.ZERO, Vector2.ZERO, ArtCharge.INDRA, Callable())
	var dm2 := AlucardDarkMeta.new()
	dm2.state = 2
	w2.slots = {1: {"obj": ind, "t": 0.0, "time": 0.0}, 2: {"obj": dm2, "t": 0.0, "time": 0.0}}
	var s0 := Node2D.new()
	w2.objects = [ind, dm2, s0]
	w2._stop_objects(true)
	_eq("AL-P2-1 blocked state: Indra charge and aura gone at once, no fade; slot 0 untouched", [ind.dead, dm2.dead, dm2.state], [true, true, 2])
	# --- AL-P2-3
	var dk := DllShotFumaDokugan.new()
	dk.mode = 2
	dk.on_player_hit()
	_eq("AL-P2-3 Dokugan mode 2 passes a player body", dk.hit_once, false)
	dk.on_guarded()
	_eq("AL-P2-3 Dokugan mode 2 stops on the guard", dk.hit_once, true)
	var dk4 := DllShotFumaDokugan.new()
	dk4.mode = 4
	dk4.on_player_hit()
	_eq("AL-P2-3 Dokugan mode 4 skull stops on the player", dk4.hit_once, true)
	var dk1 := DllShotFumaDokugan.new()
	dk1.mode = 1
	dk1.on_guarded()
	_eq("AL-P2-3 Dokugan mode 1 only stops on the guard with the owner flag", dk1.hit_once, false)
	dk1.player_owner = true
	dk1.on_guarded()
	_eq("AL-P2-3 Dokugan mode 1, owner flag: stops on the guard", dk1.hit_once, true)
	var ry := DllShotFumaRyukotsu.new()
	ry.form = 3
	ry.flags = 8
	ry.bounces = 1
	ry.on_player_hit()
	_eq("AL-P2-3 Ryukotsu form 3 passes a player body", ry.state, 0)
	var ry0 := DllShotFumaRyukotsu.new()
	ry0.form = 0
	ry0.on_player_hit()
	_eq("AL-P2-3 Ryukotsu form 0 pops on a player body", ry0.state, 1)
	ry.on_guarded()
	_eq("AL-P2-3 Ryukotsu form 3 after a bounce pops on the guard", ry.state, 1)
	var uk := DllShotPsUkobach.new()
	uk.player_owner = true
	uk.on_player_hit()
	_eq("AL-P2-3 Ukobach player-owned copy ignores a player contact", uk.state, 0)
	uk.player_owner = false
	uk.on_player_hit()
	_eq("AL-P2-3 Ukobach enemy-owned flame shrinks on a player contact", uk.state, 1)
	# --- AL-P2-4
	var pl := Player.new()
	_eq("AL-P2-4 knock_field is 0 from spawn", pl.knock_field, 0.0)
	# --- AL-P2-2 Gurkha Master hand on the guard
	const DIR := "res://assets/enemies/troop"
	var target := Node2D.new()
	target.position = Vector2(2000, 300)
	root.add_child(target)
	var g := EnemyGurkhaMaster.new()
	g.position = Vector2(1000, 300)
	g.facing = 1
	g.is_solid = func(q: Vector2) -> bool: return q.y >= 300.0
	g.on_se = func(_id: int, _p: Vector2) -> void: pass
	root.add_child(g)
	g.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), target)
	await physics_frame
	await physics_frame
	g.state = EnemyGurkhaMaster.S_THROW
	g.sub = 1
	g.hand_away = true
	g.hand_pos = g.position + Vector2(60, -40)
	g.hand_v = Vector2(500, 16)
	var hand_box := Rect2()
	for r in g.jp.sk.points8:
		if int(r[6]) == 1 and int(r[5]) == EnemyGurkhaMaster.HAND:
			hand_box = g._pts_box(r)
			break
	var body_box := Rect2()
	for r in g.jp.sk.points8:
		if int(r[6]) == 3:
			body_box = g._pts_box(r)
			break
	g.on_guarded(Rect2(-5000, -5000, 10, 10))
	_eq("AL-P2-2 a guard rect away from the hand does nothing", g.hand_v, Vector2(500, 16))
	g.on_guarded(hand_box)
	_eq("AL-P2-2 the hand flying out into the guard turns back", g.hand_v, Vector2(-500, -16))
	g.hand_v = Vector2(500, 16)
	g.sub = 2
	g.on_guarded(hand_box)
	_eq("AL-P2-2 not in sub 1: no reaction", g.hand_v, Vector2(500, 16))
	g.sub = 1
	g.hand_away = false
	g.on_guarded(body_box)
	_eq("AL-P2-2 the body over the guard does nothing", g.hand_v, Vector2(500, 16))
