# Headless: godot --headless --path godot --script res://tests/enemies/plant_shot_room_test.gd
# Man-eating Plant shots (docs/enemies/syoku.md "Shots"): no timer; the shot driver 0x82482128 keeps the launch room (+0x15f) and the contact check 0x82482ac0
# treats a point in another room as a tile contact: the seed ball bounces (then bursts on the third contact), the Demonseed bursts at once.
extends SceneTree

var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

func _init() -> void:
	var root := Node2D.new()
	get_root().add_child(root)
	var room := func(p: Vector2) -> int: return 0 if p.x < 200.0 else 1   # room border at x = 200
	# seed ball flying right across the border: one contact (bounce) at the border, no 10 s cull
	var b := EnemySeedBall.make(Vector2(190, 100), 1, 80.0, 10.0)
	b.room_at = room
	root.add_child(b)
	var bounced := false
	for i in 120:
		b._physics_process(1.0 / 60.0)
		if b.dead:
			break
		if b.hits >= 1:
			bounced = true
			break
	_check("seed ball: crossing into another room is a tile contact (bounce)", bounced and not b.dead, "hits %d x %.1f" % [b.hits, b.position.x])
	var b2 := EnemySeedBall.make(Vector2(100, 100), 1, 0.0, 10.0)
	b2.room_at = room
	root.add_child(b2)
	b2.age = 11.0
	b2._physics_process(1.0 / 60.0)
	_check("seed ball: no 10 s cull once a room callback is wired", not b2.dead)
	# Demonseed: bursts when it enters another room
	var s: EnemyDemonseed = CharlotteDemonseed.make_cast(1, 10.0, Vector2(158, 106), 0, EnemyDemonseed)[0]   # cast + (37, -6) = (195, 100)
	s.room_at = room
	s.vel = Vector2(60, 0)
	var holder := Node2D.new()   # outside the scene tree: the test drives step() itself
	holder.add_child(s)
	s._ready()
	s.position = Vector2(195, 100)
	s.vel = Vector2(60, 0)
	var burst := false
	for i in 30:
		s.step(1.0 / 60.0)
		if s.dead:
			burst = true
			break
	_check("Demonseed: bursts on entering another room", burst and s.position.x >= 200.0, "x %.1f" % s.position.x)
	print("FAILS: ", fails)
	quit(1 if fails else 0)
