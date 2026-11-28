# Headless test: godot --headless --path godot --script res://tests/gimmicks/chest_hard_test.gd   (docs/HARD_MODE.md fix list H8)
# 00_00 Hard boss chest: weighted pair (cat 3, idx 60) = weapon row 60 = item 111 Mjollnir, weight 30 x 10 = 300. Group id 0 is a real chest group.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _chest(o: Dictionary) -> GimmickChest:
	var c := GimmickChest.new()
	c.type = int(o.fields.type)
	c.p2 = int(o.fields.p2)
	c.p3 = int(o.fields.p3)
	c.pairs = o.fields.pairs
	return c

func _init() -> void:
	var hard := StageObjects.load_data("00_00", true)
	var normal := StageObjects.load_data("00_00", false)
	var boss: GimmickChest = null
	var g0: GimmickChest = null
	for o in hard.objects:
		if o.name == "treasureBox" and int(o.fields.type) == GimmickChest.BOSS and boss == null:
			boss = _chest(o)
	for o in StageObjects.load_data("00_04", true).objects:   # 00_04 Hard: type 5 chests with p2 = 0 and no pairs
		if o.name == "treasureBox" and int(o.fields.type) == 5 and int(o.fields.p2) == 0 and g0 == null:
			g0 = _chest(o)
	_check("Hard boss chest found", boss != null)
	var weight := 0
	var kinds := 0
	for kind in range(1, 12):
		for e in boss.pool(kind)[0]:
			if e[0] == 111:
				weight = e[1]
				kinds += 1
	_check("Hard boss chest pool holds item 111 with weight 300", weight == 300 and kinds > 0, "w %d kinds %d" % [weight, kinds])
	var nboss: GimmickChest = null
	for o in normal.objects:
		if o.name == "treasureBox" and int(o.fields.type) == GimmickChest.BOSS:
			nboss = _chest(o)
	var in_normal := false
	for kind in range(1, 12):
		for e in nboss.pool(kind)[0]:
			if e[0] == 111: in_normal = true
	_check("Normal boss chest has no Mjollnir", not in_normal)
	_check("Hard type-5 chest with p2 = 0 found", g0 != null)
	var real := false
	for kind in range(1, 12):
		var pl: Array = g0.pool(kind)
		var entries: Array = pl[0]
		if not (entries.size() == 1 and entries[0][0] == GimmickChest.FALLBACK_ITEM) and entries.size() > int(pl[1]):
			real = true   # group items beyond the weighted pairs
	_check("group 0 builds a real pool (not skipped, not the fallback)", real)
	print("FAILS: ", fails)
	quit(1 if fails else 0)
