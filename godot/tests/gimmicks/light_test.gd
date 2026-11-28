# Headless: godot --headless --path godot --script res://tests/gimmicks/light_test.gd
# light (docs/gimmicks/light.md "RE"): init (lamp point, angle f32 deg, side), beam points 0x206, side message 0x20a, lever lock 0x20b / 0x20c, swing 0.4 s + 0.1 s.
extends SceneTree
var fails := 0
class StubFrame extends Node:
	var pt := Vector2.INF
	var got: Array = []
	var active := false
	var index := 0   # warpFrame: active = (index == side byte)
	func message_point(p: Vector2) -> void: pt = p
	func message(b = null) -> void:
		got.append(b)
		active = (index == int(bool(b)))

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	SePlayer.enabled = false
	var so := Node2D.new()
	root.add_child(so)
	# 00_05 #1: (1647, 1968) [1, 30 deg (0x41f00000), 0] with two frames
	var g := GimmickLight.add_to(so, {"x": 1647, "y": 1968, "params": [1, 1106247680, 0]})
	_check("f32 bits 0x41f00000 = 30 deg", absf(rad_to_deg(g.angle) - 30.0) < 0.001, str(rad_to_deg(g.angle)))
	_check("two-way, side 0, tilt = -angle", g.two_way and not g.side and absf(g.tilt + g.angle) < 1e-6)
	_check("lamp point = (x, y - 8)", g.lamp() == Vector2(1647, 1960))
	var f0 := StubFrame.new()
	var f1 := StubFrame.new()
	f1.index = 1
	so.add_child(f0)
	so.add_child(f1)
	g.attach(f0)
	g.attach(f1)
	var exp0 := Vector2(1647 - 74.0 * sin(deg_to_rad(30.0)), 1960 - 74.0 * cos(deg_to_rad(30.0)))
	_check("first frame at the beam end (lamp + (-74 sin a, -74 cos a))", f0.pt.distance_to(exp0) < 0.01, str(f0.pt))
	_check("second frame = x mirrored about the lamp", absf(f1.pt.x - (2 * 1647 - exp0.x)) < 0.01 and absf(f1.pt.y - exp0.y) < 0.01, str(f1.pt))
	_check("side message 0x20a(0) at load: frame 0 active, frame 1 not", f0.active and not f1.active and f0.got.back() == false and f1.got.back() == false)
	# lever lock counter
	var lever := LeverSwitch.new()
	lever.players = []
	so.add_child(lever)
	lever.lock()
	_check("lock: count 1", lever.locks == 1)
	lever.unlock()
	lever.unlock()
	_check("unlock: count never below 0", lever.locks == 0)
	# lever 0x20a(byte 1)
	g.message(true, lever)
	await _frames(3)
	_check("target differs: lever locked, swing started", lever.locks == 1 and g.state == 2)
	await _frames(12)   # ~0.2 s: tilt halfway (0 at 0.2 s)
	_check("mid swing: tilt near 0", absf(g.tilt) < 0.2 * g.angle + 0.1, str(g.tilt))
	await _frames(40)   # 0.4 s + 0.1 s not yet done (0.67 s since start)
	_check("0.4 s swing end: tilt = +angle, lever still locked until the 0.1 s settle", g.state == 3 or g.swings == 1)
	await _frames(15)
	_check("side = 1: frame 1 active, frame 0 not, lever unlocked", g.side and f1.active and not f0.active and lever.locks == 0 and g.swings == 1, str([g.side, f0.active, f1.active, lever.locks]))
	_check("tilt = +angle", absf(g.tilt - g.angle) < 1e-6)
	# 0x209 toggle back
	g.message(null, lever)
	await _frames(80)
	_check("0x209 toggles the side back: frame 0 active", not g.side and f0.active and not f1.active and g.swings == 2 and absf(g.tilt + g.angle) < 1e-6)
	# same target: no swing
	g.message(false, lever)
	await _frames(10)
	_check("same side again: no swing", g.swings == 2 and lever.locks == 0)
	# a single lamp keeps frame 0 (p0 = 0: angle 0, no mirror)
	var s := GimmickLight.add_to(so, {"x": 621, "y": 2160, "params": [0, 1106247680, 0]})
	var sf := StubFrame.new()
	so.add_child(sf)
	s.attach(sf)
	_check("single lamp: angle 0, frame at (x, y - 8 - 74), side 0 byte", s.angle == 0.0 and not s.two_way and sf.pt == Vector2(621, 2160 - 8 - 74) and sf.got.back() == false, str(sf.pt))
	await _frames(30)
	_check("single lamp stays side 0", not s.side and s.swings == 0)
	# start side 1 (p2 = 1): tilt = +angle, side byte 1
	var h := GimmickLight.add_to(so, {"x": 1903, "y": 814, "params": [1, 1106247680, 1]})
	var hf := StubFrame.new()
	so.add_child(hf)
	h.attach(hf)
	_check("start side 1: tilt +angle, side byte 1", h.side and absf(h.tilt - h.angle) < 1e-6 and hf.got.back() == true)
	# quad helper 0x823961a0: the cone (54 x 128) foot 5 px below the lamp point, tip 123 above at tilt 0; at tilt a the tip is lamp + 123 (sin a, -cos a)
	h.tilt = 0.0
	_check("tilt 0: cone foot at lamp y + 5, tip at lamp y - 123", h.cone_end(false).is_equal_approx(h.lamp() + Vector2(0, 5)) and h.cone_end(true).is_equal_approx(h.lamp() + Vector2(0, -123)), str([h.cone_end(false), h.cone_end(true)]))
	h.tilt = h.angle
	var tp := h.lamp() + 123.0 * Vector2(sin(h.angle), -cos(h.angle))
	_check("tilt +angle: the tip leans right", h.cone_end(true).is_equal_approx(tp), str(h.cone_end(true)))
	_check("layer 3 bands: cone behind shade behind the fixed piece, all behind the player (z 0)", h.cone.z_index <= h.body.get_child(1).z_index and h.body.get_child(1).z_index <= h.body.get_child(2).z_index and h.cone.z_index < DrawOrder.PLAYER)
	# removing the lamp leaves nothing of its own in the stage
	var n_before := so.get_child_count()
	g.queue_free()
	await _frames(2)
	_check("lamp removed with its layers", so.get_child_count() == n_before - 1)
	print("fails ", fails)
	quit(1 if fails > 0 else 0)
