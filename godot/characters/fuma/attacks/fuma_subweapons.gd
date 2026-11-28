## Fuma's subweapon throw on the four B slots (FUMA.md 2, 3): the Belmont cast host (BelmontSubweapons: slot pick, MP from the row, level and damage rule,
## candles) with his three DLC subweapons, subweaponset_dlc16 rows 17..19 = global ids 1568 War Drum, 1569 Hexplosives, 1570 Throwing Star. Pose: 0xde
## (stand) / 0xdf (air) for the War Drum (row 17), 0xef / 0xf0 for the others, 15 ticks each (3 steps x 5), pushed at the Enter. A crouching throw stands
## him up (as Simon). No held throw. Objects: FumaDrum, FumaHexplosive (bomb + sparks), FumaStar; the DLL's parent objects of the stars (they only spawn the
## stars and remove themselves) are not built.
class_name FumaSubweapons extends BelmontSubweapons

const WAR_DRUM := 1568
const HEXPLOSIVES := 1569
const THROWING_STAR := 1570
## Poses of the War Drum (row 0x11 in Enter 0x83641358 / 0x83641738); every other subweapon uses stand_anim / air_anim (0xef / 0xf0).
const DRUM_STAND := 0xde
const DRUM_AIR := 0xdf
const POSE_TICKS := 15.0

static func is_fuma(id: int) -> bool:
	return id >= WAR_DRUM and id <= THROWING_STAR

func _request(dir: int) -> bool:
	var slot := slot_for(dir)
	if slot < 0:
		return false
	var id: int = subweapons[slot]
	if not is_fuma(id):
		last_open = id
		return false
	var cost := cost_of(id)
	if player.mp_available() < cost:
		return false
	var drum := id == WAR_DRUM
	stand_anim = DRUM_STAND if drum else 0xef
	air_anim = DRUM_AIR if drum else 0xf0
	if not _on_ground():
		player.spend_mp(cost)
		_begin(id, slot, true, false)
		return true
	var crouched: bool = "crouching" in player and player.crouching
	if crouched and player.has_method("can_stand") and not player.can_stand():
		player.spend_mp(cost)
		cast_dropped += 1
		return true
	player.spend_mp(cost)
	_begin(id, slot, false, false)
	return true

func _resolve_anim(aid: int) -> void:
	cast_opd = maxi(def.opd_of(aid), 0) if def != null else 23
	cast_ticks = POSE_TICKS
	_measure_cast()

func _push() -> Array:
	var c := cast_pending
	cast_pending = {}
	if c.is_empty():
		return []
	var id: int = c.id
	var slot: int = c.slot
	var facing: int = player.facing if "facing" in player else 1
	var sgn := -1 if facing < 0 else 1
	var level := level_of(id)
	var dmg := damage_of(id, level)
	var cast := cast_origin()
	var made: Array = []
	match id:
		WAR_DRUM:
			var d := FumaDrum.new()
			d.setup_fuma(id - KNIFE, level, facing, dmg, cast + Vector2(FumaDrum.SPAWN.x * sgn, FumaDrum.SPAWN.y))
			made.append(d)
		THROWING_STAR:
			for i in FumaStar.count_for(level):
				var s := FumaStar.new()
				s.setup_fuma(id - KNIFE, level, facing, dmg, cast, i)
				made.append(s)
		HEXPLOSIVES:
			var b := FumaHexplosive.new()
			b.setup_bomb(id - KNIFE, level, facing, dmg, cast + FumaHexplosive.SPAWN)
			made.append(b)
	for s in made:
		_configure(s, id, slot)
	return made
