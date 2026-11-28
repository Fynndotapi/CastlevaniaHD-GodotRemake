# Debug (not a test): godot --headless --fixed-fps 60 --path godot --script res://tests/tools/char_air_anim.gd -- <char id> [lift px, default 0 = a jump]
# Prints every body anim change of a character falling (lift) or jumping straight up and landing, with the OPD anim name and the DLL ids it came from.
extends SceneTree
const FLOOR := 480
func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	var a := OS.get_cmdline_user_args()
	var ch := int(a[0]) if a.size() > 0 else 10
	var lift := float(a[1]) if a.size() > 1 else 0.0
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
	var sf: SpriteFrames = p.spr.sprite_frames
	print("char %d %s: %d anims; remap of DLL ids 0x1c jump %s, 0x1f jump-walk %s, 0x22 fall %s, 0x20 double %s, land 0x13/0x14 %s %s" % [ch, def.key, sf.get_animation_names().size(), def.opd_of(0x1c), def.opd_of(0x1f), def.opd_of(0x22), def.opd_of(0x20), def.opd_of(0x13), def.opd_of(0x14)])
	if lift > 0.0:
		p.fy = FLOOR - lift
		p.position.y = p.fy
		p.on_ground = false
		p._air(Player.Air.FALL)
	else:
		p.script_in = Vector3(0, 1, 0)
	var n := 0
	var last := ""
	while n < 140:
		await physics_frame
		if n == 4:
			p.script_in = Vector3.ZERO
		var key := "%s|%s|%s" % [p.spr.animation, p.on_ground, p.land]
		if key != last:
			print("t=%03d anim=%s (%d frames) on_ground=%s land=%d y=%.0f" % [n, p.spr.animation, sf.get_frame_count(p.spr.animation), p.on_ground, p.land, p.position.y - FLOOR])
			last = key
		n += 1
	quit()
