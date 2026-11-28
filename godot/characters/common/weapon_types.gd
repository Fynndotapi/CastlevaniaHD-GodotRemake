## The weapon item types of the weaponset (record field rec+4) and their game names. Data only: the exe reads the type for a handful of generic things
## (PlayerSystems) and everything else about a type is a per-character table (SomaWeaponTable, AlucardWeaponTable). Names and ids: PLAYER_SYSTEMS.md 1a.
class_name WeaponTypes extends RefCounted

const BARE_KNUCKLES := 0
const THROWING_SWORD := 1
const DAGGER := 2
const SWORD := 4
const GREATSWORD := 5
const RAPIER := 6
const SNAKE_SWORD := 7
const KATANA := 8
const AXE := 9
const CESTUS := 10
const CUDGEL := 11
const FIREARM := 12
const SHIELD := 14
const STAFF := 15
const TOME := 16
const WHIP := 17
const LANCE := 18
const GLYPHS := 19
const MISC := 20

## Type -> name (the "By Type" sort names of the equipment menu; 0 has none).
const NAMES := {
	BARE_KNUCKLES: "Bare Knuckles", THROWING_SWORD: "Throwing Sword", DAGGER: "Dagger", SWORD: "Sword", GREATSWORD: "Greatsword", RAPIER: "Rapier",
	SNAKE_SWORD: "Snake Sword", KATANA: "Katana", AXE: "Axe", CESTUS: "Cestus", CUDGEL: "Cudgel", FIREARM: "Firearm", SHIELD: "Shield",
	STAFF: "Staff", TOME: "Tome", WHIP: "Whip", LANCE: "Lance", GLYPHS: "Glyphs", MISC: "Miscellaneous",
}

## Types 3 and 13 have no sort name and no base-game row; they stay valid ids (a DLC row may carry one).
const UNNAMED := [3, 13]

static func is_known(type: int) -> bool:
	return NAMES.has(type) or type in UNNAMED

static func type_name(type: int) -> String:
	return NAMES.get(type, "")
