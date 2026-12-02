# Headless test: godot --headless --path godot --script res://tests/enemies/bat_test.gd   (docs/roadmap/M1/69, ENEMY_AUDIT T2/T7)
extends SceneTree
var th := TestHarness.new(self)
var sounds: Array = []

func _init() -> void:
	var target := Node2D.new()
	target.position = Vector2(300, 260)   # in the wake box (ahead, below) but another room
	root.add_child(target)
	var b := EnemyBat.new()
	b.position = Vector2(200, 200)
	b.facing = 1
	b.room_at = func(p: Vector2) -> int: return 0 if p.x < 280.0 else 1
	b.on_sound = func(id: int, _p: Vector2) -> void: sounds.append(id)
	root.add_child(b)
	b.setup("res://assets/enemies/armc02", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/armc02/enemy.json")), target)
	for i in 10: await physics_frame
	th.check("no wake from another room (T2)", b.state == EnemyBat.S_HANG, "state=%d" % b.state)
	target.position = Vector2(260, 260)
	var n := 0
	while b.state != EnemyBat.S_FLY and n < 600:
		await physics_frame; n += 1
	th.check("wakes in same room", b.state == EnemyBat.S_FLY, "state=%d" % b.state)
	n = 0
	while not sounds.has(0x9e) and n < 300:
		await physics_frame; n += 1
	th.check("flap SE 0x9e per loop (T7)", sounds.has(0x9e), str(sounds))
	b.kill()
	await physics_frame
	th.check("death SE 0x9f (T7)", sounds.has(0x9f), str(sounds))
	th.finish()
