# Headless test: godot --headless --path godot --script res://tests/characters/overlay_readers_test.gd
# AL-I-12..15 (docs/characters/alucard.md "Sonnet fix list (AL-I build leftovers, 2026-11-27)"): the axe, the Skeleton bone, the Holy Lightning bolt and
# the Summon Skeleton bone react to a tile contact only at a room change ahead or an overlay cell (0x823c2230); the Skeleton Gunman bullet runs the
# forward pre-check 0x82482ac0.
extends SceneTree
var fails := 0
const DT := 1.0 / 60.0
const WALL_X := 30          # tile column of the 1-cell wall (px 480..496)
const FLOOR_Y := 20         # tile row of the 1-cell platform (px 320..336)

func _check(n: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + n + " " + info)
	if not ok:
		fails += 1

## 80 x 60 map in room 1. kind "none", "wall" (column WALL_X solid), "floor" (row FLOOR_Y solid), "wall0" / "floor0" (thick, solid, room 0),
## "split" (open air, room 2 from column WALL_X on).
func _map(kind: String) -> StageHit:
	var h := StageHit.new()
	h.w = 80
	h.h = 60
	h.data.resize(h.w * h.h * 2)
	for ty in h.h:
		for tx in h.w:
			var room := 1
			var type := 0
			match kind:
				"wall":
					if tx == WALL_X: type = 3
				"floor":
					if ty == FLOOR_Y: type = 3
				"wall0":
					if tx >= WALL_X:
						room = 0
						type = 3
				"floor0":
					if ty >= FLOOR_Y:
						room = 0
						type = 3
				"split":
					if tx >= WALL_X: room = 2
			h.data[(ty * h.w + tx) * 2] = room
			h.data[(ty * h.w + tx) * 2 + 1] = type
	return h

func _overlay_wall() -> StageHit:
	var h := _map("wall")
	for ty in h.h:
		h.set_type(WALL_X, ty, 3)
	return h

