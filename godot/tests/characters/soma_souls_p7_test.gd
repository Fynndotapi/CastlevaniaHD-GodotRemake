# Headless: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/characters/soma_souls_p7_test.gd
# Souls pass 7 fix list (docs/characters/soma.md "Sonnet fix list (souls pass 7)"): SO-P7-1 DLL shell frame order (move by v dt first), SO-P7-2 R. The Count landing / Flying Flower
# landing + wall bounce, SO-P7-4 tile-contact pre-check for R. Skeleton / Pejora's Mask with the spawn room as launch_room, SO-P7-5..7 Gergoth band clip / particle layer / movers in the row probe, SO-P7-8 Persephone guard box.
extends SceneTree
var fails := 0
const DT := 1.0 / 60.0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

func _grid() -> StageHit:
	var sh := StageHit.new()
	sh.w = 100; sh.h = 20
	sh.data = PackedByteArray()
	sh.data.resize(sh.w * sh.h * 2)
	return sh

func _cell(sh: StageHit, x: int, y: int, room: int, type: int) -> void:
	sh.data[(y * sh.w + x) * 2] = room
	sh.data[(y * sh.w + x) * 2 + 1] = type

## Floor row F = 10 (y 160) over the whole width; optional full wall column `wall_x` (rows 0..9).
func _field(wall_x := -1) -> StageHit:
	var sh := _grid()
	for x in sh.w:
		_cell(sh, x, 10, 0, 1)
	if wall_x >= 0:
		for y in 10:
			_cell(sh, wall_x, y, 0, 3)
	return sh

func _world() -> Node2D:
	var w := Node2D.new()
	root.add_child(w)
	return w

