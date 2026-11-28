# Headless test: godot --headless --path godot --script res://tests/enemies/dll_fcdrapet_test.gd   (docs/enemies/DLL_FcDraPet.md)
# DLL_FcDraPet has no part record: nothing drawn, no boxes; its pre-think 0x88c11558 latches +0x44c0 when the player is in its room and raises +0x3e.
extends SceneTree
const DIR := "res://assets/enemies_dlc/02/dll_fccommon/fccommon"
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _step(g: EnemyBase, n: int) -> void:
	for i in n:
		g._physics_process(1.0 / 60.0)

func _init() -> void:
	var st = StageObjects._dlc_stats("DLL_FcDraPet")
	_check("stats row in EnemyParam04", st != null)
	var t := Node2D.new()
	root.add_child(t)
	t.position = Vector2(5000, 5000)
	var room := [0]
	var g := EnemyDllFcDraPet.new()
	g.position = Vector2(1100, 550)
	g.room_at = func(p: Vector2) -> int: return 1 if p.x < 2000.0 else room[0]
	root.add_child(g)
	g.setup(DIR, {"stats": st}, t)
	_check("HP 9999, ATK 0", int(g.max_hp) == 9999 and int(g.atk) == 0, "%s %s" % [g.max_hp, g.atk])
	_step(g, 3)
	_check("far: not watching, signal low", not g.watching and not g.signal_raised)
	_check("no part: hidden, no boxes, no hurt boxes, no gravity", not g.spr.visible and g.boxes().is_empty() and g.hurt_boxes().is_empty() and not g.terrain.gravity_on)
	t.position = Vector2(1000, 550)
	_step(g, 1)
	_check("player in its room: watching + signal raised in the same pre-think", g.watching and g.signal_raised)
	t.position = Vector2(5000, 5000)
	_step(g, 3)
	_check("the latch stays when the player leaves", g.watching and g.signal_raised)
	g.kill()
	_step(g, 2)
	_check("death: removed at once, nothing drawn", g.removed and g.done and not g.spr.visible)
	for k in root.get_children():
		k.queue_free()
	await process_frame
	await process_frame
	_check("no node left behind", root.get_children().size() == 0)
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
