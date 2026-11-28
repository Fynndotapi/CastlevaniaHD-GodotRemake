# Debug render (not headless): godot --path godot --script res://tests/tools/spittle_bone_render.gd -- <out_prefix>
# Spittle Bone (boosk) on a StageHit test room drawn as grey cells: bones on the floor (both facings), the ceiling, both walls, a 1:1 and a
# 1:2 slope, all 8 OPD anims as still strips along the top, the spray, the death of bone 0 at 3 s and 5 s after it. Saves <prefix>_<t>.png.
extends SceneTree
const MOMENTS := {30: "a_0.5s", 90: "b_1.5s", 150: "c_2.5s", 185: "d_death+0.1s", 230: "e_death+0.8s", 480: "f_death+5s"}
var ticks := 0
var bones: Array = []
var hit: StageHit

func _cells() -> Dictionary:
	var c := {}
	for x in 60:   # floor (row 30) and ceiling (row 4)
		for y in range(30, 34): c[Vector2i(x, y)] = 3
		for y in range(0, 5): c[Vector2i(x, y)] = 3
	for y in range(5, 30):   # walls
		c[Vector2i(0, y)] = 3
		c[Vector2i(59, y)] = 3
	for x in range(20, 26):   # pillar (outer corners)
		for y in range(18, 30): c[Vector2i(x, y)] = 3
	c[Vector2i(34, 29)] = 0x45   # 1:1 "/" up to a ledge
	for x in range(35, 40): c[Vector2i(x, 29)] = 3
	c[Vector2i(40, 29)] = 0x81   # 1:2 "\" down from the ledge
	c[Vector2i(41, 29)] = 0xa1
	return c

func _init() -> void:
	SePlayer.enabled = false
	hit = StageHit.new()
	hit.w = 60
	hit.h = 34
	hit.data = PackedByteArray()
	hit.data.resize(60 * 34 * 2)
	var cells := _cells()
	for k in cells:
		hit.set_type(k.x, k.y, cells[k])
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.1, 0.16)
	bg.size = Vector2(960, 544)
	bg.z_index = -100   # enemies draw at DrawOrder.ENEMY (-20)
	root.add_child(bg)
	for k in cells:
		var r := Polygon2D.new()
		var t: int = cells[k]
		var pts := PackedVector2Array()
		if t == 3:
			pts = PackedVector2Array([Vector2(0, 0), Vector2(16, 0), Vector2(16, 16), Vector2(0, 16)])
		else:   # slope cell: polygon of its solid rows
			var top := PackedVector2Array()
			for lx in [0, 15]:
				top.append(Vector2(lx + (1 if lx == 15 else 0), StageHit.slope_row(t, lx)))
			pts = PackedVector2Array([top[0], top[1], Vector2(16, 16), Vector2(0, 16)])
		r.polygon = pts
		r.position = Vector2(k.x * 16, k.y * 16)
		r.color = Color(0.45, 0.45, 0.5)
		r.z_index = -90
		root.add_child(r)
	var json = JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/boosk/enemy.json"))
	var target := Node2D.new()
	root.add_child(target)
	var specs := [[0, Vector2(120, 470), 1], [0, Vector2(250, 470), -1], [0x10, Vector2(600, 120), -1], [0x100, Vector2(60, 300), -1],
		[0x100, Vector2(900, 300), 1], [0, Vector2(500, 470), 1], [0, Vector2(700, 440), 1], [0, Vector2(330, 280), 1]]
	for s in specs:
		var e := EnemySpittleBone.new()
		e.param = s[0]
		e.position = s[1]
		e.facing = s[2]
		e.hit = hit
		e.is_solid = hit.point
		e.spawn_shot = func(n) -> void: root.add_child(n)
		root.add_child(e)
		e.setup("res://assets/enemies/boosk", json, target)
		bones.append(e)
	# all 8 anims, frame 0 of each, both facings (upper row facing right, lower row mirrored)
	var sf := OpdLoader.load_object("res://assets/enemies/boosk")
	for a in 8:
		for m in 2:
			var sp := AnimatedSprite2D.new()
			sp.sprite_frames = sf
			sp.material = OpdLoader.make_material("res://assets/enemies/boosk")
			sp.centered = false
			sp.animation = "a%03d" % a
			sp.play()
			sp.scale = Vector2(0.35 * (-1 if m == 1 else 1), 0.35)
			sp.position = Vector2(20 + a * 115 + (70 if m == 1 else 0), 5 + m * 0)
			root.add_child(sp)

func _physics_process(_d: float) -> bool:
	ticks += 1
	if ticks == 180 and is_instance_valid(bones[0]):
		print("kill bone 0 at ", bones[0].position, " state ", bones[0].state)
		bones[0].kill()
	if MOMENTS.has(ticks):
		var args := OS.get_cmdline_user_args()
		var pre: String = args[0] if args.size() > 0 else "user://spittle_bone"
		root.get_texture().get_image().save_png("%s_%s.png" % [pre, MOMENTS[ticks]])
	return ticks > 490
