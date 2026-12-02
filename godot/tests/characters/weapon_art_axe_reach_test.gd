# Headless test: godot --headless --path godot --script res://tests/characters/weapon_art_axe_reach_test.gd
# M6/02 bug report "axe art misses": Soma's row-4 axe spin hop against targets in front at several distances and behind (docs/attacks/art/weapon-art-04-axe-spin.md).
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
	for i in 80:
		await physics_frame
		frame += 1
	for dx in dummies:
		var d: Dummy = dummies[dx]
		print("dx %d: hits %s" % [dx, str(d.got)])
	_check("adjacent target in front (dx 20) is hit", not (dummies[20] as Dummy).got.is_empty())
	_check("target behind (dx -20) is hit once (the spin box reaches both sides, 0.3 - 0.6 s < re-hit 30 f)", (dummies[-20] as Dummy).got.size() == 1)
	_check("1 body length (dx 40 and more, either side) is out of reach: the looped axe boxes are 16 px and 24 px squares within ~25 px of the body", (dummies[40] as Dummy).got.is_empty() and (dummies[-40] as Dummy).got.is_empty() and (dummies[100] as Dummy).got.is_empty())
	quit(1 if fails > 0 else 0)
