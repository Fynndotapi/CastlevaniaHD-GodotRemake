## Jonathan's weapon swing (X): the Belmont whip lash (BelmontWhip) with dllJonathan's data: lash anims 0xbb / 0xbc / 0xbd / 0xc1, recoveries 0xbf / 0xc0,
## the horizontal / diagonal stroke pick and the wp75 whip sprite (roadmap M2/07, docs/JONATHAN.md 2).
class_name JonathanAttack extends BelmontWhip

## Global item id of the start weapon (weaponset row 123, START_EQUIPMENT hand 1).
const START_WHIP := 174
## Body anims (DLL ids) of the lash: stand, crouch, air rising, air falling.
const STAND_ANIM := 0xbb
const CROUCH_ANIM := 0xbc
const AIR_RISE_ANIM := 0xbd
const AIR_FALL_ANIM := 0xc1
## Recovery anims after a lash that ran out: stand, crouch.
const STAND_RECOVERY := 0xbf
const CROUCH_RECOVERY := 0xc0
## Weapon sprite y offset of the crouch lash.
const CROUCH_OFFSET_Y := 16.0

func _init() -> void:
	start_whip = START_WHIP
	stand_anim = STAND_ANIM
	crouch_anim = CROUCH_ANIM
	air_rise_anim = AIR_RISE_ANIM
	air_fall_anim = AIR_FALL_ANIM
	stand_recovery = STAND_RECOVERY
	crouch_recovery = CROUCH_RECOVERY
	crouch_offset_y = CROUCH_OFFSET_Y
	diagonal = true
	jonathan_air_pick = true

## Attaches the swing: Vampire Killer in hand 1 from the start gear.
func setup_jonathan(p: Node2D, st: StageObjects, d: CharacterDef, s: SaveData) -> void:
	setup_whip_attack(p, st, d, s)
