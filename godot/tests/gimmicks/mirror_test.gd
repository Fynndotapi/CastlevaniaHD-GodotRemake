# Headless test: godot --headless --path godot --script res://tests/gimmicks/mirror_test.gd   (docs/roadmap/M1/47, 53, 54)
extends SceneTree
var fails := 0
var press := false

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	GameInput.setup()
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [p])
	var hooks := so.get_children().filter(func(c): return c is GimmickMagnetHook)
	var n := 0
	for h in hooks: n += h.points.size()
	_check("13 magnet anchors in 5 objects", hooks.size() == 5 and n == 13, "%d %d" % [hooks.size(), n])
	var clouds := so.get_children().filter(func(c): return c is GimmickCloud)
	_check("one cloud layer of 50", clouds.size() == 1 and clouds[0].clouds.size() == 50)
	var m: GimmickWarpMirror = so.get_children().filter(func(c): return c is GimmickWarpMirror)[0]
	_check("mirror pair (2880,2116) -> (2712,2116), type 1", m.mirrors == [Vector2(2880, 2116), Vector2(2712, 2116)] and m.type == 1)
	# the warp itself (prompt, scripted walk, reflection, SE, camera) is tested in warp_mirror_test.gd
	print("DONE fails=", fails)
	quit(1 if fails else 0)
