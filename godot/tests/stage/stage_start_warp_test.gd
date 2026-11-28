# Headless test: godot --headless --path godot --script res://tests/stage/stage_start_warp_test.gd [-- <stage id> ...]
# Stage checklist step 4 / 3 of a stage (docs/stages/00_05.md, 00_03.md; 00_00.md fix 3): the start points read from the set.dat (slot % count, alternating sides) with their
# start facing (flag 1 = right, flag 0 = left), the loaded players standing on them facing that way, and, on a stage with warpFrames, one trip through an active frame
# (the frame's destination reached after the ~4.7 s sequence). Built through the real StageLoader. A stage is added as a row of STAGES.
extends SceneTree
var fails := 0

# facing = start_facing() per slot of the file; spawns = number of start points in the file; warp = ride one active warpFrame.
const STAGES := {
	"00_05": {"spawns": 4, "facing": [1, -1, 1, -1], "pos": [Vector2(366, 2336), Vector2(3984, 2336), Vector2(366, 2336), Vector2(3984, 2336)], "warp": true},
	"00_03": {"spawns": 6, "facing": [-1, -1, -1, -1, -1, -1], "pos": [Vector2(3024, 351), Vector2(3048, 351), Vector2(3072, 351), Vector2(3096, 351), Vector2(3120, 351), Vector2(3144, 351)], "warp": false},
	"00_04": {"spawns": 6, "facing": [1, -1, 1, -1, 1, -1], "pos": [Vector2(244, 2096), Vector2(5436, 2096), Vector2(260, 2096), Vector2(5420, 2096), Vector2(276, 2096), Vector2(5404, 2096)], "warp": false},
	"00_07": {"spawns": 4, "facing": [1, 1, 1, 1], "pos": [Vector2(186, 2160), Vector2(3780, 2160), Vector2(3708, 1984), Vector2(258, 1984)], "warp": false},
	"00_08": {"spawns": 4, "facing": [1, 1, 1, 1], "pos": [Vector2(208, 2032), Vector2(192, 2032), Vector2(176, 2032), Vector2(160, 2032)], "warp": false},
	"00_09": {"spawns": 6, "facing": [1, 1, 1, 1, 1, 1], "pos": [Vector2(240, 2816), Vector2(264, 2816), Vector2(288, 2816), Vector2(312, 2816), Vector2(336, 2816), Vector2(360, 2816)], "warp": false},
	"00_10": {"spawns": 6, "facing": [1, 1, 1, 1, 1, 1], "pos": [Vector2(192, 3200), Vector2(208, 3200), Vector2(224, 3200), Vector2(240, 3200), Vector2(256, 3200), Vector2(272, 3200)], "warp": false},
	"00_11": {"spawns": 6, "facing": [1, -1, 1, -1, 1, -1], "pos": [Vector2(368, 2432), Vector2(4080, 2432), Vector2(384, 2432), Vector2(4064, 2432), Vector2(400, 2432), Vector2(4048, 2432)], "warp": false, "no_zones": true},
}

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	GameInput.setup()
	SePlayer.enabled = false
	var ids: Array = OS.get_cmdline_user_args()
	if ids.is_empty():
		ids = STAGES.keys()
	for id in ids:
		await _stage(String(id))
	print("DONE fails=", fails)
	quit(1 if fails else 0)

