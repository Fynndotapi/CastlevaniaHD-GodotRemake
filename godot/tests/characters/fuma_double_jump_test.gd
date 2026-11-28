# Headless test: godot --headless --path godot --script res://tests/characters/fuma_double_jump_test.gd --fixed-fps 60
# Double jump look (roadmap M2/20 Bug, docs/characters/fuma.md 8, PLAYER_PHYSICS.md "Jump anims"), CONFIRMED from dllSoma / dllFuma:
# - state 0xc (Air.DOUBLE) always leaves to 0xd (Air.DAMP), at vy >= -8, a ceiling or a jump release (0x830add38 / 0x83649658), never to 0xf;
# - 0xc -> 0xd writes no anim and the 0xd Enter / Update write none, so the double jump anim 0x20 keeps running until 0xf writes 0x22;
# - 0xb -> 0xd writes 0x22 at the change (0x830ad6c8): after a plain jump the fall starts in 0xd.
# Fuma: 0x20 = OPD 7 (4 frames x 2 ticks = one turn, table mode 2 = the host sprite loop flag) loops through 0xc and 0xd;
# 0x22 = OPD 6 rakka (mode 0) plays once and holds frame 11. Soma / Jonathan: same flow, their 0x20 (mode 0) holds its last frame.
extends SceneTree
const FLOOR := 480
var fails := 0
var world: Node2D

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	world = Node2D.new()
	root.add_child(world)
	var fdef: CharacterDef = CharacterRegistry.kit(CharacterRegistry.FUMA).player_def()
	_eq("Fuma table modes: 0x20 loops (2), 0x22 holds (0)", [fdef.mode_of(0x20), fdef.mode_of(0x22)], [2, 0])
	# Fuma, tapped double jump
	var r: Dictionary = await _run(CharacterRegistry.FUMA, false)
	_flow("Fuma tap", r, "a007", "a006")
	_eq("Fuma tap: spin loops (more than its 4 frames)", r.spin_frames > 4, true)
	print("Fuma tap: spin ", r.spin_ticks, " ticks = ", r.spin_ticks / 8.0, " turns")
	# Fuma, double jump with A held
	r = await _run(CharacterRegistry.FUMA, true)
	_flow("Fuma held", r, "a007", "a006")
	_eq("Fuma held: 0xc -> 0xd at vy >= -8, 0xd -> 0xf at vy >= 0", [r.damp_vy >= Player.FALL_VY, r.fall_vy >= 0.0], [true, true])
	print("Fuma held: spin ", r.spin_ticks, " ticks = ", r.spin_ticks / 8.0, " turns")
	var fseq: Array = r.seq
	# a long fall from height: rakka plays frame 12 (index 0), then frame 11 (index 1) and holds it
	var p: Player = r.p
	p.fy = FLOOR - 300; p.position.y = p.fy; p.on_ground = false; p.vel = Vector2.ZERO; p.air_jump_used = true; p._air(Player.Air.FALL)
	p.script_in = Vector3.ZERO
	var fall: Array = []
	for i in 120:
		await physics_frame
		if String(p.spr.animation) == "a006" and (fall.is_empty() or fall[-1] != p.spr.frame):
			fall.append(p.spr.frame)
		if p.on_ground:
			break
	_eq("Fuma fall: frame 0 then frame 1, then holds (no restart)", fall, [0, 1])
	p.queue_free()
	# Soma and Jonathan: the same flow (shared core); only the 0xc -> 0xd change at vy >= -8 is new, the anims are theirs
	for cid in [CharacterRegistry.SOMA, CharacterRegistry.JONATHAN]:
		var d: CharacterDef = CharacterRegistry.kit(cid).player_def()
		var dj := "a%03d" % d.opd_of(0x20)
		var fl := "a%03d" % d.opd_of(0x22)
		_eq("%s table modes 0x20 / 0x22 = 0 (play once, hold)" % d.key, [d.mode_of(0x20), d.mode_of(0x22)], [0, 0])
		for held in [false, true]:
			r = await _run(cid, held)
			_flow("%s %s" % [d.key, "held" if held else "tap"], r, dj, fl)
			r.p.queue_free()
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)

# One jump + double jump; returns per-frame (air state, anim, frame, vy) after the double-jump press.
func _run(cid: int, held: bool) -> Dictionary:
	var kit := CharacterRegistry.kit(cid)
	var def: CharacterDef = kit.player_def()
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	var p := Player.new()
	p.def = def
	p.hit = h
	p.use_script = true
	p.fx = 480.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(480, FLOOR)
	world.add_child(p)
	kit.build(p, null, SaveData.new())
	await physics_frame
	await physics_frame
	p.script_in = Vector3(0, 1, 0)   # first jump held to its top (a tap would cut it: 0xe)
	var rise_anim := ""   # anim right after the first jump's 0xb -> 0xd change
	var pressed := false
	var rows: Array = []
	var steps := 0
	while steps < 400:
		var was := p.air
		await physics_frame
		steps += 1
		if not pressed and was == Player.Air.RISE and p.air == Player.Air.DAMP:
			rise_anim = String(p.spr.animation)
			p.script_in = Vector3.ZERO   # release one frame, then press again
		elif not pressed and rise_anim != "" and not p.on_ground:
			p.script_in = Vector3(0, 1, 0)   # press at the top of the first jump
			pressed = true
			await physics_frame
			steps += 1
			if not held:
				p.script_in = Vector3.ZERO
		if pressed:
			rows.append([p.air, String(p.spr.animation), p.spr.frame, p.vel.y])
			if p.on_ground:
				break
	p.script_in = Vector3.ZERO
	var states: Array = []
	var seq: Array = []
	var spin_frames := 0
	var damp_vy := -INF
	var fall_vy := -INF
	var spin_ticks := 0
	var dj := "a%03d" % def.opd_of(0x20)
	for i in rows.size():
		var row: Array = rows[i]
		if states.is_empty() or states[-1] != row[0]:
			states.append(row[0])
			if row[0] == Player.Air.DAMP and damp_vy == -INF:
				damp_vy = row[3]
			if row[0] == Player.Air.FALL and fall_vy == -INF:
				fall_vy = row[3]
		var e := [row[1], row[2]]
		if seq.is_empty() or seq[-1] != e:
			seq.append(e)
			if row[1] == dj:
				spin_frames += 1
		if row[1] == dj:
			spin_ticks += 1
	return {p = p, rows = rows, states = states, seq = seq, spin_frames = spin_frames, spin_ticks = spin_ticks, damp_vy = damp_vy, fall_vy = fall_vy, rise_anim = rise_anim}

func _flow(tag: String, r: Dictionary, dj: String, fl: String) -> void:
	var st: Array = r.states
	_eq(tag + ": first jump 0xb -> 0xd shows the fall at once (0x830ad6c8)", r.rise_anim, fl)
	_eq(tag + ": air states 0xc -> 0xd -> 0xf (never 0xc -> 0xf)", st.slice(0, 3), [Player.Air.DOUBLE, Player.Air.DAMP, Player.Air.FALL])
	var ok := true
	for row in r.rows:
		if row[0] == Player.Air.DOUBLE or row[0] == Player.Air.DAMP:
			ok = ok and row[1] == dj
		elif row[0] == Player.Air.FALL:
			ok = ok and row[1] == fl
	_eq(tag + ": double jump anim through 0xc and 0xd, the fall only in 0xf", ok, true)

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
	else:
		print("PASS ", name)
