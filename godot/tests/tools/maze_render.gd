# Debug render (not headless): godot --path godot --script res://tests/tools/maze_render.gd -- <out prefix>
# Aliorumnas (docs/enemies/maze.md): two copies (facing right / left): hover, melee (orb), cast (Ignis x 3 / Grando / Fulgur + spell object), death and 5 s after; nothing may be left.
extends SceneTree
const FLOOR := 300.0
var f := 0
var es: Array = []
var stage := Node2D.new()
var pre := "user://maze"
var pl := Node2D.new()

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
	stage.scale = Vector2(3, 3)
	stage.position = Vector2(-60 * 3, -120 * 3)
	root.add_child(stage)
	pl.position = Vector2(5000, FLOOR)
	stage.add_child(pl)
	for i in 2:
		var e := EnemyAliorumnas.new()
		e.position = Vector2(200 + 260 * i, 200)
		e.facing = 1 if i == 0 else -1
		e.is_solid = func(p: Vector2) -> bool: return p.y >= FLOOR + 1.0
		e.spawn_shot = func(s) -> void: stage.add_child(s)
		stage.add_child(e)
		e.setup("res://assets/enemies/maze", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/maze/enemy.json")), pl)
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

func _force(state: int, spell: int) -> void:
	for e in es:
		e.sub = 0
		e.spell = spell
		e.state = state

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		10: _snap("hover")
		11:
			for e in es: pl.position = e.position + Vector2(200 * e.facing, 100)
			_force(EnemyAliorumnas.S_MELEE, -1)
		60: _snap("melee_wind")
		130: _snap("melee_orb")
		200:
			for e in es: e.state = EnemyAliorumnas.S_HOVER
			_force(EnemyAliorumnas.S_CAST, 0)
		300: _snap("cast_spell_object")
		420: _snap("ignis")
		520:
			for e in es: e.state = EnemyAliorumnas.S_HOVER
			_force(EnemyAliorumnas.S_CAST, 1)
		680: _snap("grando")
		800:
			for e in es: e.state = EnemyAliorumnas.S_HOVER
			_force(EnemyAliorumnas.S_CAST, 2)
		960: _snap("fulgur")
		1000:
			pl.position = Vector2(5000, 0)
			for e in es: e.kill()
		1003: _snap("dead0")
		1030: _snap("dead1")
		1070: _snap("dead2")
		1500:
			var left := stage.get_children().filter(func(c): return not (c is ColorRect or c == pl or c is EnemyAliorumnas))
			print("left: ", left.size(), " ", left.map(func(c): return c.get_class()))
			return true
	return false
