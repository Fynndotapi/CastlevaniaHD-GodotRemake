# Debug render (not headless): godot --path godot/godot --script res://tests/tools/game_window_render.gd -- <out dir>
# The game window (docs/menus/window-settings.md "The game window"). game_window.png: left = selection, right = display; tail below L / R and on
# top L / R; bottom row the open sequence. game_window_users.png: action prompts (text, icon only) and a two-line speech bubble over stand-ins.
extends SceneTree
var t := 0
var layer := CanvasLayer.new()
var users := Node2D.new()

func _init() -> void:
	GameInput.setup()
	SaveData.set_current(SaveData.new_game())

func _window(type: int, at: Vector2, ref: Vector2, size: Vector2i, steps: int) -> void:
	var w := GameWindow.new(type)
	w.size = size
	w.offset = at
	w.reference = ref
	layer.add_child(w)
	w.open()
	for i in steps + 1:
		w.step(1.0 / 60.0)

func _build() -> void:
	root.add_child(layer)
	for type in 2:
		var x := 120.0 if type == GameWindow.TYPE_SELECTION else 1040.0
		var size := Vector2i(320, 80)
		_window(type, Vector2(x, 100), Vector2(x + 40, 280), size, 12)          # tail below, window right of the point: L
		_window(type, Vector2(x + 400, 100), Vector2(x + 700, 280), size, 12)   # tail below, R
		_window(type, Vector2(x, 420), Vector2(x + 40, 330), size, 12)          # on top, L
		_window(type, Vector2(x + 400, 420), Vector2(x + 700, 330), size, 12)   # on top, R
		var i := 0
		for steps in [2, 4, 6, 9, 12]:
			_window(type, Vector2(x + 160 * i, 640), Vector2(x + 160 * i + 70, 800), Vector2i(140, 60), steps)
			i += 1

func _users() -> void:
	layer.queue_free()
	root.add_child(users)
	var bg := ColorRect.new()
	bg.color = Color(0.18, 0.16, 0.2)
	bg.size = Vector2(1280, 720)
	users.add_child(bg)
	var who := []
	for x in [250.0, 640.0, 1000.0]:
		var p := Node2D.new()
		p.position = Vector2(x, 450)
		users.add_child(p)
		var body := ColorRect.new()
		body.color = Color(0.6, 0.6, 0.65)
		body.position = Player.BODY_BOX.position
		body.size = Player.BODY_BOX.size
		p.add_child(body)
		who.append(p)
	var a := ActionPrompt.new("Open chest")
	users.add_child(a)
	a.show_to(who[0])
	var b := ActionPrompt.new("")
	users.add_child(b)
	b.show_to(who[1])
	PhraseBubble.show_for(who[2], "Hello")
	PhraseBubble.show_for(who[2], "Good work")

func _process(_d: float) -> bool:
	t += 1
	if t == 1:
		_build()
	if t == 20:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/game_window.png")
		_users()
	if t == 90:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0] + "/game_window_users.png")
		return true
	return false
