# Debug render (not headless): godot --path godot --script res://tests/tools/jonathan_held_whip_render.gd -- <out_prefix>
# Jonathan in the held whip (state 0x2b): saves the view (x4) at the start (rope out forward), limp at rest, and 4 / 10 frames after a right press.
extends SceneTree
const FLOOR := 150
var cv: Node2D
var p: Player
var whip: BelmontHeldWhip
var atk: JonathanAttack
var ticks := 0

class Boxes extends Node2D:
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		draw_line(Vector2(0, FLOOR), Vector2(400, FLOOR), Color.GREEN, 1.0)

func _init() -> void:
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	cv = Node2D.new()
	cv.scale = Vector2(4, 4)
	root.add_child(cv)
	cv.add_child(Boxes.new())
	var h := StageHit.new()
	h.w = 40; h.h = 20
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	p = Player.new()
	p.def = load("res://characters/jonathan/jonathan.tres")
	p.hit = h
	p.use_script = true
	p.fx = 80.0; p.fy = FLOOR; p.position = Vector2(80, FLOOR); p.on_ground = true
	cv.add_child(p)
	atk = JonathanAttack.new()
	p.add_child(atk)
	atk.setup_jonathan(p, null, p.def, SaveData.new())
	p.attack = atk
	var guard := BelmontGuard.new()
	p.add_child(guard)
	guard.setup(p, p.def)
	whip = BelmontHeldWhip.new()
	p.add_child(whip)
	whip.setup_whip(p, atk, guard)
	atk.held_whip = whip
	p.max_hp = 300.0; p.hp = 300.0
	whip.script_x = true

func _shot(name: String) -> void:
	var args := OS.get_cmdline_user_args()
	var pre: String = args[0] if args.size() > 0 else "user://hw"
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, name])

func _physics_process(_d: float) -> bool:
	ticks += 1
	if ticks == 5:
		atk.request(0)
	if ticks == 100:
		print("hold:", whip.active, " pose ", whip.pose())
	if whip.active and whip.timer < 0.04 and ticks < 200:
		_shot("start")
	if ticks == 130:
		_shot("fall")
	if ticks == 260:
		_shot("rest")
		whip.script_dirs = BelmontHeldWhip.BIT_RIGHT
	if ticks == 264:
		_shot("push4")
	if ticks == 270:
		_shot("push10")
	return ticks > 275
