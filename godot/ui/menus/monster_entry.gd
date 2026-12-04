# Monster Compendium entry data (page 0x1a, `0x823f82a0`; docs/menus/monster-compendium.md "Exe data" sections 7): which texts / icons / stars an EnemyParam record shows
# for a save and a stat block. Pure data: the pages (`MonsterCompendium` list, `MonsterEntryPage` spread) only draw what `fields()` returns.
# Monsters come from EnemyParam_named (cat 9 name rec `+0x28`, cat 10 description), items from the *set tables via ItemDef, texts from the text table
# (GameText), known / owned / held from the save, LCK / ring counts / Gambler Glasses from the live stat block (GrimoireStats, exe `0x8245d9a0`).
class_name MonsterEntry extends RefCounted
const UNKNOWN := "???"             # 0x821e8500
const UNKNOWN_RATE := "???.??%"    # 0x821e8504
const NO_ITEM := "--------"        # 0x821e850c
const STAT_SOUL_RING := 0x0a       # GetStat t: Soul Eater Ring count (stat +0xb4)
const STAT_THIEF_RING := 0x0e      # Thief Ring count (stat +0xc4)
const STAT_GAMBLER := 5            # Gambler Glasses (stat +0xa0): the numbers show instead of stars
const STAR_LIMITS := [100, 300, 1000, 3000]   # 0x823f8d18: value (0.01 %) <= limit k -> 5 - k stars, above all -> 1, below 1 -> 0
const SOUL_FRAMES := {8: 36, 12: 37, 13: 38}   # slot kind (bullet / guardian / enchant) -> ui_guid00 soul_R / soul_B / soul_Y (0x8246ec70 = soul kind 0 / 1 / 2, SOULS.md; monster-compendium.md), else 35 grey
const RESIST_COLS := [0x32, 0x30, 0x34, 0x36, 0x38, 0x3a, 0x42, 0x3c, 0x3e, 0x40, 0x44]   # icon order (frames 15 hammer, 16 sword, 17 javelin, 18 fire, 19 ice, 20 thunder, 21 stone, 24 light, 25 dark, 23 curse, 22 poison)
const RESIST_FRAMES := [15, 16, 17, 18, 19, 20, 21, 24, 25, 23, 22]
const RESIST_ROWS := {"resist": 6, "weak": 5, "none": 0}   # palette row (+0x54)

# What the stat block gives the page: LCK total, ring counts, Gambler Glasses (a Dictionary from GrimoireStats.compute)
class Ctx extends RefCounted:
	var save: SaveData
	var lck := 5
	var thief := 0
	var soul_eater := 0
	var gambler := false
	static func for_save(p_save: SaveData, char_id := SaveData.SOMA) -> Ctx:
		var c := Ctx.new()
		c.save = p_save
		var st := GrimoireStats.compute(p_save, char_id)
		c.lck = int(st.LCK)
		var fold: Dictionary = st.stat
		c.thief = int(fold.get(STAT_THIEF_RING, 0))
		c.soul_eater = int(fold.get(STAT_SOUL_RING, 0))
		c.gambler = int(fold.get(STAT_GAMBLER, 0)) != 0
		return c

# Bestiary records (EnemyParam rec `+0x4c` != 0) in index order (the list order, not the No.): the base set, then the DLC packages' records
# (MN-monster-compendium-7: file EnemyParamNN.dat record k -> index (NN - 1) x 10 + k + 0x38, name / description from the package's textresNN, tools/dlc_enemyparam.mjs)
const DLC_FIRST := 0x38
static func bestiary() -> Array:
	var out := []
	var d: Variant = ItemCatalog._read_json("EnemyParam_named")
	if d is Dictionary:
		for r in d.records:
			if int(r.o4c) != 0:
				out.append(r)
	out.sort_custom(func(a, b): return int(a.index) < int(b.index))
	out.append_array(dlc_records())
	return out

static func dlc_records() -> Array:
	var out := []
	var dir := ItemCatalog.default_json_dir()
	var files := DirAccess.get_files_at(dir)
	files.sort()
	for f in files:
		if f.begins_with("EnemyParam_dlc") and f.ends_with(".json"):
			out.append_array(_dlc_file(dir.path_join(f), int(f.get_basename().trim_prefix("EnemyParam_dlc"))))
	out.sort_custom(func(a, b): return int(a.index) < int(b.index))
	return out

static func _dlc_file(path: String, nn: int) -> Array:   # the listed records of EnemyParamNN.dat with their bestiary index
	var out := []
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var recs: Array = d.records if d is Dictionary else []
	for r in recs:
		var rec: Dictionary = r.duplicate()
		rec["index"] = (nn - 1) * 10 + int(r.index) + DLC_FIRST
		if int(r.o4c) != 0 and r.has("display_name"):
			out.append(rec)
	return out

static func known(save: SaveData, rec: Dictionary) -> bool:   # kill counter B + 0x3700 + 4 index > 0
	return save.monster_kills(int(rec.index)) > 0

static func name_of(save: SaveData, rec: Dictionary) -> String:
	return str(rec.display_name if rec.has("display_name") else rec.name) if known(save, rec) else UNKNOWN

