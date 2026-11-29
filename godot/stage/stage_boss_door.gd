# bossDoor node (inner class StageObjects.BossDoor until M10 P4; the state machine comment is on stage_boss_door_collider.gd).
extends Sprite2D
const SE_CLOSED := 235       # 0xeb = SE_GM_DOOR_STONE_CLOSE (se.json)
const SE_MOVE := 242         # 0xf2 = SE_GM_ROOM_MOVE: the door's move sound at the start of the opening and of the closing
var forced_open := false     # stage flag 0x80 (boss finished): req_closed forced to 0
var hit: StageHit
var tx := 0
var ty0 := 0                 # first row pixel y (obj+0xf0)
var ceil := false
var hold := 0.0              # p1
var fc := 1.0
var state := 3               # state 0 (wait for sprite load) skipped
var t := 0.0
var req_closed := true
var tex_h := 64
const BossDoorCollider := preload("res://stage/stage_boss_door_collider.gd")
var collider: BossDoorCollider = null
func closed() -> bool:
	return fc > 0.0
func message(b: bool) -> void:
	req_closed = not b
func force_open() -> void:   # test / debug helper: opens and keeps open
	req_closed = false
func step(dt: float) -> void:
	var want_closed := req_closed and not forced_open   # Update 0x823805c8: [0x8291d9c8]+8 bit 7 forces the request to 0
	match state:
		3:
			var was := fc
			fc += 2.0 * dt
			if fc >= 1.0:
				fc = 1.0
				if was < 1.0:
					SePlayer.play(SE_CLOSED, position)   # 0xeb SE_GM_DOOR_STONE_CLOSE when fully closed
			if not want_closed:
				t = 0.0
				state = 2
				SePlayer.play(SE_MOVE, position)   # 0xf2 when it starts opening
		2:
			fc = maxf(fc - 2.0 * dt, 0.0)
			if want_closed:
				t = 0.0
				state = 4
		4:
			fc = maxf(fc - 2.0 * dt, 0.0)
			t += dt
			if t >= hold:
				t = 0.0
				state = 3
				SePlayer.play(SE_MOVE, position)   # 0xf2 when the hold ends and it starts closing (STAGES.md)
	_apply()
func _apply() -> void:
	var n := int(fc * 64.0) >> 4
	for i in 4:
		var y := ty0 + 16 * i if ceil else ty0 - 16 * (i + 1)
		var ti := (y >> 4) * hit.w + tx
		if y >= 0 and ti >= 0 and ti < hit.w * hit.h:
			hit.set_type(tx, y >> 4, 3 if i < n else 0)   # the hit map overlay (0 = the grid shows)
	var vis := int(fc * tex_h)   # the quad is fc x 64 px long, texture V from 1 - fc at the anchor to 1 at the free end: the texture's bottom fc part
	region_enabled = true
	region_rect = Rect2(0, tex_h - vis, 16, vis)
	flip_v = not ceil   # a floor door grows upward with the picture upside down (its bottom row at the free end, the top)
	position.y = ty0 if ceil else ty0 - vis
	visible = vis > 0
