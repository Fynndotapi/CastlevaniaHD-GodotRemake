# Headless test: godot --headless --path godot --script res://tests/characters/weapon_art_axe_reach_test.gd
# M6/02 bug report "axe art misses": Soma's row-4 axe spin hop and its end swing (the slam after 0.6 s) against targets in front at several distances and behind (docs/attacks/art/weapon-art-04-axe-spin.md).
extends SceneTree
const FLOOR := 480
const D := BelmontCommands.DOWN
const R := BelmontCommands.RIGHT
const X := BelmontCommands.X
var fails := 0
var p: Player
var arts: WeaponArts
var atk: SomaAttack
var frame := 0

class Dummy extends Node2D:
	var hp := 100000.0
	var removed := false
	var got: Array = []
	var test: Object
	func hurt_boxes() -> Array:
		return [Rect2(position + Vector2(-12, -64), Vector2(24, 64))]   # skeleton-sized
	func receive_hit(power: float, _flags := 0) -> float:
		got.append([test.frame, power])
		return power

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

func _word(w: int) -> void:
	arts.script_keys = w
	await physics_frame
	frame += 1

func _init() -> void:
	create_timer(60.0, true, true).timeout.connect(func() -> void:
		print("FAIL watchdog")
		quit(2))
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	p = Player.new()
	p.def = load("res://characters/soma/soma.tres")
	p.hit = h
	p.use_script = true
	p.fx = 320.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(320, FLOOR)
	root.add_child(p)
	atk = SomaAttack.new()
	p.add_child(atk)
	atk.setup_default(p, null)
	p.attack = atk
	arts = WeaponArts.new()
	p.add_child(arts)
	arts.setup_weapon_arts(p, SaveData.new(), null)
	var dummies := {}
	for dx in [20, 40, 60, 80, 100, 140, -20, -40, -60, -100]:
		var d := Dummy.new()
		d.test = self
		d.position = Vector2(320 + dx, FLOOR)
		root.add_child(d)
		atk.enemies.append(d)
		dummies[dx] = d
	await physics_frame
	await physics_frame
	atk.set_hands(null, null)
	p.mp = 100.0
	await _word(D)
	await _word(D | R)
	await _word(R)
	await _word(R | X)
	arts.script_keys = 0
	_check("art row 4 started", arts.running >= 0 and arts.art_row == 4)
	var start := frame
	var shown_slam := 0
	var lunge := false
	var last_running := 0
	for i in 110:
		await physics_frame
		frame += 1
		var tt := float(frame - start) / 60.0
		if tt > 0.62 and tt < 1.1 and atk.art_mode == 2 and atk.spr.visible:
			shown_slam += 1
		if tt > 0.62 and tt < 0.7 and p.spr.animation == "a%03d" % p.def.opd_of(0x91) and p.spr.frame >= 4:
			lunge = true   # OPD 54 frame 132+ (the lunge), not frame 0 (stand)
		if arts.running >= 0:
			last_running = frame - start
	for dx in dummies:
		var d: Dummy = dummies[dx]
		print("dx %d: hits %s" % [dx, str(d.got)])
	var front: Array = (dummies[40] as Dummy).got
	var tf := float(front[0][0] - start) / 60.0 if not front.is_empty() else -1.0
	_check("M6/02 slam: a skeleton 40 px in front (as in the RPCS3 clip) is hit once by the end swing (arc box ticks 26-30 / floor slam ticks 30-53, t >= 0.55 s)", front.size() == 1 and tf >= 0.55, "%s t %.3f" % [str(front), tf])
	_check("M6/02 slam: the floor slam box reaches 60 px (dx 60 hit), not 80", not (dummies[60] as Dummy).got.is_empty() and (dummies[80] as Dummy).got.is_empty() and (dummies[100] as Dummy).got.is_empty())
	_check("M6/02 slam: the axe object stays drawn (mode 2) through the slam", shown_slam >= 20, str(shown_slam))
	_check("M6/02 slam: body anim 0x91 goes on from the air swing's tick (lunge at once)", lunge)
	_check("M6/02 slam: the art lasts to the body anim end (~0.6 + 0.68 s)", last_running > 70 and last_running < 85, str(last_running))
	_check("nothing 40 px or more behind is hit", (dummies[-40] as Dummy).got.is_empty() and (dummies[-60] as Dummy).got.is_empty())
	quit(1 if fails > 0 else 0)
