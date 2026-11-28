# Player ailments (docs/PLAYER_AILMENTS.md). Host player object, shared by every character; the DLL only stores the three bits
# (vt+0x140 set / vt+0x148 test, bit i of mover+0x130).
# Apply 0x8244dca0 (flag 1) / clear (flag 0), per-update tick 0x8244df80, status look 0x824531c8, hit hook 0x8244bf10 (lines at 0x8244c4a8..0x8244c4f8),
# item hook 0x8245b100, stone state 0x1e (dllSoma Enter 0x830a8ea8, Update 0x830a9018 / 0x830a9140). All CONFIRMED unless tagged.
#   0 POISONED  hit flag 0x4000  30 s, once per second a non-lethal hit of 3 HP (leaves 1 HP), skipped while the player is untouchable
#   1 CURSED    hit flag 0x2000  10 s, every update MP -= max MP * dt (the host drops the whole step when int(max MP * dt) is 0)
#   2 STONE     hit flag 0x8000  no timer; DLL state 0x1e; ten fresh button presses break it; needs the body column free of solid tiles
# Names are the game's own status texts (0x1001cf..0x1001cc at 0x821d32fc, category 16 index 0x1cf / 0x1ce / 0x1cd / 0x1cc).
class_name PlayerAilments extends Node

const POISON := 0
const CURSE := 1
const STONE := 2
const NAMES := ["POISONED", "CURSED", "STONE"]
const GOOD := "GOOD"
const HIT_FLAG := [0x4000, 0x2000, 0x8000]       # attack flag that applies ailment i (0x8244c4a8..0x8244c4f8)
const ITEM_MASK := [0x400, 0x200, 0x800]         # use-item record o1c bit of ailment i (0x8245b100: array {0x400, 0x200, 0x800})
const DURATION := [30.0, 10.0, 0.0]              # DAT_821bfa84 = 30, DAT_82103b00 = 10 (stack array in 0x8244dca0)
const PERIOD := [1.0, 0.0, 0.0]                  # DAT_82102fdc = 1 for poison; the others re-run every update
const POISON_DAMAGE := 3.0                       # DAT_821be748 passed to the hit resolver by the tick
const MASH_TO_BREAK := 10                        # fresh presses (counter > 9 frees)
const SHAKE_TIME := 0.1                          # DAT_83092230 after each press
const ICON_SWAP := 2.0                           # DAT_821d8f38: both ailments shown -> the status look swaps every 2 s
const SE_APPLY := [0x143, 0xb5]                  # SE_PL_POISON, SE_PL_CURSE (only when the ailment was not already on)
const SE_STONE := 0xb8                           # SE_PL_STONE (state 0x1e Enter)
const SE_STONE_MOVE := 0xb9                      # SE_PL_STONE_MOVE (each press)
const SE_STONE_RECOVER := 0xba                   # SE_PL_STONE_RECOVER (break)
const VOICE_CONDITION := 0xf                     # host voice 0xf at every apply (VX_xxx_CONDITION)
const MASH_ACTIONS := [&"left", &"right", &"up", &"down", &"jump", &"attack", &"attack2", &"soul", &"guardian", &"backdash", &"item", &"interact"]
# Guard record columns o24 / o26 / o28 = resist bonus of curse / poison / stone by the item texts (Blessed Ring "neutralizes curses", Immunity Ring
# "neutralizes poison attacks", Mirror Cuirass "protects from petrification"); the exe copy into vt+0x2fc..0x304 was not traced (INFERRED order).
const RESIST_COL := {POISON: "o26", CURSE: "o24", STONE: "o28"}

static var local: PlayerAilments = null   # the local player's ailments (set by main.gd; the Grimoire status line reads it)

var player
var has := [false, false, false]       # bit i of mover+0x130
var timer := [0.0, 0.0, 0.0]           # host +0xafc + 4i
var acc := [0.0, 0.0, 0.0]             # host +0xb14 + 4i
var status := 4                        # host +0x9e8: 1 poison look, 2 curse look, 4 none
var status_t := 0.0                    # host +0x9ec
var resist_bonus := [0, 0, 0]          # ailment resist bonus per ailment (equipment); landing chance = 100 - bonus %, bonus >= 100 never lands
var rng := RandomNumberGenerator.new()
var presses := 0                       # stone: counted fresh presses (state +0x14)
var shake_t := 0.0                     # stone: > 0 for 0.1 s after a press (obj+0x2ec = 1)
var stone_t := 0.0                     # time in the stone state
var pending_roll := -1                 # tests: fixed rand % 100 for the landing roll
var _prev := {}

signal applied(index)
signal cleared(index)
signal broke                           # stone broken by presses

func setup(p) -> void:
	player = p
	rng.randomize()

func stone_active() -> bool:
	return has[STONE]