func _init() -> void:
	_order()
	_count()
	_flower()
	_precheck()
	_gergoth()
	_persephone()
	_stationary()
	print("soma_souls_p7_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)

# ---- SO-P7-1 ----
func _order() -> void:
	var w := _world()
	var c := SomaSoulCount.new()
	c.setup_soul(1, 1, 10.0)
	c.place(Vector2(100, 40))
	c.stage_hit = null
	w.add_child(c)
	var p0 := c.position
	var v0 := c.vel
	c.step(DT)
	_check("P7-1 the Count moves by v dt of the previous update first", c.position.is_equal_approx(p0 + v0 * DT), "%s vs %s" % [c.position, p0 + v0 * DT])
	_check("P7-1 gravity lands on v after the move", absf(c.vel.y - (v0.y + SomaSoulCount.GRAVITY * DT)) < 1e-3, str(c.vel))

# ---- SO-P7-2 Count ----
func _count() -> void:
	var w := _world()
	var sh := _field()
	var c := SomaSoulCount.new()
	c.setup_soul(1, 1, 10.0)
	c.place(Vector2(100, 100))   # y 116
	c.stage_hit = sh
	w.add_child(c)
	var landed := false
	var same_row := 0
	for i in 300:
		var y_before := c.position.y
		var vy := c.vel.y
		var was := c.state
		c.step(DT)
		if was == 0 and c.state == 1:
			landed = true
			_check("P7-2 Count: state 1 on the first step whose move reaches the floor row", int(y_before + vy * DT) >= 160 and vy >= 0.0, "y %.2f vy %.1f" % [y_before, vy])
			_check("P7-2 Count: anim 7 on the landing frame", c.anim == 7)
			break
		_check("P7-2 Count: no landing above the floor row", int(y_before + vy * DT) < 160 or vy < 0.0, "y %.2f" % y_before)
		if int(c.position.y) == 159:
			same_row += 1
		if not c.state == 0:
			break
	_check("P7-2 Count landed", landed)
	_check("P7-2 Count: never rests two steps in state 0 on the floor's first row", same_row <= 1, str(same_row))
	for i in 5:
		c.step(DT)
	_check("P7-2 Count: after the snap int(y) == F - 1", int(c.position.y) == 159 and c.vel == Vector2.ZERO, str(c.position))
	for i in 15:
		c.step(DT)
	_check("P7-2 Count: anim 5 after 0.2 s", c.state == 2 and c.anim == 5, "state %d anim %d" % [c.state, c.anim])

# ---- SO-P7-2 Flower ----
func _flower() -> void:
	var w := _world()
	# (c) landing from the (0, 1) floor probe
	var sh := _field()
	var f := SomaSoulFlower.new()
	f.setup_soul(1, 1, 10.0)
	f.place(Vector2(100, 150))
	f.stage_hit = sh
	w.add_child(f)
	var ok_land := false
	for i in 200:
		var y_before := f.position.y
		var vy := f.vel.y
		var was := f.state
		f.step(DT)
		if was != 1 and f.state == 1:
			ok_land = int(y_before + vy * DT) + 1 >= 160 and vy >= 0.0
			_check("P7-2 Flower: state 1 on the first step whose move puts (int) y + 1 into the floor", ok_land, "y %.2f vy %.1f" % [y_before, vy])
			_check("P7-2 Flower: v stays on the landing frame, zero from state 1 next update", f.vel != Vector2.ZERO)
			f.step(DT)
			_check("P7-2 Flower: v = 0 on the next update", f.vel == Vector2.ZERO)
			break
	_check("P7-2 Flower landed", ok_land)
	# (b) wall bounce
	var W := 30 * 16
	var sh2 := _field(30)
	var g := SomaSoulFlower.new()
	g.setup_soul(1, 1, 10.0)
	g.place(Vector2(400, 150))
	g.stage_hit = sh2
	w.add_child(g)
	var first := -1
	var bounced := -1
	var max_probe := 0
	for i in 400:
		g.step(DT)
		if first < 0 and int(g.position.x) + 7 >= W:
			first = i
		if g.vel.x < 0.0 and bounced < 0:
			bounced = i
		if bounced < 0:
			max_probe = maxi(max_probe, int(g.position.x) + 5)
		if bounced >= 0:
			break
	_check("P7-2 Flower: bounces off the wall within 3 steps of the first mover contact", first >= 0 and bounced >= 0 and bounced - first <= 3, "first %d bounced %d" % [first, bounced])
	_check("P7-2 Flower: its (int) x + 5 never goes beyond W + 1 before the bounce", max_probe <= W + 1, "%d vs %d" % [max_probe, W + 1])

# ---- SO-P7-4 ----
func _room_grid(wall_cells: Array, tail_room := 5) -> StageHit:
	var sh := _grid()
	for x in sh.w:
		for y in sh.h:
			_cell(sh, x, y, 5, 0)
	for x in wall_cells:
		for y in sh.h:
			_cell(sh, x, y, 5, 3)
	if tail_room != 5:
		for y in sh.h:
			_cell(sh, 7, y, tail_room, 3)
	return sh

func _fly(shot: SomaDllShot, sh: StageHit) -> void:
	var w := _world()
	shot.setup_soul(1, 1, 10.0)
	shot.place(Vector2(64, 40))
	shot.stage_hit = sh
	shot.vel = Vector2(100, 0)
	w.add_child(shot)
	for i in 60:
		if shot.dead:
			break
		shot.vel.y = 0.0
		shot.step(DT)

func _precheck() -> void:
	var a := SomaSoulSkeleton.new()
	_fly(a, _room_grid([5, 6]))
	_check("P7-4 R. Skeleton: a two-cell room-5 wall then room-5 air is flown through", a.position.x > 100.0 and not a.stopped, str(a.position))
	_check("P7-4 launch_room = the spawn cell's room", a.launch_room == 5, str(a.launch_room))
	var b := SomaSoulSkeleton.new()
	_fly(b, _room_grid([5, 6], 0))
	_check("P7-4 R. Skeleton: the same wall followed by a room-0 cell stops it", b.stopped and b.position.x < 100.0, str(b.position))
	var m := SomaSoulMask.new()
	_fly(m, _room_grid([5, 6]))
	_check("P7-4 Pejora's Mask: flown through the same wall", m.position.x > 100.0 and not m.stopped, str(m.position))
	var m2 := SomaSoulMask.new()
	_fly(m2, _room_grid([5, 6], 0))
	_check("P7-4 Pejora's Mask: stopped by a wall followed by a room-0 cell", m2.stopped and m2.position.x < 100.0, str(m2.position))
	# launch_room is the spawn room even when the first contact is in another room (room 7 wall cell at x 5, spawn room 5)
	var sh := _room_grid([6])
	for y in sh.h:
		_cell(sh, 5, y, 7, 3)
	var c := SomaSoulSkeleton.new()
	_fly(c, sh)
	_check("P7-4 launch_room stays the spawn room 5 after a contact in room 7", c.launch_room == 5, str(c.launch_room))

# ---- SO-P7-5..7 Gergoth ----
class MoverStub extends RefCounted:
	var r := Rect2()
	var on := true
	func rect() -> Rect2:
		return r
	func active() -> bool:
		return on
	func solid_kind() -> bool:
		return true

func _beam(sh: StageHit) -> SomaSoulGergoth:
	var g := SomaSoulGergoth.new()
	g.rng.seed = 7
	g.setup_soul(1, 1, 10.0)
	g.place(Vector2(100, 100))   # origin (132, 84), band 72 .. 96 at width 0.5
	g.state = 4
	g.width = 0.5
	g.face_ceil = sh.ceil_ofs
	g.face_floor = sh.floor_ofs
	g.band_floor = func(x: int, y: int) -> int: return sh.floor_ofs(x, y, true)
	return g

func _gergoth() -> void:
	# SO-P7-5 band clip: one ceiling probe, one floor probe skipping one-way cells
	var sh := _grid()
	_cell(sh, 8, 4, 0, 2)   # a ceiling cell: y 64..79 at x 128..143
	var g := _beam(sh)
	g.step(DT)
	_check("P7-5 band top inside a ceiling cell: the beam starts at the cell's bottom", g.boxes.size() > 0 and g.boxes[0].position.y == 80.0, str(g.boxes))
	var sh2 := _grid()
	_cell(sh2, 8, 6, 0, 1)   # a one-way floor cell under the band bottom (y 96)
	var g2 := _beam(sh2)
	g2.step(DT)
	_check("P7-5 a one-way floor cell under the band bottom does not move the bottom", g2.boxes.size() > 0 and g2.boxes[g2.boxes.size() - 1].end.y == 96.0, str(g2.boxes))
	var sh3 := _grid()
	for y in range(4, 7):
		_cell(sh3, 8, y, 0, 3)
	var g3 := _beam(sh3)
	g3.step(DT)
	_check("P7-5 a band inside one full-solid column: no boxes", g3.boxes.is_empty() and g3.length == 0.0, str(g3.boxes))
	# SO-P7-6 particle layer memory
	var c := SomaSoulGergoth.new()
	c.rng.seed = 3
	c.setup_soul(5, 1, 10.0)
	c.place(Vector2(100, 100))
	c.step(DT)
	_check("P7-6 a fresh slot starts on the front layer", c.parts.size() == 32 and c.parts.filter(func(p): return not p.on).all(func(p): return p.front))
	var p0: Dictionary = c.parts[0]
	p0.on = true
	p0.done = false
	p0.hit = true
	p0.age = 0.0
	p0.f = 1.0
	p0.o = Vector2.ZERO
	p0.ang = Vector3.ZERO
	p0.front = false
	c.step(DT)
	_check("P7-6 a slot last written below -0.4 stays on the low layer at z = 0 (-0.4 <= z <= top)", p0.front == false and p0.on, str(p0.front))
	var p1: Dictionary = c.parts[1]
	p1.on = true
	p1.done = false
	p1.hit = true
	p1.age = 0.0
	p1.f = 1.0
	p1.o = Vector2.ZERO
	p1.ang = Vector3.ZERO
	c.step(DT)
	_check("P7-6 a fresh slot at z = 0 keeps the front layer", p1.front == true)
	# SO-P7-7 movers in the row probe
	var sh4 := _grid()
	var base_r := sh4.beam_row(132.0, 100.0, 1)   # the tile walk alone (the grid ends inside 8192 px)
	var base_off := sh4.beam_row(132.0, 200.0, 1)
	var base_beh := sh4.beam_row(232.0, 100.0, 1)
	var m := MoverStub.new()
	m.r = Rect2(172, 90, 20, 30)   # near edge x 172, 40 px ahead of the origin x 132
	sh4.movers = [m]
	_check("P7-7 a solid mover 40 px ahead on the row ends the row at 39 px", sh4.beam_row(132.0, 100.0, 1) == 39.0, str(sh4.beam_row(132.0, 100.0, 1)))
	_check("P7-7 a mover off the row changes nothing", sh4.beam_row(132.0, 200.0, 1) == base_off)
	_check("P7-7 a mover behind the origin changes nothing", sh4.beam_row(232.0, 100.0, 1) == base_beh)
	_check("P7-7 facing left the row ends 1 px past the mover's right edge", sh4.beam_row(232.0, 100.0, -1) == 232.0 - 193.0, str(sh4.beam_row(232.0, 100.0, -1)))
	m.on = false
	_check("P7-7 an inactive mover changes nothing", sh4.beam_row(132.0, 100.0, 1) == base_r)

# ---- SO-P7-8 Persephone vacuum guard box ----
class ShotStub extends Node2D:
	var harmful := true
	var dead := false
	var guarded := 0
	var r := Rect2(-1000, -1000, 4, 4)
	func hit_rects() -> Array:
		return [r]
	func on_guarded() -> void:
		guarded += 1

class PlainShot extends Node2D:
	var harmful := true
	var dead := false
	var r := Rect2(-1000, -1000, 4, 4)
	func hit_rects() -> Array:
		return [r]

func _vac(two_boxes: bool, shots: Array) -> SomaSoulPersephone:
	var w := _world()
	var v := SomaSoulPersephone.new()
	v.setup_vacuum(0, -1, 10.0)   # facing left: not mirrored
	var boxes := [{"x": -50, "y": -50, "w": 100, "h": 100}]
	if two_boxes:
		boxes.append({"x": 300, "y": 0, "w": 10, "h": 10})
	v.data = {"anims": [{"steps": [{"dur": 100000.0, "frame": 0}]}], "frames": [{"png": null, "w": 10, "h": 10, "ox": 0, "oy": 0, "boxes": boxes}]}
	v.feet_point = func() -> Vector2: return Vector2(200, 300) - Vector2(SomaSoulPersephone.OFFSET_X * -1.0, 0.0)
	v.enemy_shots = func() -> Array: return shots
	w.add_child(v)
	v.step(DT)   # places it at the feet point first
	return v

func _persephone() -> void:
	var a := ShotStub.new()
	_world().add_child(a)
	var v := _vac(true, [a])
	var b: Rect2 = v._box_rect(v._frame_boxes()[0])
	a.r = Rect2(b.position + Vector2(5, 5), Vector2(4, 4))
	v.step(DT)
	_check("P7-8 a shot touching box 0 of a 2-box frame gets its guard reaction", a.guarded == 1, str(a.guarded))
	v.step(DT)
	_check("P7-8 again on every update while it touches", a.guarded == 2, str(a.guarded))
	a.r = Rect2(b.position + Vector2(-50, -50), Vector2(4, 4))
	v.step(DT)
	_check("P7-8 a shot off the box is left alone", a.guarded == 2)
	var c := ShotStub.new()
	_world().add_child(c)
	var v1 := _vac(false, [c])
	var b1: Rect2 = v1._box_rect(v1._frame_boxes()[0])
	c.r = Rect2(b1.position + Vector2(5, 5), Vector2(4, 4))
	v1.step(DT)
	_check("P7-8 a 1-box frame has no guard box", c.guarded == 0)
	var d := PlainShot.new()
	var v2 := _vac(true, [d])
	var b2: Rect2 = v2._box_rect(v2._frame_boxes()[0])
	d.r = Rect2(b2.position + Vector2(5, 5), Vector2(4, 4))
	v2.step(DT)
	_check("P7-8 a shot without a guard reaction flies on (no error)", not d.dead)
	var body := ShotStub.new()   # an enemy body is not a shot of the list: never routed through the vacuum
	body.r = Rect2(b.position + Vector2(5, 5), Vector2(4, 4))
	var v3 := _vac(true, [])
	v3.step(DT)
	_check("P7-8 an enemy body in the box is not blocked or touched", body.guarded == 0)

# ---- AT-P3-2: the base tick moves unconditionally; shells without a velocity stay put ----
func _stationary() -> void:
	var w := _world()
	for cls in [SomaSoulChimyriad, SomaSoulFishMan, SomaSoulUkoback]:
		var s = cls.new()
		s.setup_soul(1, 1, 10.0)
		s.place(Vector2(300, 200))
		s.stage_hit = null
		w.add_child(s)
		var p0: Vector2 = s.position
		var moved := false
		for i in 30:
			s.step(DT)
			if s.dead:
				break
			if s.vel != Vector2.ZERO or not s.position.is_equal_approx(p0):
				moved = true
		_check("AT-P3-2 %s keeps vel 0 and its position over 30 steps" % s.get_script().get_global_name(), not moved, "%s %s" % [s.vel, s.position])
