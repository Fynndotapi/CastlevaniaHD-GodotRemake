# Headless: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/characters/soma_soul_brauner_contact_test.gd
# docs/attacks/soul/brauner.md "Sonnet fix list (b)4": BR-B1 enemy contact / shot pop sources, BR-B2 the shot's body-contact reaction, BR-B3 breakable shots struck by blobs.
extends SceneTree
var fails := 0
const DT := 1.0 / 60.0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

class Foe extends Node2D:
	var hp := 100.0
	var removed := false
	var contact := Rect2()
	var hurt := Rect2(5000, 5000, 8, 8)
	func hurt_boxes() -> Array:
		return [hurt]
	func contact_boxes() -> Array:
		return [contact]

class Shot extends Node2D:
	var harmful := true
	var dead := false
	var flags := 0x40000002
	var rect := Rect2()
	var hits := 0
	var struck := 0
	var breakable := false
	func hit_rects() -> Array:
		return [rect]
	func on_player_hit() -> void:
		hits += 1
	func hurt_rect() -> Rect2:
		return rect if breakable else Rect2()
	func take_player_hit(_p: float, _f: int, _from: Vector2, _kick := false) -> float:
		struck += 1
		return 1.0

class Plain extends Node2D:
	var harmful := true
	var dead := false
	var flags := 0x40000002
	var rect := Rect2()
	func hit_rects() -> Array:
		return [rect]

func _painter(foes: Array, shots: Array) -> SomaSoulBrauner:
	var v := SomaSoulBrauner.new()
	v.setup_painter(10.0)
	v.targets = func() -> Array: return foes
	v.enemy_shots = func() -> Array: return shots
	root.add_child(v)
	return v

func _blob(v: SomaSoulBrauner, slot: int, pos: Vector2) -> void:
	v.blobs[slot] = {"pos": pos, "rot": 0.0, "scale": 1.0, "age": 0.0, "state": 0, "spr": null}

func _popped(v: SomaSoulBrauner, slot: int) -> bool:
	return v.blobs[slot] != null and v.blobs[slot].state == 1

func _initialize() -> void:
	# BR-B1: enemy contact box only (hurt box elsewhere)
	var foe := Foe.new()
	foe.contact = Rect2(0, 0, 20, 20)
	root.add_child(foe)
	var v := _painter([foe], [])
	_blob(v, 0, Vector2(10, 10))
	v.step(DT)
	_check("BR-B1 a blob over an enemy contact box pops", _popped(v, 0))
	# shot 0x40000002
	var sh := Shot.new()
	sh.rect = Rect2(0, 0, 20, 20)
	var v2 := _painter([], [sh])
	_blob(v2, 0, Vector2(10, 10))
	v2.step(DT)
	_check("BR-B1 a blob over an enemy shot (0x40000002) pops", _popped(v2, 0))
	_check("BR-B2 the shot got one on_player_hit", sh.hits == 1)
	# gimmick bone 0x30081
	var gim := Shot.new()
	gim.flags = 0x30081
	gim.rect = Rect2(0, 0, 20, 20)
	var v3 := _painter([], [gim])
	_blob(v3, 0, Vector2(10, 10))
	v3.step(DT)
	_check("BR-B1 a neutral gimmick entry (0x30081) does not pop", not _popped(v3, 0) and gim.hits == 0)
	# 0x40000008 only
	var ho := Shot.new()
	ho.flags = 0x40000008
	ho.rect = Rect2(0, 0, 20, 20)
	var v4 := _painter([], [ho])
	_blob(v4, 0, Vector2(10, 10))
	v4.step(DT)
	_check("BR-B1 a hurt-only region (0x40000008) does not pop", not _popped(v4, 0))
	# two blobs: one per frame
	var v5 := _painter([foe], [])
	_blob(v5, 0, Vector2(10, 10))
	_blob(v5, 1, Vector2(12, 12))
	v5.step(DT)
	_check("BR-B1 two touching blobs: only the first slot pops", _popped(v5, 0) and not _popped(v5, 1))
	# BR-B2: shot without the method flies on
	var pl := Plain.new()
	pl.rect = Rect2(0, 0, 20, 20)
	var v6 := _painter([], [pl])
	_blob(v6, 0, Vector2(10, 10))
	v6.step(DT)
	_check("BR-B2 a shot without on_player_hit is untouched, the blob pops", _popped(v6, 0) and not pl.dead)
	# BR-B3: breakable shot struck by the blob
	var bs := Shot.new()
	bs.flags = 0x40000008
	bs.breakable = true
	bs.rect = Rect2(0, 0, 20, 20)
	var v7 := _painter([], [bs])
	_blob(v7, 0, Vector2(10, 10))
	v7.step(DT)
	v7.strike_shots([bs])
	_check("BR-B3 a breakable shot gets one take_player_hit and the blob pops", bs.struck == 1 and _popped(v7, 0), "struck %d" % bs.struck)
	print("FAILS ", fails)
	quit(1 if fails > 0 else 0)
