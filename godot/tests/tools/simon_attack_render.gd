# Debug render (not headless): godot --path godot --script res://tests/tools/simon_attack_render.gd -- <out.png>
# Simon attack render (attack checklist step 12, docs/characters/simon.md SI-R1): the lash mid-swing with each weapon set (level 0 wpaa / 1 wpab / 2 wpac) on the
# ground, facing right (top row) and left (second row), and the Vampire Killer fireball (right column: flying right / left, fire end right / left).
# Crouch and air lashes are NOT rendered here (those poses need the input path / a real jump; open). Scaled x2. End rules: tests/characters/simon_fireball_test.gd.
extends SceneTree
const FLOOR := 100
var cv: Node2D
var ps: Array = []
var ticks := 0

class Ground extends Node2D:
	func _draw() -> void:
		for r in 4:
			draw_line(Vector2(0, 40 + r * 100), Vector2(640, 40 + r * 100), Color.GREEN, 1.0)

func _init() -> void:
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	GameInput.setup()
	MenuInput.setup()
	cv = Node2D.new()
	cv.scale = Vector2(2, 2)
	root.add_child(cv)
	cv.add_child(Ground.new())
	var kit := CharacterRegistry.kit(10)
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for row in 4:
		for tx in h.w:
			h.data[(((40 + row * 100) >> 4) * h.w + tx) * 2 + 1] = 3
	for row in 2:
		for lv in 3:
			var save := SaveData.new()
			if lv > 0:
				for id in [1551, 1552, 1553, 1554, 1556]:
					save.acquire(id, 1)
					save.set_subweapon_counter(10, id, SaveData.COUNTER_MAX if lv == 2 else 12)
			var p := Player.new()
			p.def = kit.player_def()
			p.hit = h
			p.use_script = true
			var x := 70.0 + lv * 100.0
			var y := 40.0 + row * 100.0
			p.fx = x; p.fy = y; p.on_ground = true
			p.position = Vector2(x, y)
			p.facing = 1 if row % 2 == 0 else -1
			cv.add_child(p)
			kit.build(p, null, save)
			ps.append([p, row])

func _physics_process(_d: float) -> bool:
	ticks += 1
	if ticks == 4:
		for e in ps:
			var p: Player = e[0]
			(p.attack as SimonAttack).cooldowns = [0.0, 0.0]
			(p.attack as SimonAttack).request(0)
	if ticks == 10:
		for e in ps:
			(e[0] as Player).process_mode = Node.PROCESS_MODE_DISABLED
		for i in 4:
			var f := SimonFireball.new()
			f.setup_fireball(1 if i % 2 == 0 else -1, 1.0, Vector2.ZERO, 0)
			f.position = Vector2(400 + (i % 2) * 70, 20 if i < 2 else 120)
			f.process_mode = Node.PROCESS_MODE_DISABLED
			cv.add_child(f)
			if i >= 2:
				f._burn()
				f.process_mode = Node.PROCESS_MODE_DISABLED
	if ticks == 14:
		var args := OS.get_cmdline_user_args()
		var out: String = args[0] if args.size() > 0 else "user://simon_attack.png"
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		return true
	return false
