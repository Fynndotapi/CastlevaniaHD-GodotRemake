# Headless test: godot --headless --path godot --script res://tests/gimmicks/lever_draw_test.gd
# switch / lever draw + SE (docs/gimmicks/switch.md, checklist run 1 fix list 1-2): base = still frame 0 for both sets, lever = frame 1 / 7 rotated by
# progress x -pi/2 (reversed when on), layer 3 depth 5000 / 5032.768, SE 0xe6 at the start of each throw.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _lever(so: Node, p0: int, start_on: int) -> LeverSwitch:
	return LeverSwitch.add_to(so, {"x": 100, "y": 100, "params": [p0, 0, start_on, 48, 64]})

func _adv(l: LeverSwitch, secs: float) -> void:   # the physics step clamps dt to 2 / 59.94
	for i in int(round(secs / 0.01)):
		l._physics_process(0.01)

func _init() -> void:
	var so := StageObjects.new()
	root.add_child(so)
	var a := _lever(so, 1, 0)
	var b := _lever(so, 0, 0)
	var tex := func(l: LeverSwitch, spr: Sprite2D) -> String: return spr.texture.resource_path.get_file()
	_check("base = frame 0 for set 1 and set 0", tex.call(a, a.base_spr) == "000.png" and tex.call(b, b.base_spr) == "000.png")
	_check("lever = frame 1 (p0 != 0) / frame 7 (p0 = 0)", tex.call(a, a.lever_spr) == "001.png" and tex.call(b, b.lever_spr) == "007.png")
	_check("layer 3, depth 5000: the enemy-low band; lever drawn after the base", a.z_index == DrawOrder.layer_depth(3, 5000.0) and a.lever_pivot.get_index() > a.base_spr.get_index())
	_check("pivot = the object origin; the sprite keeps the frame offset (-32, -32)", a.lever_pivot.position == Vector2.ZERO and a.lever_spr.position == Vector2(-32, -32))
	_check("off: angle 0", a.angle() == 0.0 and a.lever_pivot.rotation == 0.0)
	var on := _lever(so, 1, 1)
	_check("start on: angle -pi/2 (a quarter turn)", is_equal_approx(on.angle(), -PI / 2.0) and is_equal_approx(on.lever_pivot.rotation, PI / 2.0))
	SePlayer.played.clear()
	a.message()
	a.state = 2
	a._physics_process(0.01)   # state 2 sees the request: SE 0xe6, state 3
	_check("SE 0xe6 at the start of the throw", a.state == 3 and SePlayer.cue(0xe6) in SePlayer.played, SePlayer.cue(0xe6))
	_adv(a, 0.1)    # t = 0.1: progress 0.5
	_check("throw progress 0.5: angle -pi/4 (off -> on)", absf(a.angle() + PI / 4.0) < 0.01 and absf(a.lever_pivot.rotation - PI / 4.0) < 0.01, str(a.angle()))
	_adv(a, 0.11)
	_check("throw ends at 0.2 s: on, angle -pi/2, state 4", a.current and a.state == 4 and is_equal_approx(a.angle(), -PI / 2.0))
	SePlayer.played.clear()
	_adv(a, 0.2)    # rest 0.1 s -> state 2
	a.message()
	a._physics_process(0.01)
	_check("second throw (on -> off) plays the SE again", a.state == 3 and SePlayer.cue(0xe6) in SePlayer.played)
	_adv(a, 0.1)
	_check("progress reversed when it was on: angle -pi/4 at t = 0.1", absf(a.angle() + PI / 4.0) < 0.01, str(a.angle()))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
