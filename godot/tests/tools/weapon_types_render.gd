# Debug render (not headless): tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --path godot --script res://tests/tools/weapon_types_render.gd -- <out_dir> [case ...]
# Checklist step 12 of the 12 weapon-type docs (docs/attacks/weapon-type/): one sheet <out_dir>/wt_<case>.png per case. Each sheet has 6 strips = stand / crouch / air x facing
# right / left, and the columns are the frames after the press (SAMPLES: mid swing, end of swing, recovery, the shot / cast in flight and 5 s after). Soma cases: one row per weapon
# type (axe, cestus, cudgel, dagger, greatsword, lance, rapier, snake sword, Nebula, katana, Muramasa wave, Laevatain flame, Silver Gun, RPG); Alucard cases: sword, katana wave,
# Laevatain stream, knuckle row, fist (empty hand). Real Player + SomaAttack / AlucardAttack on an empty floor grid; green = floor line.
extends SceneTree
const SAMPLES := [3, 8, 16, 30, 60, 120, 330]   # frames after the press (330 = 5 s after for the shots)
const CW := 240
const CH := 110
const GROUND := [160.0, 304.0, 448.0]   # stand, crouch, air floor lines (air: starts 70 px above)
const PX := [50.0, 700.0]               # right-facing x, left-facing x (left crops 190 px to its left)
const PRESS := 14
# [name, who, row, last sample count]
const CASES := [
	["soma_axe", "soma", 5, 6], ["soma_cestus", "soma", -10, 6], ["soma_cudgel", "soma", -11, 6], ["soma_dagger", "soma", -2, 6],
	["soma_greatsword", "soma", -5, 6], ["soma_lance", "soma", -18, 6], ["soma_rapier", "soma", -6, 6], ["soma_snake_sword", "soma", -7, 6],
	["soma_nebula", "soma", 0x48, 6], ["soma_katana_muramasa", "soma", 6, 7], ["soma_throwing_sword", "soma", 0x43, 7], ["soma_sword", "soma", -4, 6], ["soma_laevatain", "soma", 0x19, 7],
	["soma_silver_gun", "soma", 0x42, 7], ["soma_rpg", "soma", 0x44, 7],
	["alucard_sword", "alucard", 0x10, 6], ["alucard_katana_wave", "alucard", 6, 7], ["alucard_laevatain", "alucard", 0x19, 7],
	["alucard_knuckle", "alucard", -1000, 6], ["alucard_fist", "alucard", -999, 6],
]
var out_dir := "user://"
var only: Array = []
var ci := -1
var f := 0
var cv: Node2D
var players: Array = []   # [player, stance, facing]
var sheet: Image
var col := 0
var last := 7

class Floor extends Node2D:
	func _draw() -> void:
		for g in [160.0, 304.0, 448.0]:
			draw_line(Vector2(0, g), Vector2(1280, g), Color(0, 0.7, 0), 1.0)

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	for i in range(1, args.size()):
		only.append(args[i])
	GameInput.setup()
	DirAccess.make_dir_recursive_absolute(out_dir)

# First row of an item type Soma can equip (or Alucard: mask bit 1), by the type constant of a negative `row` code (-type).
func _row_of_type(t: int, who: String) -> int:
	var bit := 1 if who == "soma" else 2
	for r in 0x90:
		var d := ItemDef.of(51 + r)
		if d != null and d.kind == ItemDef.KIND_WEAPON and d.weapon_type() == t and (int(d.row.get("o36", 0)) & bit) != 0 and (who != "soma" or d.soma_opd() >= 0):
			return r
	return -1

func _build(c: Array) -> void:
	cv = Node2D.new()
	root.add_child(cv)
	cv.add_child(Floor.new())
	players.clear()
	var who: String = c[1]
	var row: int = c[2]
	last = c[3]
	if row < 0 and row != -999:
		row = _row_of_type(0 if row == -1000 else -row, who)
	var def: CharacterDef = load("res://characters/%s/%s.tres" % [who, who])
	var h := StageHit.new()
	h.w = 80; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for g in GROUND:
		for tx in 80:
			h.data[((int(g) >> 4) * h.w + tx) * 2 + 1] = 3
		for ty in range((int(g) - 100) >> 4, int(g) >> 4):   # walls at x = 208..223 (right-facing players) and 528..543 (left-facing): bullets end on them, the rocket explodes
			h.data[(ty * h.w + 13) * 2 + 1] = 3
			h.data[(ty * h.w + 33) * 2 + 1] = 3
	var st := StageObjects.new()
	st.hit = h
	cv.add_child(st)
	for fi in 2:
		for si in 3:
			var facing := 1 if fi == 0 else -1
			var p := Player.new()
			p.def = def
			p.use_script = true
			p.hit = h
			var feet := Vector2(PX[fi], GROUND[si] - (70.0 if si == 2 else 0.0))
			p.fx = feet.x; p.fy = feet.y
			p.on_ground = si != 2
			p.position = feet
			cv.add_child(p)
			p.facing = facing
			var a: CharacterAttack
			if who == "soma":
				a = SomaAttack.new()
				p.add_child(a)
				a.setup(p, "", {"o1c": 8, "o1e": 8, "o24": 0}, 5.0, [])
				a.stage = st
				p.attack = a
				if row >= 0:
					a.set_weapon(ItemDef.of(51 + row))
			else:
				var aa := AlucardAttack.new()
				p.add_child(aa)
				aa.setup_alucard(p, st, def)
				p.attack = aa
				aa.set_hands(ItemDef.of(51 + row) if row >= 0 else null, null)
				a = aa
			a.stage = st
			players.append([p, si, facing])

func _process(_d: float) -> bool:
	if ci < 0 or (cv != null and f > PRESS + int(SAMPLES[last - 1]) + 2):
		if cv != null:
			var name: String = CASES[ci][0]
			sheet.save_png(out_dir.path_join("wt_%s.png" % name))
			print("saved wt_", name)
			cv.queue_free()
			cv = null
		ci += 1
		while ci < CASES.size() and not only.is_empty() and not (CASES[ci][0] in only):
			ci += 1
		if ci >= CASES.size():
			return true
		_build(CASES[ci])
		sheet = Image.create(CW * SAMPLES.size(), CH * 6, false, Image.FORMAT_RGBA8)
		sheet.fill(Color(0.08, 0.08, 0.1))
		f = 0
		col = 0
		return false
	f += 1
	if f == 6:
		for e in players:
			if e[1] == 1:
				e[0].script_in = Vector3(0, 0, 1)   # crouch (z = down)
	if f == PRESS:
		for e in players:
			var p: Player = e[0]
			p.attack.script_aim = Vector2(0, 1.0 if e[1] == 1 else 0.0) if "script_aim" in p.attack else Vector2.ZERO
			p.attack.request(0)
	if f > PRESS and col < last and f - PRESS == int(SAMPLES[col]):
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		for i in players.size():
			var e: Array = players[i]
			var p: Player = e[0]
			var x0: int = int(p.position.x) - (30 if int(e[2]) > 0 else CW - 30)
			var y0: int = int(GROUND[int(e[1])]) - CH + 16
			var strip: int = int(e[1]) + (0 if int(e[2]) > 0 else 3)
			var r := Rect2i(maxi(x0, 0), maxi(y0, 0), CW, CH)
			sheet.blit_rect(img, r, Vector2i(col * CW, strip * CH))
		col += 1
	return false
