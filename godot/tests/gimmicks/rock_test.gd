# Headless test: godot --headless --path godot --script res://tests/gimmicks/rock_test.gd   (docs/gimmicks/Rock.md fix list 1-8)
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _world() -> StageHit:   # 60 x 30 tiles, solid floor row 20 (y 320), solid side columns
	var h := StageHit.new()
	h.w = 60
	h.h = 30
	h.data.resize(60 * 30 * 2)
	for y in 30:
		for x in 60:
			h.data[(y * 60 + x) * 2 + 1] = 3 if (y >= 20 or x == 0 or x == 59) else 0
	return h

func _run(n: Node, secs: float, ticks := 60.0) -> void:
	for i in int(secs * ticks + 0.5):
		n.step(1.0 / ticks)

func _init() -> void:
	GameInput.setup()
	# ---- placements: Normal and Hard params of the real stage 00_04 ----
	var hit := StageHit.load_bin("res://assets/stage00_04/stage00_04_hit.bin")
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)
	for hard in [false, true]:
		var so := StageObjects.new()
		root.add_child(so)
		so.setup(hit, "00_04", [p], hard)
		var rocks := []
		for o in so.get_children():
			if o is GimmickRock:
				rocks.append(o)
		_check("%s: 5 Rock spawners" % ("Hard" if hard else "Normal"), rocks.size() == 5, str(rocks.size()))
		var r94: GimmickRock = so.nodes_by_index[94]
		var r95: GimmickRock = so.nodes_by_index[95]
		_check("%s: #94 left, interval %.1f, endless" % ["Hard" if hard else "Normal", r94.interval], r94.dir == -1 and absf(r94.interval - (3.0 if hard else 5.0)) < 0.001 and r94.endless and r94.position == Vector2(1648, 2665))
		_check("%s: #95 right, interval %.1f" % ["Hard" if hard else "Normal", r95.interval], r95.dir == 1 and absf(r95.interval - (5.0 if hard else 8.0)) < 0.001)
		for r in rocks:
			r.set_physics_process(false)
		# first boulder after one full interval, then every interval
		var before := so.get_child_count()
		_run(r94, r94.interval - 0.1)
		_check("no boulder before the interval", r94.spawned == 0)
		_run(r94, 0.2)
		_check("first boulder after one interval", r94.spawned == 1)
		_run(r94, r94.interval + 0.1)
		_check("second after another interval, none capped", r94.spawned == 2)
		so.process_mode = Node.PROCESS_MODE_DISABLED
	await process_frame

	# ---- physics on a flat synthetic world ----
	var w := _world()
	var so := StageObjects.new()
	so.hit = w
	root.add_child(so)
	var b := RockBoulder.spawn(so, Vector2(300, 150), 1)
	b.set_physics_process(false)
	await process_frame
	_check("not a player-attack target (rule 9)", not b.has_method("hurt_rect") and not b.has_method("take_player_hit"))
	_check("is in the stage bones list", so.bones.has(b))
	_run(b, 0.05)
	_check("appear: palette shift 5 for the first 0.1 s", b.spr.material != null and b.spr.material == b._mat_shift[5] and int(b.spr.material.get_shader_parameter("palette_offset")) == 5 and b.spr.material.get_shader_parameter("shift_all"))
	_run(b, 0.1)
	_check("appear state 0 for 0.2 s, harmless", b.state == 0 and not b.harmful)
	_check("appear: palette shift 6 for the second 0.1 s", b.spr.material == b._mat_shift[6])
	_run(b, 0.2)
	_check("plain palette after the appear state", b.spr.material == b._mat_plain)
	_check("then falls: state 1, harmful", b.state == 1 and b.harmful)
	var t := 0.0
	while b.state == 1 and t < 5.0:
		_run(b, 1.0 / 60.0)
		t += 1.0 / 60.0
	_check("lands and rolls", b.state == 2 and not b.airborne, "t=%.2f y=%.1f" % [t, b.position.y])
	_check("feet on the floor (y 320 - 21)", absf(b.position.y - 299.0) <= 1.5, str(b.position.y))
	_check("landing SE 0x100 then roll SE 0x101", SePlayer.played.has(SePlayer.cue(0x100)) and SePlayer.played.has(SePlayer.cue(0x101)))
	var x0 := b.position.x
	_check("roll SE handle kept while rolling (instance limit 1)", b.rolling_sound)
	_run(b, 1.0)
	_check("rolls right on flat ground, 133.3 px/s^2", b.position.x > x0 + 40.0 and absf(b.speed - 133.333) < 4.0, "dx=%.1f v=%.1f" % [b.position.x - x0, b.speed])
	_check("spin clockwise when rolling right", b.angle > 0.0)
	# the circle region hits players only: 10 % of max HP
	var rect := Rect2(b.position - Vector2(4, 8), Vector2(8, 16))
	_check("region hits an overlapping player rect", b.hits_rect(rect))
	_check("percent attack flags 0x30001, power 10", b.flags == 0x30001 and b.atk == 10.0 and CvDamage.enemy_hits_player(b.atk, b.flags, 0.0, 0.0, 300.0, []) == 30.0)
	b.on_player_hit()
	_check("0.5 s re-hit gate", not b.hits_rect(rect))
	_run(b, 0.51)
	rect = Rect2(b.position - Vector2(4, 8), Vector2(8, 16))
	_check("hits again after 0.5 s", b.hits_rect(rect))
	_check("far player rect not hit", not b.hits_rect(Rect2(b.position + Vector2(60, 0), Vector2(8, 16))))
	# wall: 25.2 px ahead on the spawn side (column 59 = x 944)
	t = 0.0
	while b.state == 2 and t < 30.0:
		_run(b, 1.0 / 60.0)
		t += 1.0 / 60.0
	_check("breaks at the right wall", b.state >= 3, "state=%d x=%.1f t=%.1f" % [b.state, b.position.x, t])
	_check("broke ~25 px before the wall", b.position.x > 944.0 - 40.0 and b.position.x < 944.0 - 20.0, str(b.position.x))
	_check("roll SE stopped at the break", not b.rolling_sound and b.roll_handle == null)
	_check("SE 0xfe at the break", SePlayer.played.has(SePlayer.cue(0xfe)))
	_run(b, 0.05)
	_check("pieces flying, no longer harmful", b.pieces != null and is_instance_valid(b.pieces) and not b.harmful)
	_check("one piece per part of frame 10 (11 parts)", b.pieces.pieces.size() == 11, str(b.pieces.pieces.size()))
	_run(b.pieces, 6.0)
	await process_frame
	_run(b, 0.1)
	await process_frame
	await process_frame
	_check("pieces freed, boulder removed", not is_instance_valid(b) and not so.bones.has(b))
	await process_frame

	# ---- left spawn, rolls left ----
	var bl := RockBoulder.spawn(so, Vector2(600, 150), -1)
	bl.set_physics_process(false)
	await process_frame
	_run(bl, 0.2 + 3.0)
	var xl := bl.position.x
	_run(bl, 1.0)
	_check("left boulder rolls left", bl.state == 2 and bl.position.x < xl - 10.0, "dx=%.1f" % (bl.position.x - xl))
	_check("spin counter-clockwise rolling left", bl.angle > 180.0 or bl.angle < 0.001)

	# ---- tile contact rules ----
	var bs := RockBoulder.spawn(so, Vector2(300, 150), 1)
	bs.set_physics_process(false)
	bs._contact(0x45)   # "/" floor slope, 45 deg: downhill left
	_check("45 deg '/' slope: dir (-1, 1) normalised, factor 1.4", bs.dir.x < 0.0 and absf(bs.dir.y - absf(bs.dir.x)) < 0.001 and bs.factor == 1.4)
	bs._contact(0x41)   # "\" floor slope: downhill right
	_check("'\\' slope: rolls right, even though it was left", bs.dir.x > 0.0 and bs.factor == 1.4)
	bs._contact(0x81)   # 1:2
	_check("1:2 slope: factor 1.2, dir (2, 1)", bs.factor == 1.2 and absf(bs.dir.x - 2.0 * bs.dir.y) < 0.001)
	bs._contact(0xc1)   # 1:4
	_check("1:4 slope: factor 1.1, dir (4, 1)", bs.factor == 1.1 and absf(bs.dir.x - 4.0 * bs.dir.y) < 0.001)
	bs._contact(0x03)
	_check("flat tile keeps the sign the slope gave, factor 1", bs.dir == Vector2.RIGHT and bs.factor == 1.0)
	bs._contact(0x43)   # ceiling slope
	_check("ceiling slope tile breaks the boulder", bs.state == 3)
	bs.queue_free()

	# ---- life: breaks (removed) after 25 s ----
	var bt := RockBoulder.spawn(so, Vector2(400, 150), -1)
	bt.set_physics_process(false)
	await process_frame
	bt.life = 24.9
	_run(bt, 0.2)
	_check("removed after 25 s of life", bt.dead)

	# ---- spawner above the map (y -32): factor 1.0 fall ----
	var ba := RockBoulder.spawn(so, Vector2(300, -32), 1)
	ba.set_physics_process(false)
	await process_frame
	_run(ba, 0.2)
	_run(ba, 1.0)
	_check("above y 42 the fall factor is 1.0 (133 px/s^2)", ba.factor == 1.0 and ba.state == 1 and ba.speed < 140.0, "v=%.1f f=%.1f" % [ba.speed, ba.factor])

	# ---- effects free with the stage ----
	var bp := RockBoulder.spawn(so, Vector2(300, 150), 1)
	bp.set_physics_process(false)
	await process_frame
	_run(bp, 0.2)
	bp._start_break()
	_run(bp, 0.05)
	var pcs := bp.pieces
	var cnt := so.get_child_count()
	so.queue_free()
	await process_frame
	await process_frame
	_check("pieces freed with the stage", pcs == null or not is_instance_valid(pcs))
	# audit 2026-11-29 item 3: the rolling loop SE stops when the boulder is freed mid-roll
	SePlayer.enabled = true
	var so2 := StageObjects.new()
	root.add_child(so2)
	so2.setup(hit, "00_04", [p], false)
	var br := RockBoulder.spawn(so2, Vector2(300, 150), 1)
	br.set_physics_process(false)
	await process_frame
	_run(br, 1.0)
	var rh := AudioStreamPlayer2D.new()   # stand-in for the loop voice (no stream headless)
	root.add_child(rh)
	br.roll_handle = rh
	_check("roll loop handle exists while rolling", is_instance_valid(rh))
	br.queue_free()
	await process_frame
	await process_frame
	_check("roll loop SE stopped when the boulder is freed", not is_instance_valid(rh) or rh.is_queued_for_deletion())
	print("DONE fails=", fails)
	quit(1 if fails else 0)
