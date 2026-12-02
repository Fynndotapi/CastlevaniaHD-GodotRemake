# Soma's Bat guardian soul (RB, soulset 48, summon variant 4 -> class 0x82579600, update 0x82579c00; docs/SOULS.md "Guardian souls (RB)").
# CONFIRMED from the code (2026-10-23): count = 1 / 2 / 3 for type (level - 1) < 4 / 4..7 / 8 (0x82577520, +0x179; the RB driver passes type = level - 1);
# Bat i of n: orbit phase = PI/n*(i-1) (+0x1a8), orbit angle = phase*2.5 (0x821d4ac4), phase += dt; spawn offset from the owner centre (+-30, -70)
# (0x821f8b50, 0x821f93f0; sign flips with the facing flag), follow anchor (+-30, -50) plus an ellipse (20, 30) (0x821bfa84 = 30, 0x820f8cdc = 20);
# fade-in alpha +400/s (0x821eb7e0), fade-out -600/s (0x821c6d4c) then removed; the attack dash accelerates +40 per frame (0x821d8f34) up to 400 (0x821eb7e0),
# vel = dir * speed, ends after 1.0 s (0x82102fdc); a cooldown of 3.0 s (0x821be748) follows.
# Follow + attack read from update 0x82579c00 (2026-10-31, player attack checklist): state 2 follow: speed +0x1a0 (starts 0) moves +-1 per frame toward the cruise
# speed +0x1a4 = 100 + rand(0..100) (0x821c4464); step = min(speed, distance to the anchor) (0x8257ad18) + 0.2 rand(-30, 30) + 30; the heading +0x1c4 turns at most
# 0.05 rad per update (0x8224ee38 with 0x821bfa40) toward the direction of the anchor (angle = acos(x), negated when y < 0: 0x8257c580), vel = (cos, sin) x step.
# Attack roll as the Ghost's: faded in, cooldown spent, 1 in 101 per frame -> search 0x8257b3f8 over the list 0x82533fa0 builds (nearest first, rings of 16 px up to
# 300 px = 0x12c); found -> cooldown 3.0 s, state 3: sub 0 recoil vel -= dir x 100; sub 1 vel x 0.95 per frame for 0.5 s (0x82103838), then re-aim at the target
# position, speed = 0; sub 2 speed +40 per frame up to 400, vel = dir x speed, until the target is within sqrt(30) px or 1.0 s; sub 3 speed and vel x 0.85 per
# frame until speed < cruise, then follow again. Sounds: SE 0x9e (follow) / 0x9f (attack) once per anim loop (INFERRED trigger). Hit boxes (2026-10-31): the OPD frame boxes of anim 2 (13 px wide, 12..29 high), placed with the frame pivot (75, 58) like every OPD part (box getter 0x823d34e0), mirrored about the position when flying left; box flags not in the OPD export (attack INFERRED from the power set in the init). Sprite (2026-10-24): init 0x825798c8 loads data/opd/skill/gs/p_gs16.opd anim 2 (A_YABA_2).
class_name SomaSoulBat extends Node2D
const OFFSET_SPAWN := Vector2(30.0, -70.0)
const OFFSET_ANCHOR := Vector2(30.0, -50.0)
const ORBIT := Vector2(20.0, 30.0)
const ORBIT_K := 2.5
const FADE_IN := 400.0
const FADE_OUT := 600.0
const DASH_ACC := 40.0        # per 60 Hz frame (0x821d8f34)
const DASH_MAX := 400.0       # 0x821eb7e0
const DASH_TIME := 1.0        # 0x82102fdc
const COOLDOWN := 3.0
const RANGE := 300.0          # search list radius 0x12c (0x82533fa0 call in 0x82579a30); nearest-first, ring granularity 16 px INFERRED as plain nearest
const BOX := Vector2(13, 13)  # only without the sprite data (tests); the real boxes are the OPD frame boxes (hit_rects)
const CRUISE_MIN := 100.0     # 0x821c4464; cruise = 100 + rand(0..100)
const SPEED_RAMP := 1.0       # per 60 Hz frame (0x82102fdc)
const JITTER := 30.0          # step += 0.2 rand(-30, 30) + 30 (0x821d49a4, 0x821bfa84, 0x82103d38)
const TURN := 0.05            # rad per update (0x821bfa40)
const RECOIL := 100.0         # 0x821f8f10
const WIND := 0.5             # 0x82103838
const WIND_DAMP := 0.95       # per frame (0x821f8ac0)
const BRAKE := 0.85           # per frame (0x821d8eb0, 0x821f8c00)
const NEAR_SQ := 30.0         # 0x821bfa84
const SE_FLAP := 0x9e         # follow (end of 0x82579c00)
const SE_ATTACK := 0x9f       # attack states (0x82579c00 state 3)
const DIR := "res://assets/fx/skill/gs/gs16"
const ANIM := 2
var spr: AnimatedSprite2D = null
var dtrail: AfterimageTrail = null   # SO-G9c: anim afterimage of part 0 (0.3, 1.0, 0.1), moved every update, restarted when the fade-in reaches 255, stopped at the ending, freed with the familiar
var _trail_started := false
var mirror := false   # drawn flipped by the horizontal direction

