# Headless: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/characters/soma_enchant_stats_test.gd
# SO-G13 (soma.md): per-soul stat test of every class 3 / 4 / 6 enchant soul row: value = o22 + (o24 - o22) (e - 1) / (cap - 1) (e = the level effective for the cap, 0x823cace0),
# added to the stat offset the o0e id selects (class 3: 0x24..0x2a -> +0x1c / 0x20 INT / 0x24 / 0x28 MND / 0x2c LCK / 0x08 / 0x0c; class 4: 0x2b / 0x2c -> +0x60 / +0x64; class 6: resist array).
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

func _want_off(cls: int, sid: int) -> int:
	if cls == 3:
		return {36: 0x1c, 37: 0x20, 38: 0x24, 39: 0x28, 40: 0x2c, 41: 0x08, 42: 0x0c}.get(sid, -1)
	if cls == 4:
		return {43: 0x60, 44: 0x64}.get(sid, -1)
	if cls == 6 and sid - 0x2f >= 0 and sid - 0x2f < 11:
		return [0x30, 0x34, 0x38, 0x3c, 0x40, 0x44, 0x48, 0x4c, 0x54, 0x50, 0x58][sid - 0x2f]
	return -1

func _init() -> void:
	var t := SomaSouls.table()
	var base := ItemCatalog.base_count(ItemDef.KIND_SOUL)
	var rows := 0
	var bad := 0
	var by_stat := {}
	for i in t.size():
		var r: Dictionary = t[i]
		if r.is_empty() or int(r.get("o30", 0)) != SomaSouls.TYPE_ENCHANT:
			continue
		var cls := int(r.get("o0c", 0))
		if cls != 3 and cls != 4 and cls != 6:
			continue
		var key := int(r.id) if i < base else SomaSouls.DLC_KEY + i
		var off := _want_off(cls, int(r.get("o0e", 0)))
		if off < 0:
			continue
		var lo := float(int(r.get("o22", 0)))
		var hi := float(int(r.get("o24", 0)))
		var cap := int(r.get("o34", 0))
		for lv in [1, 5, 9, 12]:   # 12 clamps to the level cap 9
			var s := SomaSouls.new()
			s.absorbed[key] = lv
			s.enchant = key
			var st := s.enchant_stats()
			var e := SomaSouls.effective_level(mini(lv, 9), cap)
			var want := lo if (cap <= 1 or e <= 0) else lo + (hi - lo) * float(e - 1) / float(cap - 1)
			var got = st.get(off)
			rows += 1
			if got == null or st.size() != 1 or absf(float(got) - want) > 0.999:
				bad += 1
				print("  mismatch row %d class %d L%d off 0x%x: want %.3f got %s" % [i, cls, lv, off, want, str(st)])
			if cls == 3 and lo == 1.0 and hi == 9.0 and cap == 9 and lv != 12:
				by_stat[off] = by_stat.get(off, 0) + 1
	_check("G13 every class 3 / 4 / 6 enchant row (%d level samples) gives the exact stat" % rows, rows > 0 and bad == 0, "bad %d" % bad)
	for off in [0x20, 0x28, 0x2c]:
		_check("G13 a class 3 row for stat offset 0x%x exists with +1 / +5 / +9 at L1 / 5 / 9" % off, by_stat.get(off, 0) >= 3, str(by_stat))
	print("soma_enchant_stats_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
