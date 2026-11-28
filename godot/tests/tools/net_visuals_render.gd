# Render check (not headless): godot --path godot --script res://tests/tools/net_visuals_render.gd [-- <char id>]
# Online attack mirror (net/net_visuals.gd): the owner (left, real kit) casts its B spell; a copy (right) draws the VIS data the owner would
# send at 30 Hz. Saves _net_vis_<char>_<frame>.png in the project folder: the copy's mirror should look like the owner's attack, nothing more.
extends SceneTree
var lvl: TestLevel
var owner_p: Player
var copy_p: Player
var vo := NetVisuals.new()
var vc := NetVisuals.new()
var frames := 0
var cid := 7

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if not a.is_empty():
		cid = int(a[0])
	GameInput.setup()
	await process_frame   # the root is in the tree from here
	SaveData.set_current(SaveData.new_game())
	SaveData._booted = true
	var kit := CharacterRegistry.kit(cid)
	owner_p = Player.new()
	owner_p.def = kit.player_def()
	lvl = TestLevel.new()
	root.add_child(lvl)
	lvl.build([owner_p], false)
	var sv := SaveData.new()
	sv.init_character(cid, ItemCatalog.START_EQUIPMENT.get(CharacterRegistry.kit(cid).player_def().key, {}))
	kit.build(owner_p, lvl.objs, sv)
	owner_p.use_script = true
	owner_p.position = Vector2(150, TestLevel.FLOOR_Y); owner_p.fx = 150.0
	copy_p = Player.new()
	copy_p.def = kit.player_def()
	copy_p.hit = lvl.hit
	lvl.add_child(copy_p)
	copy_p.set_physics_process(false)
	copy_p.position = Vector2(800, TestLevel.FLOOR_Y)
	if lvl.zombie != null:
		lvl.zombie.set_physics_process(false)
		lvl.zombie.visible = false
	var cam := Camera2D.new()
	cam.position = Vector2(700, 330)
	lvl.add_child(cam)
	cam.make_current()
	vo.setup(lvl, [owner_p], 0)
	vc.level = lvl
	vc.players = [copy_p, owner_p]
	vc.local_slot = 1

func _physics_process(_d: float) -> bool:
	if lvl == null or copy_p == null:
		return false
	frames += 1
	if frames == 10:
		owner_p.mp = owner_p.max_mp
		print("cast: ", owner_p.soul.request(CharacterSpells.SLOT_B) if owner_p.soul != null else "no soul")
	if frames % 2 == 0:
		vc.apply(0, vo.collect())
	if frames in [20, 30, 45, 70]:
		var d: Array = vo.collect()
		print("frame %d: %d mirror items" % [frames, d[1].size()])
		for it in d[1]:
			print("   ", it[0], " at ", (it[2] as Transform2D).origin, " z ", it[7], " mat ", it[9])
		var img := root.get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path("res://") + "_net_vis_%d_%d.png" % [cid, frames])
	if frames == 72:
		quit()
	return false
