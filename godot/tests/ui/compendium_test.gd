# Headless test: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/ui/compendium_test.gd
# Compendiums (M3/06): the kill counter (B+0x3700) and held-once bits make rows appear; Monster rows are ??? until killed; Item rows only for
# items held at least once; page fields (drop names / rates hidden until known); the Grimoire opens both screens and B returns.
extends SceneTree
var fails := 0

func _eq(name: String, got, want) -> void:
	var ok = got == want
	if not ok:
		fails += 1
	print("PASS " if ok else "FAIL ", name, "" if ok else "  got %s want %s" % [str(got), str(want)])

func _id(kind: int, name: String) -> int:
	var t := ItemCatalog.table(kind)
	for i in t.size():
		if t[i].name == name:
			return ItemCatalog.THRESHOLDS[kind - 1] + i
	return -1

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	var s := SaveData.new_game()
	_eq("counter starts at 0", s.monster_kills(0), 0)
	s.add_monster_kill(0)
	s.add_monster_kill(0)
	_eq("counter +1 per kill", s.monster_kills(0), 2)
	s._w32(SaveData.O_MONSTER_KILLS + 4 * 5, 999999)
	s.add_monster_kill(5)
	_eq("counter clamps at 999 999", s.monster_kills(5), 999999)
	s._w32(SaveData.O_MONSTER_KILLS + 4 * 5, 0)
	_eq("round trip through the file bytes", SaveData.from_bytes(s.to_bytes()).monster_kills(0), 2)
	var rec: Dictionary = {}
	var entries := MonsterCompendium.bestiary()
	_eq("51 bestiary entries", entries.size(), 51)
	for r in entries:
		if r.name == "zombi":
			rec = r
	_eq("zombie record index 0, No. 1", [int(rec.index), int(rec.o4e)], [0, 1])
	var c := MonsterCompendium.create(s)
	root.add_child(c)
	await process_frame
	_eq("51 rows", c.list.rows.size(), 51)
	_eq("Zombie row shown after a kill", c.list.rows[0].text, "Zombie")
	_eq("others are ???", c.list.rows.slice(1).all(func(r): return r.text == "???"), true)
	var s2 := SaveData.new_game()
	var c2 := MonsterCompendium.create(s2)
	root.add_child(c2)
	await process_frame
	_eq("no kills: every row ???", c2.list.rows.all(func(r): return r.text == "???"), true)
	var f0 := c2.fields(rec)
	_eq("unknown page fields", [f0.score, f0.kills, f0.soul, f0.common_name, f0.common_rate], ["???", "???", "???.??%", "???", "???.??%"])
	s2.add_monster_kill(0)
	var f1 := c2.fields(rec)
	_eq("killed: score, kills, name", [f1.score, f1.kills, f1.name, f1.no], ["50", "1", "Zombie", "No. 1"])
	_eq("soul rate stays hidden until the soul is owned", f1.soul, "???.??%")
	_eq("common drop still hidden until held once", [f1.common_name, f1.common_rate], ["???", "???.??%"])
	var drop := MonsterCompendium.ref_id(rec, "o1c", "o1e")
	var soul := MonsterCompendium.ref_id(rec, "o24", "o26")
	_eq("zombie drops id 750, soul 1678", [drop, soul], [750, 1678])
	s2.acquire(drop, 1)
	s2.acquire(soul, 1)
	var f2 := c2.fields(rec)
	_eq("common drop name and rate (rate + LCK 5, 4.50 %)", [f2.common_name, f2.common_rate], [ItemDef.of(drop).item_name, "  4.50%"])
	_eq("soul rate once owned (2.0 %)", f2.soul, "  2.00%")
	_eq("rare slot id 0 shows --------", f2.rare_name, "--------")
	# the stage hook: a dead enemy bumps its EnemyParam counter
	var sess := StageSession.new()
	sess.save = s2
	var stub := GDScript.new()
	stub.source_code = "extends Node2D\nvar stats := {\"record\": {\"index\": 7, \"o18\": 0, \"o1a\": 10}}\n"
	stub.reload()
	sess._on_enemy_died(stub.new())
	_eq("enemy death bumps counter 7", s2.monster_kills(7), 1)
	# item compendium
	var s3 := SaveData.new_game()
	var potion := _id(13, "Potion")
	var gl := _id(4, "Glasses")
	var ic := ItemCompendium.create(s3)
	root.add_child(ic)
	await process_frame
	var names := func(): return ic.list.rows.map(func(r): return r.text)
	_eq("fresh save: Weapons tab lists the start weapon only", names.call(), ["Axe"])
	ic.set_tab(2)
	_eq("Head tab empty before any head item", names.call(), [])
	ic.set_tab(7)
	_eq("Items tab empty", names.call(), [])
	s3.acquire(potion, 1)
	s3.acquire(gl, 1)
	ic.set_tab(7)
	_eq("a pickup makes the Potion appear", names.call(), ["Potion"])
	ic.set_tab(2)
	_eq("Glasses appear on Head", names.call(), ["Glasses"])
	s3.acquire(potion, -1)
	ic.set_tab(7)
	_eq("used-up item stays listed (bit 0x1 never clears)", names.call(), ["Potion"])
	ic.set_tab(3)
	_eq("Tailcoat in Chest", names.call(), ["Tailcoat"])
	ic.set_tab(1)
	_eq("Skills tab lists the Skeleton soul", names.call(), ["Skeleton"])
	_eq("stat block: Glasses DEF", ItemCompendium.stat_block(ItemDef.of(gl)).DEF, ItemDef.of(gl).guard_def())
	# Grimoire opens both screens, B returns
	var g := Grimoire.create(s3, false)
	root.add_child(g)
	await process_frame
	g.list.confirmed.emit(3)
	await process_frame
	_eq("Monster Compendium opens in the Grimoire", [g.compendium is MonsterCompendium, g.list.active], [true, false])
	g.compendium.list.handle("menu_cancel")
	await process_frame
	_eq("B returns to the Grimoire list", [g.compendium, g.list.active], [null, true])
	g.list.confirmed.emit(4)
	await process_frame
	_eq("Item Compendium opens", g.compendium is ItemCompendium, true)
	print("FAILS: ", fails)
	quit(fails)
