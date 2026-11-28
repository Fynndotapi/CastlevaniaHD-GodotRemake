# Headless test: godot --headless --path godot --script res://tests/items/alucard_spell_loot_test.gd
# Roadmap M2/06: how Alucard can obtain spells in chapter 1. Prints what chapter 1 chests / hidden spots give as dark magic, whether the hidden-spot special
# items (7326 Dark Metamorphosis, 7328 Hellfire: specialset, category 14) land in the save and can be equipped, and whether a dark magic item (1851..1855)
# put on a B slot reaches AlucardSpells. Findings: CHARACTERS.md "Alucard spells" ("How Alucard gets spells").
extends SceneTree
var fails := 0
const KIND := 2   # character kind of Alucard for the chest pool filter (bit kind-1 of the item masks)

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	GameInput.setup()
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	# 1. hidden-spot items are specialset (category 14) items: they land in the save as items
	var save := SaveData.new_game()
	for id in [7326, 7328]:
		save.acquire(id, 1)
		_check("special %d (%s) is in the save" % [id, ItemCatalog.row(id).get("name", "?")], save.count(id) == 1)
	# 2. dark magic rows: Alucard (char 2) may equip 1851 / 1852 / 1853 / 1854 (mask o2a:o2c bit 1), nobody else
	for id in [1851, 1852, 1853, 1854, 1855]:
		var r := ItemCatalog.row(id)
		var mask := (int(r.get("o2a", 0)) << 16) | (int(r.get("o2c", 0)) & 0xffff)
		_check("%s mask allows Alucard (bit 1)" % r.get("name", id), (mask >> 1) & 1 == 1, "mask %x" % mask)
	# 3. a dark magic item in the save's B slot reaches AlucardSpells
	save.set_equip(2, 9, 1853)
	var sp := AlucardSpells.new()
	sp.save = save
	sp.reload_slots()
	_check("equipped Hellfire is in the Up+B slot of AlucardSpells", sp.spells[1] == 1853, str(sp.spells))
	_check("Hellfire is a built spell", 1853 in AlucardSpells.BUILT_SPELLS)
	# 4. chapter 1 chests: dark magic / learning items Alucard can roll
	var data := StageObjects.load_data("00_00")
	var found := {}
	for o in data.get("objects", []):
		if o.name == "treasureBox" and int(o.mode) == 0:
			var c := GimmickChest.new()
			var f: Dictionary = o.fields
			c.type = int(f.type); c.p2 = int(f.p2); c.p3 = int(f.p3); c.pairs = f.pairs
			for e in c.pool(KIND)[0]:
				var cat := GimmickChest.category(e[0])
				if cat == 7 or cat == 8:
					found[e[0]] = int(o.index)
	print("chapter 1 chest items of category dark magic / learning for Alucard: ", found)
	print("DONE fails=", fails)
	quit(1 if fails else 0)
