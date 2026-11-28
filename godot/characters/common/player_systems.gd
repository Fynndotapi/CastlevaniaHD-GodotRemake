## The generic player-attack systems every character shares (PLAYER_SYSTEMS.md 1b, 2, 5): which presses are refused, how the record's fields turn into
## hit parameters, the landing rule, the weapon sound rule, the depth rule and the weapon OPD path. Static and data-driven: what a character's DLL
## overrides is its PlayerOverrides record; per-type tables (Soma, Alucard) and per-row exceptions live in the character's own table file.
class_name PlayerSystems extends RefCounted

## Weaponset record bits of rec+8 (the flag word).
const CUT_ON_LAND := 0x4000
const TWO_HANDED := 0x2000

## The X / Y press hands the weapon to the character unless it is a shield (the Y press of the held shield belongs to the guard).
static func press_refused(type: int) -> bool:
	return type == WeaponTypes.SHIELD

## Re-hit time of a record in seconds: byte `ov.rehit_byte` of the pair at rec+0x28 over the frame rate; 0xff falls back to byte 0.
## `o28` = the JSON field (big-endian s16 at byte 0x28: byte 0 is the high byte, byte 1 the low byte).
static func rehit_seconds(o28: int, ov: Dictionary) -> float:
	var b0 := (o28 >> 8) & 0xff
	var b1 := o28 & 0xff
	var b := b1 if int(ov.get("rehit_byte", 0)) == 1 else b0
	if b == 0xff:
		b = b0
	return float(b) / 59.94

## An air swing that lands is cut when the record carries the bit, else it carries on as a rooted stand swing. `locks` is that second case.
static func locks_movement(raw_flags: int) -> bool:
	return (raw_flags & CUT_ON_LAND) == 0

static func is_two_handed(raw_flags: int) -> bool:
	return (raw_flags & TWO_HANDED) != 0

## The host plays the record's weapon sound for this weapon row of the character (the character's `sound` switch and its excluded rows).
static func plays_sound(ov: Dictionary, row: int) -> bool:
	return bool(ov.get("sound", true)) and not (row in ov.get("sound_rows", []))

## The weapon is drawn behind the body during the swing: only for characters with swing mode 1, and not for the cestus.
static func weapon_behind(ov: Dictionary, type: int) -> bool:
	return int(ov.get("swing_mode", 0)) == 1 and type != WeaponTypes.CESTUS

## Weapon OPD folder of number `n` for a character and item type (Godot asset layout).
static func opd_folder(char_id: int, type: int, n: int) -> String:
	match char_id:
		PlayerOverrides.ALUCARD:
			return "res://assets/fx/weapon/ar/%s%02x" % ["arsh" if type == WeaponTypes.SHIELD else "arsw", n]
		PlayerOverrides.SHANOA:
			return "res://assets/fx/weapon/wp/rap%02x" % n
	return "res://assets/fx/weapon/wp/wp%02x" % n

## B items: the item object kind (item object +0x8c) -> host object category. The class of the cast is chosen by category and row, never by a type.
const OBJECT_KIND_WEAPON := 1
const OBJECT_KIND_SUBWEAPON := 2
const OBJECT_KIND_SOUL := 3
const OBJECT_KIND_DARK_MAGIC := 4
const OBJECT_KIND_LEARNING := 5
const OBJECT_KIND_GLYPH := 6
const OBJECT_KIND_SPIRIT := 7
const OBJECT_KIND_BEAST := 8
const OBJECT_KIND_WEAPON_SKILL := 9
const OBJECT_KIND_UNION := 11
const CATEGORY_OF_KIND := {1: 10, 2: 1, 3: 0, 4: 2, 5: 8, 6: 3, 7: 6, 8: 7, 9: 4, 10: 0, 11: 9}

## Category of an item object kind, -1 when the kind casts nothing.
static func category_of(object_kind: int) -> int:
	return int(CATEGORY_OF_KIND.get(object_kind, -1))
