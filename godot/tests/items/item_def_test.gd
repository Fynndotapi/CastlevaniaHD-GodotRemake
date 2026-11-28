# Headless: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/items/item_def_test.gd
# Item definition layer (ItemDef over ItemCatalog): kind, name, typed fields per kind, equip mask, soul ATK, and the soul equip gate (roadmap M1/13, 38, 61; docs/EQUIPMENT.md, SOULS.md, EQUIP_RULES.md).
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

func _init() -> void:
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/useset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"   # worktree without generated assets (main checkout)

	# No definition for id 0 (empty slot), negative ids, unidentified kinds (1, 2, 10, 11, 14, 16)
	_check("no definition for 0, -1, 1, 7400", ItemDef.of(0) == null and ItemDef.of(-1) == null and ItemDef.of(1) == null and ItemDef.of(7400) == null)

	# Weapon: Soma's start Axe, global 56 = weaponset 5 (EQUIPMENT.md: type 0, attack 200, MP 0; EQUIP_RULES: mask o36 = 1 -> Soma)
	var axe := ItemDef.of(56)
	_check("56 is the Axe weapon", axe != null and axe.item_name == "Axe" and axe.kind_name() == "weapon", str(axe.item_name if axe else ""))
	_check("axe type 9, attack 8, OPD 8, MP 0", axe.weapon_type() == 9 and axe.weapon_attack() == 8 and axe.soma_opd() == 8 and axe.mp_cost() == 0)
	_check("axe: Soma yes, Alucard no", axe.can_equip(1) and not axe.can_equip(2) and axe.equip_mask() == 1)
	_check("weapon has no soul / guard / use fields", axe.soul_type() == -1 and axe.guard_def() == -1 and axe.use_type() == -1)

	# Subweapon: Knife, global 1551 (subweaponset 0): MP 6 (o10, EQUIPMENT.md)
	var knife := ItemDef.of(1551)
	_check("1551 Knife: MP 6, mask o20 = 0x21c", knife != null and knife.item_name == "Knife" and knife.mp_cost() == 6 and knife.equip_mask() == 0x21c)
	_check("knife: Jonathan yes, Soma no", knife.can_equip(3) and not knife.can_equip(1))

	# Armour: Soma's Tailcoat, global 753 = guardset 202 (mask o12 = 1)
	var coat := ItemDef.of(753)
	_check("753 Tailcoat: guard, Soma only", coat != null and coat.item_name == "Tailcoat" and coat.kind_name() == "guard" and coat.can_equip(1) and not coat.can_equip(2))
	_check("guard fields are the raw columns", coat.guard_effect_type() == int(coat.row["o0e"]) and coat.guard_effect_value() == int(coat.row["o2c"]) and coat.guard_def() == int(coat.row["o3c"]))

	# Use items (kind 13 = useset, 2321 + local index): High Potion row 0 (o10 type 0 HP, o12 amount 60; USE_ITEM_EFFECTS.md)
	var hp := ItemDef.of(2321)
	_check("2321 High Potion: HP type 0, amount 60", hp != null and hp.kind == ItemDef.KIND_USE and hp.item_name == "High Potion" and hp.use_type() == 0 and hp.use_amount() == 60, str(hp.use_amount() if hp else ""))
	_check("High Potion: 5 stat values, any character", hp.use_stat_values().size() == 5 and hp.can_equip(1) and hp.can_equip(16))
	# Remedy row 5 = 2326: cure only (type 3), o12 amount 0
	var remedy := ItemDef.of(2326)
	_check("2326 Remedy: cure only (type 3)", remedy != null and remedy.item_name == "Remedy" and remedy.use_type() == 3 and remedy.use_amount() == 0)
	_check("use item: no equip-mask field, not a soul", remedy.equip_mask() == -1 and remedy.soul_type() == -1)

	# Soul: Skeleton, global 1674 = soulset 38 (SOULS.md: bullet o30 21, MP o2a 12, ATK 6 at L1 and 48 at L9, max level 9; Soma mask o0a = 1)
	var sk := ItemDef.of(1674)
	_check("1674 is soulset 38 Skeleton", sk != null and int(sk.row["id"]) == 38 and sk.item_name == "Skeleton" and sk.kind_name() == "soul")
	_check("skeleton: bullet, MP 12, max level 9", sk.is_bullet_soul() and not sk.is_enchant_soul() and sk.mp_cost() == 12 and sk.soul_max_level() == 9)
	_check("skeleton ATK L1 = 6, L9 = 48", sk.soul_atk(1) == 6 and sk.soul_atk(9) == 48, "%d %d" % [sk.soul_atk(1), sk.soul_atk(9)])
	_check("skeleton: Soma yes, Alucard no", sk.can_equip(1) and not sk.can_equip(2))
	# Zombie enchant, global 1678 = soulset 42 (SOULS.md: enchant o30 22, MP 0, ATK 5 -> 45)
	var zb := ItemDef.of(1678)
	_check("1678 Zombie: enchant, MP 0, ATK 5 -> 45", zb != null and zb.item_name == "Zombie" and zb.is_enchant_soul() and not zb.is_bullet_soul() and zb.mp_cost() == 0 and zb.soul_atk(1) == 5 and zb.soul_atk(9) == 45)
	# Undocumented cost columns stay -1 (glyph Magnes, global 2065)
	_check("glyph Magnes: no MP column documented (-1)", ItemDef.of(2065) != null and ItemDef.of(2065).mp_cost() == -1)
	# Personal skill: no name table, fails the mask check (EQUIP_RULES section 4 note)
	var ps := ItemDef.of(8321)
	_check("8321 personal skill: no name, no mask check", ps != null and ps.kind_name() == "personal skill" and ps.item_name == "" and not ps.can_equip(1))
	# Soul ids of soulset and global ids agree both ways (SomaSouls.item_id)
	_check("soulset 38 -> global 1674 -> soulset 38", SomaSouls.item_id(38) == 1674 and SomaSouls.item_id(42) == 1678 and SomaSouls.item_id(999) == 0)

	# Soma equip gate (SomaSouls.equip_bullet / equip_enchant)
	var s := SomaSouls.new()
	_check("starting bullet Skeleton is accepted for B", s.equip_bullet(SomaSouls.SLOT_B, 38) and s.bullet[SomaSouls.SLOT_B] == 38)
	_check("enchant soul refused in a bullet slot", not s.equip_bullet(SomaSouls.SLOT_SIDE, 60) and s.bullet[SomaSouls.SLOT_SIDE] == 0)
	_check("bad slot index refused", not s.equip_bullet(4, 38) and not s.equip_bullet(-1, 38))
	_check("zombie (enchant) equips into the enchant slot", s.equip_enchant(42) and s.enchant == 42)
	_check("bullet soul refused as enchant, slot kept", not s.equip_enchant(38) and s.enchant == 42)
	_check("0 clears a bullet slot", s.equip_bullet(SomaSouls.SLOT_B, 0) and s.bullet[SomaSouls.SLOT_B] == 0)
	_check("0 clears the enchant slot", s.equip_enchant(0) and s.enchant == 0)

	# Armour stats (EQUIPMENT_EFFECTS.md section 3): the fold rules and the values the doc gives per item
	var ids := {}
	for n in ["Winged Boots", "Mercury Boots", "Sage Ring", "Chaos Ring", "Healing Mail", "Impervious Mail", "Heavy Armor", "Soul Eater Ring", "Tough Ring", "Feather Gear"]:
		ids[n] = _guard_named(n)
	_check("armour names resolve", not ids.values().has(0), str(ids))
	var f := EquipStats.fold([ItemDef.of(ids["Winged Boots"]), ItemDef.of(ids["Mercury Boots"])])
	_check("run speed = max of boots (50)", f["stat"].get(1, -1) == 50, str(f["stat"]))
	_check("Sage Ring: MP regen 0.2 /s", absf(EquipStats.regen_per_second(EquipStats.fold([ItemDef.of(ids["Sage Ring"])])["stat"])["mp_still"] - 0.2) < 0.0001)
	_check("Chaos Ring: MP regen 0.4 /s", absf(EquipStats.regen_per_second(EquipStats.fold([ItemDef.of(ids["Chaos Ring"])])["stat"])["mp_still"] - 0.4) < 0.0001)
	var hm := EquipStats.fold([ItemDef.of(ids["Healing Mail"])])
	_check("Healing Mail: +1/3 HP /s moving", absf(EquipStats.regen_per_second(hm["stat"])["hp_move"] - 1.0 / 3.0) < 0.0001, str(hm["stat"]))
	var im := EquipStats.fold([ItemDef.of(ids["Impervious Mail"])])
	_check("Impervious Mail: block 80", im["stat"].get(0x1c, -1) == 80)
	_check("Tough Ring: flinch 30", EquipStats.fold([ItemDef.of(ids["Tough Ring"])])["stat"].get(0x17, -1) == 30)
	_check("Soul Eater Ring: count 1", EquipStats.fold([ItemDef.of(ids["Soul Eater Ring"])])["stat"].get(0x0a, -1) == 1)
	# Negative-only effects: Feather Gear -20 counts, a positive value would not
	var fg := EquipStats.fold([ItemDef.of(ids["Feather Gear"])])
	_check("Feather Gear: t 0x1b = -20 (negative only)", fg["stat"].get(0x1b, 0) == -20, str(fg["stat"]))
	_check("Heavy Armor: slow keeps the min (-20)", EquipStats.fold([ItemDef.of(ids["Heavy Armor"])])["stat"].get(0x1e, 0) == -20)
	# Two boots with the same effect: only the max counts; the sum rule applies to the others
	var two := EquipStats.fold([ItemDef.of(ids["Sage Ring"]), ItemDef.of(ids["Chaos Ring"]), ItemDef.of(ids["Healing Mail"])])
	_check("MP regen sums: Sage + Chaos = 3 raw", two["stat"].get(6, 0) == 3, str(two["stat"]))
	_check("weapons and subweapons fold to nothing", EquipStats.fold([ItemDef.of(56), ItemDef.of(1551)])["stat"].is_empty())
	_check("bonus columns sum (INFERRED names)", EquipStats.fold([ItemDef.of(753)])["bonus"].has("STR") and ItemDef.of(753).stat_lines().size() > 0)
	# Stat lines for each kind
	_check("stat lines: weapon, subweapon, guard, use, soul", ItemDef.of(56).stat_lines()[0].begins_with("attack 8,") and ItemDef.of(1551).stat_lines()[0] == "MP 6 (o10)" and ItemDef.of(2321).stat_lines()[0].begins_with("HP") and ItemDef.of(1674).stat_lines()[0].begins_with("bullet, MP 12"), str(ItemDef.of(1674).stat_lines()))

	quit(1 if fails > 0 else 0)

# Global id of the guard (armour) row with this name, 0 if none (guardset index + 551).
static func _guard_named(n: String) -> int:
	var t := ItemCatalog.table(4)
	for i in t.size():
		if str(t[i].get("name", "")) == n:
			return 551 + i
	return 0
