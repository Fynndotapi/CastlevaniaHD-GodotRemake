# Headless test: godot --headless --fixed-fps 60 --path godot --script res://tests/characters/julius_hold_landing_test.gd
# Regression (V 2026-10-28): a held whip that lands must show the stand hold on its LAST frame; it used to replay the whole stand lash from frame 0
# (BelmontArts did not forward take_seek_end to the held whip). Needs --fixed-fps 60 so the sprite advances like the physics frames.
extends SceneTree
const FLOOR := 480
var fails := 0

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
	print("PASS " if got == want else "FAIL ", name, " ", got)

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	for ch in [3, 4, 5]:   # Jonathan, Julius, Richter share the Belmont held whip
		await _one(ch)
	print("DONE fails=", fails)
	quit(1 if fails else 0)

func _one(ch: int) -> void:
	var kit := CharacterRegistry.kit(ch)
	var def: CharacterDef = kit.player_def()
	var world := Node2D.new()
	root.add_child(world)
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
	var arts := p.skill as BelmontArts
	var whip := arts.inner as BelmontHeldWhip
	p.facing = 1
	p.fy = FLOOR - 220.0
	p.position.y = p.fy
	p.on_ground = false
	p._air(Player.Air.FALL)
	p.attack.script_aim = Vector2.ZERO
	await physics_frame
	p.attack.request(0)
	whip.script_x = true
	var n := 0
	while not (p.on_ground and whip.active) and n < 300:
		await physics_frame
		n += 1
	_eq("%s: the held whip is active on the floor after the fall" % def.key, [p.on_ground, whip.active], [true, true])
	await physics_frame
	await physics_frame
	var frames := p.spr.sprite_frames.get_frame_count(p.spr.animation)
	_eq("%s: landed hold starts on the last frame of its anim, not a replayed lash" % def.key, p.spr.frame >= frames - 1, true)
	world.queue_free()
	await physics_frame
