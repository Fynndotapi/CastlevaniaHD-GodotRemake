# Debug render (not headless): godot --path godot --script res://tests/tools/test_level_render.gd -- <out_prefix>
# Multiplayer test level (stage/test_level.gd, docs/stages/test_mp.md step 12): two players, the gold / item / boss chests and the zombie zone.
# Saves <out_prefix>_0.png (the start, both players) and <out_prefix>_1.png (player 1 parked beside the chests, the zombie zone ahead).
extends SceneTree
var ticks := 0
var lvl: TestLevel
var pre := "user://test_level"

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if not a.is_empty():
		pre = a[0]
	GameInput.setup()

func _build() -> void:   # the root is inside the tree only after the first frame (the camera reads the viewport)
	var ps: Array = []
	for i in 2:
		var p := Player.new()
		var kit := CharacterRegistry.kit(i)
		p.def = kit.player_def()
		p.z_index = DrawOrder.PLAYER
		ps.append(p)
	lvl = TestLevel.new()
	root.add_child(lvl)
	lvl.build(ps, true, 0)
	for i in ps.size():
		CharacterRegistry.kit(i).build(ps[i], lvl.objs, SaveData.current())

func _physics_process(_d: float) -> bool:
	ticks += 1
	if ticks == 1:
		_build()
	elif ticks == 90:
		root.get_texture().get_image().save_png("%s_0.png" % pre)
		var p: Player = lvl.players[0]
		p.position = Vector2(620, TestLevel.FLOOR_Y)
		p.fx = p.position.x
		p.fy = p.position.y
	elif ticks == 240:
		root.get_texture().get_image().save_png("%s_1.png" % pre)
		return true
	return false
