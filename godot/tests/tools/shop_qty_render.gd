# Debug render (not headless): godot --path godot --script res://tests/tools/shop_qty_render.gd -- <out.png>
# Opens the Shop's Sell list with a Short Sword owned, opens the quantity popup and saves the viewport to a PNG.
extends SceneTree
var frames := 0
var sh: Shop

func _id(kind: int, name: String) -> int:
	var t := ItemCatalog.table(kind)
	for i in t.size():
		if t[i].name == name:
			return ItemCatalog.THRESHOLDS[kind - 1] + i
	return -1

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	var s := SaveData.new_game()
	var sword := _id(3, "Short Sword")
	s.acquire(sword, 2)
	sh = Shop.create(s, 1)
	root.add_child(sh)

func _process(_d: float) -> bool:
	frames += 1
	sh.list.check_on_confirm = false
	match frames:
		3:
			sh.list.index = 1
			sh.list.handle("menu_ok")   # Sell
		5:
			sh.list.index = 1
			sh.list.handle("menu_ok")   # Weapons
		7:
			sh.list.index = 0
			sh.list.handle("menu_ok")   # list -> quantity popup
	if frames == 12:
		var args := OS.get_cmdline_user_args()
		var out: String = args[0] if args.size() > 0 else "user://shop_qty.png"
		root.get_texture().get_image().save_png(out)
		print("saved ", out, " qty_open=", sh.qty_open, " mode=", sh.mode)
		quit()
	return false
