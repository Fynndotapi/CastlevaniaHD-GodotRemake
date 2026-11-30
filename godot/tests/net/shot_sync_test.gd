# Headless test: godot --headless --path godot --script res://tests/net/shot_sync_test.gd
# Enemy shots online (roadmap M5/29): 2 peers on 00_01. A shot an enemy spawns on the host (spawn_shot wiring) is built on the client (same class, same
# variables, on its damage list), follows the host's position, is removed with the host's; the client's own PlayerDamage takes the hit it sees.
extends SceneTree
var fails := 0
var port := 24990
func _ok(name: String, ok: bool, info := "") -> void:
	if not ok:
		fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _wait(cond: Callable, max_s := 4.0) -> bool:
	var t := 0.0
	while not cond.call():
		if t > max_s:
			return false
		await physics_frame
		t += 1.0 / 60.0
	return true

func _node(nm: String) -> NetSession:
	var side := Node2D.new()
	side.name = nm
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), side.get_path())
	var n := NetSession.new()
	n.my_name = nm
	side.add_child(n)
	return n

func _init() -> void:
	GameInput.setup()
	await process_frame
	port += 1
	var t := [_node("H"), _node("C")]
	t[0].char_id = 1
	t[0].host_lobby({"max": 2, "hard": false, "chapter": 2}, port)
	t[1].char_id = 2
	t[1].join_lobby("127.0.0.1", port)
	await _wait(func(): return t[0].roster.size() == 2 and t[1].in_team)
	t[0].finalize()
	await _wait(func(): return t.all(func(x): return x.state == NetSession.State.FINALIZED))
	for x in t:
		x.set_ready(true)
	await _wait(func(): return t[0].all_ready())
	t[0].try_start()
	await _wait(func(): return t.all(func(x): return x.started))
	var ld := []
	for n in t:
		var specs := []
		for r in n.roster:
			specs.append({"char": int(r[NetSession.R_CHAR]), "color": 0})
		seed(n.start_seed)
		var l := StageLoader.new()
		l.build(n.get_parent(), "00_01", specs, n.local_slot)
		n.attach(l.players, l.objs, l.session, l.chests())
		ld.append(l)
	var o0: StageObjects = ld[0].objs
	var o1: StageObjects = ld[1].objs
	# a host enemy with the shot wiring
	var owner_e: EnemyBase = null
	for e in o0.all_enemies():
		if "spawn_shot" in e and e.spawn_shot.is_valid():
			owner_e = e
			break
	_ok("the stage has an enemy with spawn_shot", owner_e != null)
	var spot: Vector2 = ld[1].players[1].position + Vector2(300, -20)
	var b := EnemyGunmanBullet.make(spot, 1, 12.0)
	b.vel = Vector2.ZERO   # hold it still so positions can be compared
	owner_e.spawn_shot.call(b)
	var sid: int = o0.shots.back().id
	_ok("the host tracks the shot", o0.shots.size() >= 1)
	_ok("the client builds the same class on its damage list", await _wait(func(): return o1.net_shots.has(sid) and o1.bones.has(o1.net_shots[sid]), 2.0))
	var cs: Node = o1.net_shots.get(sid)
	_ok("same variables (atk, flags, harmful)", cs != null and cs.atk == 12.0 and cs.harmful and cs.flags == b.flags)
	# the host moves it; the client's copy follows
	b.position += Vector2(80, 0)
	_ok("the client's shot follows the host's position", await _wait(func(): return cs != null and absf(cs.position.x - b.position.x) < 1.0, 2.0))
	# M5/34: what the shot's script does to its body sprite (the client's runs no script) reaches the client
	var bone := EnemyBone.new()
	bone.position = spot + Vector2(0, -40)
	bone.atk = 5.0
	owner_e.spawn_shot.call(bone)
	bone.set_physics_process(false)   # hold it: the test sets what its script would
	var bid: int = o0.shots.back().id
	await _wait(func(): return o1.net_shots.has(bid), 2.0)
	var cb = o1.net_shots.get(bid)
	bone.spr.rotation = 1.25
	bone.spr.modulate = Color(1, 1, 1, 0.5)
	bone.spr.flip_h = true
	bone.modulate = Color(1, 0.5, 0.5, 1)
	_ok("the bone's sprite spin / fade / flip and node modulate reach the client", await _wait(func():
		var c = cb.get("spr") if is_instance_valid(cb) else null
		return c != null and absf(c.rotation - 1.25) < 0.001 and absf(c.modulate.a - 0.5) < 0.01 and c.flip_h and absf(cb.modulate.g - 0.5) < 0.01, 2.0))
	bone.queue_free()
	# the client's own player takes the hit it sees
	var p: Player = ld[1].players[1]
	var hp0: float = p.hp
	p.damage.set_physics_process(true)
	b.position = p.position + Vector2(0, -20)
	await _wait(func(): return false, 0.5)
	_ok("the client's player takes the shot's hit on its own console", p.hp < hp0, str(p.hp))
	# the host removes it; the client's goes too
	b.queue_free()
	_ok("the host's shot gone: the client's is removed and off the damage list", await _wait(func(): return not o1.net_shots.has(sid) and not o1.bones.has(cs), 2.0))
	for n in t:
		n.shutdown()
	print("shot_sync_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
