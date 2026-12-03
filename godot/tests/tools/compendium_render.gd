# Debug render (not headless): godot --path godot --script res://tests/tools/compendium_render.gd -- <out_dir>
# Monster Compendium list + entry spread (known / unknown right page, stars without and numbers with Gambler Glasses) and the Item Compendium tabs + sort chooser
# (MN-monster-compendium-6, MN-item-compendium-5). Every page is stepped to rest before its capture.
extends SceneTree
var steps: Array = []
var frame := 0
var out := "user://"
var save: SaveData
var mc: MonsterCompendium
var ic: ItemCompendium

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0] + "/"
	save = SaveData.new_game()
	for i in [0, 1, 2, 3, 12]:
		for _k in 3:
			save.add_monster_kill(int(MonsterEntry.bestiary()[i].index))
	var zombie := MonsterEntry.ref_id(MonsterEntry.bestiary()[0], "o1c", "o1e")
	save.acquire(zombie, 1)
	save.acquire(MonsterEntry.ref_id(MonsterEntry.bestiary()[0], "o24", "o26"), 3)
	steps = [_open_list, _shot_list, _open_spread, _shot_spread, _glasses_spread, _shot_glasses, _unknown_spread, _shot_unknown, _items0, _shot_items0, _items_head, _shot_items_head, _items_acc, _shot_items_acc, _chooser, _shot_chooser, _done]

func _rest(f: MenuFrame) -> void:
	f.book.step(2.0)

func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(out + "compendium_" + n + ".png")
	print("saved ", out + "compendium_" + n + ".png")

func _process(_d: float) -> bool:
	frame += 1
	if frame % 6 == 0 and not steps.is_empty():
		steps.pop_front().call()
	return false

func _open_list() -> void:
	mc = MonsterCompendium.create(save)
	mc.book.auto_step = false
	root.add_child(mc)
	_rest(mc)

func _shot_list() -> void:
	_shot("list")

func _open_spread() -> void:
	mc._show_spread(0, false)
	_rest(mc.spread)

func _shot_spread() -> void:
	_shot("spread_stars")

func _glasses_spread() -> void:
	var gl := ItemCatalog.THRESHOLDS[3] + 0
	for i in ItemCatalog.table(4).size():
		if ItemCatalog.table(4)[i].name == "Gambler Glasses":
			gl = ItemCatalog.THRESHOLDS[3] + i
	save.acquire(gl, 1)
	save.set_equip(SaveData.SOMA, 2, gl)
	mc.ctx = MonsterEntry.Ctx.for_save(save)
	mc._show_spread(0, false)
	_rest(mc.spread)

func _shot_glasses() -> void:
	_shot("spread_numbers")

func _unknown_spread() -> void:
	mc._show_spread(4, false)   # entries 4 (unknown) and 5 (unknown)
	_rest(mc.spread)

func _shot_unknown() -> void:
	_shot("spread_unknown")
	mc.queue_free()

func _id(kind: int, n: String) -> int:
	for i in ItemCatalog.table(kind).size():
		if ItemCatalog.table(kind)[i].name == n:
			return ItemCatalog.THRESHOLDS[kind - 1] + i
	return 0

func _items0() -> void:
	for n in ["Alucart Sword", "Axe", "Book of Binding", "Vampire Killer", "Confodere"]:
		save.acquire(_id(3, n), 1)
	for n in ["Glasses", "Gambler Glasses", "Thief Ring", "Soul Eater Ring", "Tailcoat"]:
		save.acquire(_id(4, n), 1)
	ic = ItemCompendium.create(save)
	ic.book.auto_step = false
	root.add_child(ic)
	_rest(ic)

func _shot_items0() -> void:
	_shot("items_weapons")

func _items_head() -> void:
	ic.set_tab(2)
	_rest(ic)

func _shot_items_head() -> void:
	_shot("items_head")

func _items_acc() -> void:
	ic.set_tab(6)
	_rest(ic)

func _shot_items_acc() -> void:
	_shot("items_accessory")

func _chooser() -> void:
	ic.set_tab(0)
	ic.list.handle("menu_x")
	_rest(ic)

func _shot_chooser() -> void:
	_shot("items_chooser")

func _done() -> void:
	quit()
