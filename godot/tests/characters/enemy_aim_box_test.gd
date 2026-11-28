# Headless test: godot --headless --path godot --script res://tests/characters/enemy_aim_box_test.gd
# M2/22 Shared "EnemyAimPoint aim_box()" (AL-T2 follow-up, writer 0x82240cb0): enemies whose first part's box 0 is not hurt_boxes()[0] give the aim point from that part:
# DLL_Region (core piece 0 frame 0, not the first live mass region), DLL_PsBeel (body part 0), Man-eating Plant (head part, asleep too); an unchanged enemy (Spittle Bone-like single part) keeps hurt_boxes()[0].
extends SceneTree
const DT := 1.0 / 60.0
var fails := 0

class Single extends Node2D:
	var hp := 10.0
	func hurt_boxes() -> Array:
		return [Rect2(0, 10, 10, 20)]

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	SePlayer.enabled = false
	var target := Node2D.new()
	root.add_child(target)
	# --- DLL_Region: core frame 0 box (-24, -24, 48 x 48) about the position: aim y = position.y, whatever the first live mass region is
	var hit := StageHit.load_bin("res://assets/stage00_03/stage00_03_hit.bin")
	var r := EnemyDllRegion.new()
	r.position = Vector2(832, 2248)
	r.param = 0x25025
	r.hit = hit
	r.is_solid = hit.point
	r.room_at = func(p: Vector2) -> int: return hit.room_at(int(p.x) >> 4, int(p.y) >> 4)
	root.add_child(r)
	r.setup("res://assets/enemies_dlc/04/dll_region/region", {"stats": StageObjects._dlc_stats("DLL_Region")}, target, false)
	r.players = [target]
	for i in 3:
		r._physics_process(DT)
	var ab: Rect2 = r.aim_box()
	var hb: Array = r.hurt_boxes()
	_check("Region: aim_box = core frame 0 box about the position", ab.size == Vector2(48, 48) and ab.position == r.position + Vector2(-24, -24), str(ab))
	_check("Region: differs from hurt_boxes()[0] (first live mass region)", not hb.is_empty() and (hb[0] as Rect2) != ab, str(hb[0] if not hb.is_empty() else null))
	_check("Region: aim point y = core mid-y", absf(EnemyAimPoint.of(r).y - r.position.y) < 0.01 and EnemyAimPoint.of(r).x == r.position.x)
	# --- DLL_PsBeel: body part 0 box 0 = the first of boxes()
	var hit9 := StageHit.load_bin("res://assets/stage00_09/stage00_09_hit.bin")
	var b := EnemyDllPsBeel.new()
	b.position = Vector2(3356, 810)
	b.param = 0x140c0004
	b.hit = hit9
	b.is_solid = hit9.point
	b.room_at = func(p: Vector2) -> int: return hit9.room_at(int(p.x) >> 4, int(p.y) >> 4)
	root.add_child(b)
	b.setup("res://assets/enemies_dlc/01/dll_psbeel/bel", {"stats": StageObjects._dlc_stats("DLL_PsBeel")}, target, false)
	b.players = [target]
	for i in 3:
		b._physics_process(DT)
	var f0: Dictionary = b.sf.get_meta("frames")[0].boxes[0]
	_check("PsBeel: aim_box = box 0 of FRAME 0 of body part 0 (AIM-5)", b.aim_box() == Rect2(b.position + b.L[0].off + Vector2(f0.x, f0.y) - EnemyDllPsBeel.BODY_PIVOT, Vector2(f0.w, f0.h)), str(b.aim_box()))
	# --- Man-eating Plant: head box 0 even while asleep (hurt_boxes() = side body box then)
	var p := EnemyManEatingPlant.new()
	p.position = Vector2(400, 300)
	p.facing = 1
	p.is_solid = func(q: Vector2) -> bool: return q.y >= 300.0
	root.add_child(p)
	var json = JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/fu_he/enemy.json"))
	json.stats = StageObjects._param_stats("syoku")
	p.setup("res://assets/enemies/fu_he", json, target)
	for i in 5:
		p._physics_process(DT)
	var pb: Array = p.boxes()
	_check("Plant: aim_point = head point + (10 x facing, 0) (AIM-3)", EnemyAimPoint.of(p) == p.head_world() + Vector2(10.0 * p.facing, 0.0) and not p.has_method("aim_box"), str(EnemyAimPoint.of(p)))
	_check("Plant: asleep gives the same rule", not p.awake)
	# --- White Dragon (AIM-7): aim_point = head_world(), also after its HP reaches 0
	var wd := EnemyWhiteDragon.new()
	wd.position = Vector2(500, 200)
	wd.facing = 1
	wd.is_solid = func(q: Vector2) -> bool: return q.x < 480.0
	root.add_child(wd)
	wd.setup("res://assets/enemies/wdrag", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/wdrag/enemy.json")), target)
	for i in 5:
		wd._physics_process(DT)
	_check("White Dragon: aim_point = head_world() (AIM-7)", EnemyAimPoint.of(wd) == wd.head_world(), str(EnemyAimPoint.of(wd)))
	var h0 := wd.head_world()
	for i in 20:
		wd._physics_process(DT)
	_check("White Dragon: follows the oscillating head", EnemyAimPoint.of(wd) == wd.head_world() and wd.head_world() != h0, "%s %s" % [h0, wd.head_world()])
	wd.hp = 0.0
	_check("White Dragon: still the head at HP 0 (no dead freeze)", EnemyAimPoint.of(wd) == wd.head_world())
	# --- unchanged: no aim_box, hurt_boxes()[0] mid-y
	var s := Single.new()
	root.add_child(s)
	s.global_position = Vector2(50, 100)
	_check("single part enemy unchanged: hurt_boxes()[0] mid-y", not s.has_method("aim_box") and EnemyAimPoint.of(s) == Vector2(50, 20))   # world rect (0, 10, 10, 20): mid-y 20
	_aim_cases(target)
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)

