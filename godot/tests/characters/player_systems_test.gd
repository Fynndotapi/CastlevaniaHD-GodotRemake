# Headless: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/characters/player_systems_test.gd
# The shared player-attack layer (PlayerSystems, PlayerOverrides, WeaponTypes, SomaWeaponTable, AlucardWeaponTable; PLAYER_SYSTEMS.md): every item
# type of the weaponset resolves, the generic rules and the per-character records read as the exe's tables (M9/02).
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

func _init() -> void:
	# 1. every weapon row's item type is a known type (names from the equipment sort)
	var bad := []
	var seen := {}
	for r in ItemCatalog.table(ItemDef.KIND_WEAPON):
		if r.is_empty():
			continue
		var t := ((int(r.get("o04", 0)) & 0xffff) << 16) | (int(r.get("o06", 0)) & 0xffff)
		seen[t] = true
		if not WeaponTypes.is_known(t):
			bad.append(t)
	_check("every weapon type of the weaponset is known", bad.is_empty() and seen.size() > 10, "unknown %s, %d types" % [str(bad), seen.size()])
	_check("shield 14, whip 17, lance 18, misc 20", WeaponTypes.SHIELD == 14 and WeaponTypes.WHIP == 0x11 and WeaponTypes.LANCE == 0x12 and WeaponTypes.type_name(20) == "Miscellaneous")

	# 2. generic rules
	_check("a shield is never sent as an attack", PlayerSystems.press_refused(WeaponTypes.SHIELD) and not PlayerSystems.press_refused(WeaponTypes.SWORD))
	var ov0 := PlayerOverrides.of(PlayerOverrides.SOMA)
	var ov1 := PlayerOverrides.of(PlayerOverrides.ALUCARD)
	_check("re-hit byte 0 (Axe 45) = 0.751 s", absf(PlayerSystems.rehit_seconds(45 << 8 | 0x10, ov0) - 45.0 / 59.94) < 0.0001)
	_check("Alucard: byte 1 (Katana 10 / 12 -> 12)", absf(PlayerSystems.rehit_seconds(10 << 8 | 12, ov1) - 12.0 / 59.94) < 0.0001)
	_check("Alucard: byte 1 = 0xff falls back to byte 0", absf(PlayerSystems.rehit_seconds(10 << 8 | 0xff, ov1) - 10.0 / 59.94) < 0.0001)
	_check("landing bit 0x4000: set = cut, clear = rooted stand swing", PlayerSystems.locks_movement(0x2001) and not PlayerSystems.locks_movement(0x4001))
	_check("two-handed bit", PlayerSystems.is_two_handed(0x2001) and not PlayerSystems.is_two_handed(0x4001))
	_check("sound rule: Soma Sickle row excluded, Axe row plays; Yoko and Maria never", not PlayerSystems.plays_sound(ov0, 0x43) and PlayerSystems.plays_sound(ov0, 5)
		and not PlayerSystems.plays_sound(PlayerOverrides.of(PlayerOverrides.YOKO), 5) and not PlayerSystems.plays_sound(PlayerOverrides.of(PlayerOverrides.MARIA), 5))
	_check("sound rule: Alucard Bare Knuckles (0x79) excluded", not PlayerSystems.plays_sound(ov1, 0x79) and PlayerSystems.plays_sound(ov1, 0x6a))
	_check("depth: behind only for Alucard, not the cestus", PlayerSystems.weapon_behind(ov1, WeaponTypes.SWORD) and not PlayerSystems.weapon_behind(ov1, WeaponTypes.CESTUS)
		and not PlayerSystems.weapon_behind(ov0, WeaponTypes.SWORD))
	_check("OPD path: Alucard sword / shield, Shanoa, Soma", PlayerSystems.opd_folder(2, 4, 0x0a).ends_with("ar/arsw0a") and PlayerSystems.opd_folder(2, 14, 1).ends_with("ar/arsh01")
		and PlayerSystems.opd_folder(6, 4, 2).ends_with("wp/rap02") and PlayerSystems.opd_folder(1, 4, 8).ends_with("wp/wp08"))
	_check("kind -> category table", PlayerSystems.category_of(1) == 10 and PlayerSystems.category_of(2) == 1 and PlayerSystems.category_of(3) == 0
		and PlayerSystems.category_of(9) == 4 and PlayerSystems.category_of(11) == 9 and PlayerSystems.category_of(99) == -1)

	# 3. per-character records: eleven characters, only Alucard with re-hit byte 1, only Shanoa / Alucard with a swing mode
	var recs: Dictionary = PlayerOverrides.RECORDS
	var b1 := recs.keys().filter(func(k): return recs[k].rehit_byte == 1)
	var modes := recs.keys().filter(func(k): return recs[k].swing_mode != 0)
	_check("11 records, re-hit byte 1 only Alucard, swing mode only Alucard 1 / Shanoa 2", recs.size() == 11 and b1 == [2] and modes == [2, 6] and recs[2].swing_mode == 1 and recs[6].swing_mode == 2)
	_check("OPD count 3 for Charlotte, Simon, Fuma", recs[7].opd_count == 3 and recs[10].opd_count == 3 and recs[11].opd_count == 3 and recs[1].opd_count == 1)

	# 4. Soma table: every type resolves to a group; unlisted types fall into the cestus group
	var a := CharacterAttack.new()
	var ok := true
	for t in seen.keys():
		a.item_type = t
		a.weapon_row = 0
		ok = ok and SomaWeaponTable.group(a) >= 0x61 and AlucardWeaponTable.group(t, 0) in ["sword", "knuckle", "fist"]
	_check("Soma and Alucard tables resolve every known type", ok)
	a.item_type = WeaponTypes.FIREARM
	a.weapon_row = 66
	_check("Silver Gun: group 0xa9, recovery 0xad", SomaWeaponTable.group(a) == 0xa9 and SomaWeaponTable.recovery(a) == 0xad)
	a.weapon_row = 0x44
	_check("RPG: group 0xb5, no recovery", SomaWeaponTable.group(a) == 0xb5 and SomaWeaponTable.recovery(a) == 0)
	a.item_type = WeaponTypes.AXE
	a.weapon_row = 5
	_check("Axe: group 0x91, no recovery, no cast", SomaWeaponTable.group(a) == 0x91 and SomaWeaponTable.recovery(a) == 0 and not SomaWeaponTable.is_no_swing(a))
	_check("Alucard groups: Estoc row 0x73 type 6 sword, Tonfa fist-type 0x14 not sword", AlucardWeaponTable.group(6, 0x73) == "sword" and AlucardWeaponTable.group(0x14, 0x4b) == "fist"
		and AlucardWeaponTable.group(10, 59) == "knuckle")
	a.free()
	print("FAILS=", fails)
	quit(1 if fails > 0 else 0)
