## Simon's weapon swing (X): the Belmont whip lash (BelmontWhip) with dllSimon's data (SIMON.md 2): lash anims 0xbb stand / 0xbc crouch / 0xbd air
## (the stand pose again; no air-falling variant, no recoveries), the crouch stroke (vt+0x414: weapon anim 1 "attack down" while crouching, anim 0
## otherwise) and the whip level: the DLC Vampire Killer (row 143) lists three weapon sets, wpaa / wpab / wpac (leather, short chain, long flashing
## chain), and the host picks one from the sum of the subweapon levels (0x8244d4e8): sum < 20 -> wpaa, < 45 (all five at 9) -> wpab, else wpac.
class_name SimonAttack extends BelmontWhip

## Sum of the five subweapon levels (each capped at 9) from which the chain whip is used.
const CHAIN_FROM := 20

## Whip level of the loaded weapon set: 0 leather (wpaa), 1 chain (wpab), 2 long chain (wpac).
var whip_level := 0

func _init() -> void:
	start_whip = 194
	stand_anim = 0xbb
	crouch_anim = 0xbc
	air_rise_anim = 0xbd
	air_fall_anim = 0xbd
	stand_recovery = -1
	crouch_recovery = -1
	crouch_offset_y = 0.0   # the crouch stroke is its own weapon anim ("attack down", drawn 6-7 px lower), no extra offset
	diagonal = false
	weapon_pivot = false

## Whip level from the skill levels (0x8244d4e8 + 0x823cace0 with 3 sets): sum < 20 -> 0; sum < 9 x count -> 1; all at 9 -> 2.
func level_for(sum: int, count: int) -> int:
	if sum < CHAIN_FROM:
		return 0
	return 2 if sum >= count * MAX_LEVEL else 1

func current_level() -> int:
	var ids := skill_ids()
	if ids.is_empty() or save == null:
		return 0
	var sum := 0
	for id in ids:
		sum += mini(save.subweapon_level(def.char_id, int(id)), MAX_LEVEL)
	return level_for(sum, ids.size())

# The weapon set of the current whip level: the n-th non-0xff byte of the row's list (low byte first) at rec+0x4c + 4 x char id.
func _weapon_dir(d: ItemDef) -> String:
	var at := 0x4c + 4 * (def.weapon_char_id if def != null else 10)
	var v: int = (int(d.row.get("o%02x" % at, -1)) & 0xffff) << 16 | (int(d.row.get("o%02x" % (at + 2), -1)) & 0xffff)
	var sets: Array = []
	for i in 4:
		var b := (v >> (8 * i)) & 0xff
		if b != 0xff:
			sets.append(b)
	if sets.is_empty():
		return ""
	whip_level = current_level() if def != null else 0
	return "res://assets/fx/weapon/wp/wp%02x" % sets[mini(whip_level, sets.size() - 1)]

## vt+0x414: a whip (type 0x11) plays anim 1 while crouching (posture 1), anim 0 standing and in the air.
func stroke_for(_a: Vector2) -> int:
	return 1 if is_whip() and crouch and not air else 0

func _on_swing_start() -> void:
	var d: ItemDef = hand_defs[0] if hand_defs[0] != null else ItemDef.of(start_whip)
	if kind == 0 and d != null and current_level() != whip_level:
		_load_sprite(_weapon_dir(d))   # the level changed since the set was loaded (a subweapon levelled up)
	super._on_swing_start()
