# Debug render (not headless): godot --path godot --script res://tests/tools/cyupa_render.gd -- <out prefix>
# Cave Troll (docs/enemies/cyupa.md): both facings through the full attack cycles (spark, tongue lash, spin + aimed tongue, turn + hop), death + 5 s;
# nothing may be left on the stage afterwards.
extends SceneTree
const STUB := """extends Node2D
func target_point() -> Vector2: return position + Vector2(0, -20.5)
func _draw() -> void:
	draw_rect(Rect2(-8, -40, 16, 40), Color(0.2, 0.5, 1.0, 0.8))
"""
var f := 0
var es: Array = []
var pls: Array = []
var stage := Node2D.new()
var pre := "user://cyupa"
const FLOOR_Y := 304.0   # a 16 px cell row (19) so the tile grid and the drawn floor agree

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.4, 0.4, 0.4)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(1.5, 1.5)
	stage.position = Vector2(0, -60)
	root.add_child(stage)
	var floor_r := ColorRect.new()
	floor_r.color = Color(0.25, 0.2, 0.2)
	floor_r.position = Vector2(0, FLOOR_Y)
	floor_r.size = Vector2(1000, 100)
	floor_r.z_index = -10
	stage.add_child(floor_r)
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	var h := StageHit.new()   # the troll moves through EnemyTerrain: a real tile grid (solid from row 19 = y 304)
	h.w = 80
	h.h = 40
	h.data.resize(80 * 40 * 2)
	for x in 80:
		for y in 40:
			h.data[(y * 80 + x) * 2] = 0
			h.data[(y * 80 + x) * 2 + 1] = 3 if y >= int(FLOOR_Y / 16.0) else 0
	for i in 2:
		var pl: Node2D = gs.new()
		pl.position = Vector2(1500, FLOOR_Y)
		stage.add_child(pl)
		pls.append(pl)
		var e := EnemyCaveTroll.new()
		e.position = Vector2(200 if i == 0 else 640, FLOOR_Y)
		e.facing = 1 if i == 0 else -1
		e.hit = h
		e.is_solid = h.point
		stage.add_child(e)
		e.setup("res://assets/enemies/cyupa", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/cyupa/enemy.json")), pl)
		es.append(e)

func _snap(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])

# Player offset from each troll's body (dx, signed toward its facing) and the state to force.
func _phase(dx: float) -> void:
	for i in 2:
		var e = es[i]
		pls[i].position = Vector2(e.position.x + dx * (1.0 if i == 0 else -1.0), FLOOR_Y)
		e.grav = true   # a forced state change must not leave the spin gravity-off latch
		e._unrotate()
		e._go(EnemyCaveTroll.S_DECIDE)

func _physics_process(_d: float) -> bool:
	f += 1
	match f:
		20: _snap("idle")
		40: _phase(20.0)                                        # spark
		100, 160, 220, 260, 300, 340: _snap("spark%d" % f)
		420: _phase(55.0)                                       # lash
		456, 462, 468, 474, 482, 495: _snap("lash%d" % f)
		620: _phase(85.0)                                       # spin + aimed tongue
		660, 700, 740, 760, 780, 790, 800, 810, 820, 840, 880: _snap("spin%d" % f)
		1000: _phase(-120.0)                                    # player behind: turn, then hop
		1030, 1060, 1090, 1120, 1150: _snap("turnhop%d" % f)
		1280: for i in 2: es[i].position.x = 400.0 if i == 0 else 500.0; es[i].vel.x = 0.0; pls[i].position.x = 1500.0
		1290: print("pre", es.map(func(e): return [e.state, e.sub, e.position, e.visible]))
		1300: for e in es: e.receive_hit(9999.0)
		1302: print("post", es.map(func(e): return [e.state, e.sub, e.position, e.visible, e.removed]))
		1305, 1315, 1330, 1360, 1400: _snap("dead%d" % f)
		1700:
			var left := stage.get_children().filter(func(c): return not (c is ColorRect or c in pls or c is EnemyCaveTroll))
			print("left: ", left.size(), " ", left.map(func(c): return c.get_class()))
			return true
	return false