func _init() -> void:
	SePlayer.enabled = false
	await process_frame
	var world := Node2D.new()
	root.add_child(world)
	_axe(world)
	_bone(world)
	_bolt(world)
	_summon_bone(world)
	_gunman(world)
	world.queue_free()
	await physics_frame
	print("overlay_readers_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)

# AL-I-12
func _throw_axe(world: Node2D, h: StageHit) -> EnemyAxe:
	var a := EnemyAxe.new()
	a.position = Vector2(420, 300)
	a.type_at = func(p: Vector2) -> int: return h.type_at(int(floor(p.x)) >> 4, int(floor(p.y)) >> 4)
	a.room_of = h.room_px
	a.overlay_at = h.overlay_point
	a.on_se = func(_i: int, _p: Vector2) -> void: pass
	a.launch(1, 1)
	world.add_child(a)
	a.set_physics_process(false)
	for i in 45:
		if a.contacts > 0 or a.position.x > 520.0:
			break
		a.step(DT)
	return a

func _axe(world: Node2D) -> void:
	var a := _throw_axe(world, _map("wall"))
	_check("axe flies through a same-room 1-cell wall", a.contacts == 0 and a.position.x > 520.0, str([a.contacts, a.position]))
	var b := _throw_axe(world, _overlay_wall())
	_check("axe bounces on an overlay cell", b.contacts > 0 and b.position.x < 500.0, str([b.contacts, b.position]))
	var c := _throw_axe(world, _map("wall0"))
	_check("axe bounces on a room-0 wall", c.contacts > 0 and c.position.x < 500.0, str([c.contacts, c.position]))
	for n in [a, b, c]:
		n.free()

# AL-I-13
func _drop_bone(world: Node2D, h: StageHit) -> EnemyBone:
	var e := EnemyBone.new()
	e.position = Vector2(300, 290)
	e.is_solid = h.point
	e.room_of = h.room_px
	e.overlay_at = h.overlay_point
	world.add_child(e)
	e.set_physics_process(false)
	for i in 90:
		if e.bounces > 0 or e.position.y > 360.0:
			break
		e._physics_process(DT)
	return e

func _bone(world: Node2D) -> void:
	var a := _drop_bone(world, _map("floor"))
	_check("bone falls through a same-room 1-cell platform", a.bounces == 0 and a.position.y > 360.0, str([a.bounces, a.position]))
	var b := _drop_bone(world, _map("floor0"))
	_check("bone bounces on a room-0 floor", b.bounces > 0 and b.position.y < 345.0, str([b.bounces, b.position]))
	a.free()
	b.free()

# AL-I-14 (a)
func _fly_bolt(world: Node2D, h: StageHit, to_x: float) -> YokoShot:
	var s := YokoShot.new()
	s.setup_spirit(2, 1, 5.0, Vector2(440, 300), 2, 0)
	s.is_solid = h.point
	s.room_of = h.room_px
	s.overlay_at = h.overlay_point
	world.add_child(s)
	s.set_physics_process(false)
	s.state = 2
	s.speed = YokoShot.BOLT_SPEED
	s.theta = 0.0
	s.position = Vector2(440, 300)
	s.room0 = 1
	for i in 110:
		if s.state == 4 or s.position.x > to_x:
			break
		s._bolt_step(DT)
	return s

func _bolt(world: Node2D) -> void:
	var a := _fly_bolt(world, _map("wall"), 520.0)
	_check("bolt flies through a same-room solid wall", a.state == 2 and a.position.x > 520.0, str([a.state, a.position]))
	var b := _fly_bolt(world, _map("wall0"), 520.0)
	_check("bolt ends in a room-0 wall (state 4)", b.state == 4 and b.position.x < 500.0, str([b.state, b.position]))
	var c := _fly_bolt(world, _map("split"), 520.0)
	_check("bolt: another room 50 px ahead in open air does not end it", c.state == 2 and c.position.x > 520.0, str([c.state, c.position]))
	var d := _fly_bolt(world, _overlay_wall(), 520.0)
	_check("bolt ends on an overlay cell", d.state == 4, str([d.state, d.position]))
	for n in [a, b, c, d]:
		n.free()

# AL-I-14 (b)
func _drop_summon_bone(world: Node2D, h: StageHit) -> CharlotteSummonShot:
	var s := CharlotteSummonShot.make_bone(1, 5.0, Vector2(300, 290))
	s.vel = Vector2.ZERO
	s.is_solid = h.point
	s.room_of = h.room_px
	s.overlay_at = h.overlay_point
	world.add_child(s)
	s.set_physics_process(false)
	for i in 90:
		if s.bounces > 0 or s.position.y > 360.0:
			break
		s.step(DT)
	return s

func _summon_bone(world: Node2D) -> void:
	var a := _drop_summon_bone(world, _map("floor"))
	_check("Summon Skeleton bone falls through a same-room platform", a.bounces == 0 and a.position.y > 360.0, str([a.bounces, a.position]))
	var b := _drop_summon_bone(world, _map("floor0"))
	_check("Summon Skeleton bone bounces on a room-0 floor", b.bounces > 0 and b.position.y < 345.0, str([b.bounces, b.position]))
	a.free()
	b.free()

# AL-I-15
func _fire_bullet(world: Node2D, h: StageHit) -> EnemyGunmanBullet:
	var b := EnemyGunmanBullet.make(Vector2(400, 310), 1, 10.0)
	b.hit = h
	world.add_child(b)
	b.set_physics_process(false)
	for i in 20:
		if b.dead:
			break
		b._physics_process(DT)
	return b

func _gunman(world: Node2D) -> void:
	var a := _fire_bullet(world, _map("wall"))
	_check("enemy gunman bullet flies through a same-room 1-cell wall", not a.dead and a.position.x > 520.0, str([a.dead, a.position]))
	var b := _fire_bullet(world, _map("wall0"))
	_check("enemy gunman bullet ends on a room-0 wall", b.dead and b.position.x < 500.0, str([b.dead, b.position]))
	var c := _fire_bullet(world, _map("split"))
	_check("enemy gunman bullet: crossing open air into another room does not remove it", not c.dead and c.position.x > 520.0, str([c.dead, c.position]))
	for n in [a, b, c]:
		if is_instance_valid(n):
			n.queue_free()
