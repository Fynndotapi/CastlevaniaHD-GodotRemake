# Debug render (not headless): godot --path godot --script res://tests/tools/richter_attack_render.gd -- <out.png>
# Richter attack render (attack checklist step 12, docs/characters/richter.md RI-R1): the lash mid-swing (wp74, ground) facing right / left (rows 1 / 2) and the held whip
# (16-link rope, state 0x2a) at rest facing right / left (rows 3 / 4); the held whip in the air is the second column (down held: no pi/4 pose, RH-H1).
# Crouch lashes are NOT rendered (the crouch pose needs the input path; open). Scaled x1.6. Rules: tests/characters/richter_attack_fix_test.gd.
extends SceneTree
var cv: Node2D
var ps: Array = []
var ticks := 0

class Ground extends Node2D:
	func _draw() -> void:
		for r in 4:
			draw_line(Vector2(0, 80 + r * 100), Vector2(640, 80 + r * 100), Color.GREEN, 1.0)

func _init() -> void:
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	GameInput.setup()
	MenuInput.setup()
	cv = Node2D.new()
	cv.scale = Vector2(1.6, 1.6)
	root.add_child(cv)
	cv.add_child(Ground.new())
	var kit := CharacterRegistry.kit(5)
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for row in 4:
		for tx in h.w:
			h.data[(((80 + row * 100) >> 4) * h.w + tx) * 2 + 1] = 3
	for row in 4:
		for col in 2:
			var p := Player.new()
			p.def = kit.player_def()
			p.hit = h
			p.use_script = true
			var x := 100.0 + col * 150.0
			var y := 80.0 + row * 100.0
			p.fx = x; p.fy = y; p.on_ground = true
			p.position = Vector2(x, y)
			p.facing = 1 if row % 2 == 0 else -1
			cv.add_child(p)
			kit.build(p, null, SaveData.new())
			ps.append([p, row, col])

func _physics_process(_d: float) -> bool:
	ticks += 1
	if ticks == 4:
		for e in ps:
			var p: Player = e[0]
			if e[1] < 2:
				if e[2] == 0:
					(p.attack as RichterAttack).cooldowns = [0.0, 0.0]
					(p.attack as RichterAttack).request(0)
			else:
				var whip := (p.skill as BelmontArts).inner as BelmontHeldWhip
				if e[2] == 1:
					p.fy -= 50.0
					p.position.y = p.fy
					p.on_ground = false
					p.script_in.z = 1.0
				whip.script_x = true
				whip.begin()
	if ticks == 12:
		for e in ps:
			(e[0] as Player).process_mode = Node.PROCESS_MODE_DISABLED
	if ticks == 14:
		var args := OS.get_cmdline_user_args()
		var out: String = args[0] if args.size() > 0 else "user://richter_attack.png"
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		return true
	return false
