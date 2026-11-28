## Alucard's weapon tables: what his DLL decides per weapon item type (sword / knuckle / fist group, the falling variant of the dagger, the stroke
## offset of the weapon anim) and the row exceptions (Tonfa, Estoc, Takemitsu, knives, the cast rows). Data and lookups only; the swing itself is
## AlucardAttack on the shared CharacterAttack. Source: PLAYER_SYSTEMS.md 1c and 3, CHARACTERS.md "Alucard weapon rows".
class_name AlucardWeaponTable extends RefCounted

## Types of the sword group (anims 0x79 / 0x7d); everything else is the fist group, the cestus its own knuckle group.
const SWORD_TYPES := [3, WeaponTypes.SWORD, WeaponTypes.GREATSWORD, WeaponTypes.RAPIER, WeaponTypes.SNAKE_SWORD, WeaponTypes.KATANA, WeaponTypes.CUDGEL, 0xf]
const SWORD_ROWS := [0x6a, 0x6b]
const TONFA := 0x4b            # counted as type 0x14 with its own anims 0x49..0x52 and stroke set
const TONFA_TYPE := 0x14
const TAKEMITSU := 0xe
const BLUE_KNUCKLES := 0x39
const BARE_KNUCKLES := 0x79
const ESTOC := 0x73
const KNIFE_ROWS := [0x6d, 0x6f]     # Combat Knife, Baselard: own stroke set
const SLIM_ROWS := [7, 0x11, 0x22, 0x8b, 0x8d]   # body 0x7d / 0x84 only, then the cast
const CAST_COOLDOWN := {0x6e: 0.1, 7: 0.1, 0x11: 0.2, 0x22: 0.1, 0x39: 0.5, 0x78: 1.0, 0x8b: 0.2, 0x8d: 0.1}

## "sword", "knuckle" (the cestus) or "fist" for a weapon.
static func group(type: int, row: int) -> String:
	var g := TONFA_TYPE if row == TONFA else type
	if row in SWORD_ROWS or g in SWORD_TYPES:
		return "sword"
	return "knuckle" if g == WeaponTypes.CESTUS else "fist"

## The falling anim of the air swing depends on the dagger type (its own anim ids).
static func is_dagger(type: int) -> bool:
	return type == WeaponTypes.DAGGER

## The weapon stroke offset for (row, type) at a posture (0 stand, 1 crouch, 2 rising, 3 falling) and held direction.
static func stroke_offset(row: int, type: int, mode: int, a: Vector2) -> int:
	var down := a.y > 0.0
	var diag := a.x != 0.0 and down
	if type == WeaponTypes.CESTUS or row == TAKEMITSU:
		return clampi(mode, 0, 3)
	if row == TONFA:
		return [0, 1, 2, 4 if down else 3][mode]
	if row in KNIFE_ROWS:
		return [1 if down else 0, 3 if diag else 2, 4, 5 if down else 4][mode]
	if row == ESTOC:
		return 0
	return [0, 2 if diag else 1, 3, 5 if down else 4][mode]
