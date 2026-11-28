# Headless test: godot --headless --path godot --script res://tests/stage/stage_empty_stages_load_test.gd
# Every empty stage (StageObjects.EMPTY_STAGES, roadmap M4/01..05): lobby mapping, BGM, spawn on a floor, no enemies, debug boss chest on a floor by the spawn that clears the stage.
extends SceneTree
var fails := 0
const CHAPTERS := {"00_04": 7, "00_03": 8, "00_09": 9, "00_10": 10}   # 7-11 = DLC (docs/DLC.md, roadmap M4/06..07)

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	GameInput.setup()
	for id in StageObjects.EMPTY_STAGES:   # empty since 2026-11-06: nothing to check until a stage is made map-only again
		_one(id)
	_check("every empty stage has a chapter row", StageObjects.EMPTY_STAGES.all(func(i): return CHAPTERS.has(i)))
	print("DONE fails=", fails)
	quit(1 if fails else 0)

func _one(id: String) -> void:
	var t := id + " "
	_check(t + "chapter mapping", LevelRegistry.stage_of(CHAPTERS[id]) == id)
	_check(t + "BGM cue", StageBgm.cue(id) != "", StageBgm.cue(id))
	var hit := StageHit.load_bin("res://assets/stage%s/stage%s_hit.bin" % [id, id])
	_check(t + "grid loaded", hit != null and hit.w > 0 and hit.h > 0, "%dx%d" % [hit.w, hit.h])
	for f in ["bg", "fg"]:
		_check(t + f + " picture", ResourceLoader.exists("res://assets/stage%s/stage%s_%s.png" % [id, id, f]))
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, id, [p])
	var sp := so.start_point(0)
	_check(t + "start point present", sp != Vector2.INF, str(sp))
	var fy := so.debug_chest_floor(int(sp.x), int(sp.y))   # same search as main._stage_spawn
	_check(t + "spawn on a floor", fy >= 0, "raw %s floor y %d" % [sp, fy])
	sp.y = fy
	_check(t + "spawn body not inside solid", not hit.solid(int(sp.x), int(sp.y) - 1) and not hit.solid(int(sp.x), int(sp.y) - 40))
	var boss_only := StageObjects.BOSS_ONLY_STAGES.has(id)   # 00_04: Astarte is built, her set.dat entry is the only enemy (docs/enemies/asyu.md)
	if boss_only:
		_check(t + "only the boss", so.enemy_count == 1 and so.static_enemies.size() == 1 and so.boss is EnemyAsyu and so.zones.is_empty())
	else:
		_check(t + "no enemies", so.enemy_count == 0 and so.static_enemies.is_empty() and so.zones.is_empty())
	_check(t + "no candles / doors / movers", so.candles.is_empty() and so.boss_doors.is_empty() and so.movers.is_empty() and so.pickups.is_empty())
	var c: GimmickChest = so.boss_chest
	_check(t + "boss chest exists", c != null and c.type == GimmickChest.BOSS)
	if c == null:
		return
	_check(t + "boss chest next to spawn", absf(c.position.x - sp.x) <= 96.0 and absf(c.position.y - sp.y) <= 8.0, "%s vs %s" % [c.position, sp])
	var cx := int(c.position.x); var cy := int(c.position.y)
	_check(t + "boss chest on a floor", hit.type_at(cx >> 4, (cy - 1) >> 4) == 0 and hit.type_at(cx >> 4, cy >> 4) != 0, "%s" % c.position)
	_check(t + "boss chest not in solid", not hit.solid(cx, cy - 8))
	if boss_only:
		_check(t + "boss chest dormant until the boss is removed", c.dormant)
	else:
		_check(t + "boss chest visible, not dormant", c.visible and not c.dormant)
	_check(t + "only one chest", so.get_children().filter(func(n): return n is GimmickChest).size() == 1)
	var hud := Hud.create([p])
	root.add_child(hud)
	var session := StageSession.new()
	root.add_child(session)
	session.setup(p, so, hud)
	if c.boss_chest_opened.get_connections().is_empty():
		session.hook_chests([c])
	if boss_only:   # the boss is removed (death chain done): the chest wakes
		so.boss.removed = true
		so._physics_process(0.016)
		_check(t + "chest wakes when the boss is removed", not c.dormant)
	p.position = c.position
	_check(t + "chest opens, stage clear", c.try_open(p) and session.result == 1, str(session.result))
