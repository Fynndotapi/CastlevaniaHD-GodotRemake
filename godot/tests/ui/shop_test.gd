extends SceneTree
# Headless test: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/ui/shop_test.gd
# Shop (M3/07 + MN-shop-1..8, docs/menus/shop.md): catalogue by shop field and character, prices, quantity range min(9 - owned, affordable), sell = price >> 2 and only
# copies above the most any character wears, Exit Shop saves only after a trade, lobby hook.
var fails := 0

func _eq(name: String, got, want) -> void:
	var ok = got == want
	if not ok:
		fails += 1
	print("PASS " if ok else "FAIL ", name, "" if ok else "  got %s want %s" % [str(got), str(want)])

func _id(kind: int, name: String) -> int:
	var t := ItemCatalog.table(kind)
	for i in t.size():
		if t[i].name == name:
			return ItemCatalog.THRESHOLDS[kind - 1] + i
	return -1

func _names(ids: Array) -> Array:
	return ids.map(func(i): return ItemDef.of(i).item_name)

func _init() -> void:
	_eq("legend glyph cells 32 px (MN-shop-9)", Shop.GLYPH_PX, 32.0)
	GameInput.setup()
	MenuInput.setup()
	var s := SaveData.new_game()
	var potion := _id(13, "Potion")
	var gladius := _id(3, "Gladius")
	var cestus := _id(3, "Cestus")
	var great_axe := _id(3, "Great Axe")
	var axe := _id(3, "Axe")
	_eq("Potion price 200", Shop.price(potion), 200)
	_eq("Gladius price 7700", Shop.price(gladius), 7700)
	_eq("Cestus sells for 1320", Shop.sell_price(cestus), 1320)
	_eq("Potion sells for 50", Shop.sell_price(potion), 50)
	_eq("Great Axe is shop field 2", Shop.shop_field(great_axe), 2)
	# catalogue
	_eq("Soma items: 9", Shop.buy_ids(s, 1, 0).size(), 9)
	_eq("Soma weapons on a fresh save: 14", Shop.buy_ids(s, 1, 1).size(), 14)
	_eq("captured weapon order", Shop.sorted_ids(Shop.buy_ids(s, 1, 1), 1).map(func(i): return ItemDef.of(i).item_name), ["Long Sword", "Damascus Sword", "Gladius", "Hrunting", "Claymore", "Combat Knife", "Axe", "Battle Axe", "Blunt Sword", "Katana", "Lance", "Cestus", "Morning Star", "Handgun"])
	_eq("last weapon is Handgun-priced 12000", Shop.price(_id(3, "Handgun")), 12000)
	_eq("Great Axe hidden before Chapter 6", great_axe in Shop.buy_ids(s, 1, 1), false)
	_eq("Jagdplaute (not Soma) hidden", _id(3, "Jagdplaute") in Shop.buy_ids(s, 1, 1), false)
	_eq("Jagdplaute listed for a character that can equip it", Shop.buy_ids(s, 2, 1).size() > 0, true)
	s.set_cleared(6, false)
	_eq("after Chapter 6 Normal: 10 more weapons for Soma", Shop.buy_ids(s, 1, 1).size(), 24)
	_eq("Great Axe now listed", great_axe in Shop.buy_ids(s, 1, 1), true)
	_eq("Gram (not Soma) still hidden", _id(3, "Gram") in Shop.buy_ids(s, 1, 1), false)
	var guards := 0
	for t in range(2, 7):
		guards += Shop.buy_ids(s, 1, t).size()
	_eq("guards listed for Soma after the clear (field 1 + 2, minus not-Soma)", guards > 26, true)
	s.set_cleared(6, false, false)
	# buy quantity
	s.set_gold(1000)
	_eq("1000 G buys 5 Potions", Shop.buy_max(s, potion), 5)
	s.set_gold(99999)
	_eq("rich: capped at 9", Shop.buy_max(s, potion), 9)
	_eq("buy 0 refused", Shop.buy(s, potion, 0), false)
	_eq("buy 10 refused", Shop.buy(s, potion, 10), false)
	_eq("buy 4 ok", Shop.buy(s, potion, 4), true)
	_eq("gold paid", s.gold(), 99999 - 800)
	_eq("owned 4", s.count(potion), 4)
	_eq("quantity now 9 - 4", Shop.buy_max(s, potion), 5)
	_eq("buy 6 refused", Shop.buy(s, potion, 6), false)
	_eq("buy 5 ok to the cap", Shop.buy(s, potion, 5), true)
	_eq("at the cap: none", Shop.buy_max(s, potion), 0)
	s.set_gold(7699)
	_eq("1 G short of Gladius: none", Shop.buy_max(s, gladius), 0)
	_eq("buy refused when short", Shop.buy(s, gladius, 1), false)
	_eq("gold unchanged", s.gold(), 7699)
	s.set_gold(7700)
	_eq("exactly enough: 1", Shop.buy_max(s, gladius), 1)
	_eq("buy it", Shop.buy(s, gladius, 1), true)
	_eq("gold 0", s.gold(), 0)
	# sell
	_eq("start Axe pair is worn: not sellable", Shop.sellable(s, axe), 0)
	_eq("Axe not in the sell list", axe in Shop.sell_ids(s, 1), false)
	_eq("unworn Gladius sellable 1", Shop.sellable(s, gladius), 1)
	_eq("sell list has Gladius", gladius in Shop.sell_ids(s, 1), true)
	s.set_equip(1, 0, gladius)
	_eq("worn Gladius: 0 sellable", Shop.sellable(s, gladius), 0)
	_eq("sell refused while worn", Shop.sell(s, gladius, 1), false)
	s.set_equip(1, 0, axe)
	s.set_equip(2, 6, potion)   # another character wears a copy (any slot)
	_eq("another character's worn copy counts", Shop.worn_max(s, potion) >= 1, true)
	s.set_equip(2, 6, 0)
	_eq("sell 10 Potions refused", Shop.sell(s, potion, 10), false)
	_eq("sell 9 Potions", Shop.sell(s, potion, 9), true)
	_eq("gold +450", s.gold(), 450)
	_eq("owned 0", s.count(potion), 0)
	_eq("sell Gladius for 1925", Shop.sell(s, gladius, 1), true)
	_eq("gold 2375", s.gold(), 2375)
	# screen: Buy a Potion with the keys, Exit Shop saves only after a trade
	var sh := Shop.create(s, 1)
	root.add_child(sh)
	await process_frame
	_eq("main list", sh.list.rows.map(func(r): return r.text), ["Buy", "Sell", "Exit Shop"])
	sh.list.check_on_confirm = false
	sh.list.handle("menu_ok")   # Buy
	_eq("catalog has 7 tabs", sh.list.rows.size(), 7)
	sh.list.handle("menu_ok")   # Item
	_eq("item list 9 rows", sh.list.rows.size(), 9)
	_eq("captured item order", sh.list.rows.map(func(r): return r.text), ["Potion", "High Potion", "Super Potion", "Mind Up", "High Mind Up", "Mana Prism", "Remedy", "Uncurse Potion", "Anti-Venom"])
	sh.list.handle("menu_rb")
	_eq("RB goes to Weapons", sh.tab_index, 1)
	sh.list.handle("menu_lb")
	sh.list.index = 0   # Potion
	_eq("cursor on Potion", sh.current_id(), potion)
	sh.list.handle("menu_ok")
	_eq("quantity popup open, max 9", [sh.qty_open, sh.qty_max], [true, 9])
	sh.qty_input("menu_up")
	_eq("quantity 2", sh.qty, 2)
	sh.qty_input("menu_ok")
	_eq("2 Potions bought", [s.count(potion), s.gold()], [2, 1975])
	_eq("traded flag", sh.traded, true)
	sh.list.handle("menu_cancel")   # list -> catalog
	sh.list.handle("menu_cancel")   # catalog -> main
	_eq("back on the main list", sh.mode, Shop.Mode.MAIN)
	var closed := []
	sh.closed.connect(func(t: bool): closed.append(t))
	sh.list.index = 2
	sh.list.handle("menu_ok")
	_eq("Exit Shop closes with traded = true", closed, [true])
	var sh2 := Shop.create(s, 1)
	root.add_child(sh2)
	await process_frame
	var closed2 := []
	sh2.closed.connect(func(t: bool): closed2.append(t))
	sh2.list.check_on_confirm = false
	sh2.list.index = 2
	sh2.list.handle("menu_ok")
	_eq("no trade: Exit Shop reports traded = false", closed2, [false])
	_eq("no trade: nothing saved", sh2.last_saved, false)
	# ---- MN-shop-2: Hunter Skills tab
	var fresh := SaveData.new_game()
	_eq("fresh Soma: no Hunter Skills to buy", Shop.hunter_enabled(fresh, 1, false), false)
	_eq("Jonathan (3): Hunter Skills buy list exists", Shop.hunter_enabled(fresh, 3, false), true)
	_eq("hunter tab ids are skill kinds", Shop.tab_ids(7).all(func(i): return ItemCatalog.kind(i) in Shop.HUNTER_KINDS), true)
	# ---- MN-shop-1 / 3 / 7: layout, colours, info box (Soma, fresh)
	var s3 := SaveData.new_game()
	s3.set_gold(5000)
	var sh3 := Shop.create(s3, 1)
	root.add_child(sh3)
	await process_frame
	var w0: Dictionary = sh3.widget("row0")
	_eq("top row 0 at 720p (400, 245.33)", [snappedf(w0.x, 0.01), snappedf(w0.y, 0.01)], [400.0, 245.33])
	_eq("top row 1 / 2 bottoms", [snappedf(sh3.widget("row1").y, 0.01), snappedf(sh3.widget("row2").y, 0.01)], [302.0, 358.67])
	_eq("top cursor row has the red copy", [sh3.widget("row0").red, sh3.widget("row1").red], [true, false])
	_eq("Gold widget right edge 709.33", snappedf(sh3.widget("gold").x, 0.01), 709.33)
	_eq("catalog hidden while the cursor is on the rows", sh3.widget("catalog").is_empty(), true)
	_eq("hint Buy", sh3.hint_label.text, "Purchase weapons, armor, and items.")
	sh3.list.move(1)
	_eq("hint Sell = exe text", sh3.hint_label.text, "Sell your possessions.")
	sh3.list.move(1)
	_eq("hint Exit Shop = exe text", sh3.hint_label.text, "Return to the Hunters' Camp.")
	sh3.list.move(-2)
	sh3.list.check_on_confirm = false
	sh3.list.handle("menu_ok")
	_eq("catalog: 7 rows without Hunter Skills", sh3.list.rows.size(), 7)
	_eq("catalog row pitch 32.89 (49.33 x 2/3)", snappedf(sh3.widget("cat1").y - sh3.widget("cat0").y, 0.01), 49.33)
	_eq("catalog row 0 at x 946.67, bottom 245.33", [roundi(sh3.widget("cat0").x * 100), roundi(sh3.widget("cat0").y * 100)], [94667, 24533])
	_eq("catalog pen x 866.67", roundi((sh3.list.position.x + sh3.list.pen_x) * 100), 86667)
	_eq("Accessories icon frame 165", Shop.TAB_ICON_FRAME[6], 165)
	_eq("Hunter Skills icon frame 163", Shop.TAB_ICON_FRAME[7], 163)
	sh3.list.index = 1
	sh3.list.handle("menu_ok")   # Weapons
	_eq("list mode, 14 weapons", [sh3.mode, sh3.list.rows.size()], [Shop.Mode.LIST, 14])
	_eq("name row 0 x 837.33 bottom 241.33", [snappedf(sh3.widget("name0").x, 0.01), snappedf(sh3.widget("name0").y, 0.01)], [837.33, 241.33])
	_eq("name row 11 bottom 593.33", snappedf(sh3.widget("name11").y, 0.01), 593.33)
	_eq("price right edge 1177.33", snappedf(sh3.widget("price0").x, 0.01), 1177.33)
	_eq("category title white", sh3.widget("cat_title").col, Color(1, 1, 1))
	_eq("cursor row red with copy", [sh3.widget("name0").col, sh3.widget("name0").red], [Color(1, 0, 0), true])
	_eq("others black", [sh3.widget("name1").col, sh3.widget("name1").red], [Color(0, 0, 0), false])
	_eq("grid icon frames", Shop.GUID_GRID, [15, 18, 21, 23, 16, 19, 24, 22, 17, 20, 25])
	_eq("pen at (820, row bottom - 9.33)", [snappedf(sh3.list.position.x + sh3.list.pen_x, 0.01), snappedf(sh3.list.position.y + 16.0, 0.01)], [820.0, 232.0])
	var axe_row := -1
	var gl_row := -1
	for k in sh3.list.rows.size():
		if int(sh3.list.rows[k].value) == axe:
			axe_row = k
		if int(sh3.list.rows[k].value) == gladius:
			gl_row = k
	_eq("worn Axe row flagged equipped (green)", sh3.list.rows[axe_row].equipped, true)
	sh3.list.index = gl_row
	sh3._set_top(0)
	sh3._on_moved(gl_row)
	_eq("Gold red when it is below the price", sh3.widget("gold").col, Color(1, 0, 0))
	_eq("buy row flagged refuse", sh3.list.rows[gl_row].refuse, true)
	# ---- MN-shop-4: wrap on a fresh press only, LT / RT 11 rows
	sh3.list.index = 0
	sh3._set_top(0)
	sh3.list.move(-1, false)
	_eq("held up at row 0 does not wrap", sh3.list.index, 0)
	sh3.list.move(-1, true)
	_eq("fresh up at row 0 wraps to the last row", sh3.list.index, 13)
	sh3.list.index = 0
	sh3._set_top(0)
	sh3._on_list_button("menu_rt")
	_eq("RT from row 0: row 11 (14 rows: top 2)", [sh3.list.index, sh3.list.top], [11, 2])
	_eq("RT pulses the down marker, scroll leaves the up one (MN-shared-6)", [sh3.mk_down.pulse_t > 0.0, sh3.mk_up.pulse_t > 0.0], [true, false])
	sh3._on_list_button("menu_lt")
	_eq("LT back: row 0, top 0", [sh3.list.index, sh3.list.top], [0, 0])
	_eq("LT pulses the up marker", sh3.mk_up.pulse_t > 0.0, true)
	sh3.list.index = 3
	sh3._on_moved(3)
	sh3._on_tab(1)
	_eq("RB: Head tab", sh3.tab_index, 2)
	sh3._on_tab(-1)
	_eq("LB back: Weapons cursor remembered", [sh3.tab_index, sh3.list.index], [1, 3])
	sh3._on_tab(-1)
	sh3._on_tab(-1)
	_eq("LB twice wraps past Item to Accessories (Hunter Skills hidden)", sh3.tab_index, 6)
	sh3._on_tab(1)
	_eq("RB from Accessories skips the hidden Hunter Skills tab", sh3.tab_index, 0)
	var rich := SaveData.new_game()
	for id in Shop.tab_ids(0):
		rich.acquire(id, 5)
	var shr := Shop.create(rich, 1)
	shr.selling = true
	root.add_child(shr)
	await process_frame
	shr.tab_index = 0
	shr._enter(Shop.Mode.LIST)
	var nrows: int = shr.list.rows.size()
	_eq("sell Item list has rows", nrows > 0, true)
	if nrows > 12:
		shr.list.index = 0
		shr._set_top(0)
		shr._on_list_button("menu_rt")
		_eq("RT from row 0: row 11, top min(11, n - 12)", [shr.list.index, shr.list.top], [11, mini(11, nrows - 12)])
	# ---- MN-shop-5: B from the list returns to the catalog on the same category
	sh3.tab_index = 3
	sh3._enter(Shop.Mode.LIST)
	sh3.list.handle("menu_cancel")
	_eq("B from Buy tab 3 -> catalog on row 3", [sh3.mode, sh3.list.index, sh3.tab_index], [Shop.Mode.CATALOG, 3, 3])
	# ---- MN-shop-6: sounds
	sh3.tab_index = 1
	sh3._enter(Shop.Mode.LIST)
	sh3.list.index = gl_row
	sh3._on_moved(gl_row)
	MenuList.record = true
	MenuList.recorded.clear()
	sh3.list.check_on_confirm = true
	sh3.list.handle("menu_ok")
	_eq("A on an unaffordable row: kind 3 only", MenuList.recorded, [3])
	MenuList.recorded.clear()
	sh3.list.handle("menu_cancel")
	_eq("B in the list: kind 0 then kind 6", MenuList.recorded, [0, 6])
	MenuList.recorded.clear()
	sh3.list.handle("menu_cancel")
	_eq("B in the catalog: kind 0 only", MenuList.recorded, [0])
	MenuList.record = false
	# ---- MN-shop-6 / 7: a buy: SEs and the count-up
	var s4 := SaveData.new_game()
	s4.set_gold(1000)
	var sh4 := Shop.create(s4, 1)
	root.add_child(sh4)
	await process_frame
	sh4.tab_index = 0
	sh4._enter(Shop.Mode.LIST)
	sh4.list.index = 0
	sh4._on_moved(0)
	sh4._open_qty(potion)
	_eq("popup max 5 (1000 G)", sh4.qty_max, 5)
	sh4.qty_input("menu_up")
	sh4.qty_input("menu_ok")
	_eq("2 Potions bought for 400", [s4.count(potion), s4.gold()], [2, 600])
	_eq("click at once on a buy", sh4.se_log, ["SE_GM_SWITCH_PUSH"])
	_eq("gold shows the old value at t 0", sh4.gold_shown(), 1000)
	sh4.advance(0.1)
	_eq("gold halfway at 0.1 s", sh4.gold_shown(), 800)
	_eq("bell + click at 0.1 s", sh4.se_log, ["SE_GM_SWITCH_PUSH", "SE_GM_ELEVATOR_BELL", "SE_GM_SWITCH_PUSH"])
	sh4.advance(0.15)
	_eq("gold settled at 600", sh4.gold_shown(), 600)
	_eq("cursor row stays after the buy", sh4.list.index, 0)
	_eq("Stock widget shows 2", sh4.text_of("stock"), "2")
	s4.acquire(potion, 7)
	sh4._fill_list(false, potion)
	sh4._on_moved(sh4.list.index)
	_eq("Stock red at 9", sh4.widget("stock").col, Color(1, 0, 0))
	var s5 := SaveData.new_game()
	s5.acquire(potion, 3)
	var sh5 := Shop.create(s5, 1)
	sh5.selling = true
	root.add_child(sh5)
	await process_frame
	sh5.tab_index = 0
	sh5._enter(Shop.Mode.LIST)
	sh5._open_qty(potion)
	sh5.qty_input("menu_ok")
	_eq("sell: no click on the first frame", sh5.se_log, [])
	sh5.advance(0.1)
	_eq("sell: bell + click at 0.1 s", sh5.se_log, ["SE_GM_ELEVATOR_BELL", "SE_GM_SWITCH_PUSH"])
	# ---- MN-shop-4: sort chooser
	_eq("sort modes of Weapons: Alphabetical, Strength, Value first", Shop.sort_modes(1, Shop.buy_ids(s, 1, 1)).slice(0, 3), [0, 1, 2])
	_eq("Item category: no By Strength", Shop.sort_modes(0, Shop.buy_ids(s, 1, 0)), [0, 2])
	_eq("Accessories: no By Strength", 1 in Shop.sort_modes(6, []), false)
	var alpha: Array = Shop.sort_ids(Shop.buy_ids(s, 1, 0), 0, 0).map(func(i): return ItemDef.of(i).item_name)
	_eq("Alphabetical order", alpha.slice(0, 2), ["Anti-Venom", "High Mind Up"])
	var byv: Array = Shop.sort_ids(Shop.buy_ids(s, 1, 1), 2, 1)
	_eq("By Value is descending", Shop.price(byv[0]) >= Shop.price(byv[1]), true)
	# ---- MN-shop-7: use-item line
	_eq("Potion line", Shop.use_line(potion).map(func(u): return u[0]), ["HP%+d" % ItemDef.of(potion).use_amount()])
	print("shop_test: %d fail(s)" % fails)
	quit(1 if fails > 0 else 0)
