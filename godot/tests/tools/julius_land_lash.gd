# Debug (not a test): godot --headless --fixed-fps 60 --path godot --script res://tests/tools/julius_land_lash.gd -- [char id, default 4] [stroke aim y, default 0] [hold: X kept down]
# Prints, per change, the state of an air lash that lands: swing tick, body anim / frame, weapon anim / frame / visibility.
extends SceneTree
const FLOOR := 480
func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	var a := OS.get_cmdline_user_args()
	var ch := int(a[0]) if a.size() > 0 else 4
	var aim_y := float(a[1]) if a.size() > 1 else 0.0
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
	var atk := p.attack
	var arts := p.skill as BelmontArts
	var whip := arts.inner as BelmontHeldWhip
	var hold := a.size() > 2 and a[2] == "hold"
	p.facing = 1
	p.fy = FLOOR - (float(a[3]) if a.size() > 3 else 40.0)
	p.position.y = p.fy
	p.on_ground = false
	p._air(Player.Air.FALL)
	atk.script_aim = Vector2(0, aim_y)
	await physics_frame
	atk.request(0)
	whip.script_x = hold
	var n := 0
	var last := ""
	while n < 200:
		await physics_frame
		var wf := "%s f%d vis=%s" % [atk.spr.animation, atk.spr.frame, atk.spr.visible] if atk.spr != null else "-"
		var key := "%s|%d|%s|%s|%s|%d|%s" % [p.spr.animation, p.spr.frame, atk.attacking, wf, p.on_ground, int(atk.tick), whip.active]
		if key != last:
			print("t=%02d tick=%.0f/%.0f atk=%s air=%s ground=%s hold=%s body=%s f%d weapon=%s" % [n, atk.tick, atk.body_ticks, atk.attacking, atk.air, p.on_ground, whip.active, p.spr.animation, p.spr.frame, wf])
			last = key
		n += 1
	quit()
