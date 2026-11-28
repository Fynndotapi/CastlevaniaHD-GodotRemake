# Debug (not a test): godot --headless --path godot --script res://tests/tools/richter_kick_anim.gd
# Prints, per physics frame of one ground Spin Kick, the sprite animation / frame, the art state and the player's motion.
extends SceneTree
const FLOOR := 480
func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	var kit := CharacterRegistry.kit(5)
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
	var save := SaveData.new()
	kit.build(p, null, save)
	await physics_frame
	await physics_frame
	var arts := p.skill as BelmontArts
	p.facing = 1
	arts.script_rb = true
	var sf: SpriteFrames = p.spr.sprite_frames
	print("anim a015 fps=%s frames=%d durations=%s speed_scale=%s" % [sf.get_animation_speed("a015"), sf.get_frame_count("a015"), [sf.get_frame_duration("a015", 0), sf.get_frame_duration("a015", 1), sf.get_frame_duration("a015", 5), sf.get_frame_duration("a015", 9)], p.spr.speed_scale])
	var n := 0
	var last := ""
	while n < 90:
		await physics_frame
		var s := "%s f%d art=%d on_ground=%s vx=%.0f y=%.1f" % [String(p.spr.animation), p.spr.frame, arts.running, p.on_ground, arts.vx, p.position.y - FLOOR]
		var key := "%s|%d|%d" % [p.spr.animation, p.spr.frame, arts.running]
		if key != last:
			print("t=%02d %s" % [n, s])
			last = key
		n += 1
	quit()
