# Headless test: godot --headless --path godot --script res://tests/characters/subweapon_tile_precheck_test.gd
# SO-P6-2 wiring (M2/22): shots whose exe ctor sets shell +0x15e = 1 (Knife / Kunai, Cross, Boomerang, Paper Airplane, Shuriken, Hymn note, Qing Long,
# Ghost Chaser, Nightmare, Axe) fly through the solid cells of their launch room when an empty cell of that room follows (ShotTilePrecheck, 0x82482ac0).
extends SceneTree
var fails := 0

func _eq(n: String, a, b) -> void:
	if a != b:
		fails += 1
		print("FAIL ", n, ": ", a, " != ", b)

## Row 10 (y 160..175): rooms 5 everywhere; cell 10 is a wall; cell 11 is air (room 5) or a wall of room `after_room`.
func _grid(after_wall: bool, after_room: int) -> StageHit:
	var sh := StageHit.new()
	sh.w = 60; sh.h = 40
	sh.data.resize(sh.w * sh.h * 2)
	for x in sh.w:
		sh.data[(10 * sh.w + x) * 2] = 5
	sh.data[(10 * sh.w + 10) * 2 + 1] = 3
	if after_wall:
		sh.data[(10 * sh.w + 11) * 2] = after_room
		sh.data[(10 * sh.w + 11) * 2 + 1] = 3
	return sh

func _knife(h: StageHit, precheck := true) -> BelmontKnife:
	var k := BelmontKnife.new()
	k.stage_hit = h
	k.tile_type = func(p: Vector2) -> int: return BelmontShot.contact_type(h, p)
	k.setup_knife(1, 10.0, Vector2(120, 168))
	k.tile_precheck = precheck
	root.add_child(k)
	await physics_frame
	return k

func _fly(k: BelmontKnife) -> void:
	for i in 40:
		k.step(1.0 / 60.0)

func _init() -> void:
	# every wired class carries the flag
	_eq("flags", [BelmontKnife.new().tile_precheck, BelmontCross.new().tile_precheck, BelmontBoomerang.new().tile_precheck, BelmontPaperAirplane.new().tile_precheck,
		BelmontShuriken.new().tile_precheck, MariaHymnNote.new().tile_precheck, MariaQingLong.new().tile_precheck], [true, true, true, true, true, true, true])
	_eq("base shot has no flag", BelmontRetroDagger.new().tile_precheck, false)
	# wall then room-5 air: the knife passes through
	var k := await _knife(_grid(false, 5))
	_fly(k)
	_eq("knife: wall + room-5 air: no bounce", k.bouncing, false)
	_eq("knife: launch room recorded", k.launch_room, 5)
	_eq("knife: flew past the wall", k.position.x > 176.0, true)
	# wall then a room-0 wall: the contact counts
	var k2 := await _knife(_grid(true, 0))
	_fly(k2)
	_eq("knife: wall then room-0 cell: bounces", k2.bouncing, true)
	# wall then a wall of the same room and no air within 1024 px: dropped
	var k3 := await _knife(_grid(true, 5))
	_fly(k3)
	_eq("knife: wall then room-5 wall, air beyond: no bounce", k3.bouncing, false)
	# without the flag the first contact bounces
	var k4 := await _knife(_grid(false, 5), false)
	_fly(k4)
	_eq("no flag: every tile contact bounces", k4.bouncing, true)
	# Ghost Chaser dissolve gate (state 4/5 tile contact)
	var h := _grid(false, 5)
	var gc := CharlotteGhostChaser.new()
	gc.pre_hit = h
	gc.vel = Vector2(100, 0)
	gc.launch_room = 5
	_eq("ghost chaser: wall + air ahead passes", ShotTilePrecheck.passes(h, Vector2(168, 168), gc.vel, gc.launch_room), false)
	# Nightmare keeps its own gate
	var nm := CharlotteNightmare.make(1, 1.0, Vector2(100, 168))
	nm.pre_hit = h
	_eq("nightmare: pre_hit set", nm.pre_hit != null, true)
	# Axe: the contact reaches its routine only after the trace
	var ax := EnemyAxe.new()
	ax.stage_hit = _grid(false, 5)
	ax.type_at = func(p: Vector2) -> int: return ax.stage_hit.type_at(int(floor(p.x)) >> 4, int(floor(p.y)) >> 4)
	ax.room0 = 5
	ax.vel = Vector2(150, 0)
	ax.position = Vector2(168, 168)
	ax._contact(Vector2(160, 168))
	_eq("axe: wall + room-5 air ahead: no bounce", ax.contacts, 0)
	var ax2 := EnemyAxe.new()
	ax2.stage_hit = _grid(true, 0)
	ax2.type_at = func(p: Vector2) -> int: return ax2.stage_hit.type_at(int(floor(p.x)) >> 4, int(floor(p.y)) >> 4)
	ax2.room0 = 5
	ax2.flag191 = true
	ax2.vel = Vector2(150, 0)
	ax2.position = Vector2(168, 168)
	ax2._contact(Vector2(160, 168))
	_eq("axe: wall then room-0 cell: the contact counts", ax2.contacts, 1)
	print("subweapon_tile_precheck_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
