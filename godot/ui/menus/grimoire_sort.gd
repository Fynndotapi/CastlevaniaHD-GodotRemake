# Grimoire item sort modes: chooser names, type table, sort keys (moved out of grimoire.gd in M10 P4; Grimoire forwards).
extends RefCounted

const SORT_NAME := ["Alphabetical", "By Strength", "By Value"]   # 0x1001ab, 0xc0063, 0x1001ac; 3..20 = "By Type" 0x1001ad
const TYPE_NAME := ["Sword", "Greatsword", "Dagger", "Rapier", "Throwing Sword", "Snake Sword", "Axe", "Lance", "Katana", "Cestus", "Cudgel", "Firearm", "Shield", "Whip", "Glyphs", "Staff", "Tome", "Miscellaneous"]   # modes 3..20, 0x823e0b50
const TYPE_OF_MODE := {3: 4, 4: 5, 5: 2, 6: 6, 7: 1, 8: 7, 9: 9, 10: 18, 11: 8, 12: 10, 13: 11, 14: 12, 15: 14, 16: 17, 17: 19, 18: 15, 19: 16, 20: 20}   # 0x823e0a98

static func sort_name(m: int) -> String:   # chooser row text (0x823e0b50)
	return SORT_NAME[m] if m < 3 else TYPE_NAME[m - 3]

# sort keys (stable over id order, 0x823e0788): names by raw bytes ascending (0x823e0a10); strength descending (0x823e0638): weapons
# |ATK o1c| + 10000 (shields, type 14: o20 alone), armour DEF o3c, subweapon o0a, soul o22, dark magic / learning o1c; value descending
# = shop price (0x823c9c98); type ascending (0x823e0590): weapon type, souls 0x673 + class group of o0c, others their kind's first id
static func sort_key(m: int, id: int) -> int:
	var d := ItemDef.of(id)
	if d == null:
		return 0
	if m == 1:
		var v := 0
		match d.kind:
			ItemDef.KIND_WEAPON: v = d._f("o20") if d.weapon_type() == 14 else d.weapon_attack() + 10000
			ItemDef.KIND_GUARD: v = d.guard_def()
			ItemDef.KIND_SUBWEAPON: v = d._f("o0a")
			ItemDef.KIND_SOUL: v = d._f("o22")
			ItemDef.KIND_DARK_MAGIC, ItemDef.KIND_LEARNING: v = d._f("o1c")
		return absi(v)
	if m == 2:
		return Shop.price(id)
	match d.kind:
		ItemDef.KIND_WEAPON: return d.weapon_type()
		ItemDef.KIND_SOUL:
			var t := d._f("o0c")
			return 0x673 + (2 if t in [3, 4, 6, 7, 8, 11, 12] else 1 if t in [5, 9, 10, 13, 14] else 0)
	return ItemCatalog.THRESHOLDS[d.kind - 1] if d.kind >= 1 and d.kind <= ItemCatalog.THRESHOLDS.size() else 0