func any() -> bool:
	return has[POISON] or has[CURSE] or has[STONE]

## Status text of the Grimoire page (0x823ee6e0 checks stone, curse, poison in that order).
static func status_text(a) -> String:
	if a == null:
		return GOOD
	if a.has[STONE]:
		return NAMES[STONE]
	if a.has[CURSE]:
		return NAMES[CURSE]
	if a.has[POISON]:
		return NAMES[POISON]
	return GOOD

## Resist of the landing roll (82227b70): bonus - 100, lands when r <= -100 or rand % 100 <= -r (signed compare, AIL-2).
func lands(i: int, roll: int) -> bool:
	var r: int = int(resist_bonus[i]) - 100
	if r < -99:
		return true
	if r < 0:
		return roll <= -r
	return false

## Enemy / trap hit with attack flags: every flag bit that lands applies its ailment (one rand % 100 shared by the three tests).
## Returns true when the stone landed (the hit then enters state 0x1e instead of a flinch).
func on_hit(flags: int, dir_x := 0.0) -> bool:
	if flags & (0x2000 | 0x4000 | 0x8000) == 0:
		return false
	var roll := pending_roll if pending_roll >= 0 else rng.randi() % 100
	var stoned := false
	for i in 3:
		if flags & HIT_FLAG[i] and lands(i, roll):
			if apply(i, dir_x) and i == STONE:
				stoned = true
	return stoned

func immune(i: int) -> bool:           # GetStat(0x26 + i) must be 0
	return player != null and int(player.equip_stat.get(0x26 + i, 0)) != 0

## 0x82451e70: the player is untouchable (invincible flag, dead, ...).
func untouchable() -> bool:
	return player.dead or (player.damage != null and player.damage.invincible())

## Apply 0x8244dca0 with flag 1. Returns true when the ailment is now on. from_hit: the hit pipeline already passed the untouchable gate.
func apply(i: int, dir_x := 0.0, from_hit := true) -> bool:
	if player == null or player.dead:
		return false
	if SkeletonForm.is_skeleton(player):   # vt+0xa8: a skeleton gets no ailment (AIL-3)
		return false
	if immune(i):
		return false
	if i == STONE:
		if has[STONE] or (not from_hit and untouchable()):
			return false
		if not player.stone_room():
			return false
		_enter_stone()
	else:
		status = 1 if i == POISON else 2
		status_t = 0.0
		if not has[i]:
			SePlayer.play(SE_APPLY[i], player.position)
	timer[i] = DURATION[i]
	acc[i] = 0.0
	SePlayer.voice(VOICE_CONDITION, player.position, player)
	if player.get_parent() != null:   # status text pop-up on every apply that passed the gates (0x8222d7b8, type 2 + i)
		GuardText.spawn(player.get_parent(), player.body_rect().get_center(), 2 + i)
	if not has[i]:
		has[i] = true
		applied.emit(i)
	return true

func clear(i: int) -> void:            # vt+0x140(i, 0)
	if has[i]:
		if i == STONE:
			StoneDust.burst(player, true)   # event 6 off: the break / cure / death
			if player != null and player.spr != null:
				player.spr.speed_scale = 1.0   # the frozen stone anim is released
		has[i] = false
		cleared.emit(i)

## Death (AIL-3): the three bits are cleared silently (no SE / text; the stone dust of `Player.die` is made there), the timers stay until the respawn reset.
func clear_at_death() -> void:
	for i in 3:
		has[i] = false
	presses = 0
	shake_t = 0.0

func reset() -> void:                  # respawn / revive (0x8244e488 zeroes the timers; the bits are reset with the DLL object)
	for i in 3:
		has[i] = false
		timer[i] = 0.0
		acc[i] = 0.0
	status = 4
	status_t = 0.0
	presses = 0
	shake_t = 0.0

## Use item (0x8245b100): type 3 cures every ailment of the record mask the player has; other types apply the ones it lacks. True when something changed.
func item(mask: int, cure: bool) -> bool:
	var changed := false
	for i in 3:
		if mask & ITEM_MASK[i] == 0:
			continue
		if cure:
			if has[i]:
				clear(i)
				changed = true
		elif not has[i]:
			apply(i, 0.0, false)
			changed = true
	return changed

func _enter_stone() -> void:           # state 0x1e Enter 0x830a8ea8
	presses = 0
	shake_t = 0.0
	stone_t = 0.0
	_prev = {}
	for a in MASH_ACTIONS:
		_prev[a] = InputMap.has_action(a) and Input.is_action_pressed(a)
	player.begin_stone()
	SePlayer.play(SE_STONE, player.position)

## One fresh press (any button or direction) of the input word, 0x830a9140: counter, SE 0xb9, shake 0.1 s; the tenth frees.
func press() -> void:
	presses += 1
	if presses >= MASH_TO_BREAK:
		_break()
	else:
		SePlayer.play(SE_STONE_MOVE, player.position)
		shake_t = SHAKE_TIME
		StoneDust.burst(player, false)   # event 6 on

