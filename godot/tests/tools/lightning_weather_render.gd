# Debug render (not headless): godot --path godot --script res://tests/tools/lightning_weather_render.gd -- <out prefix>
# lightningWeather over the 00_08 far picture: clouds, the intro flash (with the silhouette), a bolt, after stop().
extends SceneTree
var f := 0
var pre := "user://lightning"
var g: GimmickLightningWeather
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	SePlayer.enabled = false
	var far_layer := CanvasLayer.new()
	far_layer.layer = -10
	var far := TextureRect.new()
	far.texture = load("res://assets/stage00_08/stage00_08_far.png")
	far.set_anchors_preset(Control.PRESET_FULL_RECT)
	far.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	far.stretch_mode = TextureRect.STRETCH_SCALE
	far_layer.add_child(far)
	root.add_child(far_layer)
	var bg := Sprite2D.new()
	bg.texture = load("res://assets/stage00_08/stage00_08_bg.png")
	bg.centered = false
	bg.z_index = DrawOrder.STAGE_BG
	root.add_child(bg)
	var so := Node2D.new()
	root.add_child(so)
	g = GimmickLightningWeather.add_to(so, {"x": 0, "y": 0, "params": []})
	g.set_physics_process(false)
	g.intro_running = func(): return true
	root.size = Vector2i(1280, 720)
func _step(secs: float) -> void:
	for i in int(secs * 600.0):
		g.update(1.0 / 600.0)
func _shot(n: String) -> void:
	root.get_texture().get_image().save_png("%s_%s.png" % [pre, n])
func _physics_process(_d: float) -> bool:
	f += 1
	if f == 3:
		_step(0.02)
	elif f == 6: _shot("clouds")
	elif f == 8: _step(3.45)
	elif f == 11: _shot("flash_intro")
	elif f == 12: _step(1.4)
	elif f == 15: _shot("bolt")
	elif f == 16:
		g.stop()
		_step(11.0)
	elif f == 30: _shot("stopped")
	return f > 32
