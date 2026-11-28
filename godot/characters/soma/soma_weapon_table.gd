## Soma's weapon tables: what his DLL decides per weapon item type (body anim group, recovery, crouch weapon offset) and the row exceptions on top
## (guns, RPG, cast rows, the Alucard Sword offset). Data and lookups only; the swing itself is SomaAttack on the shared CharacterAttack.
## Source: PLAYER_SYSTEMS.md 1c and 3, ATTACK_AND_CANDLES.md 1b, 3b.
class_name SomaWeaponTable extends RefCounted

## Item type -> first DLL anim id of its group: +0 stand, +1 crouch, +2 air. A type not listed falls into the cestus group (the switch default).
const GROUPS := {
	WeaponTypes.DAGGER: 0x61, WeaponTypes.SWORD: 0x79, WeaponTypes.GREATSWORD: 0x85, WeaponTypes.RAPIER: 0x6d, WeaponTypes.SNAKE_SWORD: 0xbb,
	WeaponTypes.KATANA: 0x9d, WeaponTypes.AXE: 0x91, WeaponTypes.CESTUS: 0xa3, WeaponTypes.CUDGEL: 0x97, WeaponTypes.FIREARM: 0xaf,
	WeaponTypes.WHIP: 0xbb, WeaponTypes.LANCE: 0x8b,
}
const DEFAULT_GROUP := 0xa3

## Item type -> stand recovery anim id (crouch = +1). The greatsword, axe, cudgel and lance have none, nor has the firearm group.
const RECOVERY := {
	WeaponTypes.DAGGER: 0x65, WeaponTypes.SWORD: 0x7d, WeaponTypes.RAPIER: 0x71, WeaponTypes.SNAKE_SWORD: 0xbf, WeaponTypes.KATANA: 0xa1,
	WeaponTypes.CESTUS: 0xa7, WeaponTypes.WHIP: 0xbf,
}

## Types whose crouched weapon sits 8 px lower.
const CROUCH_LOW_TYPES := [WeaponTypes.GREATSWORD, WeaponTypes.AXE, WeaponTypes.CUDGEL]

# Row exceptions (weaponset rows).
const GUN_ROWS := [66, 70]          # Silver Gun, Handgun: group 0xa9, recovery 0xad
const GUN_GROUP := 0xa9
const GUN_RECOVERY := 0xad
const RPG_ROW := 0x44               # group 0xb5, crouch weapon offset 19
const RPG_GROUP := 0xb5
const RPG_CROUCH_OFFSET := 19.0
const HIGH_ROWS := [0x10, 0x87]     # Alucard Sword rows: weapon y offset -20 (crouch -4)
const SLASH_ROWS := [0x11, 0x8b]    # cast object is the four-stage slash chain
## No-swing rows (cast instead of a swing) -> cooldown seconds.
const NO_SWING_COOLDOWN := {0x11: 0.2, 0x8b: 0.2, 0x43: 1.0, 0x45: 1.0, 0x47: 1.0, 0x4c: 0.5}

## DLL anim id of the swing group (stand) for the loaded weapon of `a`.
static func group(a: CharacterAttack) -> int:
	if a.item_type == WeaponTypes.FIREARM:
		if a.weapon_row in GUN_ROWS:
			return GUN_GROUP
		if a.weapon_row == RPG_ROW:
			return RPG_GROUP
	return GROUPS.get(a.item_type, DEFAULT_GROUP)

## DLL anim id of the stand recovery, 0 = none.
static func recovery(a: CharacterAttack) -> int:
	if a.item_type == WeaponTypes.FIREARM and a.weapon_row in GUN_ROWS:
		return GUN_RECOVERY
	return RECOVERY.get(a.item_type, 0)

## The row casts instead of swinging. Rows 0x11 / 0x8b only in the sword group, 0x43 / 0x45 / 0x47 only in the firearm group, 0x4c in the default group.
static func is_no_swing(a: CharacterAttack) -> bool:
	if not NO_SWING_COOLDOWN.has(a.weapon_row):
		return false
	match a.weapon_row:
		0x11, 0x8b:
			return a.item_type == WeaponTypes.SWORD
		0x43, 0x45, 0x47:
			return a.item_type == WeaponTypes.FIREARM
	return not GROUPS.has(a.item_type) or a.item_type == WeaponTypes.CESTUS

## Weapon sprite y offset from the player origin for the stance.
static func offset_y(a: CharacterAttack) -> float:
	var special := a.weapon_row in HIGH_ROWS
	if not a.crouch or a.air:
		return -20.0 if special else 0.0
	if special:
		return -4.0
	if a.item_type in CROUCH_LOW_TYPES:
		return 8.0
	if a.item_type == WeaponTypes.FIREARM and a.weapon_row == RPG_ROW:
		return RPG_CROUCH_OFFSET
	return 16.0