## AIL-6: a partner's weapon swing region touched the stone body (0x8244bf10, attacker side 0x80000000, flag bit 0, power > 0, not untouchable): the stone
## breaks at the first touch exactly as on the tenth press (SE 0xba, dust off); no damage / flinch / spark. Returns true when the stone was freed.
func free_by_partner(power: float) -> bool:
	if not has[STONE] or power <= 0.0 or untouchable():
		return false
	_break()
	return true

func _break() -> void:                # return 1 of 0x830a9140: SE 0xba, stone bit cleared, state 1 (idle) or 0xf (fall)
	SePlayer.play(SE_STONE_RECOVER, player.position)
	shake_t = 0.0
	clear(STONE)
	broke.emit()

func _fresh_press() -> bool:
	var fresh := false
	for a in MASH_ACTIONS:
		var now: bool = InputMap.has_action(a) and GameInput.held(a)
		if now and not _prev.get(a, false):
			fresh = true
		_prev[a] = now
	return fresh

## State 0x1e Update, once per frame while stone: the bit cleared from outside (cure, Revive) ends the state like a break.
func stone_step(dt: float, input := true) -> void:
	stone_t += dt
	shake_t = maxf(shake_t - dt, 0.0)
	if input and _fresh_press():
		press()

## Per-update tick 0x8244df80 (dt already clamped by the caller).
func tick(dt: float) -> void:
	if player == null:
		return
	if not player.dead:
		if int(player.equip_stat.get(0x14, 0)) != 0:      # no item has stat 0x14 (30 s ailment 0, period 1 s)
			has[POISON] = true
			timer[POISON] = DURATION[POISON]
			acc[POISON] = 0.0
		if int(player.equip_stat.get(0x15, 0)) != 0:      # Skull Ring: ailment 1 re-armed to 10 s on every update
			has[CURSE] = true
			timer[CURSE] = DURATION[CURSE]
	for i in 3:
		if not has[i]:
			continue
		timer[i] -= dt
		if timer[i] > 0.0:
			acc[i] += dt
			if PERIOD[i] <= acc[i]:
				acc[i] -= PERIOD[i]
				if i == POISON:
					_poison_hit()
				elif i == CURSE:
					_curse_drain(dt)
		elif i != STONE:
			clear(i)
	_status_look(dt)

# The tick calls the hit resolver 0x8244bf10 with power 3 and the byte 0x57(r1) = 0: no DEF, HP leaves at least 1, no flinch, nothing when the
# resolver's gates refuse (dead, +0x948, vt+0x3f0 / 0x3b4 / 0x3b8, the invincible flag +0x9a0).
func _poison_hit() -> void:
	if player.dead or (player.damage != null and player.damage.invincible()):
		return
	var d := minf(POISON_DAMAGE, player.hp - 1.0)
	if d < 1.0:
		return
	d = floorf(d)
	player.hp -= d
	DamageNumber.spawn_player(player, int(d), DamageNumber.ROW_PLAYER)   # number look INFERRED (as PlayerDamage)

# 0x8244e3c8(-(max MP * dt)): returns at once when the int cast of the amount is 0, else AddMP (vt+0x88, not for a dead player).
func _curse_drain(dt: float) -> void:
	var step: float = player.max_mp * dt
	if player.dead or int(-step) == 0:
		return
	player.mp = clampf(player.mp - step, 0.0, player.max_mp)

# 0x824531c8: status look id +0x9e8 (1 poison, 2 curse; both -> swaps every 2 s); while it is not 4 the 1.5 s tinted additive copy of the body
# (PlayerStatusLook, object 0x8222c8f8) is created whenever the previous one is gone. Gates read 2026-11-15: alive and not held by the menu mode;
# GetStat 0x23 (the worn Cape of Invisibility) hides it (gate 0x82453440, CONFIRMED 2026-11-27, CI-1); the other gates (vt+0x428(0x20), vt+0x3b4, vt+0x194) are not mapped to a Godot state (INFERRED: stone hides it, as the stone body is the stone look).
var look: PlayerStatusLook = null

func _status_look(dt: float) -> void:
	_update_status(dt)
	if status == 4 or player == null or player.dead or player.stone or int(player.equip_stat.get(0x23, 0)) > 0:
		return
	if look == null or not is_instance_valid(look):
		look = PlayerStatusLook.spawn(player, status)

func _update_status(dt: float) -> void:
	if not (has[POISON] and has[CURSE]):
		status = 4
		if has[POISON]:
			status = 1
		elif has[CURSE]:
			status = 2
		return
	status_t += dt
	if status_t > ICON_SWAP:
		status_t = 0.0
		status = 2 if status == 1 else 1
