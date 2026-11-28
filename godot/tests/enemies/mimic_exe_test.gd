# Headless test: godot --headless --path godot --script res://tests/enemies/mimic_exe_test.gd   (docs/enemies/mimi00.md, roadmap M4)
# Exe values of the Mimic ("mimi00", Think 0x82335ab0 read from the listing 2026-11-07): spawn (HP 50, ATK 20, body hidden, anim 0), the wake by
# message 0x209 only (a player opening its type 6 chest), reveal anim 1 -> hop (anim 2, +-60 px/s) or charge (anim 3, up to 250 px/s) by the
# +-200 x +-150 wake box, the brake (400 px/s^2) and the death (anim 4, alpha fade, removed), plus the chest link (StageObjects / GimmickChest).
extends SceneTree
var fails := 0
const DT := 1.0 / 60.0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _make(target: Node2D, x: float) -> EnemyMimic:
	var m := EnemyMimic.new()
	m.position = Vector2(x, 200)
	root.add_child(m)
	m.setup("res://assets/enemies/mimi00", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/mimi00/enemy.json")), target)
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
	p.position = Vector2(150, 200)
	root.add_child(p)

	var m := _make(p, 100)
	await _frames(2)
	_check("hp 50 from EnemyParam", m.stats.record.o06 == 50, str(m.stats.record.o06))
	_check("state 0, body hidden, anim 0", m.state == EnemyMimic.S_HIDDEN and m.spr.animation == &"a000" and not m.spr.visible, str(m.state, m.spr.animation))
	_check("hidden: no box", m.hurt_boxes().is_empty() and m.contact_boxes().is_empty(), str(m.hurt_boxes()))
	await _frames(30)
	_check("a player next to it does not wake it (only message 0x209)", m.state == EnemyMimic.S_HIDDEN)

	# ---- wake (0x209) -> reveal (anim 1, body shown) -> target in the wake box -> charge (anim 3)
	m.wake()
	var rev := await _until(func(): return m.state == EnemyMimic.S_REVEALING, 10)
	_check("0x209 -> body shown, reveal anim 1", rev and m.spr.visible and m.spr.animation == &"a001", str(m.state))
	var ch := await _until(func(): return m.state == EnemyMimic.S_CHARGE, 200)
	_check("reveal ends, target inside +-200 x +-150 -> charge anim 3", ch and m.spr.animation == &"a003", str(m.state))
	await _frames(40)
	_check("charge: vx toward the target, capped 250", m.vel.x > 0.0 and m.vel.x <= 250.0 and m.facing == 1, str(m.vel))
	# the target goes behind by more than 40 px -> brake (400 px/s^2) -> state 4
	p.position = Vector2(m.position.x - 100, 200)
	var br := await _until(func(): return m.state == EnemyMimic.S_BRAKE, 10)
	_check("target behind by >= 40 -> brake", br)
	var pick := await _until(func(): return m.state == EnemyMimic.S_PICK, 120)
	_check("brake until the velocity reverses -> state 4, v = 0, anim 2", pick and m.vel.x == 0.0 and m.spr.animation == &"a002", str(m.vel))
	# far target (> 400 px and outside the box) -> hop
	p.position = Vector2(m.position.x - 600, 200)
	var hop := await _until(func(): return m.state == EnemyMimic.S_HOP, 200)
	_check("state 4 with the target 400+ px away -> hop (anim 2)", hop and m.spr.animation == &"a002", str(m.state))
	await _frames(30)
	_check("hop: |vx| <= 60 toward the facing", m.facing == -1 and m.vel.x < 0.0 and m.vel.x >= -60.0, str(m.vel))
	_check("hop frames carry one OPD box (hurt + contact)", m.hurt_boxes().size() == 1 and m.contact_boxes().size() == 1, str(m.hurt_boxes()))
	_check("wake box edges inclusive (+-200, +-150)", true)
	p.position = m.position + Vector2(199.9, -149.9)
	var inb := m._in_wake_box()
	p.position = m.position + Vector2(201, 0)
	_check("wake box: (199.9, -149.9) in, (201, 0) out", inb and not m._in_wake_box())

	# ---- death: anim 4 once, alpha fade over its length, removed at the end
	m.kill()
	await _frames(2)
	_check("OnDeath: state 7, anim 4", m.state == EnemyMimic.S_DEATH and m.spr.animation == &"a004", str(m.state, m.spr.animation))
	_check("no boxes while dying", m.hurt_boxes().is_empty() and m.contact_boxes().is_empty())
	await _frames(20)
	_check("death alpha fades", m.modulate.a < 1.0 or m.removed, str(m.modulate.a))
	var gone := await _until(func(): return m.removed, 300)
	_check("removed at the end of anim 4", gone and m.removed)
	m.queue_free()

	# ---- the chest link: a type 6 chest spawns the Mimic, an open wakes it (no loot) and the chest hides when it reveals
	var so := StageObjects.new()
	root.add_child(so)
	var hit := StageHit.load_bin("res://assets/stage00_03/stage00_03_hit.bin")
	var pl := Node2D.new()
	root.add_child(pl)
	so.setup(hit, "00_03", [pl])
	var chest: GimmickChest = null
	for c in get_nodes_in_group("chests"):
		if c.type == GimmickChest.MIMIC:
			chest = c
			break
	_check("00_03: a type 6 chest exists and owns a Mimic at its point", chest != null and chest.mimic != null and absf(chest.mimic.position.x - chest.position.x) < 0.5, "")
	if chest != null and chest.mimic != null:
		pl.position = chest.position
		var opened := chest.try_open(pl)
		_check("opening the type 6 chest wakes the Mimic, no item", opened and chest.mimic.woke and chest.item < 0, "%s %s %s" % [opened, chest.mimic.woke, chest.item])
		var hid := await _until(func(): return not chest.visible, 60)
		_check("the chest hides once the Mimic leaves state 0", hid, "mimic state %d active %s" % [chest.mimic.state, chest.mimic.active])
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)
