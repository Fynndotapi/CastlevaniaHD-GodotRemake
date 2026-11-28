# Soma's two RB-hold soul STATES (SO-B2-6 Final Guard 0x24, SO-B2-7 Medusa Head 0x2f / R. Medusa 0x43; docs/attacks/soul/final-guard.md, medusa-head.md, r-medusa.md).
# They are player states, not guardian objects: SomaGuardian only calls `try_start` each frame; while the state runs this skill is `player.skill` (the swap trick of
# SomaPuppetSwap, the weapon arts skill is put back on exit) and the player's own physics keep running, rooted like the Belmont Guard.
# Guard = DLL state 0x27: on the ground (idle / walk / crouch-free), RB held, MP >= max(20 dt, 1): velocity 0, anim 0xe9 then 0xea looped, MP -= 20 dt per frame;
# every hit without FLAG_PERCENT is blocked (PlayerDamage.take_hit asks `blocks_hits()`: the Impervious Mail path, `blocked` signal, no damage, no invincibility); a hit
# that gets through (percent damage) hurts as usual and leaves the state. SomaSoulFinalGuard (dome + ripple) lives while it runs.
# Hover = DLL state 0x26: in the air, RB held, MP >= max(cost dt, 1): velocity / accel 0, gravity 0, anim 0x22 unless a swing / cast runs (they are allowed and carry on),
# MP -= cost dt per frame; release or no MP -> fall (state 0xf); a hurt ends it. No object.
class_name SomaGuardSkill extends CharacterSkill

const LOCAL_FINAL_GUARD := 0x24
const LOCAL_MEDUSA := 0x2f
const LOCAL_R_MEDUSA := 0x43
const GUARD_COST := 20.0
const ANIM_GUARD_ENTER := 0xe9
const ANIM_GUARD := 0xea
const ANIM_HOVER := 0x22

var mode := 0                     # 0 inactive, 1 guard, 2 hover
var prev: CharacterSkill = null
var cost := 0.0                   # hover MP per second
var guardian: Node = null         # SomaGuardian (souls, RB slot)
var obj: SomaSoulFinalGuard = null
var guard_clock := 0.0
## Tests: RB held (the real input is read when use_script is off).
var script_held := false
var targets := Callable()         # -> enemies the dome's ripple reacts to (the guardian's list)

func setup_state(p: Player, g: Node) -> void:
	player = p
	guardian = g

func busy() -> bool:
	return mode == 1

func rooted() -> bool:
	return mode != 0

func blocks_hits() -> bool:
	return mode == 1

func pose() -> String:
	if mode == 0 or player._swinging():
		return ""
	if mode == 1:
		var id := ANIM_GUARD_ENTER if guard_clock < 0.05 else ANIM_GUARD   # anim 0xe9 is the one-frame enter, then the 0xea loop
		return "a%03d" % maxi(player.def.opd_of(id), 0)
	return "a%03d" % maxi(player.def.opd_of(ANIM_HOVER), 0)

func _held() -> bool:
	if player.use_script:
		return script_held
	return InputMap.has_action("guardian") and GameInput.held("guardian")

func _local() -> int:
	return SomaSouls.local_index(guardian.souls.guardian) if guardian != null else -1

func _skeleton() -> bool:
	return SkeletonForm.is_skeleton(player)

## Called every frame by SomaGuardian while no state runs.
func try_start(dt: float) -> void:
	if mode != 0 or not _held() or player.dead or player.hurt_t > 0.0 or player.knock or player.held_by != null or _skeleton():
		return
	var li := _local()
	if li == LOCAL_FINAL_GUARD:
		if player.on_ground and not player._swinging() and player.slide_t < 0.0 and player.can_stand() and player.mp_available() >= maxf(GUARD_COST * dt, 1.0):
			_enter_guard(dt)
	elif li == LOCAL_MEDUSA or li == LOCAL_R_MEDUSA:
		var c: float = guardian.cost()
		if not player.on_ground and player.air != Player.Air.KICK and player.mp_available() >= maxf(c * dt, 1.0):
			_enter_hover(c)

func _take_over() -> void:
	prev = player.skill
	player.skill = self

func _leave() -> void:
	if obj != null and is_instance_valid(obj):
		obj.finish()
	obj = null
	var was := mode
	mode = 0
	guard_clock = 0.0
	if player.skill == self:
		player.skill = prev
	player.vel = Vector2.ZERO
	if was == 2:   # state 0xf: the plain fall again
		player.gravity = Player.GRAVITY
		player._air(Player.Air.FALL)

func _enter_guard(dt: float) -> void:
	_take_over()
	mode = 1
	guard_clock = 0.0
	player.spend_mp(GUARD_COST * dt)
	player.dash_t = -1.0
	player.crouching = false
	_hold()
	obj = SomaSoulFinalGuard.new()
	obj.body_centre = func() -> Vector2: return player.target_point()
	obj.facing = func() -> int: return player.facing
	obj.targets = targets
	obj.stage = guardian.stage if guardian != null else null
	if player.get_parent() != null:
		player.get_parent().add_child(obj)

func _enter_hover(c: float) -> void:
	_take_over()
	mode = 2
	cost = c
	_hold()

func _hold() -> void:
	player.vel = Vector2.ZERO
	player.air_mvx = 0.0
	player.air_ax = 0.0
	player.land = 0
	player.land_vx = 0.0
	if mode == 2:
		player.gravity = 0.0

func _skill_update(dt: float) -> bool:
	if mode == 0:
		return false
	if player.dead or player.hurt_t > 0.0 or player.knock or player.held_by != null:
		_leave()   # a hit that got through hurts as usual
		return false
	if mode == 1:
		guard_clock += dt
		var c := GUARD_COST * dt
		if not _held() or player.mp_available() < c or not player.on_ground:
			_leave()
			return false
		player.spend_mp(c)
	else:
		var c2 := cost * dt
		if not _held() or player.mp_available() < c2 or player.on_ground:
			_leave()
			return false
		player.spend_mp(c2)
	_hold()
	return false

func _exit_tree() -> void:
	if obj != null and is_instance_valid(obj):
		obj.finish()
