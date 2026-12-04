# Debug render (not headless): godot --path godot --script res://tests/tools/grasha_render.gd -- <out prefix>
# Glasya Labolas (docs/enemies/grasha.md): both facings, every anim of every state as a contact strip (one crop every 6 frames):
# idle, turn, hop (crouch loops, jump, landing, dust), slide back, breath (wind-up, bubbles), death (whole death part, pieces, burn puffs)
# and 5 s after the kill: nothing may be left. Writes <prefix>_<phase>_<facing>.png (one strip per phase and facing).
extends SceneTree
const FLOOR := 256.0   # a floor row top (the base terrain step lands on tile rows)
const SC := 2.0
const CROP := Vector2(150, 120)   # world px around the object point (x centred, y from 100 above to 20 below the feet)
const STEP := 6
var stage := Node2D.new()
var pl := Node2D.new()
var pre := "user://grasha"
var gs: Array = []   # [facing 1, facing -1]
var strips := {}

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.5, 0.5, 0.5)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(SC, SC)
	root.add_child(stage)
	var fl := ColorRect.new()   # the floor line
	fl.color = Color(0.25, 0.25, 0.25)
	fl.size = Vector2(1000, 6)
	fl.position = Vector2(0, FLOOR)
	fl.z_index = -3000
	stage.add_child(fl)
	pl.position = Vector2(5000, FLOOR)
	stage.add_child(pl)
	for i in 2:
		var g := EnemyGlasyaLabolas.new()
		g.position = Vector2(150 + 280 * i, FLOOR)
		g.facing = 1 if i == 0 else -1
		g.hit = TestHarness.flat_floor(int(FLOOR))
		g.spawn_shot = func(s) -> void: stage.add_child(s)
		stage.add_child(g)
		g.setup("res://assets/enemies/grasha", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/grasha/enemy.json")), pl)
		gs.append(g)
	_run()

func _crop(g: Node2D) -> Image:
	var img := root.get_texture().get_image()
	var o := g.position + Vector2(-CROP.x / 2.0, -100.0)
	var r := Rect2i(Vector2i(o * SC), Vector2i(CROP * SC))
	var c := img.get_region(r.intersection(Rect2i(Vector2i.ZERO, img.get_size())))
	c.convert(Image.FORMAT_RGBA8)
	return c

func _grab(phase: String, i: int) -> void:
	var key := "%s_%s" % [phase, "R" if i == 0 else "L"]
	if not strips.has(key): strips[key] = []
	strips[key].append(_crop(gs[i]))

func _save(phase: String) -> void:
	for i in 2:
		var key := "%s_%s" % [phase, "R" if i == 0 else "L"]
		var arr: Array = strips.get(key, [])
		if arr.is_empty(): continue
		var w := int(CROP.x * SC)
		var h := int(CROP.y * SC)
		var cols := mini(arr.size(), 8)
		var rows := (arr.size() + cols - 1) / cols
		var sheet := Image.create(w * cols, h * rows, false, Image.FORMAT_RGBA8)
		sheet.fill(Color(0.5, 0.5, 0.5))
		for k in arr.size():
			sheet.blit_rect(arr[k], Rect2i(Vector2i.ZERO, arr[k].get_size()), Vector2i((k % cols) * w, (k / cols) * h))
		sheet.save_png("%s_%s.png" % [pre, key])
	strips.erase(phase)

func _reset(g: EnemyGlasyaLabolas, i: int) -> void:
	g.position = Vector2(150 + 280 * i, FLOOR)
	g.vel = Vector2.ZERO
	g.state = EnemyGlasyaLabolas.S_IDLE
	g.sub = 0

# Force a state, then run until it is back to idle (or `max_f` frames), grabbing every STEP frames.
func _phase(phase: String, state: int, target_dx: float, max_f: int) -> void:
	for i in 2:
		var g: EnemyGlasyaLabolas = gs[i]
		_reset(g, i)
	for k in 30: await physics_frame
	for i in 2:
		var g: EnemyGlasyaLabolas = gs[i]
		g.state = state
		g.sub = 0
		g.t = 0.0
		pl.position = g.position + Vector2(target_dx * g.facing, 0)
		g.seen = true
	var f := 0
	var done := [false, false]
	while f < max_f and not (done[0] and done[1]):
		await physics_frame
		f += 1
		for i in 2:
			var g: EnemyGlasyaLabolas = gs[i]
			if g.position.y > FLOOR: g.position.y = FLOOR
			if f > 4 and g.state == EnemyGlasyaLabolas.S_IDLE: done[i] = true
			if f % STEP == 0 and not done[i]: _grab(phase, i)
	var seen_anims := gs.map(func(g): return g.anim_id if "anim_id" in g else -1)
	print(phase, " frames=", f, " facing=", gs.map(func(g): return g.facing), " anims=", seen_anims)
	_save(phase)

func _run() -> void:
	await physics_frame
	await physics_frame
	for k in 90:
		await physics_frame
		if k % STEP == 0:
			for i in 2: _grab("idle", i)
	_save("idle")
	await _phase("turn", EnemyGlasyaLabolas.S_TURN, -120.0, 200)   # player behind: it turns to him
	await _phase("hop", EnemyGlasyaLabolas.S_HOP, 150.0, 700)
	await _phase("slide", EnemyGlasyaLabolas.S_SLIDE, -150.0, 700)
	await _phase("breath", EnemyGlasyaLabolas.S_BREATH, 150.0, 900)
	# a longer look at the bubbles after the breath (they live 1.5 s)
	for k in 90:
		await physics_frame
		if k % STEP == 0:
			for i in 2: _grab("bubbles", i)
	_save("bubbles")
	# death: whole death part, pieces falling and burning, then 5 s
	for i in 2:
		_reset(gs[i], i)
	for k in 30: await physics_frame
	for g in gs: g.kill()
	var f := 0
	var phases := {"death": 0}
	while f < 420:
		await physics_frame
		f += 1
		for g in gs:
			if is_instance_valid(g) and g.position.y > FLOOR: g.position.y = FLOOR
		if f % 10 == 0 and f <= 240:
			for i in 2:
				if is_instance_valid(gs[i]): _grab("death", i)
		if f == 420 - 1: break
	_save("death")
	for k in 300: await physics_frame
	var left := stage.get_children().filter(func(c): return not (c is ColorRect or c == pl or c is EnemyGlasyaLabolas))
	print("left after 5 s: ", left.size(), " ", left.map(func(c): return c.get_script().resource_path.get_file() if c.get_script() else c.get_class()))
	quit()
