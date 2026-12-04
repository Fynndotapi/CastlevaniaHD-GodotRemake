# A Death soul scythe (variant 1) replayed on another console (docs/attacks/soul/death.md rule 9, SURVIVAL.md RP-3): owned by the copy of the thrower, listed in
# `stage.bones` so the local player's attacks break it (vt+0x84 0x824f08e8 bursts it in Survival only, `struck_by_player`) and nothing is sent: each console breaks its own copy.
class_name ReplayScythe extends CharlotteDeathscythe
var flags := SomaSoulDeath.FLAGS   # the scythe row's flags (bit 3: a hit box other attacks may touch)

func rect() -> Rect2:
	return Rect2(position + BOX.position, BOX.size)

func hurt_rect() -> Rect2:
	return rect()

## CharacterAttack.hit_targets: a weapon / art / kick region touched it.
func struck() -> void:
	struck_by_player(null)

## CharacterSpells.hit_bones: a spell shot region touched it.
func take_player_hit(_pw: float, _fl: int, _from: Vector2, _kick := false) -> void:
	struck_by_player(null)