func _stage(id: String) -> void:
	var cfg: Dictionary = STAGES[id]
	var host := Node2D.new()
	root.add_child(host)
	var n: int = cfg.spawns
	var specs := []
	for i in n:
		specs.append({"char": 1, "color": 0})
	var ld := StageLoader.new()
	ld.build(host, id, specs, 0)
	var so := ld.objs
	var hit := ld.hit
	var tag := "[%s] " % id
	_check(tag + "%d start points in the set file" % n, so.data.get("spawns", []).size() == n, str(so.data.get("spawns", []).size()))
	for i in n:
		var p: Player = ld.players[i]
		var want_pos: Vector2 = cfg.pos[i]
		_check(tag + "slot %d: start point %s, facing %d" % [i, str(want_pos), cfg.facing[i]], so.start_facing(i) == cfg.facing[i] and ld.spawn_of(i).distance_to(want_pos) <= 2.0 and p.facing == cfg.facing[i] and p.position.distance_to(ld.spawn_of(i)) < 0.01, "facing %d pos %s" % [p.facing, str(p.position)])
	# zone byte 10 (00_00 fix 1, ENEMY_AI.md "Zones"): a byte 10 = 0 zone keeps the raw random point (inside the zone rect) as built, whatever floor lies below
	var zone_ok: bool = not so.zones.is_empty() or cfg.get("no_zones", false)   # no_zones: a stage whose set.dat has no zones (00_11)
	var zinfo := ""
	for z in so.zones:
		if int(z.z.b10) != 0:
			continue
		for e in z.members:
			var inside: bool = e.position.x >= float(z.z.x0) and e.position.x <= float(z.z.x1) and e.position.y >= float(z.z.y0) and e.position.y <= float(z.z.y1)
			zone_ok = zone_ok and inside
			zinfo += " %s" % str(e.position)
	_check(tag + "byte 10 = 0 zone members keep the raw random point inside the zone rect" + zinfo, zone_ok)
	await _frames(60)
	var all_free := true
	for p in ld.players:
		all_free = all_free and not hit.solid(int(p.position.x), int(p.position.y) - 1) and not hit.solid(int(p.position.x), int(p.position.y) - 40)
	_check(tag + "after 1 s every start-point player is free of solid", all_free)
	if cfg.warp:
		await _warp(tag, ld)
	host.queue_free()
	await _frames(2)

func _frames(k: int) -> void:
	for i in k:
		await physics_frame

func hit_solid(ld: StageLoader, pt: Vector2) -> bool:   # the player's body free of solid (the destination sits in the air: the player lands below it)
	return ld.hit.solid(int(pt.x), int(pt.y) - 1) or ld.hit.solid(int(pt.x), int(pt.y) - 30)

# One trip through an active warpFrame whose floor row shares the frame's room id (the first light of 00_05 does not: its floor row 123 is room 82, the frame point room 71,
# so a player standing on the floor is refused there: open, docs/gimmicks/warpFrame.md). The RT press is held by a hook, the sequence runs to the frame's destination.
func _warp(tag: String, ld: StageLoader) -> void:
	var so := ld.objs
	var p: Player = ld.players[0]
	var fr: GimmickWarpFrame = null
	var frames := 0
	var usable := 0
	for ch in so.get_children():
		if ch is GimmickWarpFrame:
			frames += 1
			p.position = ch.floor_pt
			if ch.in_range(p):
				usable += 1
			if fr == null and ch.active and ch.in_range(p):
				fr = ch
	_check(tag + "13 warpFrames in the stage, at least one active frame reachable from the floor", frames == 13 and fr != null, "%d frames" % frames)
	_check(tag + "every warpFrame is usable from its floor point (the range test reads the body-box centre: the first light's two frames of 00_05 too)", usable == frames, "%d of %d" % [usable, frames])
	if fr == null:
		return
	var held := [true]
	fr.use_pressed = func(): return held[0]
	p.position = fr.floor_pt
	p.fx = fr.floor_pt.x
	p.fy = fr.floor_pt.y
	p.vel = Vector2.ZERO
	var w0 := fr.warps
	var k := 0
	while fr.warps == w0 and k < 1200:
		await physics_frame
		k += 1
	held[0] = false
	await _frames(40)
	_check(tag + "warpFrame trip: one warp, the player at the destination", fr.warps == w0 + 1 and absf(p.position.x - fr.dest.x) < 3.0 and p.position.y >= fr.dest.y - 2.0 and not hit_solid(ld, p.position), "warps %d, pos %s, dest %s, %d frames" % [fr.warps, str(p.position), str(fr.dest), k])
	_check(tag + "the player is free again after the trip", not p.use_script and p.held_by == null)
