# Headless test: godot --headless --path godot --script res://tests/enemies/moldy_corpse_test.gd   (docs/enemies/matan0.md, roadmap M4/01)
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var target := Node2D.new()
	target.position = Vector2(700, 100)
	root.add_child(target)
	var shots := []
	var spawn_at := []
	var m := EnemyMoldyCorpse.new()
	m.position = Vector2(400, 100)
	m.facing = 1
	m.spawn_shot = func(s) -> void:
		spawn_at.append(s.position)
		root.add_child(s)
		shots.append(s)
	root.add_child(m)
	m.setup("res://assets/enemies/matan0", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/matan0/enemy.json")), target)
	for i in 30: await physics_frame
	_check("far player (300 px): waits", m.state == EnemyMoldyCorpse.S_WAIT, "state=%d" % m.state)
	target.position = Vector2(560, 100)   # 160 px: inside [x - 200, x + 180]
	await physics_frame
	await physics_frame
	_check("near player: rises", m.state == EnemyMoldyCorpse.S_RISE, "state=%d" % m.state)
	var reached_walk := false
	for i in 600:
		await physics_frame
		if m.state == EnemyMoldyCorpse.S_WALK:
			reached_walk = true
			break
	_check("rise -> stand -> walk", reached_walk, "state=%d" % m.state)
	var maxv := 0.0
	var minv := 999.0
	for i in 64:
		await physics_frame
		if m.state == EnemyMoldyCorpse.S_WALK and m.sub == 1:
			maxv = maxf(maxv, absf(m.vel.x))
			minv = minf(minv, absf(m.vel.x))
	_check("lurch: speed drops back to 10 px/s", minv <= 10.01, str(minv))
	_check("lurch: speed builds above 10 px/s", maxv > 30.0, str(maxv))
	target.position = m.position + Vector2(50, 0)
	m.rng.seed = 1
	var puffed := false
	for i in 1500:
		await physics_frame
		if not shots.is_empty():
			puffed = true
			break
	_check("spore burst near the player (1 % per frame)", puffed)
	_check("burst = 4 harmful + 4 smoke", shots.size() == 8 and shots.filter(func(s): return s.harmful).size() == 4, str(shots.size()))
	_check("burst at the body + (dir x 10, -30)", not spawn_at.is_empty() and (spawn_at[0] as Vector2).distance_to(m.position + Vector2(10 * m.facing, -30)) < 8.0, "%s vs %s" % [spawn_at[0] if not spawn_at.is_empty() else null, m.position])
	_check("rule 9: spores are not breakable (no flag 8)", shots.filter(func(x): return x.has_method("take_player_hit")).is_empty())
	_check("spores carry the enemy ATK", shots.is_empty() or is_equal_approx(shots[0].atk, m.atk), str(m.atk))
	m.receive_hit(9999.0)
	_check("death state", m.state == EnemyMoldyCorpse.S_DEAD)
	for i in 300: await physics_frame
	_check("faded and removed", m.removed and not m.visible, "a=%f" % m.modulate.a)
	# 0x82330848 / Think head: the target point +0x60 (body centre) copied to +0xf4c8; room id at part 0 + (0, -20)
	var tps := GDScript.new()
	tps.source_code = "extends Node2D\nfunc target_point() -> Vector2: return position + Vector2(0, -30)\n"
	tps.reload()
	var tn: Node2D = tps.new()
	root.add_child(tn)
	var k := EnemyMoldyCorpse.new()
	k.position = Vector2(3000, 100)
	var pts := []
	k.room_at = func(p: Vector2) -> int:
		pts.append(p)
		return 0
	root.add_child(k)
	k.setup("res://assets/enemies/matan0", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/matan0/enemy.json")), tn)
	tn.position = k.position + Vector2(50, 100)   # feet 100 below (outside +80), body centre 70 below (inside)
	_check("check by the target point (feet out, centre in)", k.player_near(-200, 200))
	_check("room id at part 0 + (0, -20) and at the target point", pts.size() == 2 and pts[0] == k.position + Vector2(0, -20) and pts[1] == tn.position + Vector2(0, -30), str(pts))
	tn.position = k.position + Vector2(50, -75)   # feet inside, centre 105 above
	_check("feet in, centre out: not near", not k.player_near(-200, 200))
	# 0x82330b90: wall ray from (x, y - 25) over 15 px ahead (was a point at (x + 15, y - 8))
	var wall := Rect2(k.position.x + 10, k.position.y - 30, 4, 10)   # a block at y - 30..-20, 10..14 px ahead
	k.is_solid = func(p: Vector2) -> bool: return wall.has_point(p)
	k.floor_below = func(_p: Vector2, _l: float) -> bool: return true
	k.walk_dir = 1
	_check("wall 25 px up within 15 px ahead stops the walk", not k._walkable())
	var low := Rect2(k.position.x + 14, k.position.y - 10, 4, 8)   # low block at y - 8: the old probe point, below the ray
	k.is_solid = func(p: Vector2) -> bool: return low.has_point(p)
	_check("low block below the ray does not stop it", k._walkable())
	k.queue_free()
	print("DONE fails=", fails)
	quit(1 if fails else 0)
