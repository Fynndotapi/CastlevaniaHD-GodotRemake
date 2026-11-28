# Headless test: godot --headless --path godot --script res://tests/items/gergoth_boss_chest_test.gd
# Roadmap M7/06: the boss chest after Gergoth (stage 00_00, type 4) and its boss soul: roll pool, given once, soul level in the save,
# no second opening, stage clear marks chapter 1 cleared (SaveData.record_result, same call as main.gd).
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	GameInput.setup()
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var p := Player.new()
	p.hit = hit
	p.position = Vector2(400, 400)
	root.add_child(p)
	p.set_physics_process(false)
	var sv := SaveData.new_game()
	p.set("save", sv)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [p])
	var c: GimmickChest = so.boss_chest
	_check("boss chest found (type 4)", c != null and c.type == GimmickChest.BOSS)
	if c == null:
		quit(1)
		return
	_check("real boss placed, chest dormant until he dies", so.boss != null and c.dormant)

	# pool: Soma (kind 1)
	var pl: Array = c.pool(1)
	var entries: Array = pl[0]
	var weighted: int = pl[1]
	print("boss chest pool: %d weighted + %d group items" % [weighted, entries.size() - weighted])
	for e in entries.slice(0, 12):
		var d := ItemDef.of(e[0])
		print("    ", e[0], " w=", e[1], " ", d.item_name if d else Pickup.GOLD.get(e[0], "?"))
	var souls := entries.filter(func(e): return GimmickChest.category(e[0]) == 6 and e[1] > 0)
	_check("pool holds the Gergoth soul 1652 at weight 800", souls.any(func(e): return e[0] == 1652 and e[1] == 800), str(souls))
	_check("every pool entry is allowed for Soma", entries.all(func(e): return GimmickChest.allowed(e[0], 1)))
	_check("pool is not the 2000G fallback", not (entries.size() == 1 and entries[0][0] == GimmickChest.FALLBACK_ITEM))
	c.rng.seed = 99
	var got := {}
	for i in 5000:
		var id := c.roll(1, 0, 0, 0)
		got[id] = got.get(id, 0) + 1
	_check("rolls stay inside the pool", got.keys().all(func(id): return entries.any(func(e): return e[0] == id)), str(got.keys()))
	_check("Gergoth soul is rolled, not guaranteed (V 2026-10-24 random)", got.get(1652, 0) > 0 and got.get(1652, 0) < 5000, str(got.get(1652, 0)))
	var other: bool = got.size() > 1
	_check("pool offers more than one outcome", other, str(got.size()))

	# open once
	var opens := [0]
	c.chest_opened.connect(func(_c, _p, _id): opens[0] += 1)
	c.set_dormant(false)
	p.position = c.position
	var items_before := sv.owned_list().size()
	c.rng.seed = 5
	var ok1 := c.try_open(p)
	var id := c.item
	_check("the item waits for the open anim (state 6)", c.state == GimmickChest.S_OPENING and sv.owned_list().size() == items_before or Pickup.GOLD.has(id) or Pickup.HEART_MP.has(id))
	c.step(5.0)
	var n_after := sv.owned_list().size()
	_check("opens once", ok1 and c.opened and opens[0] == 1)
	_check("a second press cannot open it again", not c.try_open(p) and opens[0] == 1 and c.item == id)
	_check("pool item given exactly once", Pickup.GOLD.has(id) or Pickup.HEART_MP.has(id) or (sv.count(id) == 1 and n_after == items_before + 1), "id %d count %d" % [id, sv.count(id)])

	# the Gergoth soul: forced result, goes to the save as soul level 1 and is marked seen / owned
	var c2 := GimmickChest.new()
	c2.type = GimmickChest.BOSS
	c2._give(p, 1652)
	var sid := int(ItemCatalog.row(1652).id)
	var ss := SomaSouls.new()
	ss.save = sv
	_check("soul 1652 in the save: level 1, seen, owned once", ss.level_of(sid) == 1 and sv.seen(1652) and sv.owned_once(1652), str(ss.level_of(sid)))
	c2._give(p, 1652)
	_check("a second copy raises the soul level (no duplicate-soul rule traced)", ss.level_of(sid) == 2, str(ss.level_of(sid)))

	# stage clear through the chest, then the records (main.gd finished handler)
	var pd := PlayerDamage.new()
	p.add_child(pd)
	pd.setup(p, so)
	pd.set_physics_process(false)
	p.damage = pd
	var hud := Hud.create([p])
	root.add_child(hud)
	var session := StageSession.new()
	root.add_child(session)
	session.setup(p, so, hud)
	var fin := [99]
	session.finished.connect(func(code): fin[0] = code)
	var c3: GimmickChest = so.boss_chest
	c3.opened = false
	c3.state = GimmickChest.S_CLOSED
	c3.dormant = false
	if c3.boss_chest_opened.get_connections().is_empty():
		session.hook_chests([c3])
	var sv2 := SaveData.new_game()
	_check("chapter 1 not cleared before", not sv2.cleared(1, false))
	p.set("save", sv2)
	_check("boss chest opens", c3.try_open(p))
	_check("stage result 1 (clear)", session.result == 1, str(session.result))
	sv2.record_result(1, false, session.result, session.total(), 6000)
	_check("chapter 1 cleared flag set on Normal, not on Hard", sv2.cleared(1, false) and not sv2.cleared(1, true))
	_check("chapter 2 opens through the flag", sv2.chapter_open(2, false))
	# saved and reloaded
	var tmp := OS.get_temp_dir().path_join("gergoth_boss_chest_test.sav")
	_check("save writes", sv2.write_file(tmp))
	var back := SaveData.load_file(tmp)
	_check("cleared flag survives a reload", back != null and back.cleared(1, false))
	DirAccess.remove_absolute(tmp)
	print("DONE fails=", fails)
	quit(1 if fails else 0)
