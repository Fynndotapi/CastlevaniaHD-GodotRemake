# The skeleton's bone throw (docs/COOP.md "Bone throw" + "Bone damage", M5/02 CONFIRMED 2026-11-15, roadmap M5/09).
# Request 0x830abf50: skeleton (vt+0xa8) and the pressed word input[1] & 0x60 (the two weapon-hand buttons X / Y, not B) -> state 0x35 (Enter 0x830aa5b0:
# anim 0x49 -> skl_pl `throw`, played once, ground: velocity zeroed, air: the fall goes on). Update 0x830aa690: hurt check, then once at state time
# >= 0.1 s (0x83092230) the host queue entry 0x830ab720(0x17, type 3, ...); anim end 0x830aa818 -> idle (ground) or fall (air).
# The host skips the level lookup for a skeleton and uses level 1, so the bone is exactly Soma's level-1 Skeleton soul bone (SomaSoulShot, tier 0, frame 0x11,
# cast point = body centre 0x82448730, vx +-60, vy -179.6): damage = 6 + (6/64 + 0.25) x INT (SomaSouls.soul_damage at level 1) with the skeleton's INT (base
# only, equipment cleared by 0x8244ece0); re-hit 0.417 s (soulset o2e). Not breakable in co-op (target bit 8 only in Survival, rule 9). No MP cost.
# B, the state-6 request, look-up and dive kick do nothing for a skeleton (refused in the DLL): this host only reacts to X / Y.
# Built on the shared cast host (CharacterSpells -> SomaSoulAttack) so the shot walk, re-hit list and candle / breakable-shot hits are the soul code's own.
class_name SkeletonThrow extends SomaSoulAttack

const THROW_ANIM := 5          # skl_pl anim index `throw` (frames 8/9/10/11/3 for 5/5/5/31/4 ticks = 50 t)
const THROW_TICKS := 50.0
const PUSH_AT := 0.1           # 0x83092230
const SOUL_INDEX := 0x17

var _xy := false               # the request comes from X / Y (never from B)
var soul_id := 0

func _init() -> void:
	var t := SomaSouls.table()
	soul_id = int(t[SOUL_INDEX].id) if t.size() > SOUL_INDEX else 0
	souls.absorbed[soul_id] = 1   # level 1 (type 0): the skeleton form never reads the character's soul level

func _base_int() -> float:   # the skeleton's INT: base only (equipment bonuses cleared)
	if player != null and player.get("def") != null and player.def != null:
		return float(player.def.int_stat)
	return INT_BASE

func soul_slots() -> SomaSouls:   # the skeleton absorbs nothing
	return null

func reveals_walls() -> bool:
	return false

func _request(_dir: int) -> bool:
	if not _xy:
		return false   # B: refused
	_resolve_anim(THROW_ANIM)
	_start_cast()
	cast_pending = {"id": soul_id, "slot": 0}
	cast_opd = THROW_ANIM
	cast_ticks = THROW_TICKS
	_measure_cast()
	return true

func _resolve_anim(_aid: int) -> void:
	cast_opd = THROW_ANIM
	cast_ticks = THROW_TICKS

func _physics_process(dt: float) -> void:
	_xy = false
	var pressed: bool = InputMap.has_action("attack") and (GameInput.just("attack") or (InputMap.has_action("attack2") and GameInput.just("attack2")))
	super._physics_process(dt)   # B reaches _request with _xy false
	if pressed and player != null and not ("dead" in player and player.dead):
		_xy = true
		request(0)
		_xy = false

# State 0x35 Update: cuts first (hurt check 0x830ab1b0, a landing / lost floor ends it), the shot once at 0.1 s, the end at the anim end.
func _cast_step(dt: float) -> void:
	if ("hurt_t" in player and player.hurt_t > 0.0) or ("knock" in player and player.knock) or ("dead" in player and player.dead):
		_end()
		return
	if cast_air and _on_ground():
		_end()
		return
	if not cast_air and not _on_ground():
		_end()
		return
	cast_t += dt
	cast_tick += dt * 60.0
	if not cast_pending.is_empty() and cast_t >= PUSH_AT:
		_push()
	if cast_tick >= cast_ticks:
		_end()
