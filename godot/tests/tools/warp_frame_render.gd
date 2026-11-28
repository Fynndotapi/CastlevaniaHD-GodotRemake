# Debug render (not headless): godot --path godot --script res://tests/tools/warp_frame_render.gd -- <out prefix>
# warpFrame (docs/gimmicks/warpFrame.md): the frame stand-in, the swallowed sprite (a coloured stand-in body) along the spline, the destination part; frames at fixed times of the sequence.
extends SceneTree
var f := 0
var so: Node2D
var g: GimmickWarpFrame
var pl: Node2D
var pre := "user://warpframe"

class StubSo extends Node2D:
	var hit: StageHit = null
	var players: Array = []
class StubPlayer extends Node2D:
	var dead := false
	var held_by: Node = null
	var use_script := false
	var script_in := Vector3.ZERO
	var fx := 0.0
	var fy := 0.0
	var vel := Vector2.ZERO
	var spr := AnimatedSprite2D.new()

func _init() -> void:
	SePlayer.enabled = false
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	var bg := ColorRect.new()
	bg.color = Color(0.15, 0.15, 0.2)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-500, -500)
	bg.z_index = -4000
	root.add_child(bg)
	so = StubSo.new()
	so.scale = Vector2(1.0, 1.0)
	so.position = Vector2(-800, -700)
	root.add_child(so)
	pl = StubPlayer.new()
	var img := Image.create(24, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.9, 0.9, 1.0))
	var sf := SpriteFrames.new()
	sf.add_animation("a")
	sf.add_frame("a", ImageTexture.create_from_image(img))
	pl.spr.sprite_frames = sf
	pl.spr.animation = "a"
	pl.spr.offset = Vector2(0, -24)
	pl.add_child(pl.spr)
	so.add_child(pl)
	so.players = [pl]
	g = GimmickWarpFrame.add_to(so, {"params": [0, 0, 1700, 1100, 30]})
	g.message_point(Vector2(1000, 1000))
	g.message(false)
	pl.position = Vector2(1000, 1000)
	g.use_pressed = func(): return f == 3

func _physics_process(_d: float) -> bool:
	f += 1
	if f in [5, 60, 100, 130, 160, 190, 230, 270, 330, 380]:
		root.get_texture().get_image().save_png("%s_%d.png" % [pre, f])
	return f > 385
