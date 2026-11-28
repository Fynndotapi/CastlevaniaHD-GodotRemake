# Headless test: godot --headless --path godot --script res://tests/items/pickup_use_at_once_test.gd
# Collect message 0x104 (0x82460f40): the touch sender 0x82374ed0 sets byte +0x18 for categories 2 / 13 / 14, so a touched use item (food, kind 13)
# is used at once (0x8245b100(inv, id, 0)) and never stored. USE_ITEM_EFFECTS.md, FACTS.md "Collect item".
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

class Stub extends Node2D:
	var gold := 0
	var hp := 10.0
	var max_hp := 100.0
	var mp := 0.0
	var max_mp := 100.0
	var mp_recovery := 0.0
	var inventory := []
	var equip_stat := {}

func _init() -> void:
	await process_frame
	var hp_id := 0
	for id in range(2321, 2383):
		var d := ItemDef.of(id)
		if d != null and d.use_type() == 0 and d.use_period() == 0 and d.use_amount() > 0:
			hp_id = id
			break
	_check("found an immediate HP use item", hp_id != 0, str(hp_id))
	var p := Stub.new()
	root.add_child(p)
	Pickup.apply(p, hp_id)
	_check("touched use item heals at once", p.hp > 10.0, str(p.hp))
	_check("touched use item is not stored", p.inventory.is_empty())
	var q := Stub.new()
	root.add_child(q)
	Pickup.apply(q, 1853)   # a non-use item (soul category) still goes to the inventory
	_check("other categories are still stored", q.inventory == [1853])
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
