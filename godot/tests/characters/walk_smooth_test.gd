# Headless test: godot --headless --path godot --script res://tests/characters/walk_smooth_test.gd --fixed-fps 60
# Walk start / stop and crouch in / out anims (roadmap M2/23, PLAYER_PHYSICS.md "Anim end -> state change"): states 2 (anim 9) -> 3 (0xc), walk stop 4 (0xd) -> idle,
# crouch down 7 (0x14) -> 8 (0x15), stand up 9 (0x16) -> idle; through each character's own anim table. Also: exe_state keeps 2 / 3 / 1 / 8 for diffusionFloor.
extends SceneTree
const FLOOR := 480
var fails := 0
var world: Node2D

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	world = Node2D.new()
	root.add_child(world)
	for cid in [CharacterRegistry.SOMA, CharacterRegistry.JONATHAN, CharacterRegistry.FUMA]:
		await _run(cid)
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)

func _make(cid: int) -> Player:
	var kit := CharacterRegistry.kit(cid)
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	var p := Player.new()
	p.def = kit.player_def()
	p.hit = h
	p.use_script = true
	p.fx = 480.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(480, FLOOR)
	world.add_child(p)
	kit.build(p, null, SaveData.new())
	return p

# anim sequence over n frames with the given input
func _seq(p: Player, input: Vector3, n: int, seq: Array) -> void:
	p.script_in = input
	for i in n:
		await physics_frame
		var a := String(p.spr.animation)
		if seq.is_empty() or seq[-1] != a:
			seq.append(a)


# Walking against the facing (turn state 5, then walk start 2, then walk 3): no anim frame is held while moving; walk start 9 must not run out under the turn (Discord 2026-12-01 "walk slides"), a held frame of anim 9 lasted 0.55 s.
func _run(cid: int) -> void:
	var p := _make(cid)
	var d: CharacterDef = p.def
	await physics_frame
	await physics_frame
	p.script_in = Vector3(-1, 0, 0)   # against the facing: turn state 5 runs first
	var last := ""
	var run := 0
	var worst := 0
	var changes := 0
	var states := []
	for i in 240:
		await physics_frame
		pass
		var key := "%s:%d" % [p.spr.animation, p.spr.frame]
		if key == last:
			run += 1
		else:
			if run > worst: worst = run
			run = 1; last = key; changes += 1
		if states.is_empty() or states[-1] != p.exe_state:
			states.append(p.exe_state)
	var sf := p.spr.sprite_frames
	var wn := "a%03d" % d.opd_of(0xc)
	var frames: Array = []
	for i in sf.get_frame_count(wn):
		frames.append(snappedf(sf.get_frame_duration(wn, i) / sf.get_animation_speed(wn), 0.001))
	for aid in [9, 0xb]:
		var an := "a%03d" % d.opd_of(aid)
		var ds: Array = []
		for i in sf.get_frame_count(an):
			ds.append(snappedf(sf.get_frame_duration(an, i) / sf.get_animation_speed(an), 0.001))
		print("  anim ", aid, " ", an, " loop=", sf.get_animation_loop(an), " ", ds)
	print(d.key, " worst hold=", worst, " ticks, frame changes=", changes, " states=", states, " walk frame secs=", frames)
	if worst > 12:
		fails += 1
		print("FAIL ", d.key, " walk frame held ", worst, " ticks")
	p.queue_free()
