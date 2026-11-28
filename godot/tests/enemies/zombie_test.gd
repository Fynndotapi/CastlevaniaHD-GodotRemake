# Headless: godot --headless --path godot --script res://tests/enemies/zombie_test.gd   (task 68 Z3: zone walk rect sink)
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _walker(has_zone: bool) -> EnemyZombie:
	var tgt := Node2D.new(); tgt.position = Vector2(1000, 200); root.add_child(tgt)
	var z := EnemyZombie.new()
	z.position = Vector2(100, 200)
	root.add_child(z)
	z.setup("res://assets/enemies/zombi", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/zombi/enemy.json")), tgt)
	z.active = false
	z.has_zone = has_zone
	z.zone_rect = Rect2(80, 200, 40, 0)
	z.state = EnemyZombie.S_WALK
	z.rise_room = 0   # no room_at hook -> room 0
	z.facing = 1
	z.vel.x = 30.0
	return z

func _init() -> void:
	var a := _walker(true)
	a.position.x = 120.0 + 16.0
	a._think(1.0 / 60.0)
	_check("inside rect + 16 px keeps walking", a.state == EnemyZombie.S_WALK, "state %d" % a.state)
	a.position.x = 120.0 + 17.0
	a._think(1.0 / 60.0)
	_check("past rect + 16 px sinks", a.state == EnemyZombie.S_SINK, "state %d" % a.state)
	var b := _walker(false)
	b.position.x = 300.0
	b._think(1.0 / 60.0)
	_check("no zone: rect ignored", b.state == EnemyZombie.S_WALK, "state %d" % b.state)
	print("DONE fails=", fails)
	quit(1 if fails else 0)
