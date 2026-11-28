## Fuma's sword swing (X): the Belmont lash host (BelmontWhip) with dllFuma's data (FUMA.md 2): body anims 0x49 stand / 0x4a crouch / 0x4b air (OPD 20 / 22 /
## 21, 15 ticks, no recovery), the stroke pick (weapon anim 2 "attack down" crouching, 1 "attack jump" in the air, 0 standing; only for weapon row
## 144 = 0x90) and the Pulse Blade's pulses: 0.1 s into a kind 0 swing the DLL pushes the `hadouken` shot once, level + 1 pulses where the level (0..2)
## comes from the sum of the three subweapon levels like Simon's whip level (< 20 -> 0, all at 9 -> 2, else 1).
class_name FumaAttack extends BelmontWhip

## Weapon id the DLL tests (obj+0x138 == 0x90): Pulse Blade, weaponset row 144.
const PULSE_ROW := 144
## The pulses are pushed once the swing accumulator (obj+0x348) was already this old at an update (DAT_83631cb0).
const PULSE_DELAY := 0.1
## Sum of the subweapon levels from which the whip level is 1 (0x8244d4e8).
const CHAIN_FROM := 20
## Pulse damage as a share of the sword hit: each child carries parent power x 1/3 (hadouken 0x84a11aa0, CONFIRMED); that the parent power = the full sword hit is INFERRED (FUMA.md 4).
const PULSE_SHARE := 1.0 / 3.0
## Re-hit key of the pulses in CharacterSpells (the subweapon slots use 2..5).
const PULSE_KEY := 9

## The subweapon thrower whose shot list and world the pulses join.
var throws: CharacterSpells = null
var pulse_t := 0.0
var pulse_fired := false
var pulses: Array = []

func _init() -> void:
	start_whip = 195
	stand_anim = 0x49
	crouch_anim = 0x4a
	air_rise_anim = 0x4b
	air_fall_anim = 0x4b
	stand_recovery = -1
	crouch_recovery = -1
	crouch_offset_y = 0.0
	diagonal = false
	weapon_pivot = false

## Whip level 0..2 (0x8244d4e8 + 0x823cace0 with 3 sets): sum < 20 -> 0; all at 9 (sum >= 9 x count) -> 2; else 1.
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

## vt+0x414 (0x836412f0): only the Pulse Blade has strokes: crouch 2, air 1, ground 0.
func stroke_for(_a: Vector2) -> int:
	if weapon_row != PULSE_ROW:
		return 0
	if air:
		return 1
	return 2 if crouch else 0

func _on_swing_start() -> void:
	super()
	pulse_t = 0.0
	pulse_fired = false

func _physics_process(dt: float) -> void:
	super(dt)
	if attacking and not pulse_fired and kind == 0 and weapon_row == PULSE_ROW:
		if pulse_t >= PULSE_DELAY:
			pulse_fired = true
			fire_pulses()
		pulse_t += minf(dt, Player.DT_MAX)

## Pushes the pulses (Update 0x83641438: item 0x90, kind 1, whip level): level + 1 children, each 16 px ahead of and 4 px above the cast point.
func fire_pulses() -> void:
	if throws == null or throws.world == null:
		return
	var lvl := current_level()
	var dir := -1 if player.facing < 0 else 1
	var at: Vector2 = throws.cast_origin() + Vector2(FumaPulse.SPAWN.x * dir, FumaPulse.SPAWN.y)
	var dmg := hand_power(0) * PULSE_SHARE
	for i in FumaPulse.count_for(lvl):
		var p := FumaPulse.new()
		p.index = i
		p.setup_fuma(player.facing, dmg, at)
		p.set_meta("hit_flags", flags & ~0x20000)   # FU-F1: category-10 shot flags (0x80000922 for row 144), only a negative knock ORs 0x20000
		p.thrower = player
		pulses.append(p)
		throws._add_shot(p, PULSE_KEY, FumaPulse.REHIT)   # FU-R1
