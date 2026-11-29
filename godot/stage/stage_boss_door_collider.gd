# ---- boss door: shutter_boss.png (16x64). p0 1 = hangs from the ceiling, else stands on the floor. State machine from the update 0x823805c8
# (docs/STAGES.md "Boss door and footSwitch"): fc (obj+0xfc) = extension 0..1, collision tiles type 3 for (fc*64)>>4 of 4 rows, else 0.
# Message 0x20a(byte b) from the parent footSwitch (handler 0x82380bb8): req_closed (obj+0x106) = 1 xor b (ctor: 1 = closed).
# 3 closing/closed: fc += 2 dt; req_closed == 0 -> 2 | 2 open: fc -= 2 dt; req_closed -> 4 | 4 hold: fc -= 2 dt, p1 seconds (obj+0x100), then -> 3.
# bossDoor (docs/gimmicks/bossDoor.md, vtable 0x821e5ab8). Draw 0x82380768: one 16 x (fc x 64) quad, the texture's BOTTOM fc part with its bottom row at the free end (a floor door
# shows it flipped vertically, drawn upward). Collider (region slot 0x82380448): the 4 tile cells (n = floor(fc x 64 / 16)) plus a solid box over the drawn extent (kind 0x10000003,
# `BossDoorCollider`); its room scope (the room check of Init) is not modelled (movers are not room-scoped). SE 0xf2 SE_GM_ROOM_MOVE at the start of both the opening and the
# closing, 0xeb when fully closed. The stage's boss-finished flag (0x80) forces req_closed = 0 for every door (`forced_open`).
extends StageMover
var door: Sprite2D = null
func _init() -> void:
	solid = true
func active() -> bool:
	return door != null and is_instance_valid(door) and door.fc > 0.0
func rect() -> Rect2:   # x .. x + 16, fc x 64 px from the anchor (down for a ceiling door, up for a floor door)
	var len: float = door.fc * 64.0
	return Rect2(door.position.x, door.ty0 if door.ceil else door.ty0 - len, 16.0, len)
