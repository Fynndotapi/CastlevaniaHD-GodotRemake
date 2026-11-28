# Soma's Ghost guardian soul (RB, soulset 32, local 0x12, class 5; summon variant 5 -> class 0x8257adf8, init 0x8257b0c0, update 0x8257b6e0;
# docs/SOULS.md "Guardian souls (RB)"). Same interface as SomaSoulBat (SomaGuardian drives both).
# CONFIRMED from the code (2026-10-24): count 1 / 2 / 3 for type < 4 / 4..7 / 8 (summon +0x179); sprite data/opd/skill/mg/p_mg13.opd anim 1 (A_BOR1),
# flipped by the horizontal direction (0x8257c460); spawn at the owner centre + (+-30, -70) (0x821f8b50, 0x821f93f0); cruise speed +0x1a4 = 70 + rand(0..70)
# (0x821c4510), the current speed +0x1a0 moves 0.5 per frame toward it (0x82103838); follow step = min(speed, distance to the anchor) (0x8257ad18) + 10 + 0.2 x
# rand(-10, 10) (0x821c123c, 0x82103b00, 0x82103d38); anchor = owner centre + (+-30, -50) + (cos p x 20, sin p x 30) (0x821f8bd0, 0x820f8cdc), p = (pi / n) x 1.7 x (i - 1)
# + t (0x829020a4, 0x821de35c); fade in +400/s (0x821eb7e0), out -600/s (0x821c6d4c) then removed. Attack: when faded in, the attack cooldown +0x1c8 is spent and a
# 1-in-100 roll per frame passes (rand(0..100) + 200 divisible by 200), it looks for an enemy box overlapping its search boxes (0x8257b3f8, mask 0x40000008); with
# one it turns toward it and speeds up +0.5 per frame up to 80 (0x821d8f38, 0x821d64d0) until it is within sqrt(20) px or 3.0 s passed (0x820f8cdc, 0x821be748),
# then brakes x0.95 per frame (0x821ca2b4) down to its cruise speed and follows again; cooldown 3.0 s (0x821be748). Damage = soul damage (0x82533878(0, 0x12, ...)).
# Read 2026-10-31 (player attack checklist): the heading turns by at most 0.03 rad per update (0x8224ee38: step toward the target angle, wrap at +-pi, snap when
# within the step; 0x821beebc, both in follow and in the attack), the angle of a vector is acos(x / len) negated when y < 0 (0x8257c580); the speed +0x1a0 starts
# at 0 (ctor 0x8257adf8; 10 is +0x1d0); the search list is 0x82533fa0 with radius 0xd2 = 210 px (rings of 16 px, nearest first), filtered by 0x8257b3f8.
# Hit box (2026-10-31): the A_BOR1 frame box 14 x 14 at (-6, -8) from the position (OPD frame pivot (24, 22), box getter 0x823d34e0), mirrored when flying
# left; box flags not in the OPD export (attack INFERRED from the power in the init).
class_name SomaSoulGhost extends Node2D
const DIR := "res://assets/fx/skill/mg/mg13"
const ANIM := 1
const OFFSET_SPAWN := Vector2(30.0, -70.0)
const OFFSET_ANCHOR := Vector2(30.0, -50.0)
const ORBIT := Vector2(20.0, 30.0)
const PHASE_K := 1.7
const CRUISE_MIN := 70.0
const CRUISE_RAND := 70.0
const SPEED_STEP := 0.5        # per 60 Hz frame
const JITTER := 10.0
const ATTACK_MAX := 80.0
const ATTACK_NEAR := 20.0      # squared distance
const ATTACK_TIME := 3.0
const BRAKE := 0.95            # per 60 Hz frame
const COOLDOWN := 3.0
const FADE_IN := 400.0
const FADE_OUT := 600.0
const TURN := 0.03             # rad per update (0x821beebc)
const RANGE := 210.0           # 0xd2 (search list of 0x82533fa0 in 0x8257b228)
const BOX := Vector2(14, 14)   # only without the sprite data (tests); the real boxes are the OPD frame boxes (hit_rects)

static func count_for(type: int) -> int:
	return SomaSoulSniper.count_for(type)

var owner_point: Callable = Callable()
var targets: Callable = Callable()
var idx := 1
var n := 1
var s := 1.0
var power := 0.0
var phase := 0.0
var alpha := 0.0
var speed := 0.0                 # +0x1a0 (ctor 0x8257adf8 sets 0)
var cruise := CRUISE_MIN         # +0x1a4
var heading := Vector2.UP
var state := 2                   # 2 follow, 3 attack
var sub := 0
var attack_t := 0.0
var target: Node2D = null
var cooldown := 0.0              # +0x1c8
var leaving := false
var dead := false
var vel := Vector2.ZERO
var rng := RandomNumberGenerator.new()
var spr: AnimatedSprite2D = null
var dtrail: AfterimageTrail = null   # SO-G9c: anim afterimage of part 0 (0.3, 1.0, 0.1), moved every update, restarted when the fade-in reaches 255, stopped at the ending, freed with the familiar
var _trail_started := false
var mirror := false   # drawn flipped by the horizontal direction

