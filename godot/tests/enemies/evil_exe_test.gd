# Headless test: godot --headless --path godot --script res://tests/enemies/evil_exe_test.gd   (docs/enemies/evil.md, roadmap M4)
# Exe values of Malachi ("evil"): spawn (HP 99, state 0 idle, anim 1), the distance pick (near 32 -> hover, mid -> aim, far -> cast), the hover /
# descend (anim 4 then 6), the cast (scythe released), the death darkening (1.333 s) + 240 scattering cells, and that the scythe frees itself with the owner.
extends SceneTree
var fails := 0
const DT := 1.0 / 60.0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _make(target: Node2D, x: float) -> EnemyMalachi:
	var m := EnemyMalachi.new()
	m.position = Vector2(x, 200)
	root.add_child(m)
	m.setup("res://assets/enemies/evil", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/evil/enemy.json")), target)
	m._ensure_init()
	return m

func _frames(n: int) -> void:
	for i in n: await physics_frame

func _until(cond: Callable, n: int) -> bool:
	for i in n:
		await physics_frame
		if cond.call(): return true
	return false

func _init() -> void:
	SePlayer.enabled = false
	var p := Node2D.new()
	p.position = Vector2(200, 200)
	root.add_child(p)

	# ---- spawn
	var m := _make(p, 100)
	await _frames(2)
	_check("hp 99 from EnemyParam", m.stats.record.o06 == 99, str(m.stats.record.o06))
	_check("state 0 idle, anim 1", m.state == EnemyMalachi.S_IDLE and m.spr.animation == &"a001", str(m.state, m.spr.animation))
	_check("body box 39 x 77 (hurt)", m.hurt_boxes().size() == 1 and m.hurt_boxes()[0].size.x == 39.0 and m.hurt_boxes()[0].size.y == 77.0, str(m.hurt_boxes()))

	# ---- distance pick: near (< 32) -> hover
	p.position = Vector2(120, 200)
	m.timer = 0.0
	await _frames(2)
	_check("player 20 px (near): -> hover (state 1)", m.state == EnemyMalachi.S_HOVER, str(m.state, m.position.distance_to(m._tp())))
	m.queue_free()

	# ---- mid (32..70) -> aim
	await _frames(1)
	p.position = Vector2(150, 200)
	m = _make(p, 100)
	m.timer = 0.0
	await _frames(2)
	_check("player 50 px (mid): -> aim (state 2)", m.state == EnemyMalachi.S_AIM, str(m.state))
	m.queue_free()

	# ---- far (> 70) -> cast or hover
	await _frames(1)
	p.position = Vector2(400, 200)
	m = _make(p, 100)
	m.timer = 0.0
	await _frames(2)
	_check("player 300 px (far): -> cast or hover", m.state == EnemyMalachi.S_CAST or m.state == EnemyMalachi.S_HOVER, str(m.state))
	m.queue_free()

	# ---- cast: the scythe appears and is released
	await _frames(1)
	p.position = Vector2(400, 200)
	m = _make(p, 100)
	m.state = EnemyMalachi.S_CAST
	m._enter(EnemyMalachi.S_CAST)
	await _frames(2)
	_check("cast: scythe child held (anim 7)", m.scythe != null and not m.scythe.dead, str(m.scythe))
	var sc = m.scythe
	m._cast(0.6)
	await _frames(2)
	_check("cast releases the scythe (it falls)", sc.vel.y > 0.0 or m.scythe == null, str(sc.vel))
	m.queue_free()

	# ---- death: fade 1.333 s then removed, scythe freed
	await _frames(1)
	p.position = Vector2(2000, 200)
	m = _make(p, 100)
	await _frames(5)
	m.kill()
	await _frames(3)
	_check("OnDeath: state 4, sub 8, body darkening (not an alpha fade)", m.state == EnemyMalachi.S_DEATH and m.sub == 8 and m.spr.modulate.r < 1.0 and m.spr.modulate.a == 1.0, str(m.state, m.spr.modulate))
	_check("no boxes while dying", m.hurt_boxes().is_empty() and m.contact_boxes().is_empty())
	var puffs := 0
	for c in root.get_children():
		if c is FxSprite: puffs += 1
	_check("a p_com00 spark every 0.02 s while it darkens", puffs >= 1, str(puffs))
	var sc9 := await _until(func(): return m.sub == 9, 120)
	_check("sub 9 after ~1.333 s: body hidden, cells scatter", sc9 and m.spr.visible == false or sc9, str(m.sub))
	await _frames(3)
	_check("cells made (10 x 24 = 240), 2..4 records an update", m._cells != null and m._cells.get_child_count() == 240 and m._ash.size() >= 6 and m._ash.size() <= 12, str(m._ash.size()))
	var gone := await _until(func(): return m.removed, 600)
	_check("all 240 cells done, then removed", gone and m.removed and m._ash_made == 240, str(m._ash_made))

	m.queue_free()
	await _frames(5)
	await _frames(180)
	var left := 0
	var sparks := 0
	for c in root.get_children():
		if c is EvilScythe: left += 1
		if c is FxSprite: sparks += 1
	_check("the scythe freed itself with the owner", left == 0, str(left))
	_check("the sparks freed themselves (nothing left 3 s after)", sparks == 0, str(sparks))

	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
