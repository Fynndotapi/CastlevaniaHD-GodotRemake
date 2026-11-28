# Debug render (not headless): godot --path godot --script res://tests/tools/survival_crown_render.gd -- <out prefix>
# Survival HUD: the crown above the leader (and parked at (540, -100) while nobody scored), the 3:00 clock without the alert style.
extends SceneTree
var f := 0
var pre := "user://survival_crown"
var hud: Hud

func _init() -> void:
	SePlayer.enabled = false
	GameInput.setup()
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: pre = args[0]
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.1, 0.16)
	bg.size = Vector2(1280, 720)
	bg.z_index = -4000
	root.add_child(bg)
	var pa := Player.new()
	pa.position = Vector2(300, 520)
	var pb := Player.new()
	pb.position = Vector2(800, 470)
	for p in [pa, pb]:
		root.add_child(p)
		p.process_mode = Node.PROCESS_MODE_DISABLED   # frozen: only the HUD is looked at
	hud = Hud.create([pa, pb], true)
	root.add_child(hud)
	hud.timer_started = true
	var sc := [0, 0]
	hud.crown_scores = func() -> Array: return [[sc[0], pa], [sc[1], pb]]
	set_meta("sc", sc)

func _physics_process(_d: float) -> bool:
	f += 1
	if f == 90:
		root.get_texture().get_image().save_png("%s_parked.png" % pre)
		get_meta("sc")[1] = 500
	if f == 240:
		root.get_texture().get_image().save_png("%s_leader.png" % pre)
	return f > 250
