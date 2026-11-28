# Headless: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/characters/friendly_overlap_test.gd
# M2/22 (b)10, PD-F1: another player's attack region (a Brauner blob, a swing, a shot) that the body query meets first ends the search: no damage that frame.
extends SceneTree
const FLOOR := 480
const DT := 1.0 / 60.0
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

class Foe extends EnemyBase:
	var bs: Array = []
	func boxes() -> Array:
		return bs

class BlobHolder extends Node:
	var bats: Array = []

class Blob extends Node2D:
	var rs: Array = []
	func hit_rects() -> Array:
		return rs

func _player(h: StageHit, x: float) -> Player:
	var p := Player.new()
	p.hit = h
	p.use_script = true
	p.fx = x
	p.fy = FLOOR
	p.position = Vector2(x, FLOOR)
	p.on_ground = true
	root.add_child(p)
	return p

func _initialize() -> void:
	_go()

func _go() -> void:
	SePlayer.enabled = false
	var h := StageHit.new()
	h.w = 60
	h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	var a := _player(h, 400.0)
	var b := _player(h, 700.0)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(h, "00_00", [a, b])
	so.session = StageSession.new()
	so.session.players = [a, b]
	var dmg := PlayerDamage.new()
	dmg.setup(a, so)
	a.damage = dmg
	root.add_child(dmg)
	await physics_frame
	var body := a.body_rect()
	var foe := Foe.new()
	foe.atk = 20.0
	foe.hp = 100.0
	foe.max_hp = 100.0
	foe.visible = true
	foe.position = a.position
	foe.bs = [body]
	so.static_enemies.append(foe)
	var holder := BlobHolder.new()
	b.add_child(holder)
	var blob := Blob.new()
	blob.rs = [body]
	holder.bats.append(blob)
	var hp0 := a.hp
	dmg._physics_process(DT)
	_check("PD-F1 inside player B's blob and an enemy contact box: no damage", a.hp == hp0, "hp %s -> %s" % [hp0, a.hp])
	blob.rs = []
	dmg._physics_process(DT)
	_check("PD-F1 with the blob gone the enemy hits", a.hp < hp0, "hp %s" % a.hp)
	print("FAILS ", fails)
	quit(1 if fails > 0 else 0)
