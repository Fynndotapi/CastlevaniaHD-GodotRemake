# Debug render (not headless): godot --path godot --script res://tests/tools/charlotte_spells_render.gd -- <out prefix> [spell ids...]
# Every Charlotte spell object (CharlotteShot.make) cast at a floor, both facings, level 5, from the cast to 5 s after; snapshots at 0.1 / 0.3 / 0.6 / 1 / 1.5 / 2 / 3 s and a leftover-node
# count at the end (every effect must have freed itself). Default list = all 26 ids 1861..1886 (Charlotte's 23 spells + the 3 DLC ones).
extends SceneTree

class Dummy extends Node2D:
	var hp := 100.0
	var removed := false
	func target_point() -> Vector2:
		return position

const FLOOR_Y := 232
const CAST := Vector2(300.0, 200.0)

var pre := "user://charlotte_spells"
var ids: Array = range(1861, 1887)
var queue: Array = []      # [id, facing]
var cur: Array = []
var stage := Node2D.new()
var hit := StageHit.new()
var dummy := Dummy.new()
var f := 0
var made: Array = []
var held: Array = []
var base_children := 0

func _init() -> void:
	SePlayer.enabled = false
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		pre = a[0]
	if a.size() > 1:
		ids = []
		for i in range(1, a.size()):
			ids.append(int(a[i]))
	hit.w = 60
	hit.h = 20
	hit.data.resize(60 * 20 * 2)
	for y in 20:
		for x in 60:
			hit.data[(y * 60 + x) * 2] = 1
	for x in 60:
		hit.set_type(x, FLOOR_Y >> 4, 3)
	var bg := ColorRect.new()
	bg.color = Color(0.25, 0.3, 0.38)
	bg.size = Vector2(4000, 4000)
	bg.position = Vector2(-2000, -2000)
	bg.z_index = -4000
	root.add_child(bg)
	stage.scale = Vector2(1.6, 1.6)
	root.add_child(stage)
	var floor_line := ColorRect.new()
	floor_line.color = Color(0.5, 0.4, 0.3)
	floor_line.position = Vector2(0, FLOOR_Y)
	floor_line.size = Vector2(960, 40)
	stage.add_child(floor_line)
	dummy.position = Vector2(480.0, 190.0)
	stage.add_child(dummy)
	for id in ids:
		queue.append([id, 1])
		queue.append([id, -1])
	base_children = stage.get_child_count()

func _start(id: int, facing: int) -> void:
	var cast := CAST if facing > 0 else Vector2(660.0, 200.0)
	dummy.position = Vector2(480.0, 190.0)
	var follow := func() -> Vector2: return cast
	var on_shot := func(s: Node2D) -> void:
		_register(s)
	held = []
	made = CharlotteShot.make(id, facing, 20.0, cast, 5, follow, on_shot, held, Callable(), func() -> Array: return [dummy])
	for s in made:
		_register(s)
	f = 0

func _register(s: Node2D) -> void:
	if cur.is_empty():
		s.queue_free()   # a holder's late shot after the run ended
		return
	CharlotteShot.tag(s, int(cur[0]))
	if "is_solid" in s:
		s.is_solid = hit.point
	if "tile_type" in s:
		s.tile_type = func(p: Vector2) -> int: return BelmontShot.contact_type(hit, p)
	if "stage_hit" in s:
		s.stage_hit = hit
	stage.add_child(s)

func _snap(tag: String) -> void:
	root.get_texture().get_image().save_png("%s_%d_%s_%s.png" % [pre, cur[0], "r" if cur[1] > 0 else "l", tag])

func _physics_process(_d: float) -> bool:
	if cur.is_empty():
		if queue.is_empty():
			return true
		cur = queue.pop_front()
		_start(int(cur[0]), int(cur[1]))
		return false
	f += 1
	match f:
		30:   # the cast state ends (~0.5 s): a holder (Splash Needle) is released
			for h in held:
				if is_instance_valid(h) and h.has_method("release"):
					h.release()
		6: _snap("0.1s")
		18: _snap("0.3s")
		36: _snap("0.6s")
		60: _snap("1s")
		90: _snap("1.5s")
		120: _snap("2s")
		180: _snap("3s")
		480:   # 5 s after the first 3 s: everything must be gone
			var left := stage.get_child_count() - base_children
			print("spell ", cur[0], " facing ", cur[1], " leftover nodes after 8 s: ", left)
			for c in stage.get_children():
				if c != dummy and c.get_index() >= base_children:
					c.queue_free()
			cur = []
	return false
