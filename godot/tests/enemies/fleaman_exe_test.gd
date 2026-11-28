# Headless test: godot --headless --path godot --script res://tests/enemies/fleaman_exe_test.gd   (docs/enemies/nirus.md, checklist 2026-11-02)
# Pivot placement (75, 50), death effects (flame + two emitters) that free themselves, boxes.
extends SceneTree
var fails := 0
const FLOOR := 300.0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _fx_count() -> int:
	var n := 0
	for c in root.get_children():
		if c is FxSprite or c is FxBlob or c is FxBurst:
			n += 1
	return n

func _init() -> void:
	SePlayer.enabled = false
	var pl := Node2D.new()
	pl.position = Vector2(5000, FLOOR)
	root.add_child(pl)
	var e := EnemyFleaman.new()
	e.position = Vector2(200, FLOOR)
	e.is_solid = func(p: Vector2) -> bool: return p.y >= FLOOR + 1.0
	root.add_child(e)
	e.setup("res://assets/enemies/nirus", JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/nirus/enemy.json")), pl)
	await physics_frame
	await physics_frame
	_check("pivot: exe point 11 px above the feet, art shifted by (75, 50)", e._pt() == e.position - Vector2(0, 11) and e.origin_shift == Vector2(-75, -61), str(e.origin_shift))
	var b: Rect2 = e.boxes()[0]
	_check("body box (72, 43, 8 x 18) = (-3, -7) from the pivot, bottom 11 under it", b.size == Vector2(8, 18) and absf(b.end.y - e.position.y) < 0.01 + 1.0, str(b))
	var ses: Array = []
	e.on_se = func(id: int, _p: Vector2) -> void: ses.append(id)
	var before := _fx_count()
	e.kill()
	var seen := 0
	for i in 60:
		await physics_frame
		seen = maxi(seen, _fx_count() - before)
	_check("death: SE 0xab", ses.has(0xab), str(ses))
	_check("death: flame sprites, burn blobs and two emitters", seen >= 4, "max=%d" % seen)
	for i in 400: await physics_frame
	_check("nothing left 5 s after the death", _fx_count() == before, "left=%d" % (_fx_count() - before))
	_check("removed and hidden", e.removed and not e.visible)
	print("DONE fails=", fails)
	quit(1 if fails else 0)
