# Base enemy piece emitter (fields +0xf3a4..+0xf3d4 of the enemy, read 2026-10-31 from Persephone's copy: update 0x82346980, draw
# 0x82346c20, spawn 0x82346d28; CONFIRMED). While active it counts a clock and a spawn timer by dt; while clock < `duration` and
# the spawn timer >= `interval` it spawns `count` pieces (rand(1, count + 1) = 1..count when `rand_count`) and resets the timer. A piece:
# kind = rand(0, 4) (one of the class's part sprites +0xf8[0..3]), position = body part 0 + (rand(x0, x1 + 1), rand(y0, y1 + 1)),
# direction (0, -1), speed 0 with acceleration 100 px/s^2 (speed += a dt, pos += dir speed dt), angle 0 with a spin of
# rand(-180, 181) deg/s when `rand_spin` (wrapped to 2 pi), alpha 255 until its age reaches `fade_from`, then 255 (fade_to - age) /
# (fade_to - fade_from), gone at `fade_to`. The emitter switches itself off when every piece is gone.
# Godot: a self-running node in the stage (so the pieces finish and free themselves even when the enemy is removed: the Cave Troll
# puffs froze when the enemy drove them).
class_name FxPieces extends Node2D

const ACCEL := 100.0            # 0x821c4464
const DIR := Vector2(0, -1)     # 0x821f8ad0 (x 0) / 0x821f8a50 (y -1)

var duration := 2.5             # +0xf3a8
var interval := 0.2             # +0xf3b0
var count := 3                  # +0xf3b4
var rand_count := true          # +0xf3b8
var rand_spin := true           # +0xf3b9
var x_range := Vector2i(-12, 12)   # +0xf3c0 / +0xf3c8
var y_range := Vector2i(-5, 0)     # +0xf3c4 / +0xf3cc
var fade_from := 0.5            # +0xf3d0
var fade_to := 1.0              # +0xf3d4
var textures: Array = []        # the class's piece sprites (+0xf8[kind]), each {tex, offset}
var origin := Vector2.ZERO      # body part 0 at the start (0x822400e0)
var clock := 0.0                # +0xf3ac
var spawn_t := 0.0              # +0x127d8 (Persephone starts it at 0.21: the first spawn is at once)
var pieces: Array = []          # {s: Sprite2D, v, a, spin, age}
var rng := RandomNumberGenerator.new()

static func rand_ab(r: RandomNumberGenerator, a: int, b: int) -> int:   # 0x825c08c8: a + r % (b - a), b excluded
	return a if b <= a else a + r.randi() % (b - a)

func _ready() -> void:
	rng.randomize()

func _process(dt: float) -> void:
	clock += dt
	spawn_t += dt
	var dead := 0
	for p in pieces:
		if not p.alive:
			dead += 1
			continue
		p.v += ACCEL * dt
		p.age += dt
		p.s.position += DIR * p.v * dt
		p.s.rotation = wrapf(p.s.rotation + p.spin * dt, 0.0, TAU)
		if p.age >= fade_from:
			if fade_to - p.age > 0.0:
				p.s.modulate.a = (fade_to - p.age) / (fade_to - fade_from)
			else:
				p.alive = false
				p.s.visible = false
	if clock < duration and spawn_t >= interval:
		_spawn()
		spawn_t = 0.0
	elif not pieces.is_empty() and dead >= pieces.size():
		queue_free()   # +0xf3a4 cleared: every piece is gone
	elif pieces.is_empty() and clock >= duration:
		queue_free()

func _spawn() -> void:
	if textures.is_empty():
		return
	var n := rand_ab(rng, 1, count + 1) if rand_count else count
	for i in n:
		var k := rand_ab(rng, 0, 4) % textures.size()
		var s := Sprite2D.new()
		s.texture = textures[k].tex
		s.centered = false
		s.offset = textures[k].offset
		s.material = material
		s.position = origin + Vector2(rand_ab(rng, x_range.x, x_range.y + 1), rand_ab(rng, y_range.x, y_range.y + 1))
		add_child(s)
		var spin := 0.0
		if rand_spin:
			spin = float(rand_ab(rng, -180, 181)) * 0.017453292   # 0x821df6a4 deg -> rad
		pieces.append({"s": s, "v": 0.0, "spin": spin, "age": 0.0, "alive": true})
