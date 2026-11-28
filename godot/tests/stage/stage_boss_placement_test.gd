# Headless test: godot --headless --path godot --script res://tests/stage/stage_boss_placement_test.gd
# V 2026-11-13: every stage with a boss in set.dat places it (no skip_boss), keeps the real boss chest dormant until every boss is done, and has a
# debug end chest before the arena (stage/debug_end_chest.gd, a debug tool) that ends the stage like the real one (00_11: DLL_Ryukotsu is its boss, docs/stages/00_11.md).
extends SceneTree
var fails := 0
const BOSS_OF := {"00_00": "fafni", "00_01": "puppet", "00_02": "last", "00_03": "DLL_Region", "00_04": "asyu", "00_05": "brau", "00_07": "death", "00_08": "x1dr00", "00_09": "DLL_PsBeel", "00_10": "DLL_FcDracula", "00_11": "DLL_Ryukotsu"}

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	GameInput.setup()
	_check("default = real bosses", not StageObjects.skip_boss and StageObjects.debug_end_chest)
	for id in BOSS_OF:
		await _one(id, BOSS_OF[id])
	print("DONE fails=", fails)
	quit(1 if fails else 0)

func _setup(id: String) -> Array:
	var hit := StageHit.load_bin("res://assets/%s/stage%s_hit.bin" % ["stage00" if id == "00_00" else "stage" + id, id])
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, id, [p])
	var session := StageSession.new()
	root.add_child(session)
	var hud := Hud.create([p])
	root.add_child(hud)
	var pd := PlayerDamage.new()
	p.add_child(pd)
	pd.setup(p, so)
	pd.set_physics_process(false)
	p.damage = pd
	session.setup(p, so, hud)
	for c in [so.boss_chest, so.debug_chest]:
		if c != null and c.boss_chest_opened.get_connections().is_empty():   # the tree is not running yet inside _init
			session.hook_chests([c])
	return [hit, p, so, session]

func _one(id: String, boss_name: String) -> void:
	var t := id + " "
	var r := _setup(id)
	var hit: StageHit = r[0]
	var p: Player = r[1]
	var so: StageObjects = r[2]
	var session: StageSession = r[3]
	_check(t + "real boss placed (" + boss_name + ")", so.boss != null and so.boss.get_meta("set_name") == boss_name and so.static_enemies.has(so.boss) and not so.boss_skipped)
	_check(t + "real boss chest dormant while the boss lives", so.boss_chest != null and so.boss_chest.dormant)
	var c: GimmickChest = so.debug_chest
	_check(t + "debug end chest placed", c != null and c.type == GimmickChest.BOSS and c.get_meta("debug_tool", false) and not c.dormant)
	if c == null:
		return
	var cx := int(c.position.x)
	var cy := int(c.position.y)
	_check(t + "on a floor (free above, solid or one-way below)", hit.type_at(cx >> 4, (cy - 1) >> 4) == 0 and DebugEndChest.standable(hit, cx >> 4, (cy - 1) >> 4), str(c.position))
	_check(t + "before the arena: not on the boss", c.position.distance_to(so.boss.position) >= 160.0, str(c.position.distance_to(so.boss.position)))
	p.position = c.position + Vector2(0, -1)
	p.fx = p.position.x
	p.fy = p.position.y
	await physics_frame
	_check(t + "opens, stage clear (result 1) without killing the boss", c.try_open(p) and session.result == 1 and not so.boss.removed, str(session.result))
