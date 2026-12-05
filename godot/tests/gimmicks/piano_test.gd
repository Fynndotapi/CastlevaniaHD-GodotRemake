# Headless test: godot --headless --path godot --script res://tests/gimmicks/piano_test.gd   (docs/gimmicks/piano.md fix list 1-5)
extends SceneTree
var th := TestHarness.new(self)
const DT := 1.0 / 600.0


class FakePlayer extends Node2D:
	var fx := 0.0
	var fy := 0.0
	var on_ground := true
	var dead := false

func _hold(g: GimmickPiano, key: int, secs: float) -> void:   # key stood on for secs
	var m := {key: true}
	for i in int(secs / DT + 0.5):
		g.press_step(DT, m)

func _release(g: GimmickPiano, secs: float) -> void:
	for i in int(secs / DT + 0.5):
		g.press_step(DT, {})

func _play(g: GimmickPiano, key: int) -> void:
	_hold(g, key, 0.1)
	_release(g, 0.1)

func _init() -> void:
	await th.setup()
	var rp := Player.new()
	root.add_child(rp)
	rp.set_physics_process(false)
	var hit := StageHit.load_bin("res://assets/stage00_01/stage00_01_hit.bin")
	rp.hit = hit
	for hard in [false, true]:
		var so := StageObjects.new()
		root.add_child(so)
		so.setup(hit, "00_01", [rp], hard)
		so.process_mode = Node.PROCESS_MODE_DISABLED
		var ps := []
		for c in so.get_children():
			if c is GimmickPiano:
				ps.append(c)
		th.check("00_01 %s: one piano, reward item 7322 (0x1c9a)" % ("Hard" if hard else "Normal"), ps.size() == 1 and ps[0].item == 7322, str(ps.size()))
		so.queue_free()
	var so := StageObjects.new()
	root.add_child(so)
	so.hit = StageHit.new()
	so.hit.w = 200
	so.hit.h = 120
	so.hit.data.resize(200 * 120 * 2)
	var g := GimmickPiano.add_to(so, {"x": 0, "y": 0, "params": [0x000E0001]})
	th.check("solid white-key top (1840, 1552)..(2480, 1568) + 6 one-way black key boxes", g.solid_kind() and g.rect() == Rect2(1840, 1552, 640, 16) and g.boxes.size() == 6 and not g.boxes[0].solid_kind() and g.boxes[0].rect() == Rect2(1950, 1505, 20, 16), str(g.boxes[0].rect()))
	g.keys[0].depth = 0.0
	th.check("black box static: same rect when the key is pressed (no sink)", g.boxes[0].rect() == Rect2(1950, 1505, 20, 16))
	g.keys[0].depth = 1.0
	th.check("black key boxes at x off + 1830: 120 / 200 / 312 / 384 / 456 / 568", g.boxes.map(func(b): return int(b.rect().position.x)) == [1950, 2030, 2142, 2214, 2286, 2398])
	th.check("not breakable (rule 9)", not g.has_method("take_player_hit") and not g.has_method("hurt_rect") and not g.harmful)
	# press / release timing
	_hold(g, 9, 0.025)
	th.check("key 9 (white): half pressed at 0.025 s (depth 0.5)", absf(g.keys[9].depth - 0.5) < 0.05 and g.notes.is_empty(), "d=%.3f" % g.keys[9].depth)
	_hold(g, 9, 0.03)
	th.check("down at 0.05 s, one note", g.keys[9].state == 2 and g.keys[9].depth == 0.0 and g.notes == [9])
	_hold(g, 9, 1.0)
	th.check("standing still does not repeat the note", g.notes == [9])
	_release(g, 0.025)
	th.check("released: depth 20 t (0.5 at 0.025 s)", absf(g.keys[9].depth - 0.5) < 0.05 and g.keys[9].state == 3, "d=%.3f" % g.keys[9].depth)
	_release(g, 0.03)
	th.check("up again after 0.05 s", g.keys[9].state == 0 and g.keys[9].depth == 1.0)
	# contacts: white by 64 px column, black by its box
	var p := FakePlayer.new()
	root.add_child(p)
	p.fx = 1840.0 + 64.0 * 3 + 5.0
	p.fy = 1552.0
	th.check("a body at x 2037 on the base marks white key 9 (6 + 3)", g._marks([p]) == {9: true}, str(g._marks([p])))
	p.fx = 1840.0 + 639.0
	th.check("the last column marks key 15", g._marks([p]) == {15: true})
	p.fx = 2290.0
	p.fy = 1505.0
	th.check("on the black key 4 box (x 2286..2306, top 1505): key 4 only", g._marks([p]) == {4: true}, str(g._marks([p])))
	p.fx = 1960.0
	th.check("feet y 1505 on black key 0 (C#3 0x1c2) presses key 0", g._marks([p]) == {0: true} and GimmickPiano.SE[0] == 0x1c2, str(g._marks([p])))
	p.on_ground = false
	th.check("an airborne body marks nothing", g._marks([p]).is_empty())
	# StageHit sees the black key as a one-way floor
	so.hit.movers.append(g.boxes[4])
	th.check("StageHit.oneway_floor: black key top row 1505 at x 2290", so.hit.oneway_floor(2290, 1505) and not so.hit.oneway_floor(2290, 1506))
	# melody with wrong notes first
	for k in [6, 7, 8, 10, 4, 11, 10]:   # a near miss: F3 A#3 G3 F3 then wrong
		_play(g, k)
	th.check("a partial melody does not solve it", not g.solved)
	var before := g.notes.size()
	for k in [10, 4, 11, 10, 1, 10, 4, 11]:
		_play(g, k)
	th.check("the 8-note melody F3 A#3 G3 F3 D#3 F3 A#3 G3 solves it after earlier wrong notes", g.solved and g.rewarded and g.notes.size() == before + 8)
	var drops := 0
	for c in so.get_children():
		if c is Pickup:
			drops += 1
	th.check("item 7322 dropped once at (2162, 1400), persistent", drops == 1 and g.reward_item != null and g.reward_item.id == 7322 and g.reward_item.position == Vector2(2162, 1400) and g.reward_item.persistent)
	_play(g, 10)
	th.check("further notes do not drop it again", so.get_children().filter(func(c): return c is Pickup).size() == 1)
	# a run of the 8 notes in the middle of other notes counts
	var g2 := GimmickPiano.add_to(so, {"x": 0, "y": 0, "params": [0x000E0001]})
	for k in [0, 1, 2, 10, 4, 11, 10, 1, 10, 4, 11]:
		_play(g2, k)
	th.check("any run of the 8 notes counts", g2.solved)
	# fix 6: draw lanes (white x = own .. next offset, black -13..+13, y bases, drops 34 / 9, depth 20262.145)
	var gd := GimmickPiano.add_to(so, {"x": 0, "y": 0, "params": [0]})
	th.check("white key 6 quad x -0.5 .. 64 (own .. next offset), y 1520 .. 1584", gd.quad_rect(gd.keys[6]) == Rect2(1839.5, 1520, 64.5, 64), str(gd.quad_rect(gd.keys[6])))
	th.check("white key 14 width 64.75 (511.25 .. 576), key 15 width 64 (x + 64)", absf(gd.quad_rect(gd.keys[14]).size.x - 64.75) < 1e-4 and gd.quad_rect(gd.keys[15]) == Rect2(1840 + 576.0, 1520, 64, 64), str(gd.quad_rect(gd.keys[14])) + str(gd.quad_rect(gd.keys[15])))
	th.check("black key 4: x -13 .. +13 around the offset, y 1496 .. 1542", gd.quad_rect(gd.keys[4]) == Rect2(1840 + 456.0 - 13.0, 1496, 26, 46), str(gd.quad_rect(gd.keys[4])))
	gd.keys[9].depth = 0.0
	gd.keys[4].depth = 0.0
	th.check("pressed: white top sinks 34 (1554 .. 1584), black 9 (1505 .. 1542)", gd.quad_rect(gd.keys[9]).position.y == 1554.0 and gd.quad_rect(gd.keys[9]).end.y == 1584.0 and gd.quad_rect(gd.keys[4]).position.y == 1505.0 and gd.quad_rect(gd.keys[4]).end.y == 1542.0)
	th.check("layer 2 draw band", gd.z_index == DrawOrder.BG_OBJECT)
	th.finish()
