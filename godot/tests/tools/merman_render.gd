# Debug render (not headless): godot --path godot --script res://tests/tools/merman_render.gd -- <out prefix>
# Merman (docs/enemies/fm68.md): two land mermen (facing right / left): walk, wind-up, spit (holder glow + shots), release; a swimmer in a pool: swim, leap, splash;
# the death (frame 13 fades, debris effects) of one on land and the swimmer; nothing may be left 5 s after.
extends SceneTree
const FLOOR := 300.0
var f := 0
var ms: Array = []
var sw: EnemyMerman
var ts: Array = []
var shots: Array = []
var stage := Node2D.new()
var pre := "user://merman"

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
	var c := ColorRect.new()
	c.color = Color(0.3, 0.3, 0.3)
	c.size = Vector2(4000, 40)
	c.position = Vector2(-2000, FLOOR)
	c.z_index = -3999
	stage.add_child(c)
	var wr := ColorRect.new()
	wr.color = Color(0.1, 0.3, 0.6, 0.5)
	wr.size = Vector2(240, 100)
	wr.position = Vector2(460, 240)
	wr.z_index = -3998
	stage.add_child(wr)
	stage.scale = Vector2(2, 2)
	stage.position = Vector2(-100 * 2, -150 * 2)
	root.add_child(stage)
	for i in 3:
		var t := Node2D.new()
		t.position = Vector2(5000, 5000)
		stage.add_child(t)
		ts.append(t)
		var e := EnemyMerman.new()
		e.position = Vector2(180 + 120 * i, FLOOR) if i < 2 else Vector2(580, 330)
		e.facing = 1 if i == 0 else -1
		e.is_solid = func(p: Vector2) -> bool: return p.y >= FLOOR + 40.0 if p.x >= 460.0 and p.x <= 700.0 else p.y >= FLOOR
		e.is_water = func(p: Vector2) -> bool: return p.x >= 460.0 and p.x <= 700.0 and p.y >= 240.0 and p.y <= 340.0
		e.water_rects = func() -> Array: return [Rect2(460, 240, 240, 100), null]
		e.spawn_shot = func(s) -> void:
			stage.add_child(s)
			shots.append(s)
		stage.add_child(e)
		e.setup("res://assets/enemies/fm68", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/fm68/enemy.json")), t)
		if i < 2: ms.append(e)
		else: sw = e

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		30: _snap("walk")
		31:
			for e in ms: e._set_action(EnemyMerman.A_WINDUP)
		60: _snap("windup0")
		110: _snap("windup1")
		170: _snap("windup2")
		200: _snap("spit0")
		215: _snap("spit1")
		260: _snap("release")
		300:
			ts[2].position = sw.position + Vector2(10, -70)
		390: _snap("leap")
		420: _snap("leap2")
		500:
			ts[2].position = Vector2(5000, 5000)
			ms[0].kill()
			sw.kill()
		503: _snap("dead0")
		512: _snap("dead1")
		525: _snap("dead2")
		600:   # splash effect 0x8223dd90 alone: type 0 on the pool (left) and type 2 (right, no water manager), seeded
			var rng := RandomNumberGenerator.new()
			rng.seed = 3
			WaterSplash.spawn(stage, 520.0, 0, 0.0, func() -> Array: return [Rect2(460, 240, 240, 100), null], rng)
			WaterSplash.spawn(stage, 640.0, 1, 0.0, func() -> Array: return [null, Rect2(600, 240, 100, 100)], rng)
			WaterSplash.spawn(stage, 300.0, 2, FLOOR, Callable(), rng)
		602: _snap("splash0")
		608: _snap("splash1")
		616: _snap("splash2")
		626: _snap("splash3")
		640: _snap("splash4")
		900:
			var left := stage.get_children().filter(func(c): return not (c is ColorRect or ts.has(c) or c is EnemyMerman))
			print("left: ", left.size(), " ", left.map(func(c): return c.get_class()))
			return true
	return false
