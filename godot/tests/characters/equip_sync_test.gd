# Headless: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/characters/equip_sync_test.gd
# The saved equipment applies to the live Soma at stage start (DebugInventory.create, as main.gd does it), and the stat totals
# (base + equipment + enchant soul, GrimoireStats) reach combat: STR -> weapon ATK, CON -> DEF, LCK -> drops, INT -> soul damage.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	GameInput.setup()
	var save := SaveData.new_game()
	SaveData.set_current(save)
	# Minotaur soul (soulset 60, STR up, class 3) absorbed 3 times -> level 3 -> STR + 3; equipped in the enchant slot (word 13)
	for i in 3:
		save.acquire(SomaSouls.item_id(60), 1)
	save.set_equip(SaveData.SOMA, 13, SomaSouls.item_id(60))
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [p])
	var atk := SomaAttack.new()
	p.add_child(atk)
	atk.setup_default(p, so)
	p.attack = atk
	var soul := SomaSoulAttack.new()
	p.add_child(soul)
	soul.setup(p, so, [], atk)
	soul.souls.save = save
	p.soul = soul
	DebugInventory.model = null
	var menu := DebugInventory.create(soul.souls, p)   # main.gd: per stage load
	root.add_child(menu)
	var st := GrimoireStats.compute(save, SaveData.SOMA)
	_check("enchant soul applied at stage start (no --debug)", soul.souls.enchant == 60)
	_check("Grimoire STR = 5 + 3 (Minotaur level 3)", st.STR == 8, str(st.STR))
	_check("live STR = Grimoire STR", absf(atk.strength - float(st.STR)) < 0.001, "%.1f" % atk.strength)
	_check("live CON / MND / LCK = Grimoire totals", absf(p.con + p.con_bonus - st.CON) < 0.001 and absf(p.mnd + p.mnd_bonus - st.MND) < 0.001 and absf(p.lck + p.lck_bonus - st.LCK) < 0.001)
	_check("live INT = Grimoire INT", absf(soul.intel() - float(st.INT)) < 0.001)
	_check("start weapon kept (Axe)", atk.hand_defs[0] != null)
	print("DONE fails=", fails)
	quit(1 if fails else 0)
