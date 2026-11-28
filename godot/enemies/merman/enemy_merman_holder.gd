# The spit holder's look (holder draw vt+0x24 0x824f6bb0, docs/enemies/fm68.md "Shot (spit)"): no sprite (texture dchd_notex), two fans of 17 vertices
# (16 segments): outer y = -(6 x s x sin a), inner y = -(4 x s x pulse x sin a), rim colour 0x4080ff00 (alpha 0), centre white with alpha +0x180.
# Listing 2026-11-07 (CONFIRMED): x = 6 s cos(a) (inner 4 s pulse cos(a)), y = -(6 s sin a): a round glow; colour words RGBA: centre (255, 255, 255,
# 255 x +0x180), rim 0x4080ff00; blend state 0x82931b4c = the plain sprite default (was additive here). Held: s = +0x17c = 1, alpha = +0x180 = 1, pulse 1.
# After the release (vt+0x5c, update 0x824f6ad8): s += 1.5 dt, alpha -= 3 dt, pulse rand(0.8, 1.2); gone when alpha < 0. The spawning is the owner's.
class_name EnemyMermanHolder extends Node2D
const GROW := 1.5
const FADE := 3.0
var s := 1.0
var alpha := 1.0
var pulse := 1.0
var released := false

func _ready() -> void:
	z_index = 5

func release() -> void:
	released = true

func _fan(r: float) -> void:
	var pts := PackedVector2Array([Vector2.ZERO])
	var cols := PackedColorArray([Color(1, 1, 1, alpha)])
	for i in 17:
		var a := TAU * i / 16.0
		pts.append(Vector2(cos(a), sin(a)) * r)
		cols.append(Color(64.0 / 255.0, 128.0 / 255.0, 1.0, 0.0))
	for i in 16:
		draw_polygon(PackedVector2Array([pts[0], pts[i + 1], pts[i + 2]]), PackedColorArray([cols[0], cols[i + 1], cols[i + 2]]))

func _draw() -> void:
	_fan(6.0 * s)
	_fan(4.0 * s * pulse)

func _physics_process(dt: float) -> void:
	dt = minf(dt, Player.DT_MAX)
	if released:
		s += GROW * dt
		alpha -= FADE * dt
		pulse = randf_range(0.8, 1.2)
		if alpha < 0.0:
			queue_free()
			return
	queue_redraw()
