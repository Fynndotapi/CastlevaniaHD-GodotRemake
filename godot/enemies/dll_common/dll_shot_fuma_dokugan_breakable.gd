# Modes 2 (fragment) and 4 (rain skull) of DllShotFumaDokugan (id 0x56): Init ORs the hit flags with 8 (vt+0x1c4 / vt+0x164), and the player-attack slot 0x85212bb8 acts on exactly
# these two modes: BREAKABLE by the player's attacks (CLAUDE.md rule 9: yes; a broken rain skull still splashes). `take_player_hit` exists only here.
class_name DllShotFumaDokuganBreakable extends DllShotFumaDokugan

func hurt_rect() -> Rect2:
	return box_rect()

func take_player_hit(_power: float, _flags: int, _from: Vector2, _kick := false) -> float:
	_stop()
	return 0.0
