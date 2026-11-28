# Debug render (not headless): godot --path godot --script res://tests/tools/matan0_render.gd -- <out prefix>
# Moldy Corpse (docs/enemies/matan0.md): both facings, every state as a contact strip (one crop every 6 frames): wait, rise (crouch, wiggles,
# grow), walk (lurch), turn, spore puff + spores, death (anim 9, threads, cap pieces + smoke, fade) and 5 s after the kill: nothing may be left.
# Writes <prefix>_<phase>_<R|L>.png (one strip per phase and facing).
extends SceneTree
const FLOOR := 250.0
const SC := 2.0
const CROP := Vector2(150, 130)   # world px around the object point (x centred, y from 110 above to 20 below the feet)
const STEP := 6
var stage := Node2D.new()
var pl := Node2D.new()
var pre := "user://matan0"
var ms: Array = []   # [facing 1, facing -1]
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
	var fl := ColorRect.new()
	fl.color = Color(0.25, 0.25, 0.25)
	fl.size = Vector2(1000, 6)
	fl.position = Vector2(0, FLOOR)
	fl.z_index = -3000
	stage.add_child(fl)
	pl.position = Vector2(5000, FLOOR)
	stage.add_child(pl)
	for i in 2:
		var m := EnemyMoldyCorpse.new()
		m.position = Vector2(150 + 280 * i, FLOOR)
		m.facing = 1 if i == 0 else -1
		m.on_ground = func() -> bool: return m.position.y >= FLOOR
		m.spawn_shot = func(s) -> void: stage.add_child(s)
		stage.add_child(m)
		m.setup("res://assets/enemies/matan0", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/matan0/enemy.json")), pl)
		ms.append(m)
	_run()

func _crop(m: Node2D) -> Image:
	var img := root.get_texture().get_image()
	var o := m.position + Vector2(-CROP.x / 2.0, -110.0)
	var r := Rect2i(Vector2i(o * SC), Vector2i(CROP * SC))
	var c := img.get_region(r.intersection(Rect2i(Vector2i.ZERO, img.get_size())))
	c.convert(Image.FORMAT_RGBA8)
	return c

func _key(phase: String, i: int) -> String:
	return "%s_%s" % [phase, "R" if i == 0 else "L"]

func _grab(phase: String, i: int) -> void:
	if not strips.has(_key(phase, i)): strips[_key(phase, i)] = []
	strips[_key(phase, i)].append(_crop(ms[i]))

func _save(phase: String) -> void:
	for i in 2:
		var arr: Array = strips.get(_key(phase, i), [])
		if arr.is_empty(): continue
		var w := int(CROP.x * SC)
		var h := int(CROP.y * SC)
		var cols := mini(arr.size(), 8)
		var rows := (arr.size() + cols - 1) / cols
		var sheet := Image.create(w * cols, h * rows, false, Image.FORMAT_RGBA8)
		sheet.fill(Color(0.5, 0.5, 0.5))
		for k in arr.size():
			sheet.blit_rect(arr[k], Rect2i(Vector2i.ZERO, arr[k].get_size()), Vector2i((k % cols) * w, (k / cols) * h))
		sheet.save_png("%s_%s.png" % [pre, _key(phase, i)])

func _reset(i: int) -> void:
	var m: EnemyMoldyCorpse = ms[i]
	m.position = Vector2(150 + 280 * i, FLOOR)
	m.vel = Vector2.ZERO
	m.state = EnemyMoldyCorpse.S_WAIT
	m.sub = 0

# Force a state (or leave the natural wait -> rise), run `frames` frames, grab every STEP frames.
func _phase(phase: String, state: int, target_dx: float, frames: int, in_state := -1) -> void:
	for i in 2: _reset(i)
	for k in 20: await physics_frame
	for i in 2:
		var m: EnemyMoldyCorpse = ms[i]
		m.state = state
		m.sub = 0
		m.t = 0.0
		m.acc = 0.0
		pl.position = m.position + Vector2(target_dx * m.facing, 0)
	for f in frames:
		await physics_frame
		for i in 2:
			var m: EnemyMoldyCorpse = ms[i]
			if m.position.y > FLOOR: m.position.y = FLOOR
			if f % STEP == 0: _grab(phase, i)
	print(phase, " facing=", ms.map(func(m): return m.facing), " state=", ms.map(func(m): return m.state), " x=", ms.map(func(m): return snappedf(m.position.x, 0.1)))
	_save(phase)

func _run() -> void:
	await physics_frame
	await physics_frame
	await _phase("wait", EnemyMoldyCorpse.S_WAIT, 900.0, 60)
	await _phase("rise", EnemyMoldyCorpse.S_RISE, 120.0, 300)          # crouch, three wiggles, grow back up
	await _phase("walk", EnemyMoldyCorpse.S_WALK, 160.0, 420)          # lurch toward the player
	await _phase("turn", EnemyMoldyCorpse.S_TURN, -120.0, 120)         # player behind: turn
	await _phase("spores", EnemyMoldyCorpse.S_SPORE, 80.0, 240)
	for k in 150:   # the spore burst after the puff
		await physics_frame
		if k % STEP == 0:
			for i in 2: _grab("sporecloud", i)
	_save("sporecloud")
	for i in 2: _reset(i)
	for k in 20: await physics_frame
	for i in 2:
		ms[i].state = EnemyMoldyCorpse.S_WALK   # standing, so the threads run
	for k in 30: await physics_frame
	for m in ms: m.kill()
	for f in 400:
		await physics_frame
		for m in ms:
			if is_instance_valid(m) and m.position.y > FLOOR: m.position.y = FLOOR
		if f % 10 == 0 and f <= 300:
			for i in 2:
				if is_instance_valid(ms[i]): _grab("death", i)
	_save("death")
	for k in 300: await physics_frame
	var left := stage.get_children().filter(func(c): return not (c is ColorRect or c == pl or c is EnemyMoldyCorpse))
	print("left after 5 s: ", left.size(), " ", left.map(func(c): return c.get_script().resource_path.get_file() if c.get_script() else c.get_class()))
	quit()
