## Tile-contact pre-check of the shell's contact check `0x82482ac0` (shell byte +0x15e = 1; DLC_ENEMIES.md "Tile-contact pre-check byte", SO-P6-2): a FORWARD trace from the
## contact point along unit(velocity) in 16 px steps, up to 1024 px. At a step point: the cell's room id differs from the shot's launch room (+0x15f), or the dynamic overlay
## byte there is not 0 -> the contact counts; else an empty cell (type 0) -> the contact is dropped (the shot passes); else the next step; past 1024 px -> dropped.
class_name ShotTilePrecheck extends RefCounted

const STEP := 16.0
const RANGE := 1024.0

## true = the tile contact counts, false = dropped. `launch_room` = hit.room_px of the spawn point (first update).
static func passes(hit: StageHit, pos: Vector2, vel: Vector2, launch_room: int) -> bool:
	if hit == null or vel.length_squared() < 1e-12:
		return false
	var dirv := vel.normalized()
	var k := 1
	while STEP * k <= RANGE:
		var p := pos + dirv * STEP * k
		if hit.room_px(p) != launch_room:
			return true
		var tx := floori(p.x / StageHit.TILE)
		var ty := floori(p.y / StageHit.TILE)
		if not hit.overlay.is_empty() and tx >= 0 and ty >= 0 and tx < hit.w and ty < hit.h and hit.overlay[ty * hit.w + tx] != 0:
			return true
		if hit.type_at(tx, ty) == 0:
			return false
		k += 1
	return false
