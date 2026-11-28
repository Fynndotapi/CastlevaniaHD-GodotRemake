# Headless test: godot --headless --path godot --script res://tests/enemies/zombie_wall_test.gd   (roadmap M1/15, ENEMY_AI.md "Zombie wall block")
# A zombie walking into a wall stops (base _move_ground sets blocked_x, never passes into the wall) and sinks at once (state 2 sink on
# +0x115 = blocked). Control: the same walk with no wall keeps walking. Synthetic 32x16 tile map, solid = type 3 (StageHit.solid).
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

# Floor row at tile y 10 (px 160..175); a wall column at tile x 8 (px 128..143) from the top down to the floor when `wall`.
func _map(wall: bool) -> StageHit:
	var h := StageHit.new()
	h.w = 32
	h.h = 16
	h.data = PackedByteArray()
	h.data.resize(32 * 16 * 2)   # byte 0 room, byte 1 type; zero = empty
	for tx in 32:
		h.data[(10 * 32 + tx) * 2 + 1] = 3
	if wall:
		for ty in 10:
			h.data[(ty * 32 + 8) * 2 + 1] = 3
	return h

func _zombie(wall: bool) -> EnemyZombie:
	var z := EnemyZombie.new()
	root.add_child(z)
	z.setup("res://assets/enemies/zombi", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/zombi/enemy.json")))
	z.set_physics_process(false)
	z.hit = _map(wall)
	z.ground_follow = true
	z.position = Vector2(100, 159)
	z._first = false   # skip _init_state (hidden wait); this test starts in the walk
	z.rise_room = 0    # no room_at hook -> room 0 everywhere, so the room rule never sinks it
	z.state = EnemyZombie.S_WALK
	z.facing = 1
	z.vel = Vector2(30.0, 0.0)
	return z

func _run(z: EnemyZombie, frames: int) -> void:
	for i in frames:
		z._physics_process(1.0 / 60.0)

func _init() -> void:
	var a := _zombie(true)
	var stopped_at := -1.0
	var sank_frame := -1
	for i in 240:
		a._physics_process(1.0 / 60.0)
		if a.blocked_x and stopped_at < 0.0:
			stopped_at = a.position.x
		if a.state == EnemyZombie.S_SINK and sank_frame < 0:
			sank_frame = i
	_check("walk hits the wall (blocked_x)", stopped_at >= 0.0, "stopped at x %.1f" % stopped_at)
	_check("never passes into the wall (x < 122)", a.position.x < 122.0, "x %.1f" % a.position.x)
	_check("sinks when the wall stops it", sank_frame >= 0, "sink frame %d" % sank_frame)
	_check("sinks within ~2 s of the wall (not the 10 s walk timer)", sank_frame >= 0 and sank_frame < 150, "frame %d" % sank_frame)
	var b := _zombie(false)
	_run(b, 120)
	_check("no wall: keeps walking", b.state == EnemyZombie.S_WALK and not b.blocked_x, "state %d x %.1f" % [b.state, b.position.x])
	print("DONE fails=", fails)
	quit(1 if fails else 0)