static func count_for(type: int) -> int:
	return SomaSoulSniper.count_for(type)

var owner_point: Callable = Callable()   # owner centre (0x82448730)
var targets: Callable = Callable()       # -> Array of enemies
var idx := 1
var n := 1
var s := 1.0
var power := 0.0
var phase := 0.0
var alpha := 0.0
var state := 2                   # 2 follow, 3 attack (+0x170)
var sub := 0                     # +0x174
var speed := 0.0                 # +0x1a0
var cruise := CRUISE_MIN         # +0x1a4
var heading := 0.0               # +0x1c4, radians
var att_t := 0.0                 # +0x1ac
var target: Node2D = null
var target_pos := Vector2.ZERO   # +0x188
var dash_dir := Vector2.ZERO     # +0x190
var rng := RandomNumberGenerator.new()
var cooldown := 0.0
var leaving := false
var dead := false
var vel := Vector2.ZERO

func setup_bat(i: int, count: int, facing: int, dmg: float, origin: Vector2) -> void:
	idx = i
	n = count
	s = -1.0 if facing < 0 else 1.0
	power = dmg
	set_meta("hit_flags", 0x80000022)   # SO-P5-5: box flags (bat.md), knock 100
	set_meta("knock_speed", 100.0)
	phase = PI / float(n) * float(i - 1)
	position = origin + Vector2(OFFSET_SPAWN.x * s, OFFSET_SPAWN.y)
	cruise = CRUISE_MIN + rng.randf_range(0.0, 100.0)
	heading = (goal() - position).angle()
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
	spr.animation_looped.connect(func(): Player.attack_se(self, SE_ATTACK if state == 3 else SE_FLAP, position))   # 0x82250ad8(0x9e / 0x9f), trigger = the anim object's +0x4a flag (loop end: INFERRED as the enemy bat's flap, FACTS)
	add_child(spr)
	dtrail = AfterimageTrail.new()
	dtrail.setup(spr.sprite_frames, ANIM, spr.material)
	dtrail.z_index = -1
	dtrail.free_when_done = true
	dtrail.set_process(false)
	add_child(dtrail)
	dtrail.start(0.3, 1.0, 0.1)

func goal() -> Vector2:
	var o: Vector2 = owner_point.call() if owner_point.is_valid() else position
	var a := phase * ORBIT_K
	return o + Vector2(OFFSET_ANCHOR.x * s + cos(a) * ORBIT.x, OFFSET_ANCHOR.y + sin(a) * ORBIT.y)

func release() -> void:
	leaving = true

func hit_rects() -> Array:
	if dead or alpha < 255.0:
		return []   # harmless while fading in / out (INFERRED)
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

func _turn(to: float) -> void:
	var d := wrapf(to - heading, -PI, PI)
	heading = to if absf(d) < TURN else heading + signf(d) * TURN   # 0x8224ee38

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
		speed = move_toward(speed, cruise, SPEED_RAMP * f)
		var to := goal() - position
		var v := minf(speed, to.length()) + 0.2 * rng.randf_range(-JITTER, JITTER) + JITTER
		if to.length_squared() > 0.0001:
			_turn(to.angle())
		vel = Vector2.from_angle(heading) * v
		if not leaving and alpha >= 255.0 and cooldown <= 0.0 and search_roll():
			target = pick_target()
			if target != null:
				target_pos = target.position + Vector2(0, -20)
				cooldown = COOLDOWN
				state = 3
				sub = 0
	else:
		if is_instance_valid(target):
			target_pos = target.position + Vector2(0, -20)
		var to := target_pos - position
		match sub:
			0:
				dash_dir = to.normalized() if to.length_squared() > 0.0001 else Vector2.RIGHT
				vel -= dash_dir * RECOIL
				att_t = 0.0
				sub = 1
			1:
				vel *= pow(WIND_DAMP, f)
				att_t += dt
				if att_t > WIND:
					dash_dir = to.normalized() if to.length_squared() > 0.0001 else dash_dir
					att_t = 0.0
					speed = 0.0
					sub = 2
			2:
				speed = minf(speed + DASH_ACC * f, DASH_MAX)
				vel = dash_dir * speed
				att_t += dt
				if to.length_squared() < NEAR_SQ or att_t > DASH_TIME:
					sub = 3
			3:
				speed *= pow(BRAKE, f)
				vel *= pow(BRAKE, f)
				if speed < cruise:
					state = 2
					sub = 0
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
