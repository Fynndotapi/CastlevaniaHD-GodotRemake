# Headless test: godot --headless --path godot --script res://tests/gimmicks/search_switch_test.gd   (docs/gimmicks/searchSwitch.md fix list 1: online relay)
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _stub() -> Node2D:
	var s := GDScript.new()
	s.source_code = "extends Node2D\nvar search_state := 1\nvar dead := false\n"
	s.reload()
	return s.new()

func _init() -> void:
	GameInput.setup()
	var p := _stub()
	p.position = Vector2(100, 100)
	root.add_child(p)
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [p])
	# p3 = 1 (co-op flag), item 0xe0002 = special 7323, mode 0: p0 x p1 = 32 x 32 at (100, 100)
	var a := GimmickSearchSwitch.add_to(so, {"x": 100, "y": 100, "params": [32, 32, 0, 1, 0xe0002, 150, 90]})
	var b := GimmickSearchSwitch.add_to(so, {"x": 100, "y": 100, "params": [32, 32, 0, 0, 0xe0002, 150, 90]})
	_check("flag p3 set / clear", a.coop_msg and not b.coop_msg)
	# solo: no relay, fires locally
	var n0 := so.pickups.size()
	a.update(0.0, [])
	_check("solo (no net): p3 fires locally at once", a.done and so.pickups.size() == n0 + 1)
	# online: net_act records the world event instead of firing at once; the host's broadcast then fires every console's copy
	var c := GimmickSearchSwitch.add_to(so, {"x": 100, "y": 100, "params": [32, 32, 0, 1, 0xe0002, 150, 90]})
	var d := GimmickSearchSwitch.add_to(so, {"x": 100, "y": 100, "params": [32, 32, 0, 0, 0xe0002, 150, 90]})
	var sent := []
	so.net_act = func(node: Node, kind: String, arg: float) -> void: sent.append([node, kind, arg])
	var kids := [0]
	c.triggered.connect(func(): kids[0] += 1)
	c.update(0.0, [])
	d.update(0.0, [])
	_check("online, p3 != 0: the sensor posts one world 'trigger' and does not fire itself", sent.size() == 1 and sent[0][0] == c and sent[0][1] == "trigger" and not c.done and c.relayed, str(sent.size()))
	c.update(0.0, [])
	_check("no re-relay while waiting for the broadcast (+0xfe)", sent.size() == 1)
	_check("online, p3 = 0: stays local (fires, no event)", d.done and sent.size() == 1)
	var n1 := so.pickups.size()
	so.apply_world(c, "trigger", 0.0, 1)   # the host's broadcast reaches this console
	_check("the broadcast fires it once: children (0x209 signal) and its own item pickup", c.done and kids[0] == 1 and so.pickups.size() == n1 + 1)
	so.apply_world(c, "trigger", 0.0, 1)
	_check("a second broadcast does nothing (one trigger per object)", kids[0] == 1 and so.pickups.size() == n1 + 1)
	# a console whose own sensor did not fire receives it too (vt+0x74 kind 1 while untriggered)
	var e := GimmickSearchSwitch.add_to(so, {"x": 3000, "y": 3000, "params": [32, 32, 0, 1, 0xe0002, 150, 90]})
	var n2 := so.pickups.size()
	so.apply_world(e, "trigger", 0.0, 0)
	_check("a remote trigger fires a copy no local player is in", e.done and so.pickups.size() == n2 + 1)
	print("DONE fails=", fails)
	quit(1 if fails else 0)
