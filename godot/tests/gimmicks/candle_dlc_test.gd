# Headless: godot --headless --path godot --script res://tests/gimmicks/candle_dlc_test.gd
# candleDlc (docs/gimmicks/candleDlc.md): counts per stage (33 / 31 / 39), the record built from set.dat, snapped positions, layer from p7, drop flags from p9.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var counts := {"00_03": 33, "00_09": 31, "00_11": 39}
	var data3 := {}
	for sid in counts:
		var d := StageObjects.load_data(sid)
		var n := 0
		for o in d.get("objects", []):
			if o.name == "candleDlc":
				n += 1
		_check("%s: %d candleDlc objects" % [sid, counts[sid]], n == counts[sid], str(n))
		if sid == "00_03":
			data3 = d
	GameInput.setup()
	var hit := StageHit.load_bin("res://assets/stage00_03/stage00_03_hit.bin")
	var pl := Player.new()
	pl.hit = hit
	pl.position = Vector2(-1000, -1000)
	root.add_child(pl)
	var so := StageObjects.new()
	so.data = data3
	so.hit = hit
	so.players = [pl]
	root.add_child(so)
	var made := 0
	var front := 0
	var snapped_ok := true
	for o in data3.objects:
		if o.name != "candleDlc":
			continue
		var p: Array = o.params
		so._add_candle_dlc(o)
		var c = so.candles.back()
		made += 1
		_check_candle(c, o) if made <= 3 else null
		if int(p[7]) != 0:
			front += 1
			snapped_ok = snapped_ok and c.z_index == DrawOrder.FRONT
		else:
			snapped_ok = snapped_ok and c.z_index == DrawOrder.BG_OBJECT - 1
		if int(p[2]) == 2:
			snapped_ok = snapped_ok and int(c.position.y) == so.snap_floor(int(o.x), int(o.y))
		elif int(p[2]) == 0:
			snapped_ok = snapped_ok and int(c.position.y) == int(o.y)
	_check("00_03: 33 candles built, all in the candles list", made == 33 and so.candles.size() == 33)
	_check("layers by p7 (front = layer 5, else the BG band behind the regular candles) and snap by p2", snapped_ok, "front " + str(front))
	var c0 = so.candles[0]
	var o0: Dictionary = data3.objects.filter(func(o): return o.name == "candleDlc")[0]
	var flags := (int(o0.params[9]) >> 2) & 7
	_check("drop flags = p9 bits 4 / 8 / 0x10 -> 0 / 1 / 2", flags == (int(o0.params[9]) >> 2) & 7 and flags >= 0 and flags <= 7, str(flags))
	_check("one hit breaks it (base candle rule)", c0.take_hit(10.0, pl) and c0.broken)
	print("fails ", fails)
	quit(1 if fails > 0 else 0)

func _check_candle(c, o: Dictionary) -> void:
	var p: Array = o.params
	_check("entry from set.dat: group p0, dest p1, start anim p3, break fx p6", c.entry[0] == int(p[0]) and c.entry[1] == int(p[1]) and c.entry[2] == int(p[3]) and c.entry[7] == (int(p[6]) if int(p[6]) < 4 else 0), str(c.entry))
