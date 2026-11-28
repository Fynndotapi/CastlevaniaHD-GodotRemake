# Headless: godot --headless --path godot --script res://tests/gimmicks/snap_helpers_test.gd   (docs/gimmicks/candle.md "Open reads": snapFloor 0x82377178 / snapCeil 0x82377208, fix 7-8)
extends SceneTree
var fails := 0
func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _grid(rows: Dictionary) -> StageHit:   # {row: type}
	var h := StageHit.new()
	h.w = 8
	h.h = 40
	h.data.resize(8 * 40 * 2)
	for r in rows:
		for tx in 8:
			h.data[(int(r) * 8 + tx) * 2 + 1] = int(rows[r])
	return h

func _init() -> void:
	var so := StageObjects.new()
	root.add_child(so)
	so.hit = _grid({10: 3})
	_check("floor tile at row 10: from row 8 (y 130) probes y, +16, +32 and lands on the tile top 160", so.snap_floor(40, 130) == 160, str(so.snap_floor(40, 130)))
	_check("from the tile's own row (y 162) the aligned top 160", so.snap_floor(40, 162) == 160)
	_check("4 probes only: a floor 5 rows below is not found (y unchanged)", so.snap_floor(40, 90) == 90 and so.snap_floor(40, 96) == 96 and so.snap_floor(40, 112) == 160)
	_check("maxdist 0 walks to the stage bottom (snap_floor_bottom)", so.snap_floor_bottom(40, 20) == 160)
	so.hit = _grid({10: 3, 11: 3})
	_check("a 2-row floor: from the top row 160, from the second row 176 -> both climb to 160", so.snap_floor(40, 160) == 160 and so.snap_floor(40, 176) == 160, "%d %d" % [so.snap_floor(40, 160), so.snap_floor(40, 176)])
	so.hit = _grid({10: 2})
	_check("a tile without the floor bit 0x01 (type 2) is not a floor", so.snap_floor(40, 130) == 130)
	so.hit = _grid({10: 1})
	_check("a floor-only tile (type 1) counts", so.snap_floor(40, 130) == 160)
	so.hit = _grid({5: 3})
	_check("snap_ceil: probes up from y 120 (4 probes) and returns the tile bottom 96", so.snap_ceil(40, 120) == 96, str(so.snap_ceil(40, 120)))
	_check("snap_ceil: a ceiling 5 rows up is out of range (y unchanged)", so.snap_ceil(40, 170) == 170)
	so.hit = _grid({5: 1})
	_check("snap_ceil: a floor-only tile (no bit 0x02) is not a ceiling", so.snap_ceil(40, 120) == 120)
	print("DONE fails=", fails)
	quit(1 if fails else 0)
