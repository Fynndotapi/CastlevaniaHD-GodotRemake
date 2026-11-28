# Debug render (not headless): godot --path godot --script res://tests/tools/weapon_arts_render.gd -- <out prefix> [char Soma|Alucard] [weaponset rows e.g. 78,124] [marks] [Daybreak variant 0..12]
# Weapon arts (docs/attacks/art/): each art of the character, both facings, snapshots at 0.05 / 0.25 / 0.5 / 0.8 s after the command, then the leftover node count 5 s after the end
# (must be 0). Images: <prefix>_<row>_f<facing>_<n>.png
extends SceneTree
const FLOOR := 480
const D := BelmontCommands.DOWN
const R := BelmontCommands.RIGHT
const L := BelmontCommands.LEFT
const X := BelmontCommands.X
const SOMA_ROWS := [78, 124, 0, 79, 5, 12, 10]
const ALUCARD_ROWS := [28, 29, 54, 52, 84, 106, 64, 82, 10, 30, 63, 32, 119, 25]
var pre := "user://wa"
var who := "Soma"
var rows: Array = []
var marks: Array = [0.05, 0.25, 0.5, 0.8]   # optional 4th arg: comma-separated seconds
var variant := -1                            # optional 5th arg: forces the Daybreak variant (12 = all six units)

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	if a.size() > 1: who = a[1]
	rows = ALUCARD_ROWS if who == "Alucard" else SOMA_ROWS
	if a.size() > 2: rows = Array(a[2].split(",")).map(func(x): return int(x))
	if a.size() > 3: marks = Array(a[3].split(",")).map(func(x): return float(x))
	if a.size() > 4: variant = int(a[4])
	_run.call_deferred()

func _run() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.45, 0.45, 0.5)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-1000, -1000)
	bg.z_index = -4000
	root.add_child(bg)
	var cam := Camera2D.new()
	cam.position = Vector2(400, FLOOR - 60)
	cam.zoom = Vector2(2, 2)
	root.add_child(cam)
	for r in rows:
		for facing in [1, -1]:
			await _one(r, facing)
	quit(0)

func _one(row: int, facing: int) -> void:
	var world := Node2D.new()
	root.add_child(world)
	var floor_r := ColorRect.new()
	floor_r.color = Color(0.25, 0.25, 0.25)
	floor_r.size = Vector2(960, 40)
	floor_r.position = Vector2(0, FLOOR)
	floor_r.z_index = -3999
	world.add_child(floor_r)
	var hit := StageHit.new()
	hit.w = 60; hit.h = 40
	hit.data.resize(hit.w * hit.h * 2)
	for tx in hit.w:
		hit.data[((FLOOR >> 4) * hit.w + tx) * 2 + 1] = 3
	var p := Player.new()
	p.def = load("res://characters/alucard/alucard.tres" if who == "Alucard" else "res://characters/soma/soma.tres")
	p.hit = hit
	p.use_script = true
	p.fx = 400.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(400, FLOOR)
	p.facing = facing
	world.add_child(p)
	var atk: CharacterAttack
	if who == "Alucard":
		atk = AlucardAttack.new()
		p.add_child(atk)
		(atk as AlucardAttack).setup_alucard(p, null, p.def)
	else:
		atk = SomaAttack.new()
		p.add_child(atk)
		(atk as SomaAttack).setup_default(p, null)
	p.attack = atk
	var arts := WeaponArts.new()
	p.add_child(arts)
	arts.setup_weapon_arts(p, SaveData.new(), null)
	await physics_frame
	var d := ItemDef.of(51 + row)
	atk.set_hands(d, d)
	p.mp = 100.0
	var fwd := R if facing > 0 else L
	for w in [D, D | fwd, fwd, fwd | X]:
		arts.script_keys = w
		await physics_frame
	arts.script_keys = 0
	await physics_frame   # the push runs in the state's first update
	for o in WeaponCasts.live(atk):   # the art objects read the stage terrain from atk.stage, which this harness lacks
		if is_instance_valid(o) and "terrain" in o:
			o.terrain = hit
		if o is DaybreakArt and variant >= 0:
			o.variant = variant
			o.count = 6 if variant == 12 else 1
			o.spots = []
			for i in o.count:
				o.spots.append({"spot": Vector2.ZERO, "a": 0, "b": 0, "stable": 0})
	var t := 1.0 / 60.0
	var n := 0
	for mark in marks:
		while t < mark:
			await physics_frame
			t += 1.0 / 60.0
		print("  t=", mark, " art_mode=", atk.art_mode, " sf=", atk.sf != null, " spr.visible=", atk.spr.visible, " art_tick=", atk.art_tick, " anim=", atk.anim, " live=", WeaponCasts.live(atk).map(func(o): return str(o.get_class()) + "@" + str(o.position) + ("/" + str(o.records.size()) if "records" in o else "")), " player=", p.position)
		root.get_viewport().get_texture().get_image().save_png("%s_%d_f%d_%d.png" % [pre.replace("user://", OS.get_user_data_dir() + "/"), row, facing, n])
		n += 1
	world.queue_free()
	for i in 360:
		await physics_frame
	print("row ", row, " facing ", facing, " leftover children of root after 5 s: ", root.get_child_count() - 2)