# Item id of a rec u32 reference (hi u16 category, lo u16 index): first id of the kind + lo; 0 / 0xffffffff = none
static func ref_id(rec: Dictionary, hi_col: String, lo_col: String) -> int:
	var hi := int(rec.get(hi_col, 0)) & 0xffff
	var lo := int(rec.get(lo_col, 0)) & 0xffff
	if hi == 0xffff and lo == 0xffff:
		return 0
	if hi >= ItemCatalog.THRESHOLDS.size() + 1:
		return 0
	return (0 if hi == 0 else int(ItemCatalog.THRESHOLDS[hi - 1])) + lo

# 0x823feb30 / 0x823fec10: f = LCK + rate; n times f = (u16(f) + 5) x 1.5; shown value = int(f x 10) (units 0.01 %)
static func rate_value(lck: int, rate: int, passes: int) -> int:
	var f := float(lck + rate)
	for _i in passes:
		f = float((int(f) & 0xffff) + 5) * 1.5
	return int(f * 10.0)

static func common_value(c: Ctx, rec: Dictionary) -> int:   # (LCK + rec +0x46) x 10, no ring passes
	return (c.lck + int(rec.o46)) * 10

static func rare_value(c: Ctx, rec: Dictionary) -> int:     # rec +0x48, Thief Ring passes
	return rate_value(c.lck, int(rec.o48), c.thief)

static func soul_value(c: Ctx, rec: Dictionary) -> int:     # rec +0x2c, Soul Eater Ring passes
	return rate_value(c.lck, int(rec.o2c), c.soul_eater)

static func rate_text(value: int) -> String:   # `%6.2f%%` of value x 0.01
	return "%6.2f%%" % (float(value) * 0.01)

static func stars(value: int) -> int:
	if value < 1:
		return 0
	for k in STAR_LIMITS.size():
		if value <= int(STAR_LIMITS[k]):
			return 5 - k
	return 1

# Soul slot colour frame of an owned soul id (ui_guid00): 36 / 37 / 38, 35 grey
static func soul_frame(soul_id: int) -> int:
	return int(SOUL_FRAMES.get(SomaSouls.slot_kind(soul_id), 35))

# Resist icon palette row per EnemyParam element value (> 0 resists = 6, < 0 weak = 5, 0 = 0)
static func resist_row(v: int) -> int:
	return int(RESIST_ROWS.resist) if v > 0 else (int(RESIST_ROWS.weak) if v < 0 else int(RESIST_ROWS.none))

static func resist_rows(rec: Dictionary) -> Array:
	var out := []
	for off in RESIST_COLS:
		out.append(resist_row(int(rec["o%02x" % off])))
	return out

# One drop slot: {name, rate_text, value, stars (-1 = not held / none)}; held = the item's bit 0x1 (0x823f9370)
static func _drop(c: Ctx, k: bool, id: int, value: int) -> Dictionary:
	if id == 0:
		return {"name": NO_ITEM, "rate": "", "value": 0, "stars": -1}
	if k and c.save.seen(id):
		var d := ItemDef.of(id)
		return {"name": d.item_name if d != null else "#%d" % id, "rate": rate_text(value), "value": value, "stars": stars(value)}
	return {"name": UNKNOWN, "rate": UNKNOWN_RATE, "value": 0, "stars": -1}

# Everything the entry page shows for rec: {known, no, name, score, kills, soul, soul_stars, soul_id, soul_count, common, rare, desc}
static func fields(c: Ctx, rec: Dictionary) -> Dictionary:
	var k := known(c.save, rec)
	var out := {"known": k, "no": "%s %d" % [GameText.get_text(16, 0x11d, "No."), int(rec.o4e)], "name": name_of(c.save, rec),
		"score": UNKNOWN, "kills": UNKNOWN, "soul": UNKNOWN if k == false else "", "soul_stars": -1, "soul_id": 0, "soul_count": 0, "desc": UNKNOWN}
	var sid := ref_id(rec, "o24", "o26")
	out.soul_id = sid
	if k:
		out.score = str(((int(rec.o18) & 0xffff) << 16) | (int(rec.o1a) & 0xffff))
		out.kills = str(c.save.monster_kills(int(rec.index)))
		out.desc = str(rec.desc) if rec.has("desc") else ""
		out.soul_count = c.save.count(sid) if sid != 0 else 0
		out.soul = ""
		if sid != 0:
			var sv := soul_value(c, rec)
			if out.soul_count > 0:
				out.soul = rate_text(sv) if sv != 0 else ""
				out.soul_stars = stars(sv) if sv != 0 else -1
			else:
				out.soul = UNKNOWN_RATE
	out.common = _drop(c, k, ref_id(rec, "o1c", "o1e"), common_value(c, rec))
	out.rare = _drop(c, k, ref_id(rec, "o20", "o22"), rare_value(c, rec))
	if not k:
		out.common = {"name": UNKNOWN, "rate": UNKNOWN_RATE, "value": 0, "stars": -1}
		out.rare = out.common.duplicate()
	return out
