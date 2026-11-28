# Specter lantern glow trail (0x824f5830, 0x60 bytes on the effect heap, vtable 0x821ed36c: update 0x824f5ba8, draw 0x824f5de0, dtor
# 0x824f5928; point add 0x824f59d0). Texture data/gimmick/candle/candle_light.dds (preloaded by the class init 0x824f4338). The lantern
# adds a point every time its 0.02 s timer is exceeded; each point stays where it was added: life 1.0 s (-dt per update), scale 1.0
# growing by frand(0.3, 0.6) per s (0x821c1240 / 0x821c5144); drawn as a quad of half size 16 x scale (0x821cb36c / 0x821bdd38) with the
# vertex colour 0x40350a00 + int(128 x life) = RGBA (64, 53, 10, 128 x life) (0x821dacb4 = -128), layer 5. finish() (+0x41, set by the
# lantern's break / destructor) stops new points; once every point is dead the trail removes itself (state 3).
# INFERRED: additive blending (the packet flags +0x198 |= 4 | 0x1c0 are not decoded; the dim colour only reads as a glow when added).
class_name SpecterGlow extends Node2D

const LIFE := 1.0                         # 0x82102fdc
const RATE_LO := 0.3                      # 0x821c1240
const RATE_HI := 0.6                      # 0x821c5144
const HALF := 16.0                        # 0x821bdd38
const COLOR := Color8(64, 53, 10)         # 0x40350a00
const ALPHA_K := 128.0                    # -0x821dacb4

var points: Array = []                    # [pos, life, scale, rate, dead]
var finished := false                     # +0x41
var tex: Texture2D = null
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.randomize()
	var p := "res://assets/gimmicks/candle/candle_light.png"
	if ResourceLoader.exists(p):
		tex = load(p) as Texture2D
	material = OpdLoader.blend_material(OpdLoader.BLEND_ADD)   # packet +0x198 bit 2, +0x170 = 0x82931b60 (additive, CONFIRMED 2026-11-08)

func add_point(p: Vector2) -> bool:   # 0x824f59d0: reuse a dead slot, else append
	if finished:
		return false
	var r := rng.randf_range(RATE_LO, RATE_HI)
	for q in points:
		if q[4]:
			q[0] = p; q[1] = LIFE; q[2] = 1.0; q[3] = r; q[4] = false
			return true
	points.append([p, LIFE, 1.0, r, false])
	return true

func finish() -> void:
	finished = true

func alive() -> int:
	var n := 0
	for q in points:
		if not q[4]: n += 1
	return n

func _physics_process(dt: float) -> void:
	dt = minf(dt, Player.DT_MAX)
	for q in points:   # 0x824f5ba8
		if not q[4]:
			q[2] += q[3] * dt
			q[1] -= dt
			if q[1] <= 0.0:
				q[4] = true
	if finished and alive() == 0:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:   # 0x824f5de0
	if tex == null:
		return
	for q in points:
		if q[4]:
			continue
		var h: float = HALF * q[2]
		var a := float(int(q[1] * ALPHA_K)) / 255.0
		draw_texture_rect(tex, Rect2(q[0] - Vector2(h, h), Vector2(h, h) * 2.0), false, Color(COLOR, a))
