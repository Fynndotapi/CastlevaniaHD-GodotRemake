# Debug render (not headless): godot --path godot --script res://tests/tools/last_bomb_render.gd -- <out prefix>
# LastBomb (docs/enemies/LastBomb.md): <prefix>_anims.png = anims 5..8 at several ticks, both facings (flip 0 / 2); <prefix>_fly.png = the swell (state 2), the chase and the
# swoop from a launch toward a stand-in player; <prefix>_death.png = one hit, the fire + smoke bursts, the fade (blackens, anim speed 2) and 5 s after (nothing may be left).
extends SceneTree
const DIR := "res://assets/enemies/last"
const K := 3.0     # screen scale (the bomb is 32 px)
const TILE := 160
const STUB := """extends Node2D
func target_point() -> Vector2: return position
func _draw() -> void:
	draw_rect(Rect2(-6, -24, 12, 48), Color(0.2, 0.5, 1.0, 0.8))
"""
var pre := "user://last_bomb"
var stage := Node2D.new()
var sheet: Image
var tile_i := 0
var cols := 6
var focus := Vector2.ZERO

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var bg := ColorRect.new()
	bg.color = Color(0.35, 0.35, 0.4)
	bg.size = Vector2(6000, 4000)
	bg.position = Vector2(-3000, -2000)
	bg.z_index = -4000
	stage.add_child(bg)
	stage.scale = Vector2(K, K)
	root.add_child(stage)
	_run.call_deferred()

func _bomb(p: Vector2) -> EnemyLastBomb:
	var e := EnemyLastBomb.new()
	e.position = p
	stage.add_child(e)
	e.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), null, false)
	e.set_physics_process(false)
	e._ensure_init()
	e._think(1.0 / 60.0)
	return e

func _snap(label: String, at: Vector2, size := TILE) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var o := stage.position + at * K
	var r := Rect2i(int(o.x) - size / 2, int(o.y) - size / 2, size, size)
	var tile := img.get_region(r)
	if size != TILE:
		tile.resize(TILE, TILE, Image.INTERPOLATE_BILINEAR)
	sheet.blit_rect(tile, Rect2i(0, 0, TILE, TILE), Vector2i((tile_i % cols) * TILE, (tile_i / cols) * TILE))
	tile_i += 1
	print("tile ", tile_i, " ", label)

func _new_sheet(rows: int) -> void:
	sheet = Image.create(cols * TILE, rows * TILE, false, Image.FORMAT_RGBA8)
	tile_i = 0

func _run() -> void:
	var win := root.size
	stage.position = Vector2(win.x * 0.5, win.y * 0.5) - Vector2(200, 100) * K
	var gs := GDScript.new()
	gs.source_code = STUB
	gs.reload()
	var pl: Node2D = gs.new()
	pl.position = Vector2(80, 100)
	stage.add_child(pl)
	# 1. anims 5..8 both facings
	_new_sheet(4)
	var b := _bomb(Vector2(200, 100))
	b.launch(Vector2(200, 100), pl)
	b.scale_k = 1.0
	b.part_scale = 1.0
	b._apply_look()
	for flip in [0, 2]:
		b.flip = flip
		for anim in [5, 6, 7, 8]:
			b.state = 12   # frozen: no Think, only the anim player
			b.play(anim, true, 1.0)
			b.spr.frame = 0
			b._place_sprite()
			for k in 1 if anim == 5 else 3:
				if k > 0:
					for i in 8 if anim != 8 else 16:
						await physics_frame
				if tile_i < 24:
					await _snap("anim %d flip %d k %d" % [anim, flip, k], b.position)
	sheet.save_png(pre + "_anims.png")
	b.queue_free()
	# 2. launch: swell, open, chase, hover, swoop
	_new_sheet(2)
	b = _bomb(Vector2(-100, -100))
	b.launch(Vector2(200, 100), pl)
	var marks := [1, 15, 35, 61, 80, 110, 160, 220, 260, 300, 340, 400]
	for u in 401:
		b._think(1.0 / 60.0)
		b.position += b.vel * (1.0 / 60.0)
		await physics_frame
		if u in marks:
			await _snap("update %d state %d" % [u, b.state], b.position)
	sheet.save_png(pre + "_fly.png")
	b.queue_free()
	# 3. death
	_new_sheet(2)
	b = _bomb(Vector2(-100, -100))
	b.launch(Vector2(200, 100), pl)
	b.state = 4
	b.scale_k = 1.0
	b.part_scale = 1.0
	b._apply_look()
	var fp := Vector2(200, 100)
	b.position = fp
	b.vel = Vector2.ZERO
	b.receive_hit(10.0)
	var dmarks := [1, 8, 20, 40, 60, 90, 120, 140]
	for u in 151:
		b._think(1.0 / 60.0)
		await physics_frame
		if u in dmarks:
			await _snap("death update %d state %d" % [u, b.state], fp, 200)
	for i in 330:
		await physics_frame
	await _snap("5 s after", fp, 200)
	var left := 0
	for c in stage.get_children():
		if c is FxBurst or c is FxSprite:
			left += 1
	print("effects left: ", left, " bomb visible part: ", b.spr.visible)
	sheet.save_png(pre + "_death.png")
	quit()
