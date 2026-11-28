# Headless test: godot --headless --path godot --script res://tests/characters/subweapon_normal_test.gd
# Shared fix 5 (docs/attacks/shared/subweapon-shot.md 7): BelmontShot.contact_normal() (exe 0x82483d08), y up.
extends SceneTree
const FLOOR := 480
var fails := 0

func _init() -> void:
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	for ty in range(20, 30):   # a wall column at x = 640..655
		h.data[(ty * h.w + 40) * 2 + 1] = 3
	var s := BelmontShot.new()
	s.stage_hit = h
	s.position = Vector2(100, FLOOR + 2)
	s.vel = Vector2(80, 50)
	_eq("falling onto the floor: normal (0, +1)", s.contact_normal(), Vector2(0, 1))
	s.position = Vector2(100, 200)
	s.vel = Vector2(0, -50)
	_eq("rising into a ceiling-free spot: (1, 0) (wall flag starts on)", s.contact_normal(), Vector2(1, 0))
	s.position = Vector2(100, FLOOR + 2)
	s.vel = Vector2(0, 50)
	_eq("straight down onto the floor: (1, 0)", s.contact_normal(), Vector2(1, 0))
	s.position = Vector2(642, 400)   # a purely horizontal velocity probes no floor (dy 0): the exe returns the ceiling normal, so a tiny vy
	s.vel = Vector2(80, 1)
	_eq("moving right into a wall: (-1, 0)", s.contact_normal(), Vector2(-1, 0))
	s.position = Vector2(653, 400)
	s.vel = Vector2(-80, 1)
	_eq("moving left into a wall: (+1, 0)", s.contact_normal(), Vector2(1, 0))
	# KU-S1: the Knife / Kunai spawn test is the ceiling / wall probe: a solid cell removes it, a one-way ledge does not
	h.data[(10 * h.w + 5) * 2 + 1] = 3
	h.data[(10 * h.w + 7) * 2 + 1] = 1
	for c in [[Vector2(88, 168), true], [Vector2(120, 168), false]]:
		var k := BelmontKnife.new()
		k.stage_hit = h
		k.setup_knife(1, 1.0, c[0], 1)
		root.add_child(k)
		await physics_frame
		_eq("KU-S1 spawn at %s removed = %s" % [c[0], c[1]], k.dead, c[1])
	# A-S1: the axe bounce ends with the vertical push-out (floor probe moving down, |depth| < 16)
	var ax := EnemyAxe.new()
	ax.stage_hit = h
	ax.type_at = func(p: Vector2) -> int: return h.type_at(int(floor(p.x)) >> 4, int(floor(p.y)) >> 4)
	ax.flag191 = true
	ax.room0 = 1   # the solid cells are room-0 "outside" cells: the +0x15e pre-check lets the contact count
	ax.position = Vector2(100, FLOOR + 5)
	ax.vel = Vector2(0, 200)
	ax._contact(Vector2(100, FLOOR - 2))
	_eq("A-S1 axe set back onto the floor after its bounce", ax.position.y <= FLOOR, true)
	print("subweapon_normal_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
