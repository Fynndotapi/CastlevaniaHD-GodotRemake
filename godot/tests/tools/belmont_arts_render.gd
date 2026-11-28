# Debug render (not headless): godot --path godot --script res://tests/tools/belmont_arts_render.gd -- <out_dir> [name ...]
# M2/22 Belmont martial arts, checklist step 12: runs each art on a flat floor, both facings, and saves one contact sheet per art
# (<out_dir>/art_<name>.png): per facing a row of crops (every 3rd frame of the move incl. trail, dust and landing) and the last column 5 s after the end.
# Names: tackle spinkick spinkick_hit somersault slidingkick slidingkick_hit uppercut dangerknee dangerknee_hit forwardroll sonicstrike guard omnia
extends SceneTree
const FLOOR_Y := 304
const CW := 100
const CH := 84
const COLS := 14
const STEP := 3
const AFTER := 300   # frames = 5 s
# name -> [def, table, row index, in the air, setup tag]
const SCENES := {
	"tackle": ["richter", 1, false, ""], "spinkick": ["richter", 2, false, ""], "spinkick_hit": ["richter", 2, false, "hit"],
	"somersault": ["richter", 3, true, ""], "slidingkick": ["richter", 4, false, "slide"], "slidingkick_hit": ["richter", 4, false, "slide_hit"],
	"uppercut": ["richter", 0, false, ""], "dangerknee": ["jonathan", 1, false, ""], "dangerknee_hit": ["jonathan", 1, false, "hit"],
	"forwardroll": ["jonathan", 3, false, ""], "sonicstrike": ["jonathan", 2, false, ""], "guard": ["jonathan", -1, false, "guard"],
	"omnia": ["julius", 0, false, ""],
}
var names: Array = []
var out_dir := "user://"
var ni := 0
var face_i := 0
var faces := [1, -1]
var frames_in := 0
var p: Player
var arts: BelmontArts
var guard: BelmontGuard
var sheet: Image
var shots := 0
var hit: StageHit
var world: Node2D
var started := false
var row_x := 0
var done_art := -1
var after_start := -1

func _init() -> void:
	GameInput.setup()
	Engine.max_fps = 60
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	for i in range(1, args.size()):
		names.append(args[i])
	if names.is_empty():
		names = SCENES.keys()
	DirAccess.make_dir_recursive_absolute(out_dir)
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	var bg := ColorRect.new()
	bg.color = Color(0.22, 0.22, 0.26)
	bg.size = Vector2(1000, 600)
	bg.z_index = -100
	root.add_child(bg)
	var fl := ColorRect.new()
	fl.color = Color(0.5, 0.5, 0.5)
	fl.position = Vector2(0, FLOOR_Y)
	fl.size = Vector2(1000, 4)
	fl.z_index = -99
	root.add_child(fl)
	world = Node2D.new()
	root.add_child(world)

func _begin_scene() -> void:
	if p != null and is_instance_valid(p):
		p.free()
	var sc: Array = SCENES[names[ni]]
	hit = StageHit.new()
	hit.w = 70; hit.h = 40
	hit.data.resize(hit.w * hit.h * 2)
	for tx in hit.w:
		hit.data[((FLOOR_Y >> 4) * hit.w + tx) * 2 + 1] = 3
	p = Player.new()
	p.def = load("res://characters/%s/%s.tres" % [sc[0], sc[0]])
	p.hit = hit
	p.use_script = true
	p.fx = 300.0; p.fy = FLOOR_Y; p.on_ground = true
	p.position = Vector2(300, FLOOR_Y)
	p.facing = faces[face_i]
	world.add_child(p)
	p.max_hp = 300.0; p.hp = 300.0; p.mp = 100.0
	var rows: Array = {"richter": RichterArts.table(), "jonathan": JonathanArts.table(), "julius": JuliusArts.table()}[sc[0]]
	var save := SaveData.new()
	guard = null
	if sc[0] == "jonathan":
		guard = BelmontGuard.new()
		p.add_child(guard)
		guard.setup(p, p.def)
	arts = BelmontArts.new()
	p.add_child(arts)
	arts.setup_arts(p, rows, save, guard)
	for a in 11:
		save.acquire(BelmontArts.ITEM_BASE + a, 1)
	frames_in = 0
	done_art = -1
	after_start = -1
	row_x = 0
	started = false

func _physics_process(_d: float) -> bool:
	if ni >= names.size():
		return true
	if p == null or not is_instance_valid(p) or frames_in == 0 and not started:
		_begin_scene()
		if face_i == 0:
			sheet = Image.create(COLS * CW, 2 * CH, false, Image.FORMAT_RGBA8)
			sheet.fill(Color(0.1, 0.1, 0.12))
	frames_in += 1
	var sc: Array = SCENES[names[ni]]
	var tag: String = sc[3]
	if frames_in == 6:
		started = true
		if bool(sc[2]):
			p.fy = FLOOR_Y - 90.0
			p.position.y = p.fy
			p.on_ground = false
			p._air(Player.Air.FALL)
		if tag.begins_with("slide"):
			p.slide_t = 0.1
			p.script_in.y = 1.0
			arts.script_jump = true
		elif tag == "guard":
			guard.script_press = true
			guard.script_held = true
		else:
			arts.pending = int(sc[1])
			arts.pending_t = 1.0
		if names[ni] == "spinkick" or names[ni] == "spinkick_hit":
			arts.pending = -1
			arts.script_rb = true
	if started:
		var k := frames_in - 6
		if tag == "hit" and k == 5:
			arts.hit_landed = true
		if tag == "slide_hit" and k == 5:
			arts.hit_landed = true
		if tag.begins_with("slide") and k == 1:
			pass
		if tag == "guard" and k == 14:
			guard.on_guarded_hit(5)
		if k > 0 and k % STEP == 0 and row_x < COLS - 1:
			_shot(row_x)
			row_x += 1
		var over: bool = (arts.running < 0 and k > 8 and tag != "guard") or (tag == "guard" and k > 70)
		if over and done_art < 0:
			done_art = k
			p.script_in = Vector3.ZERO
			guard_release()
		if done_art >= 0 and k == done_art + AFTER:
			_shot(COLS - 1)
			face_i += 1
			if face_i >= 2:
				var path := "%s/art_%s.png" % [out_dir, names[ni]]
				sheet.save_png(path)
				print("saved ", path)
				face_i = 0
				ni += 1
			p.free()
			p = null
			frames_in = 0
			started = false
		elif k > 400 and done_art < 0:
			print("timeout ", names[ni])
			done_art = k
	return false

func guard_release() -> void:
	if guard != null:
		guard.script_held = false

func _shot(col: int) -> void:
	var img := root.get_texture().get_image()
	var sp := p.position
	var r := Rect2i(Vector2i(int(sp.x) - CW / 2, int(sp.y) - CH + 14), Vector2i(CW, CH))
	var crop := img.get_region(r.intersection(Rect2i(Vector2i.ZERO, img.get_size())))
	crop.convert(Image.FORMAT_RGBA8)
	sheet.blit_rect(crop, Rect2i(Vector2i.ZERO, crop.get_size()), Vector2i(col * CW, face_i * CH))
