# Debug render (not headless): godot --path godot --script res://tests/tools/boss_door_render.gd -- <out prefix>
# bossDoor (docs/gimmicks/bossDoor.md): ceiling doors (top row) and floor doors (bottom row) at fc 1 / 0.5 / 0.25 between a ceiling and a floor strip.
extends SceneTree
var f := 0
var pre := "user://boss_door"

func _init() -> void:
	SePlayer.enabled = false
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	var h := StageHit.new()
	h.w = 80
	h.h = 45
	h.data.resize(80 * 45 * 2)
	var so := StageObjects.new()
	so.hit = h
	root.add_child(so)
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.1, 0.16)
	bg.size = Vector2(1280, 720)
	bg.z_index = -4000
	so.add_child(bg)
	var strip := func(y: float) -> void:
		var r := ColorRect.new()
		r.color = Color(0.3, 0.25, 0.2)
		r.position = Vector2(0, y)
		r.size = Vector2(1280, 16)
		r.z_index = -3999
		so.add_child(r)
	strip.call(0.0)
	strip.call(400.0)
	for x in 80:
		h.data[(0 * 80 + x) * 2 + 1] = 3
		h.data[(25 * 80 + x) * 2 + 1] = 3
	var k := 0
	for fc in [1.0, 0.5, 0.25]:
		for snap in ["ceiling", "floor"]:
			so._add_boss_door({"x": 160 + k * 160, "y": 40 if snap == "ceiling" else 380, "index": 900 + k, "fields": {"snap": snap, "p1": 0.0}})
			var d = so.boss_doors[k]
			d.process_mode = Node.PROCESS_MODE_DISABLED
			d.fc = fc
			d._apply()
			k += 1
	so.set_physics_process(false)

func _physics_process(_d: float) -> bool:
	f += 1
	if f == 12:
		root.get_texture().get_image().save_png("%s.png" % pre)
	return f > 16