class Seeker extends EnemyBase:
	pass

# AIM-1 rule: box 0 of OPD frame 0 (mid-y only), whatever the current frame is.
func _frame0_enemy(frames: Array, shift := Vector2.ZERO) -> EnemyBase:
	var e := Seeker.new()
	e.sf = SpriteFrames.new()
	e.sf.set_meta("frames", frames)
	e.origin_shift = shift
	root.add_child(e)
	e.global_position = Vector2(100, 500)
	return e

func _aim_cases(target: Node2D) -> void:
	# AIM-1: frame 0 box (y -20, h 10) -> mid -15; frame 1 differs and is ignored
	var e := _frame0_enemy([{"boxes": [{"x": 0, "y": -20, "w": 10, "h": 10}]}, {"boxes": [{"x": 0, "y": 0, "w": 10, "h": 40}]}])
	_check("AIM-1: frame 0 box 0 mid-y", EnemyAimPoint.of(e) == Vector2(100, 485), str(EnemyAimPoint.of(e)))
	var e2 := _frame0_enemy([{"boxes": [{"x": 0, "y": -20, "w": 10, "h": 10}]}], Vector2(0, 7))
	_check("AIM-1: origin shift added", EnemyAimPoint.of(e2) == Vector2(100, 492), str(EnemyAimPoint.of(e2)))
	var e3 := _frame0_enemy([{"boxes": []}])
	_check("AIM-1: no box -> the position", EnemyAimPoint.of(e3) == Vector2(100, 500))
	# the four bosses the rule gives: Puppet -4, Dracula form 2 -16, Brauner -30, Death -4 (frame 0 box 0 of their OPD)
	for c in [["boss_puppet", -4.0], ["boss_x1dr01", -16.0], ["brau00", -30.0], ["boss_sgami00", -4.0]]:
		var dir: String = "res://assets/enemies/" + str(c[0])
		var b := _frame0_enemy([])
		b.sf = DraculaFx.frames2() if c[0] == "boss_x1dr01" else OpdLoader.load_object(dir)   # form 2 draws its own pivot-baked frames
		_check("AIM-1: %s frame 0 mid-y = %d" % [c[0], c[1]], EnemyAimPoint.of(b).y == 500.0 + c[1], str(EnemyAimPoint.of(b)))
	# AIM-2: own points
	var fr := EnemyCreature.new()
	fr.global_position = Vector2(10, 100)
	_check("AIM-2: Frank feet + (0, -48)", EnemyAimPoint.of(fr) == Vector2(10, 52))
	var fd := EnemyFireDemon.new()
	fd.global_position = Vector2(10, 100)
	_check("AIM-2: Fire Demon P + (0, -40) (no bob)", EnemyAimPoint.of(fd) == Vector2(10, 60))
	fd.global_position = Vector2(10, 100)
	var td := EnemyThunderDemon.new()
	td.global_position = Vector2(10, 100)
	_check("AIM-2: Thunder Demon P + (0, -40)", EnemyAimPoint.of(td) == Vector2(10, 60))
	var sd := EnemySeaDemon.new()
	sd.global_position = Vector2(10, 100)
	_check("AIM-2: Sea Demon P + (0, -40)", EnemyAimPoint.of(sd) == Vector2(10, 60))
	var asy := EnemyAsyu.new()
	asy.global_position = Vector2(10, 100)
	_check("AIM-2: Astarte P + (0, -32)", EnemyAimPoint.of(asy) == Vector2(10, 68))
	var mu := EnemyMum.new()
	mu.global_position = Vector2(10, 100)
	_check("AIM-2: Mummy P + (0, -21)", EnemyAimPoint.of(mu) == Vector2(10, 79))
	var su := EnemySuccubus.new()
	su.global_position = Vector2(10, 100)
	_check("AIM-2: Sakyu P + (0, -21)", EnemyAimPoint.of(su) == Vector2(10, 79))
	var gm := EnemyGurkhaMaster.new()
	gm.global_position = Vector2(10, 100)
	_check("AIM-2: Gurkha Master = self_point()", EnemyAimPoint.of(gm) == gm.self_point())
	# Menace: knee -> face -> chest -> P; the knee broken gives the face point, all broken P
	var m := EnemyMenace.new()
	m.position = Vector2(2400.0, 400.0)
	m.is_solid = func(p: Vector2) -> bool: return p.y >= 400.0
	root.add_child(m)
	m.setup("res://assets/enemies/last", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/last/enemy.json")), target)
	m.set_physics_process(false)
	m.jp.set_process(false)
	for i in 3:
		m._physics_process(DT)
		m.jp._process(DT)
	m.weak_broken = [false, false, false]
	var knee := EnemyAimPoint.of(m)
	m.weak_broken = [false, false, true]
	var face := EnemyAimPoint.of(m)
	m.weak_broken = [false, true, true]
	var chest := EnemyAimPoint.of(m)
	m.weak_broken = [true, true, true]
	var none := EnemyAimPoint.of(m)
	_check("AIM-2: Menace knee, face, chest and P are four different points", knee != face and face != chest and chest != none, "%s %s %s %s" % [knee, face, chest, none])
	_check("AIM-2: Menace all broken = P", none == m.position, str(none))
	# AIM-4: position-only classes
	var gg := EnemyGergoth.new()
	gg.global_position = Vector2(10, 100)
	_check("AIM-4: Gergoth = P (no skeleton: the position)", EnemyAimPoint.of(gg) == Vector2(10, 100))
	var d1 := DraculaForm1.new()
	d1.global_position = Vector2(10, 100)
	_check("AIM-4: Dracula form 1 = P", EnemyAimPoint.of(d1) == Vector2(10, 100))
