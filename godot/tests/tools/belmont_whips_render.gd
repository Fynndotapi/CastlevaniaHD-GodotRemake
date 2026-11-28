# Debug render (not headless): godot --path godot --script res://tests/tools/belmont_whips_render.gd -- <out.png> <simon|richter|julius> <lash|held|strokes|swing> [freeze tick, default 16]
# Attack checklist step 12 for the Belmont whips (whip-simon, whip-richter, whip-julius, magnet-swing): each cell is a real Player with the character kit, driven through
# the attack request path (script input), frozen mid-swing; facing right and left side by side; green = floor, red dot = magnet.
#   lash    (simon / richter / julius): stand / crouch / air lash, both facings (Simon: the three weapon sets wpaa / wpab / wpac, levels 0 / 1 / 2)
#   held    (richter / julius): the held rope (state 0x2a / 0x27) stand / crouch / air, both facings (Julius: every stroke, see strokes)
#   strokes (julius): the nine strokes (vt+0x414 values 0..8) lash, both facings; with `held` the same cells as the held whip
#   swing   (julius): the magnet swing at angle 0 / 0.4 pi / 0.9 pi / -0.9 pi (straight and bowed rope), both facings
# Scaled x2 (1280 x 720 window). Rules: tests/characters/belmont_whips_test.gd, richter_attack_fix_test.gd, julius_attack_fix_test.gd.
extends SceneTree
const CELL_W := 100.0
const CELL_H := 96.0
const COLS := 6
var cv: Node2D
var cells: Array = []   # [player, spec]
var marks: Array = []
var ticks := 0
var who := "simon"
var mode := "lash"
var out := "user://belmont_whips.png"
var freeze := 16   # tick of the freeze (request at tick 8); 4th user arg

class Ground extends Node2D:
	var floors: Array = []
	var dots: Array = []
	func _draw() -> void:
		for f in floors:
			draw_line(Vector2(0, f), Vector2(640, f), Color.GREEN, 1.0)
		for d in dots:
			draw_circle(d, 2.0, Color.RED)

var ground: Ground

func _init() -> void:
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	GameInput.setup()
	MenuInput.setup()
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else out
	who = a[1] if a.size() > 1 else who
	mode = a[2] if a.size() > 2 else mode
	freeze = int(a[3]) if a.size() > 3 else freeze
	cv = Node2D.new()
	cv.scale = Vector2(2.0, 2.0)
	root.add_child(cv)
	ground = Ground.new()
	cv.add_child(ground)
	var kid: int = {"simon": 10, "richter": 5, "julius": 4}[who]
	var kit := CharacterRegistry.kit(kid)
	var specs := _specs()
	var rows := int(ceil(specs.size() / float(COLS)))
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for r in rows:
		var fy := 112 + r * int(CELL_H)
		ground.floors.append(fy)
		for tx in h.w:
			h.data[((fy >> 4) * h.w + tx) * 2 + 1] = 3
	for i in specs.size():
		var s: Dictionary = specs[i]
		var save := SaveData.new()
		if s.get("lv", 0) > 0:
			for id in [1551, 1552, 1553, 1554, 1556]:
				save.acquire(id, 1)
				save.set_subweapon_counter(10, id, SaveData.COUNTER_MAX if s.lv == 2 else 256)   # 256 -> subweapon level 4 each, sum 20 -> whip level 1 (wpab); 12 gave level 1 each = sum 5 -> wpaa
		var p := Player.new()
		p.def = kit.player_def()
		p.hit = h
		p.use_script = true
		var x := 50.0 + (i % COLS) * CELL_W
		var y := 112.0 + (i / COLS) * CELL_H
		p.fx = x; p.fy = y; p.on_ground = true
		p.position = Vector2(x, y)
		p.facing = s.face
		cv.add_child(p)
		kit.build(p, null, save)
		cells.append([p, s])

## Cell specs: {face, stance 0 stand / 1 crouch / 2 air, aim, lv, air_kind, angle}
func _specs() -> Array:
	var l := []
	if mode == "swing":
		for ang in [0.0, 0.4, 0.9, -0.9]:
			for f in [1, -1]:
				l.append({"face": f, "angle": ang * PI})
	elif mode == "strokes" or (who == "julius" and mode == "held"):
		# stroke: [stance, aim x (x facing), aim y, falling]
		for st in [[0, 0, 0, false], [1, 0, 0, false], [2, 0, 0, false], [0, 0, -1, false], [0, 1, -1, false],
				[2, 0, -1, false], [2, 1, -1, false], [2, 1, 1, true], [2, 0, 1, true]]:
			for f in [1, -1]:
				l.append({"face": f, "stance": st[0], "ax": st[1], "ay": st[2], "fall": st[3]})
	elif who == "simon":
		for lv in 3:
			for st in 3:
				for f in [1, -1]:
					l.append({"face": f, "stance": st, "lv": lv, "ax": 0, "ay": 0, "fall": false})
	else:
		for st in 3:
			for f in [1, -1]:
				l.append({"face": f, "stance": st, "ax": 0, "ay": 0, "fall": false})
	return l

func _physics_process(_d: float) -> bool:
	ticks += 1
	if ticks == 4:
		for c in cells:
			var p: Player = c[0]
			var s: Dictionary = c[1]
			if mode == "swing":
				continue
			if s.stance == 1:
				p.script_in = Vector3(0, 0, 1)
			elif s.stance == 2:
				p.fy -= 40.0
				p.position.y = p.fy
				p.on_ground = false
				p._air(Player.Air.FALL if s.fall else Player.Air.RISE)
	if ticks == 8:
		for c in cells:
			var p: Player = c[0]
			var s: Dictionary = c[1]
			if mode == "swing":
				var sw := ((p.skill as BelmontArts).inner as JuliusHeldWhip).swing
				var m := Vector2(p.fx, p.fy - 60.0)
				ground.dots.append(m)
				sw.begin(m)
				sw.angle = s.angle
				sw.w = 0.5
				sw.radius = 20.0
				continue
			p.attack.script_aim = Vector2(s.ax * s.face, s.ay)
			if "cooldowns" in p.attack:
				p.attack.cooldowns = [0.0, 0.0]
			if mode == "held" or (who == "julius" and mode == "held"):
				var whip := (p.skill as BelmontArts).inner as BelmontHeldWhip
				whip.script_x = true
				p.attack.crouch = s.stance == 1   # the holds start from the swing state the lash request sets (crouch / air posture)
				p.attack.air = s.stance == 2
				whip.begin()
			else:
				p.attack.request(0)
	if ticks == freeze:
		for c in cells:
			var p: Player = c[0]
			if mode == "swing":
				var sw := ((p.skill as BelmontArts).inner as JuliusHeldWhip).swing
				sw.w = 0.5
				sw._swing(0.0)
				sw._place_rope()
			p.process_mode = Node.PROCESS_MODE_DISABLED
		ground.queue_redraw()
	if ticks == freeze + 3:
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		return true
	return false