func setup_bat(i: int, count: int, facing: int, dmg: float, origin: Vector2) -> void:
	idx = i
	n = count
	s = -1.0 if facing < 0 else 1.0
	power = dmg
	set_meta("hit_flags", 0x80001002)   # SO-P5-5: 0x80000002 | element bit 7 (ghost.md), knock 0
	set_meta("knock_speed", 0.0)
	phase = PI / float(n) * PHASE_K * float(i - 1)
	position = origin + Vector2(OFFSET_SPAWN.x * s, OFFSET_SPAWN.y)
	cruise = CRUISE_MIN + rng.randf_range(0.0, CRUISE_RAND)
	heading = (anchor() - position).normalized() if anchor() != position else Vector2.UP
	z_index = 4

func _ready() -> void:
	if not FileAccess.file_exists(DIR + "/object.json"):
		return
	spr = AnimatedSprite2D.new()
	spr.sprite_frames = OpdLoader.load_object(DIR, true)   # object position = canvas pivot (SPRITES.md "Frame pivot")
	spr.material = OpdLoader.make_material(DIR)
	spr.centered = false
	var nm := "a%03d" % ANIM
	spr.play(nm)
	spr.frame_changed.connect(_place_spr)
	_place_spr()
	add_child(spr)
	dtrail = AfterimageTrail.new()
	dtrail.setup(spr.sprite_frames, ANIM, spr.material)
	dtrail.z_index = -1
	dtrail.free_when_done = true
	dtrail.set_process(false)
	add_child(dtrail)
	dtrail.start(0.3, 1.0, 0.1)

func anchor() -> Vector2:
	var o: Vector2 = owner_point.call() if owner_point.is_valid() else position
	return o + Vector2(OFFSET_ANCHOR.x * s + cos(phase) * ORBIT.x, OFFSET_ANCHOR.y + sin(phase) * ORBIT.y)

func release() -> void:
	leaving = true

func hit_rects() -> Array:
	if dead or alpha < 255.0:
		return []
	if spr == null or spr.sprite_frames == null:
		return [Rect2(position - BOX * 0.5, BOX)]
	var out := []
	for b in HitCheck.frame_boxes(spr.sprite_frames, spr.animation, spr.frame):
		out.append(SpriteFlip.box(b, position, mirror))
	return out

func _place_spr() -> void:
	if spr != null and spr.sprite_frames != null:
		var offs: Dictionary = spr.sprite_frames.get_meta("offsets")
		SpriteFlip.place(spr, offs[spr.animation][spr.frame], mirror)

func pick_target() -> Node2D:
	if not targets.is_valid():
		return null
	var best: Node2D = null
	var bd := RANGE
	for e in targets.call():
		if not is_instance_valid(e) or e.removed or not e.visible or e.hp <= 0.0:
			continue
		var d := position.distance_to(e.position + Vector2(0, -20))
		if d < bd:
			bd = d
			best = e
	return best

func _turn(to: Vector2, f: float) -> void:   # f = frames of this step (1 at 60 Hz); the exe turns once per update
	if to.length_squared() < 0.0001:
		return
	var a := wrapf(to.angle() - heading.angle(), -PI, PI)
	var m := TURN * f
	heading = Vector2.from_angle(to.angle() if absf(a) < m else heading.angle() + signf(a) * m)

func step(dt: float) -> void:
	if dead:
		return
	var f := dt * 60.0
	phase += dt
	if leaving:
		alpha -= FADE_OUT * dt
		if alpha <= 0.0:
			dead = true
			queue_free()
			return
	else:
		alpha = minf(alpha + FADE_IN * dt, 255.0)
	cooldown -= dt
	if state == 2:
		speed = move_toward(speed, cruise, SPEED_STEP * f)
		var to := anchor() - position
		var v := minf(speed, to.length()) + JITTER + 0.2 * rng.randf_range(-10.0, 10.0)
		_turn(to, f)
		vel = heading * v
		if not leaving and alpha >= 255.0 and cooldown <= 0.0 and search_roll():
			target = pick_target()
			if target != null:
				state = 3
				sub = 0
				cooldown = COOLDOWN
	elif state == 3:
		var tp := target.position + Vector2(0, -20) if is_instance_valid(target) else position
		var to := tp - position
		if sub == 0:
			attack_t = 0.0
			sub = 1
		if sub == 1:
			_turn(to, f)
			speed = minf(speed + SPEED_STEP * f, ATTACK_MAX)
			attack_t += dt
			vel = heading * speed
			if to.length_squared() < ATTACK_NEAR or attack_t > ATTACK_TIME or not is_instance_valid(target):
				sub = 2
		elif sub == 2:
			speed *= pow(BRAKE, f)
			vel = heading * speed
			if speed <= cruise:
				state = 2
	position += vel * dt
	if absf(vel.x) > 0.01 and mirror != (vel.x < 0.0):
		mirror = vel.x < 0.0
		_place_spr()
	modulate.a = clampf(alpha / 255.0, 0.0, 1.0)
	_trail_step(dt)

func search_roll() -> bool:   # SO-G3: vt+0x4cc(0, 100) = 0..99, fires when r == 0 (1 in 100 per update)
	return rng.randi() % 100 == 0

func _trail_step(dt: float) -> void:
	if not is_instance_valid(dtrail):
		return
	if leaving:
		if dtrail.shown:
			dtrail.stop()
	elif alpha >= 255.0 and not _trail_started:
		_trail_started = true
		dtrail.start(-1.0, -1.0, -1.0)   # 0x82233d28(-1, -1, -1): clears the samples, recording on
	dtrail.record(global_position, mirror, 0.0)
	dtrail._process(dt)
