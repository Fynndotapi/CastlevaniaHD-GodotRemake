## The Belmont Guard on RB (states ground / air guard): while RB is held the character stands still in the guard pose, takes half damage and does not
## flinch. Free, no MP drain. It does not own the frame (the player's own physics keep the air fall); it roots the input and picks the pose.
## Shared by Jonathan and the later Belmonts; the anim ids are fields. Facts and addresses: JONATHAN.md 6, CHARACTERS.md "Belmont guard".
class_name BelmontGuard extends CharacterSkill

## Damage taken is multiplied by (1 - this).
const FACTOR := 0.5
## Hit types that still throw the guarding character (the hurt state): the others leave him guarding.
const HURT_TYPES := [0xb, 0xc]
## Guarded knock-back hits (Update 0x831325f8 / 0x83132848 -> helper 0x8313c0e8): types 5 / 6 push (128, -128), 9 / 10 push (96, -64); 5 / 9 away from
## the facing, 6 / 10 toward it; 1..4, 7, 8 push nothing. The ground guard brakes at 480 px/s^2 (0x83122234), the air guard keeps the hop.
const PUSH := {5: [128.0, -128.0, -1], 6: [128.0, -128.0, 1], 9: [96.0, -64.0, -1], 10: [96.0, -64.0, 1]}
const BRAKE := 480.0
## Art voice 0x25 = VX_JON_WAZA18, 30 % roll on the host random (0x8313cfe8).
const VOICE := 0x25
const VOICE_PERCENT := 30

## Guard anims (DLL ids): on the ground, in the air.
var ground_anim := 0xea
var air_anim := 0xeb
## MP to start a guard (obj+0x2fc; 0 for Jonathan).
var cost := 0.0
## True while the guard state runs.
var guarding := false
## The guard is the air variant (the character is off the floor).
var in_air := false
## Horizontal push speed of the guard (px/s), moved here because the player's own physics is rooted.
var push_vx := 0.0
## Tests: the voice roll (0..99) instead of the random one, -1 = random.
var force_roll := -1
## Tests: RB pressed this frame / held.
var script_press := false
var script_held := false

func setup(p: Player, d: CharacterDef) -> void:
	player = p
	cost = d.personal_skill_cost
	p.skill = self

func busy() -> bool:
	return guarding

func rooted() -> bool:
	return guarding

func pose() -> String:
	if not guarding:
		return ""
	return "a%03d" % player.def.opd_of(air_anim if in_air else ground_anim)

func damage_factor() -> float:
	return FACTOR if guarding else 0.0

func flinches(hit_type: int) -> bool:
	return hit_type in HURT_TYPES

## A guarded hit (PlayerDamage): the knock-back types push him (ground: always, vy 0; air: only while vx is 0, with the hop).
func on_guarded_hit(hit_type: int) -> void:
	if not guarding or not PUSH.has(hit_type):
		return
	var e: Array = PUSH[hit_type]
	if player.on_ground:
		push_vx = float(e[0]) * float(e[2]) * float(player.facing)
		player.vel = Vector2.ZERO
	elif push_vx == 0.0:
		push_vx = float(e[0]) * float(e[2]) * float(player.facing)
		player.vel.y = float(e[1])
		player.gravity = Player.GRAVITY

func _voice() -> void:
	var r := force_roll if force_roll >= 0 else randi() % 100
	if r < VOICE_PERCENT:
		SePlayer.voice(VOICE, player.position, player)

func _pressed() -> bool:
	if player.use_script:
		var p := script_press
		script_press = false
		return p
	return InputMap.has_action("guardian") and GameInput.just("guardian")

func _held() -> bool:
	if player.use_script:
		return script_held
	return InputMap.has_action("guardian") and GameInput.held("guardian")

## The guard can start from idle, walk, turn, crouch, back-dash, landings and the air states (not a swing, a slide, a hurt state or the dive kick).
func can_start() -> bool:
	var p := player
	if p.dead or p.hurt_t > 0.0 or p.knock or p._swinging() or p.slide_t >= 0.0 or p.air == Player.Air.KICK:
		return false
	if not p.can_stand():
		return false
	return p.mp_available() >= cost

func _skill_update(dt: float) -> bool:
	var pressed := _pressed()
	if not guarding:
		if pressed and can_start():
			_enter()
		return false
	if not _held() or player.dead or player.hurt_t > 0.0 or player.knock:
		guarding = false   # release -> idle on the floor, fall in the air (the player's air state is already the fall)
		push_vx = 0.0
		return false
	if player.on_ground:
		if in_air:
			in_air = false   # air guard touch-down -> ground guard, the velocity kept (the push slides on)
			SePlayer.play(player.art_landing_se(), player.position)
	elif not in_air:
		in_air = true   # floor lost -> air guard (Enter 0x83132748: voice roll again)
		_stop_air()
		_voice()
	_stop()
	_push(dt)
	return false

func _enter() -> void:
	player.spend_mp(cost)
	guarding = true
	push_vx = 0.0
	in_air = not player.on_ground
	_voice()   # ground Enter (not from the air guard) and every air Enter
	player.dash_t = -1.0
	player.slide_t = -1.0
	player.crouching = false
	if in_air:
		_stop_air()
	_stop()

# Air guard Enter: the rise ends (vy kept only when it is >= 0) and the air state is the plain fall.
func _stop_air() -> void:
	player.vel.y = maxf(player.vel.y, 0.0)
	player.gravity = Player.GRAVITY
	player._air(Player.Air.FALL)

# Every frame of the guard: no horizontal motion, no landing lock.
func _stop() -> void:
	player.air_mvx = 0.0
	player.air_ax = 0.0
	player.land = 0
	player.land_vx = 0.0
	if player.on_ground and push_vx == 0.0:
		player.vel = Vector2.ZERO

# The pushed guard moves itself (the player's own physics is rooted): 1 px steps, slopes up to 2 px; ground: brake toward 0 at 480, vy 0.
func _push(dt: float) -> void:
	if push_vx == 0.0:
		return
	var p := player
	if p.on_ground:
		p.vel.y = 0.0
		push_vx = move_toward(push_vx, 0.0, BRAKE * dt)
	var x := int(floor(p.fx))
	var y := int(floor(p.fy))
	var target := p.fx + push_vx * dt
	while int(floor(target)) != x:
		var nx := x + (1 if target > x else -1)
		if not p._blocked(nx, y):
			x = nx
		elif p.on_ground and not p._blocked(nx, y - 1):
			x = nx; y -= 1
		elif p.on_ground and not p._blocked(nx, y - 2):
			x = nx; y -= 2
		else:
			target = x
			push_vx = 0.0
			break
	p.fx = target
	if p.on_ground:
		p.fy = float(y)
	p.position = Vector2(x, p.position.y if not p.on_ground else y)
