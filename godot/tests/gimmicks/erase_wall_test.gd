# Headless test: godot --headless --path godot --script res://tests/gimmicks/erase_wall_test.gd   (docs/gimmicks/eraseWall.md fix 1 / 2 / 4)
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var so := StageObjects.new()
	root.add_child(so)
	# every placed eraseWall of 00_08 / 00_09 / 00_11 (set.dat x, y, params): the five DLC pictures must load now
	var rows := [[1824, 336, [0, 0]], [2144, 2832, [3, 0, 0]], [4176, 2960, [3, 1, 0]], [2848, 1792, [3, 2, 0]], [2752, 416, [7, 0, 0]], [2816, 320, [7, 1, 0]]]
	var walls := []
	for r in rows:
		var e := GimmickEraseWall.add_to(so, {"x": r[0], "y": r[1], "params": r[2]})
		walls.append(e)
		_check("picture ewall%02d_%02d loads" % [r[2][0], r[2][1]], e.spr != null and e.spr.texture != null, "%s" % [e.spr.texture.get_size() if e.spr else null])
	_check("base picture 320 x 176", walls[0].spr.texture.get_size() == Vector2(320, 176))
	_check("top-left corner at x, y", walls[1].position == Vector2(2144, 2832) and not walls[1].spr.centered)
	_check("layer 5 depth 20655.36: in front of players (z 0) and fg walls", walls[0].z_index == DrawOrder.layer_depth(5, 20655.36) and walls[0].z_index > Player.new().z_index and walls[0].z_index == DrawOrder.FRONT)
	var w: GimmickEraseWall = walls[1]
	w.update(1.0, [])
	_check("waits until 0x209", w.state == 1 and w.spr.modulate.a == 1.0)
	w.message(true)
	w.update(0.0, []); w.update(1.5, [])
	_check("fade: alpha 0.5 after 1.5 s", w.state == 2 and absf(w.spr.modulate.a - 0.5) < 0.001, str(w.spr.modulate.a))
	w.update(2.0, [])
	_check("gone after 3 s", w.state == 3 and not w.visible)
	print("DONE fails=", fails)
	quit(1 if fails else 0)
