# Modes 2 and 3 of DllShotFumaSoul (id 0x59): Init ORs the hit flags with 8 (vt+0x1c4 / vt+0x164), so these shots are breakable by the player's attacks (CLAUDE.md rule 9: yes;
# evidence: dllshotSoulFumaRyukibi Init 0x85311b18 `vt+0x164(flags | 8)` and the player-attack slot vt+0x48 0x85312ae8, which acts on modes 2 and 3 only).
# `take_player_hit` exists only on this subclass (CharacterAttack treats every shot with the method as a target).
class_name DllShotFumaSoulBreakable extends DllShotFumaSoul

func hurt_rect() -> Rect2:
	return box_rect()

func take_player_hit(_power: float, _flags: int, _from: Vector2, _kick := false) -> float:
	_stop()
	return 0.0
