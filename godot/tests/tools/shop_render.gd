# Debug render (not headless): godot --path godot --script res://tests/tools/shop_render.gd -- <out_dir>
# Saves the Shop top, catalog, Buy list (Soma, 7 tabs) and Sell list with the quantity popup as PNGs (step 12 sanity check).
extends SceneTree
var frames := 0
var sh: Shop
var out := "user://"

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
	s.set_gold(12345)
	s.acquire(_id(3, "Short Sword"), 2)
	sh = Shop.create(s, 1)
	root.add_child(sh)
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0] + "/"

func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(out + "shop_" + n + ".png")

func _process(_d: float) -> bool:
	frames += 1
	sh.list.check_on_confirm = false
	match frames:
		4: _shot("1_top")
		5: sh.list.handle("menu_ok")
		8: _shot("2_catalog")
		9:
			sh.list.index = 1
			sh.list.handle("menu_ok")
		12: _shot("3_buy_weapons")
		13: sh.list.handle("menu_cancel")
		14: sh.list.handle("menu_cancel")
		15:
			sh.list.index = 1
			sh.list.handle("menu_ok")
		16:
			sh.list.index = 1
			sh.list.handle("menu_ok")
		17: sh.list.handle("menu_ok")
		20: _shot("4_sell_popup")
		21: quit()
	return false
