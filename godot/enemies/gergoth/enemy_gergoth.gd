# Gergoth ("fafni", chapter-1 boss) per docs/enemies/gergoth.md (tasks 28, 28a, 28b): states 0..17 except 7 and 9 (no writer found),
# AI phases and chooser (0x82298e38 / 0x82299608), wake, the floor break (state 12) and the fall (state 13).
# Drawn with the JNT2 skeleton (skeleton.json through JntPlayer); the anim ids are the skeleton's anim indices.
# Boxes: the 7 jnt2 attachment records (pts8) of j_fafni.jnt2, each one a body + contact attack box with ATK x 1.0 (boxes()).
# Every state, the AI and the death are read from the exe (checklist 12/12, "Closing pass 4" 2026-11-13); the values still MEASURED or INFERRED are
# tagged at their constants. Open (docs "Still unread"): the state 6 companion's end at the death, the walk-start push (anchor re-pin), states 7 / 9.
# Hooks for stage wiring: spawn_shot (beams, tongues), on_shake (rumble), fafni_floors, room_at, beam_row; signals boss_fight_started,
# boss_music_stop, player_voice, legs_broken.
class_name EnemyGergoth extends EnemyBase
signal boss_fight_started
signal legs_broken
signal boss_music_stop   # death sub 0: sound manager [0x8291d9d0]+0x24 = 1 (BgmPlayer.stop_music: the boss music fades out)
signal player_voice(cue)   # death sub 0: the local player (+0x101cc) says FINISH1 / 2 (0x82453960 with 0x10 | rand bit), as Menace
var finished := false      # +0x1d3: set at the end of the death anim; the stage timer 0x825950b0 brings the boss chest; the body stays

# States (table 0x82298e38 neighbourhood; ids = docs/enemies/gergoth.md "States").
const S_WALK := 0
const S_TURN := 1
const S_JUMP := 2
const S_ASLEEP := 3
const S_WAKE := 4
const S_ROAR := 5
const S_CHARGE := 6
const S_LASER := 8
const S_VACUUM := 10
const S_DEATH := 11
const S_SHATTER := 12
const S_FALL := 13
const S_IDLE := 14
const S_BACK := 15
const S_LASH := 16
const S_SLIDE := 17

# Skeleton anim indices (CONFIRMED from the docs; anim 0x20 is both turn and idle).
const A_WALK := 0
const A_IDLE := 0x20
const A_TURN := 0x20
const A_JUMP := 5          # jump up; rise 0x21, landing 0x22
const A_RISE := 0x21
const A_LAND := 0x22
const A_SLEEP := 4
const A_WAKE := 0xb
const A_ROAR := 3
const A_CHARGE := [0x31, 0x32, 0x33]        # wind-up, hold, run
const A_LASER := [0x23, 0x24, 0x25]         # start, charge, fire
const A_LASER_UP := [0x2e, 0x2f, 0x30]      # angled set
const A_VACUUM := [0xf, 0x10, 0x11]         # inhale start, inhale, bite
const A_LASH := [0x26, 0x27, 0x28, 0x29, 0x2a]   # squat start (once), squat hold (loop 3 s), lash start (once), lash hold (loop 3 s), lash end (once) - MEASURED V Xenia log
const A_BACK := 0x1a
const A_SHATTER := [0x1b, 0x1c, 0x1d, 0x1e, 0x1f]  # wind-up, run (speed 1.2), jump, stomp, fall through
const A_FALL := 0x15
const A_FALL_LAND := 0x16
const A_FALL_STAND := 0x17
const A_HEAD := 0x18
const A_DEATH := 0x19        # state 11 (0x82294a98): once, flags 0x60; rears up, holds, collapses (213 ticks)

# Sound ids (tools/soundids.mjs, docs/gimmicks/fafniFloor.md "Sound ids").
const SE_BITE := 0x144
const SE_CHAKUTI := 0x145
const SE_FOOT := 0x147
const SE_FUMITSUKE := 0x148
const SE_HEAD := 0x149
const SE_JUMP := 0x14a
const SE_OUT_BLOOD := 0x14d
const SE_OUT_TAORERU := 0x14f
const SE_VACUUM := 0x152
const SE_CRYOUT := 0x213

const TICK := 60.0                 # animation ticks per second (JntPlayer)
const ROAR_CRY_STEP := 3            # CONFIRMED 2026-11-03: the cry fires at frame (pose) 0x17 = step 3 of anim 3 (tick 75), not tick 23 (+0x2c is the pose index)
const JUMP_CUE_STEP := 3            # frame 0x1f = anim 5 step 3 (MEASURED: tick 74..76 at speed 1.2): jump velocity set, sound 0x14a
const BITE_STEP := 2               # CONFIRMED 2026-11-03: SE 0x144 at frame (pose) 0x31 = step 2 of anim 0x11 (tick 38, where the anim ends)
const DECIDE_MOVE := 0.5           # every state sets +0xf3c8 = 1.0 at its end; the AI phase 0 and state 14 (0x82291278) both count it down (CONFIRMED 2026-11-13; MEASURED 31 ticks)
const ARM_T := 30.0                # 0x821bfa84: 30 s after the wake event
const PHASE_HP := 0.75             # 0x82103380: floor break below this share of max HP
const FLOOR_HP := 0.5              # phase rule: HP stays at or above this share until the break
const ARENA_X0 := 3280.0           # arena band 0x821dcfe0 / 0x821dcfe4
const ARENA_X1 := 3360.0
const ARENA_MID := 3320.0          # 0x821dcfe8 (CONFIRMED 2026-11-03: the chooser's at-wall limit for facing 1)
const FALL_Y := 1968.0             # 0x821e0198: state 13 fall stops here
const CHARGE_KICK := 120.0          # 0x821cb370: state 6 sub 3 sets vx = -120 x s (backwards, the laser recoil's formula)
const CHARGE_DECEL := 128.0 * 60.0 # 0x821dacb4: vx -= 128 t^2 per update (t = +0xf44c, 0..1 s); per second at 60 Hz
const CHARGE_HOLD := 1.0           # anim 0x32 hold (sub 2, 0x82292760)
const CHARGE_ABORT := 1.5          # no companion beam made: +0xf3c8 = 1.5 and state 14
const LASH_JOINT_A := 17           # +0x44 / 4: organ lash tongue start segment ends (vt+0x6c 0x8228f3b8)
const LASH_JOINT_B := 19           # +0x4c / 4
const LASH_AIM := Vector2(80.0, 16.0)   # aim point = object + joint 5 + (80 s, 16) (0x821d64d0, 0x821bdd38)
const LASH_TONGUE_MAX := 12.0      # 192 x 0.0625 x frand(0.5, 1): tongue max length 6..12 units of 16 px
const RUN_T := 3.0                 # shatter run: stops after 3 s or outside the band
const LASER_CHARGE := 2.5          # 0x821d4ac4: beam fires after 2.5 s
const LASH_FLAG_T := 1.5           # +0xf434 window of the lash
const LASH_T := 3.0                # lash ends at 3 s
const SQUAT_T := 3.0               # organ lash squat, normal
const SQUAT_T_HARD := 1.0          # hard mode (0x82223348()+0xfc4)
const VAC_TIME := 3.0              # inhale 3 s, then the bite
const VAC_PULL_K := 1.0 / 256.0   # 0x821df720: the pull is |dx| x (1 / 256) x t^2 px per frame
const PULL_SPEED_OLD := 98.0           # MEASURED V Xenia log gergoth2 (2026-10-28, vacuum at dx 183): the player moves toward the mouth at a constant ~98 px/s from the first inhale frames (t = 0.15 s) until ~58 px from Gergoth, then is held (drift 4 px/s)
const VAC_N := 16                 # particles (0x8229bc08)
const VAC_EMIT_T := 2.0            # +0xf464 off after 2 s of the inhale
const VAC_CTRL := 128.0            # 0x821f91e0: the curve's control point sits 128 px in front of the mouth
const VAC_ARRIVE := 16.0           # 0x821bdd38: a particle within 16 px of the mouth is gone
const VAC_DX := 256.0              # pull box: 0 < |dx| < 256, |dy| < 160, strength |dx|/256 x t^2
const VAC_DY := 160.0
const WALK_PUSH_V := 65.0          # MEASURED: extra x speed during the first WALK_PUSH_T of a walk (x 37 px at tick 25 against 10 from the root motion alone; cause unknown, INFERRED the blend from the idle pose / code velocity 16)
const WALK_PUSH_T := 25.0 / 60.0
const CUT_DELAY := 0.1             # +0xf3c8 = 0.1 when a walk is cut (CONFIRMED code, MEASURED: 6-7 ticks)
const TURN_IDLE := 1.0               # state 1 sub 1: 1.0 s of anim 0x20 before the OPD part
const TURN_CUE_1 := 0.4            # DAT_821c06c4: second footstep, seconds into the OPD anim
const TURN_CUE_2 := 1.1            # DAT_821c4a90: third footstep
const TURN_T := 144.5 / 60.0       # MEASURED V Xenia log: state 1 lasts 144..146 ticks (the turn anim runs on part +0x108, its length is not in skeleton.json)
const FALL_STAND_T := 4.0          # CONFIRMED 0x822951a8 sub 3: anim 0x17 holds until the timer +0xf3ec passes 4.0 s (0x821c070c); MEASURED 240.7 ticks
const LEG_RAGE := 1.2              # MEASURED V Xenia log: every anim runs at speed 1.2 once the leggings are broken (+0x60 1.0 -> 1.2 at tick 3789, 3 ticks after the 18th leg hit)
const LASER_RECOIL_V := 120.0      # MEASURED: at the shot vx = 120 backwards (away from the target), +0xf44c ramps 0..1 s
const LASER_RECOIL_K := 30720.0    # MEASURED: vx falls by 512 t^2 per 60 Hz tick (= 30720 t^2 per s, t = s since the shot), the recoil ends when vx would change sign (about 14 ticks, 13..17 px)
const FALL_V := 480.0              # MEASURED: state 13 falls at a constant 480 px/s (positions; the velocity field reads 495.6)
const STOMP_X := 3336.0            # MEASURED gergoth1: the stomp leap lands at x 3335.7..3336.8 (arena middle, ARENA_MID 3320 is the band centre); used for the run direction
const STOMP_VY := STOMP_VY_EXE     # CONFIRMED 0x821f9920 = -350 (the logs' -339.4 was the first sample after gravity)
const SHATTER_JUMP_VY := -320.0    # MEASURED both logs: vy0 of the first shatter leap (gravity 603 measured, JUMP_G 600); its vx is the jump-back aim (_jump_back_vx): 172.9 in gergoth1, -202.5 in gergoth2
const FRONT_SCAN := 128.0          # 0x821c0708: phase 1 steps back instead of turning when the wall ahead is nearer than 128 px
const WALL_H := 36.0               # wall probe height (INFERRED, as the minotaur)
const JUMP_G := 600.0              # MEASURED 603 (vy -320 -> -18 in 0.5 s); base fall gravity, g = 1
const JUMP_VX_MAX := 96.0           # MEASURED V Xenia log gergoth2 (2026-10-28, 3 jumps at the player, targets 179..214 px away, dy 60): vx -96 every time (a cap: the ballistic dx / 1.1 would be 163..195), vy0 -288, gravity 604
const JUMP_VY := -288.0            # MEASURED gergoth2: launch speed of the jump at the player (vy0 -288) and of the jump back (rise 69 px = vy0 ~ -289 at g 604); was INFERRED -420
const BODY_ANCHOR := 39.0          # MEASURED both logs: the logged / Godot root sits 39 px behind the body centre (half the 78 px turn jump); root x spans wall + 39 .. wall - 39 (3127..3496)
const SLIDE_V := 240.0             # CONFIRMED code 0x82297470 sub 5: +0xf468 = s x 240 (0x82103b5c), 288 on hard (0x821dfdb0); the log's 236 is the mean over the first frames
const SLIDE_V_HARD := 288.0
const SLIDE_X_MIN := 3100.0        # CONFIRMED code (0x821e0138 / 0x821e013c): the slide stops when pos.x + joint 15 x + 16 s leaves 3100..3530
const SLIDE_X_MAX := 3530.0
const SLIDE_PROBE_JOINT := 15
const SLIDE_PROBE_DX := 16.0       # 0x821bdd38
const AIM_ANCHOR_AHEAD := 2.478    # anchor joint x ahead of the root at the launch pose (fitted on 4 launches of both logs: a = x +- 2.478, all four fits give integer aim x)
const AIM_RAY_LEN := 4096.0        # 0x821f91c0 (0x8224e890: ray length)
const AIM_MIN_ROOM := 64.0         # 0x821d6c94
const AIM_OFF_WALL := 80.0         # 0x821d64d0
const AIM_RAY_UP := 16.0           # 0x821bdd38: the ray starts 16 px above the anchor contact
const OBJ_LIFT := 86.379           # the object point +0x58/+0x5c at the launch pose sits this far above the floor (MEASURED: y 281.621 on floor 368 in all 9 launches)
const STOMP_VY_EXE := -350.0       # 0x821f9920 (CONFIRMED)
const STOMP_MID := 3320.0          # 0x821f9930: the stomp leap's vx = -|x - 3320| x s (CONFIRMED 0x82295d68 case 8)
const SLIDE_DECEL := 90.0          # MEASURED ~85..92 px/s^2; documented +0xf468 toward 0 by 1.5 per frame = 90
const A_SLIDE := [0x2b, 0x2c, 0x2d]   # MEASURED gergoth2: crouch after the landing (once, 105 ticks = to its last step), slide (loop), stand up (once, 120 ticks)
const ROOM_BACK := 64.0            # the jump back needs 64 px of room (0x823cf748)
const MOUTH := Vector2(40, -90)    # fallback only (no skeleton loaded): the real mouth is joint 16 (_mouth())
const DEATH_THUD_STEP := 2         # state 11: the 0x145 thud, dust and rumble at anim step 2 (CONFIRMED, 0x82294a98 sub 1); the collapse starts there
const DEATH_SHAKE := Vector2(0.75, 0.2)    # 0x8229c2b0(0x82103380, 0x82103d38) at the thud
const DEATH_END_SHAKE := Vector2(1.0, 1.0) # at the end: 0x8229c2b0(1.0, 1.0) (listing 0x8229507c..0x8229508c: f1 = f2 = 0x82102fdc, CONFIRMED 2026-11-13)
const DEATH_DUST_JOINT := 4         # both death dust calls at object + joint 4 ([+0xcc]+0x10)
const DEATH_BEAM_K := 40.0          # state 11 head: the laser beam start = mouth + 40 x unit(joint 15 - joint 10) (0x821f8910)
const DEATH_BLOOD_EVERY := 10       # sub 0 until the thud: a blood emitter at the mouth every 10th update (+0xf474 counter, +0xf478 flag)
# Effects (task M7/04). Foot events 1/2/4/5/6 come from animation data that is not in skeleton.json (GAP): the contact steps are INFERRED as
# the two half-cycle points of the walk (anim 0: steps 1 and 5 of 8, matching the documented events 1 and 5) and of the step back (anim 0x1a: steps 1 and 4 of 6).
const FOOT_STEPS := {A_WALK: [1, 5], A_BACK: [1, 4]}
const FOOT_SHAKE := Vector2(0.4, 0.2)   # (duration, amplitude), docs: shake (0.4, 0.2) on foot events
const DUST_PERIOD := 10.0 / 60.0   # charge and slide: a dust effect every 10 frames (docs)
const DUST_TINT := Color8(0xcc, 0x66, 0x00, 0x99)   # +0x54 = 0xCC660099 written by 0x8229a038 after the ctor (RGBA, as the Minotaur's 0xffffff80 / 0x0000ff80): brown dust
const DUST_X := 16.0               # 0x8229a038 makes three puffs per call: at the point, +16 and -16 px (CONFIRMED 2026-11-03; each call also has its own random life / scale, state-dependent)
const DUST_SPREAD := 24.0          # INFERRED x spread of a landing burst
const BUBBLE_T := 0.5              # +0x10124: one sleep bubble every 0.5 s
const BUBBLE_N := 4                # sprite ids 0x197..0x19a; after the 4th the set is cleared and restarts
const BUBBLE_HEAD := Vector2(24, 0)      # 0x8229ad58: bubble k at joint 10 + (24 s, 0) (0x821cba90) + (8 s, -8) x (k + 1) (0x821c0328, 0x821f8e40), frame 0x197 + k
const BUBBLE_STEP := Vector2(8, -8)
const BUBBLE_SCALE := 2.0                # Draw slot: holder +0xf430 vt+0x50(2.0); layer 5 (vt+0xb0(5))
# Leg armour (0x82290dd8 -> 0x8229ceb8, docs/ENEMY_AI.md "Legs"). The legs are the registered boxes 1 and 5 of vt+0x9c (list
# [+0xf3fc] +4 / +0x14 = element 1 / 5 of the 7 pts8 boxes, all registered because their flags have bit 8): LEG_A = pts8 #1
# (joint 5), LEG_B = pts8 #5 (joint 13). Element order is CONFIRMED code; that those are the legs is INFERRED (low, paired).
const LEG_A := 1
const LEG_B := 5
const LEG_HALF := 0.5              # DAT_82103838: the attack value is halved before the formula
const LEG_BROKEN_MULT := 4.0       # DAT_821c070c: damage after the leggings are off (= 2x a body hit)
const ARMOUR_FRAC := 0.1           # pool = max HP x 0.1 (0x8228efa0); hard mode 0.3
const ARMOUR_FRAC_HARD := 0.3
const SPIT_POWER := 0.5            # tongue power ATK x 0.5 (+0x110 = ATK x DAT_82103838)
const MOUTH_JOINT := 16            # +0x40 / 4: the mouth joint (vacuum point, laser, state 6 beam origin)
const CHOICE := [S_CHARGE, S_LASER, S_JUMP, S_VACUUM, S_LASH, S_SLIDE]   # chooser picks 0..5

var jp: JntPlayer
var fafni_floors: Array = []       # GimmickFafniFloor nodes (stage_objects)
var room_at: Callable = Callable()  # stage hook: room id of a point
var on_shake: Callable = Callable() # stage hook: camera shake (duration, amp) (GAP: not wired)
var on_pull: Callable = Callable()  # stage hook: vacuum pull on a player (target, vector) (GAP: not wired)
var spawn_shot: Callable = Callable()  # stage hook: laser beam joins the bones list
var beam_row: Callable = Callable()    # stage hook: StageHit.beam_row (the state 6 beam's tracer)
var hbeam: EnemyGergothHBeam = null    # +0xf428: the state 6 companion beam (boss mode of 0x824b0cf8)
var death_pending := false             # +0xf3c0: killed in a turn / the fall; the next state change goes to state 11
var leg_debris := 0                    # debris groups spawned (tests)
var turn_vis := false                  # the OPD turn part is drawn instead of the skeleton (+0x14 = 0)
var _opd_len := 1.4                    # length of the OPD turn anim (s)
var _opd_t := 0.0                      # seconds into the OPD turn anim
var _turn_cue := 0                     # footstep cues given in the OPD turn (0 = none, 1 = start, 2 = 0.4 s, 3 = 1.1 s)
var rocks: GergothRocks = null         # the 32-entry rock list after the fall (0x8229b018 / 0x8229b418 / 0x8229b640)
var _head_ev := -1
var drips: GergothDrips = null         # the four organ drips (0x8229a268)
var tongue_art := {}                   # cave troll tongue frame 0x22 + material (class 0x824ac220 draws from p_cyupa), built once
var ai_last := 0                   # +0xf3b4: 1 = last decision was a move, 2 = attack
var decide_t := 0.0                # +0xf3c8 time until the next decision
var broken := false                # +0xf3c1: floor broken, HP may fall below 50 %
var broken_under := false          # +0xf448: the stomp found a floor under him
var angled := false                # +0xf479: angled laser
var lash_on := false               # +0xf434
var hit_part := -1                 # pts8 index of the box the current hit landed on (the attacker sets it; -1 = body)
var leg_a_broken := false          # +0xf6c4
var leg_b_broken := false          # +0xf6c5
var armour_a := 0.0                # +0xf6c8 armour pool of leg A
var armour_b := 0.0                # +0xf6cc armour pool of leg B
var spits_n := 0                   # lash projectiles spawned (tests)
var armed := false                 # +0xf3c3: wake clock running (arm())
var arm_t := 0.0                   # +0xf3c4
var sub := 0                       # +0xf3ac sub-step
var timer := 0.0                   # seconds in the state
var walk_t := 0.0                  # +0xf3d0
var anim_t := 0.0                  # animation ticks (60 Hz) since the last play()
var air_t := 0.0
var cmag := 0.0                    # charge / slide speed magnitude
var fx_done := false               # one-shot event flag of the state
var forced_pick := -1              # tests: force the chooser roll (-1 = random)
var sounds: Array = []             # cue ids in order (tests / audio hook)
var last_pull := Vector2.ZERO      # last vacuum vector (tests)
var beams_n := 0                   # lasers fired (tests)
var _was_air := false
var dust_n := 0                    # dust puffs requested (tests)
var foot_n := 0                    # foot events handled (tests)
var bubbles: Array = []            # live sleep bubbles
var bubble_t := 0.0                # time since the last bubble
var _foot_step := -1
var _dust_t := 0.0
var _cut_step := -1                # walk anim step seen last frame (cut rule)
var cut_walks := true              # tests: false = never cut a walk by the band rule
var recoil_v := 0.0                # laser recoil speed (backwards), MEASURED
var recoil_t := 0.0
var _risen := false                # shatter leap: rise anim played

func _init() -> void:
	boss = true   # +0xec: boss HP scaling (CvDamage.enemy_stats)

func setup(dir: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	super.setup(dir, enemy_json, p_target, is_hard)
	_init_legs()   # pools need max HP (set by the base setup)
	spr.visible = false   # the OPD sprite has no boxes and no anims used here: the skeleton draws the body
	jp = JntPlayer.new()
	add_child(jp)
	drips = GergothDrips.new()
	add_child(drips)
	rocks = GergothRocks.new()
	add_child(rocks)
	rocks.setup(rng, Callable(self, "_dust3"))
	jp.ground_anchor = true   # play flags 0x62 / 0x60 on every Gergoth anim: root motion pins the leg joint (0x823d0e48)
	jp.load_dir(dir)
	drips.setup(jp, Callable(self, "_solid"), rng)
	_place_sprite()

func _init_state() -> void:
	_init_legs()
	_snap_floor()
	_find_walls()   # the arena room walls, from his start position
	_enter(S_ASLEEP)

func _on_floor() -> bool:
	return BodyProbe.on_floor(_solid, position)

# Facing mirrors the skeleton (the joint solve flips x and angles).
func _place_sprite() -> void:
	if jp != null:
		jp.flip = facing != art_dir
	if turn_vis:
		_place_turn()

# The turn (state 1, 0x82291b70; re-read 2026-11-03): 1.0 s of the skeleton's idle anim 0x20, then the skeleton is hidden (+0x14 = 0) and the OPD part
# plays its anim 0 (frames 17..25, 84 ticks) or anim 2 (frames 50..58) once both leggings are off (0x8225cec0 variant 0 / 2); footstep cue 0x147 + rumble
# (0.4, 0.2) at the OPD start, at 0.4 s and at 1.1 s of that anim (DAT_821c06c4, DAT_821c4a90); at its end the facing flips and the skeleton returns.
# 60 + 84 = 144 ticks = the measured 144..146. The part is drawn about the object origin, mirrored about it (vt+0x70 = 2 for facing 1).
func _turn_step(dt: float) -> void:
	if sub == 0:
		if timer >= TURN_IDLE:
			sub = 1
			_opd_t = 0.0
			_turn_cue = 0
			turn_vis = true
			jp.visible = false
			var an := "a002" if leg_a_broken and leg_b_broken else "a000"
			sf.set_animation_loop(an, false)
			spr.speed_scale = 1.0
			spr.play(an)
			_opd_len = 0.0
			for i in sf.get_frame_count(an):
				_opd_len += sf.get_frame_duration(an, i)
			_opd_len /= maxf(sf.get_animation_speed(an), 0.001)
			spr.visible = true
			_place_turn()
			_turn_foot()
		return
	_opd_t += dt
	_place_turn()
	if _turn_cue == 1 and _opd_t > TURN_CUE_1:
		_turn_cue = 2
		_turn_foot()
	elif _turn_cue == 2 and _opd_t > TURN_CUE_2:
		_turn_cue = 3
		_turn_foot()
	if _opd_t >= _opd_len:   # the OPD anim's own length (84 ticks), counted here so the turn ends without a rendered sprite too
		position.x += 2.0 * BODY_ANCHOR * facing   # the anchor swap (0x823cf748, +0x58 = fStack_50): MEASURED, the logged x jumps 78 px along the old facing
		facing = -facing
		_show_skeleton()
		_place_sprite()
		_end(DECIDE_MOVE)

func _turn_foot() -> void:
	_turn_cue = maxi(_turn_cue, 1)
	_sound(SE_FOOT)
	_shake(FOOT_SHAKE.x, FOOT_SHAKE.y)

func _place_turn() -> void:
	if spr.sprite_frames == null or not sf.get_meta("offsets").has(spr.animation):
		return
	var offs: Array = sf.get_meta("offsets")[spr.animation]
	if spr.frame >= offs.size():
		return
	SpriteFlip.place(spr, offs[spr.frame] + Vector2(TURN_PART_X * facing, 0.0), facing != art_dir, TURN_PART_X * facing)

func _show_skeleton() -> void:
	turn_vis = false
	spr.visible = false
	if jp != null:
		jp.visible = true

func play(anim: int, loop := true, speed := 1.0) -> void:
	if jp == null:   # an un-set-up instance (gergoth_hit_part_test's stub) has no skeleton
		return
	jp.play(anim, loop)
	jp.speed = maxf(speed, LEG_RAGE) if leg_a_broken else speed   # MEASURED: 1.2 on every anim once the leggings are off
	anim_t = 0.0

func anim_finished() -> bool:
	return jp.finished

func _sound(id: int) -> void:
	sounds.append(id)
	SePlayer.play(id, position)

func _shake(duration: float, amp: float) -> void:
	if on_shake.is_valid():
		on_shake.call(duration, amp)

# One call of 0x8229a038 (decoded 2026-11-03): base scale frand(1, 2), end scale frand(2, 3), vy frand(-60, -30), vx frand(0, 30); walk / step back (states 0,
# 15) halve the end scale, the jump (2) doubles vx, the death (11) doubles the end scale and vx and takes 1.5 x the base and vy. Three puffs: at x, at x + 16,
# then x again (the -16 undoes the +16, as the code does) with vx negated. GergothDust does the motion, fade and growth.
func _dust3(at: Vector2) -> void:
	var b := rng.randf_range(1.0, 2.0)
	var e := rng.randf_range(2.0, 3.0)
	var vy := rng.randf_range(-60.0, -30.0)
	var vx := rng.randf_range(0.0, 30.0)
	var sp := rng.randf_range(-PI / 100.0, PI / 100.0)   # _UNK_821e0130 / 0x821e0134
	if state == S_WALK or state == S_BACK:
		e *= 0.5
	elif state == S_JUMP:
		vx *= 2.0
	elif state == S_DEATH:
		e *= 2.0
		b *= 1.5
		vx *= 2.0
		vy *= 1.5
		sp *= 5.0
	var x := at.x
	for i in 3:
		if i == 1:
			x += DUST_X
		elif i == 2:
			x -= DUST_X
			vx = -vx
		dust_n += 1
		GergothDust.spawn(get_parent(), Vector2(x, at.y), Vector2(vx, vy), b, e, sp)

func _dust(at: Vector2, n: int, spread := 0.0) -> void:
	dust_n += n
	Dust.puffs(get_parent(), at, n, spread, DUST_TINT)

# Foot event (walk / step back): SE_BS_GEGOS_FOOT + shake (docs state 0 / 15), on the INFERRED contact steps.
func _foot_events() -> void:
	if state != S_WALK and state != S_BACK:
		return
	if jp.step == _foot_step:
		return
	_foot_step = jp.step
	if jp.step in FOOT_STEPS.get(jp.anim, []):
		foot_n += 1
		var fj := 13 if jp.step == 1 else 5   # step 1 = joint 13 (+0x34), step 5 / 4 = joint 5 (+0x14)
		_dust3(position + jp.joint_pos(fj) + Vector2(0.0, 32.0))
		_sound(SE_FOOT)
		_shake(FOOT_SHAKE.x, FOOT_SHAKE.y)

# While asleep: one bubble per 0.5 s, 4 in a row, then the set is cleared and restarts (0x8229ad58).
func _sleep_bubbles(dt: float) -> void:
	bubble_t += dt
	if bubble_t < BUBBLE_T:
		return
	bubble_t -= BUBBLE_T
	if bubbles.size() >= BUBBLE_N:
		_clear_bubbles()
		return
	var k := bubbles.size()
	var head := jp.joint_pos(10) if jp != null and not jp.wx.is_empty() else Vector2.ZERO
	var b := Dust.bubble(self, head + Vector2(facing * BUBBLE_HEAD.x, BUBBLE_HEAD.y) + BUBBLE_STEP * Vector2(facing, 1) * (k + 1), k)
	if b != null:
		b.scale = Vector2.ONE * BUBBLE_SCALE
		b.z_index = DrawOrder.FRONT
	bubbles.append(b)   # a null entry (no sheet, headless without assets) still counts for the timing

func _clear_bubbles() -> void:
	for b in bubbles:
		if b != null and is_instance_valid(b):
			b.queue_free()
	bubbles.clear()
	bubble_t = 0.0

func _centre() -> bool:
	return position.x >= ARENA_X0 and position.x <= ARENA_X1

func _same_room() -> bool:
	if target == null or not room_at.is_valid():
		return true
	return room_at.call(position) == room_at.call(target.position)

func _enter(s: int) -> void:
	if s != S_ASLEEP and not bubbles.is_empty():   # the Draw slot shows the bubbles only while asleep
		_clear_bubbles()
	if s != S_VACUUM and not vac_p.is_empty():
		_vac_clear()
	if turn_vis and s != S_TURN:   # the turn was cut (death): the skeleton comes back
		_show_skeleton()
	if death_pending and s != S_DEATH:   # 0x82290b58: with +0xf3c0 set every state change goes to state 11
		death_pending = false
		s = S_DEATH
		_on_death_now()
		return
	state = s
	sub = 0
	timer = 0.0
	walk_t = 0.0
	cut_wait = false
	fx_done = false
	vel.x = 0.0
	_foot_step = -1
	_cut_step = -1
	_dust_t = 0.0
	match s:
		S_WALK: play(A_WALK, true)
		S_BACK: play(A_BACK, true)
		S_TURN:
			play(A_IDLE, true)   # 0x82291b70 sub 0: anim 0x20 (loop) for 1.0 s, then the skeleton is hidden and OPD anim 0 / 2 turns him (sub 2)
		S_JUMP: play(A_JUMP, false)
		S_ASLEEP: play(A_SLEEP, true)
		S_WAKE: play(A_WAKE, false)
		S_ROAR: play(A_ROAR, false)
		S_CHARGE:
			play(A_CHARGE[0], false)
			_make_hbeam()
		S_LASER:
			play((A_LASER_UP if angled else A_LASER)[0], false)
			_sound(SE_VACUUM)   # charge sound at the start (docs/enemies/gergoth.md, state 8)
		S_VACUUM:
			play(A_VACUUM[0], false)
			_sound(SE_VACUUM)
			_vac_init()
			vac_emit = true
		S_LASH: play(A_LASH[0], false)
		S_SLIDE:
			play(A_JUMP, false)
			_aim_back()
		S_SHATTER:
			play(A_JUMP, false)
			_aim_back()
		S_FALL:
			play(A_FALL, true)
			fall_v = maxf(vel.y, 0.0)   # the fall began during the shatter anim 0x1f (MEASURED): keep its speed
		S_IDLE: play(A_IDLE, true)
		S_DEATH:
			play(A_DEATH, false)
			jp.speed = 1.0   # CONFIRMED OnDeath 0x82290f48: anim speed +0x60 = 1.0 (MEASURED 213 ticks with the leggings broken)

# Root motion (0x823d0e48, play flags 0x62): the planted foot stays put in the world, so the object travels by the anchor joint's own travel.
# Used where no code velocity drives him: walk, step back and the shatter run; blocked by walls and ledges like the old walk velocity.
# Elsewhere it is dropped (jumps, charge and slide keep their velocity). Applying it to the object rather than pinning the joint's x in the
# draw keeps the body continuous when the anchor switches legs (M7/11: that x pin hopped the whole body 40..60 px at every step).
const NO_ROOT_X := [7, 8, 0x15, 0x21, 0x2c]
func _root_motion() -> void:
	if jp == null:
		return
	var rm := jp.take_root_dx()
	if rm == 0.0 or state == S_DEATH or NO_ROOT_X.has(jp.anim):   # CONFIRMED table 0x821dce30: x root motion on for every anim except 7, 8, 0x15, 0x21, 0x2c
		return
	position.x += rm   # walls: the base terrain step pushes him out afterwards (0x82243ea8), as in the exe

func _end(delay: float) -> void:
	_enter(S_IDLE)
	decide_t = delay

# Arena walls, found once by probing sideways from the room middle at body height: only the jump-aim fallback without a stage uses them now.
var _wall_l := NAN
var _wall_r := NAN

func _find_walls() -> void:
	if not is_solid.is_valid():
		return
	var y := position.y - WALL_H
	var x := ARENA_MID
	if _solid(Vector2(x, y)):
		return
	var l := x
	while l > x - 1200.0 and not _solid(Vector2(l - 1.0, y)):
		l -= 1.0
	var r := x
	while r < x + 1200.0 and not _solid(Vector2(r + 1.0, y)):
		r += 1.0
	_wall_l = l
	_wall_r = r

# Base terrain step of the exe (V 2026-10-26: "he shouldn't under any circumstances go through a solid object" is what this does in the original):
# vt+0x74 0x82241f10 caps the velocity step at 8 px per 1/60 s (480 px/s, the logged fall speed), 0x82299a80 registers the probes every Think and
# 0x82243ea8 pushes the object point out of the tiles and applies the airborne gravity (EnemyTerrain, docs/enemies/gergoth.md "Base collision").
# Probes (0x82299a80, CONFIRMED listing): when the pose has an anchor joint the lists are cleared and three feet are set at the anchor contact
# (ax - int(x), ay - 1 - int(y)) and +-16 px; while |vx| > 1e-5 and not turning, seven wall probes (20, 64) (16, 48) (8, 32) (42, 16) (42, 0)
# (42, -16) (36, -32) are added (up to 10; without an anchor nothing is cleared, so the last lists stay). The exe object point is the draw origin:
# Godot position (the ground contact) + JntPlayer.anchor_off.
const WALL_PROBES := [Vector2(20, 64), Vector2(16, 48), Vector2(8, 32), Vector2(42, 16), Vector2(42, 0), Vector2(42, -16), Vector2(36, -32)]
const LAND_PROBE_DY := 32.0   # 0x821bf808: the states' landing probe at object + joint 5 + (0, 32), a 2 px line (0x821d8f38), mode 3
var terrain := EnemyTerrain.new()
var _prev_pos := Vector2.INF
var _prev_off := 0.0
var _land_at := Vector2.ZERO

func reset_terrain() -> void:   # tests / debug teleports: forget the last-update point (+0x70) so a revert cannot jump back across the stage
	_prev_pos = Vector2.INF
	terrain.clear()
	terrain.in_air = false

func _obj_off() -> float:
	return jp.anchor_off.y if jp != null else 0.0

func _pose_anchor() -> int:
	if jp == null or jp.sk.is_empty() or jp.wx.is_empty():
		return -1
	var a := int(jp.sk.poses[jp.from_pose].anchor)
	return a if a >= 0 and a < jp.wx.size() else -1

var walk_vx := 0.0   # the walk / step-back code velocity +0x80 (probe side only, see _think)

func _probe_vx() -> float:
	return walk_vx if (state == S_WALK or state == S_BACK) else vel.x

func _register_probes() -> void:   # 0x82299a80
	var a := _pose_anchor()
	var obj := position + Vector2(0.0, _obj_off())
	if a >= 0:
		terrain.clear()
		var ax := int(position.x + jp.joint_pos(a).x)
		var ay := int(position.y)   # int(anchorY + joint y + origin y) = the ground contact
		var fx := float(ax - int(obj.x))
		var fy := float(ay) - 1.0 - float(int(obj.y))
		terrain.add_foot(Vector2(fx, fy))
		terrain.add_foot(Vector2(fx + 16.0, fy))
		terrain.add_foot(Vector2(fx - 16.0, fy))
	if state != S_TURN and (absf(vel.x) > EnemyTerrain.EPS or absf(_probe_vx()) > EnemyTerrain.EPS):
		for w in WALL_PROBES:
			terrain.add_wall(w)

# The states clear the lists where the exe does (+0x125 = 0, counts 0): state 2 from anim 0x21, state 12 in the leap-away air (case 3) and the stomp
# leap once it falls (case 9 -> 10), state 13 sub 0, state 17 in the air; the turn and death need nothing.
func _terrain_clear_due() -> bool:
	match state:
		S_JUMP: return sub == 2
		S_SLIDE: return sub == 1
		S_SHATTER: return sub == 1 or (sub == 4 and vel.y > 0.0)
		S_FALL: return sub == 0
	return false

func _terrain_step(dt: float) -> void:
	if _prev_pos == Vector2.INF:
		_prev_pos = position
		_prev_off = _obj_off()
	# anim 0x1e: the stomped fafniFloor's two quad colliders carry him (gimmick_fafni_floor.gd, 0x823b3540 state 3). Godot's terrain probes read tiles
	# only, so while a quad collider is under his feet the base collision is skipped (it would drop him through the cleared row); once the crack ray
	# (state 12 sub 6, anim 0x1f) has turned the floor into a cracked one the quads are gone and gravity takes him.
	var carried := _on_quads()
	if hit != null and jp != null and not jp.wx.is_empty() and not carried:
		if _terrain_clear_due():
			terrain.clear()
		_register_probes()
		if terrain.registered:
			var off := _obj_off()
			var obj := position + Vector2(0.0, off)
			terrain.pos = obj
			terrain.prev = _prev_pos + Vector2(0.0, _prev_off)
			terrain.vel = Vector2(_probe_vx(), vel.y) if (state == S_WALK or state == S_BACK) else vel
			terrain.resolve(hit, dt)
			position += terrain.pos - obj
			vel = Vector2(vel.x, terrain.vel.y) if (state == S_WALK or state == S_BACK) else terrain.vel   # walk: the mover's vel.x (walk push) is kept
	_prev_pos = position
	_prev_off = _obj_off()
	_was_air = terrain.in_air

# A stomped fafniFloor's quad collider under his feet (object x inside the quad, feet at its top .. 20 px below).
func _on_quads() -> bool:
	if state != S_SHATTER:
		return false
	for f in fafni_floors:
		if not is_instance_valid(f) or f.state != GimmickFafniFloor.STOMPED:
			continue
		for q in f.quads:
			var r: Rect2 = q.rect()   # the foot probe = the quad's top line (he sinks 16 px into the notch during anim 0x1e; G-Q1)
			if position.x >= r.position.x and position.x <= r.end.x:
				var ty: float = q.top_y(position.x)
				if position.y >= ty - 20.0 and position.y <= ty + 20.0:   # his feet start up to 16 px above the notch line: the sink is the anim 0x1e root motion (INFERRED)
					return true
	return false

# vt+0x74 0x82241f10, run by the base Update (0x82241300) before the Think: pos += v dt, a step longer than 8 px per 1/60 s cut to that length.
func _exe_move(dt: float) -> void:
	var l := vel.length()
	var cap := dt * 60.0 * EnemyTerrain.STEP_CAP
	if l * dt <= cap:
		position += vel * dt
	elif l > 0.0:
		position += vel / l * cap

# The states' landing probe (0x82292080 sub 2, 0x82295d68 cases 3 / 10, 0x82297470 sub 2): object + joint 5 + (0, 32) to 2 px below, mode 3;
# on a hit (and vy >= 0) the anim object's ground point is set to the hit point (Godot: position.y = hit y).
func _land_probe() -> bool:
	if hit == null or jp == null or jp.wx.is_empty():
		return _on_floor()
	var p := position + jp.joint_pos(5) + Vector2(0.0, LAND_PROBE_DY)
	var h: Vector2 = hit.ray_cast(p, p + Vector2(0.0, 2.0), 3)
	if h == Vector2.INF:
		return false
	_land_at = h
	return true

func _land() -> void:
	if _land_at != Vector2.ZERO:
		position.y = _land_at.y
	vel = Vector2.ZERO
	terrain.in_air = false
	terrain.air_t = 0.0

# Update order of the exe: Update (0x82241300: the mover vt+0x74) then Tick (0x822417e0: Think, probes 0x82299a80, base collision 0x82243ea8).
func _physics_process(dt: float) -> void:
	own_move = true
	var d := minf(dt, Player.DT_MAX)
	if not removed and not puppet and state != S_ASLEEP:
		_exe_move(d)
	super(dt)
	if not removed and state != S_ASLEEP:
		_terrain_step(d)

func _think(dt: float) -> void:
	_root_motion()
	if rocks != null and jp != null and not jp.wx.is_empty():
		var m := position + jp.joint_pos(16)
		var ha := m + (jp.joint_pos(15) - jp.joint_pos(10)).normalized() * 16.0
		var hb := m + (jp.joint_pos(15) - jp.joint_pos(16)).normalized() * 16.0
		rocks.step(dt, m, ha, hb)
	if drips != null and jp != null and not jp.wx.is_empty():
		drips.step(dt, position, not removed and state != S_TURN and state != S_FALL and state != S_JUMP and state != S_DEATH)
	anim_t += dt * TICK
	timer += dt
	# Gravity and ground contact come from the base terrain step after the move (_terrain_step, 0x82243ea8); the jump states land by their own probe.
	var landed := vel.y >= 0.0 and _land_probe()
	match state:
		S_ASLEEP:
			_sleep_bubbles(dt)
			# V 2026-10-24: he must not wake (and the boss music must not start) mid level; he wakes when hit or when a player reaches his room
			if room_at.is_valid() and target != null and room_at.call(position) == room_at.call(target.position):
				_wake()
			elif armed:
				arm_t += dt
				if arm_t >= ARM_T:
					_wake()
		S_WAKE:
			if anim_finished():
				_enter(S_ROAR)
		S_ROAR:
			if not fx_done and jp.step >= ROAR_CRY_STEP:
				fx_done = true
				_sound(SE_CRYOUT)
			if anim_finished():
				_end(DECIDE_MOVE)
		S_WALK, S_BACK:
			var dir := facing if state == S_WALK else -facing
			vel.x = 0.0   # the walk speed is the anim's root motion (_root_motion)
			# 0x822913f0 / 0x822917a8: the code velocity is dir x 16 (0x821bdd38), 0 on the foot-plant poses (walk 2 / 6, step back 0x4c / 0x4f). It moves
			# nothing visible (MEASURED: the root motion alone), but |vx| > 0 registers the wall probes of 0x82299a80: kept for the probes only.
			var fp := jp.from_pose if jp != null else -1
			walk_vx = 0.0 if fp in [2, 6, 0x4c, 0x4f] else dir * 16.0
			if state == S_WALK and timer < WALK_PUSH_T:
				vel.x = facing * WALK_PUSH_V   # MEASURED: +27 px in the first 25 ticks of every walk (3 runs), the rest is the anim's root motion
		S_TURN: _turn_step(dt)
		S_JUMP: _jump_step(landed)
		S_CHARGE: _charge_step(dt)
		S_LASER: _laser_step(dt)
		S_VACUUM: _vacuum_step(dt)
		S_LASH: _lash_step(dt)
		S_SLIDE: _slide_step(dt, landed)
		S_SHATTER: _shatter_step(landed)
		S_FALL: _fall_step(dt)
		S_DEATH:
			_death_step()
	_foot_events()
	_ai(dt)

# AI (0x82298e38, CONFIRMED from the listing 2026-11-13, docs/enemies/gergoth.md "AI"). Phase 0 counts +0xf3c8 (decide_t) down; in state 14 the
# state counts it too (DECIDE_MOVE = 1.0 / 2). Phase 3 watches only the walk and the step back: at the foot event (walk step 5, step-back wrap to
# step 0) a cut is due when the walk time +0xf3d0 > 2 s or x is outside the band on the faced side; the cut sets +0xf3d0 = 0 and +0xf3c8 = 0.1
# and changes no state: he walks on for the 0.1 s, then decides; the setter 0x82290b58 ignores a request for the current state (_set_state).
const WALK_TIME_CUT := 2.0         # 0x821d8f38: +0xf3d0 > 2 s
var cut_wait := false              # phase 0 after a walk cut (+0xf3c8 > 0 while walking): he walks on

func _set_state(s: int) -> void:   # 0x82290b58 offline: the same state again is ignored (no restart)
	if s == state:
		return
	_enter(s)

func _ai(dt: float) -> void:
	if state == S_IDLE:
		decide_t -= dt
		if decide_t <= 0.0:
			_decide()
	elif state == S_WALK or state == S_BACK:
		walk_t += dt   # +0xf3d0 += dt in states 0 and 15 (0x822913f0 / 0x822917a8)
		if cut_wait:
			decide_t -= dt
			if decide_t <= 0.0:
				cut_wait = false
				_decide()
		elif _walk_cut_due():
			walk_t = 0.0
			decide_t = CUT_DELAY
			cut_wait = true

func _walk_cut_due() -> bool:
	var st := jp.step
	var prev := _cut_step
	_cut_step = st
	if not cut_walks or prev < 0:
		return false
	var ev := (state == S_WALK and st == 5 and prev != 5) or (state == S_BACK and st == 0 and prev != 0)
	if not ev:
		return false
	return walk_t > WALK_TIME_CUT or (facing < 0 and position.x < ARENA_X0) or (facing > 0 and position.x > ARENA_X1)   # object x (+0x58)

func _decide() -> void:
	if not broken and hp < max_hp * PHASE_HP:
		_set_state(S_SHATTER)
		return
	var px := _ai_p().x   # phase 0 -> 2 needs P.x (object + joint 5) in the band and the last decision a move (+0xf3b4 = 1)
	if ai_last == 1 and px >= ARENA_X0 and px <= ARENA_X1:
		_attack()
	else:
		_move()

# Phase 1 (move, listing 0x822991f4..0x822994ec, CONFIRMED 2026-11-13): nothing while turning. Target behind: the wall ray from the anchor contact
# (- 16 px) along the facing; < 128 px -> step back, else turn. Target ahead: rays from P along +x and -x; walk toward the side with more room,
# step back when that side is behind him; equal -> no change.
func _move() -> void:
	ai_last = 1
	if state == S_TURN:
		return
	if _target_behind():
		var a := _pose_anchor()
		var ahead := 0.0
		if a >= 0:
			var o := Vector2(roundf(position.x + jp.joint_pos(a).x), position.y + 1.0 - AIM_RAY_UP)
			ahead = _ray_room(o, facing)
		_set_state(S_BACK if ahead < FRONT_SCAN else S_TURN)
		return
	var p := _ai_p()
	var rp := _ray_room(p, 1)
	var rm := _ray_room(p, -1)
	if rp > rm:
		_set_state(S_WALK if facing > 0 else S_BACK)
	elif rp < rm:
		_set_state(S_WALK if facing < 0 else S_BACK)

# 0x8224e890: distance to the first solid cell along +-x (4096 px, mode 3 line probe sampled every 16 px); without a stage the solid callable
# is stepped in 16 px samples.
func _ray_room(o: Vector2, dir: int) -> float:
	if hit != null:
		var h: Vector2 = hit.ray_cast(o, o + Vector2(dir * AIM_RAY_LEN, 0.0), 3)
		return AIM_RAY_LEN if h == Vector2.INF else o.distance_to(h)
	if is_solid.is_valid():
		var d := 16.0
		while d <= AIM_RAY_LEN:
			if _solid(o + Vector2(dir * d, 0.0)):
				return d
			d += 16.0
	return AIM_RAY_LEN

# Phase 2 (attack, 0x82298e38 listing 0x82299128..): d = target point (+0x60) - P with P = object + joint 5 + (0, 16); a target behind
# (facing -x and d.x > 0, facing +x and d.x < 0) turns him first, else the chooser (CONFIRMED 2026-11-13).
func _ai_p() -> Vector2:
	return position + (jp.joint_pos(5) if jp != null and not jp.wx.is_empty() else Vector2.ZERO) + Vector2(0.0, 16.0)

func _target_behind() -> bool:
	if target == null:
		return false
	var dx := _target_pt().x - _ai_p().x
	return (facing < 0 and dx > 0.0) or (facing > 0 and dx < 0.0)

func _attack() -> void:
	ai_last = 2
	if _target_behind():
		_set_state(S_TURN)
		return
	# 0x82299608: dy = target point y - (object y + joint 5 y + 32), i.e. 25 px less than feet to feet on the same floor; x = P.x (object + joint 5).
	# 0x8229ce08 there is the once-only fight start (boss BGM), not a turn to the target (corrected 2026-11-13).
	var jp5 := jp.joint_pos(5) if jp != null and not jp.wx.is_empty() else Vector2.ZERO
	var dy := _target_pt().y - (position.y + jp5.y + 32.0) if target != null else 0.0
	var roll := forced_pick if forced_pick >= 0 else rng.randi_range(0, 5)
	forced_pick = -1
	var pick := choose_attack(_same_room(), _target_behind(), dy, broken, facing, position.x + jp5.x, roll)
	angled = pick.angled
	_set_state(pick.state)

# Chooser 0x82299608 (docs/enemies/gergoth.md "Chooser"): pure function of the inputs, so tests can call it.
# facing: +1 or -1 (the docs' facing 0 = -1). dy = target y minus own y. roll = rand(0,6) in 0..5.
static func choose_attack(same_room: bool, behind: bool, dy: float, after_break: bool, facing_: int, x: float, roll: int) -> Dictionary:
	if same_room:
		if behind:
			return {"state": S_JUMP, "angled": false}
		return {"state": CHOICE[roll], "angled": false}
	# Other room (CONFIRMED listing 0x822997c4..0x822998a0, 2026-11-13): the state 6 beam after the break when -80 < dy < 80 and
	# (facing 0 and x > 3280, or facing 1 and x < 3320), x = object + joint 5 x; Godot had this test inverted before.
	var beam_side := (facing_ == -1 and x > ARENA_X0) or (facing_ == 1 and x < ARENA_MID)
	if after_break and absf(dy) < 80.0 and beam_side:
		return {"state": S_CHARGE, "angled": false}
	var up := -80.0 if after_break else -32.0
	return {"state": S_LASER, "angled": dy < up}

func _jump(vx: float, vy: float) -> void:
	vel = Vector2(vx, vy)   # the next update's mover lifts him; the base collision turns airborne once the feet leave the floor
	air_t = 0.0

# Jump at the target (state 2, CONFIRMED 0x82292080 sub 1, frame 0x1f): d = target point (+0x60) - object point (+0x58);
# vx = sign(d.x) x min(|d|, 96) (0x8228e530 = the length of the whole vector, 0x82454930 normalises (d.x, 0), cap 0x821d0cc4 = 96), vy = -288 (0x821f9910).
func _aim_vx(ax: float, ay: float, cap: float) -> float:
	var dx := ax - position.x
	var dy := ay - (position.y - OBJ_LIFT)
	if dx == 0.0:
		return 0.0
	return signf(dx) * minf(sqrt(dx * dx + dy * dy), cap)

func _jump_at(gx: float, gy: float) -> void:
	_jump(_aim_vx(gx, gy, JUMP_VX_MAX), JUMP_VY)

func _jump_step(landed: bool) -> void:
	match sub:
		0:
			if jp.step >= JUMP_CUE_STEP:
				_sound(SE_JUMP)
				if target != null:
					_jump_at(target.position.x, target.position.y)
				else:
					_jump(0.0, JUMP_VY)
				sub = 1
		1:
			if vel.y >= -144.0:
				play(A_RISE, false)
				sub = 2
		2:
			if landed:
				_land()
				play(A_LAND, false)
				_sound(SE_CHAKUTI)
				_shake(0.75, 0.5)
				_dust3(position)
				sub = 3
		3:
			if anim_finished():
				_end(DECIDE_MOVE)

# State 6 (0x82292760 in vt+0x6c; re-read 2026-11-03): NOT a run at the player. Sub 0: anim 0x31 once and the companion request (+0xf424): the
# 0x1050-byte object ctor 0x824b0cf8 = Soma's Gergoth soul beam in boss mode (EnemyGergothHBeam); if it was not made, +0xf3c8 = 1.5 and state 14.
# Sub 1: at the end of 0x31, anim 0x32 (loop). Sub 2: after 1.0 s anim 0x33 (once, 180 ticks), the beam gets its start flag, and vx = s x -120
# (the same sign formula as the laser recoil, measured backwards) falling by 128 t^2 per update until the sign changes. Sub 3: at anim step 1 of 0x33
# vx = 0 and the beam gets its stop flag (its handle is dropped); at the end of the anim +0xf3c8 = 1.0 and state 14. Dust every 10th update.
func _charge_step(dt: float) -> void:
	match sub:
		0:
			if hbeam == null:
				_end(CHARGE_ABORT * 0.5)   # companion not made (no stage hook): +0xf3c8 = 1.5, counted down twice as fast in state 14
				return
			if anim_finished():
				play(A_CHARGE[1], true)
				sub = 1
				timer = 0.0
		1:
			if timer >= CHARGE_HOLD:
				play(A_CHARGE[2], false)
				hbeam.start()
				recoil_v = CHARGE_KICK
				recoil_t = 0.0
				_dust_t = 0.0
				sub = 2
		2:
			recoil_t = minf(recoil_t + dt, 1.0)
			if jp.step >= 1 and hbeam != null:   # the stop event (anim step 1): velocity 0, beam stop flag, handle dropped
				recoil_v = 0.0
				hbeam.stop()
				hbeam.follow = Callable()
				hbeam = null
			if recoil_v > 0.0:
				_run_dust(dt)
				recoil_v -= CHARGE_DECEL * recoil_t * recoil_t * dt
				if recoil_v <= 0.0:
					recoil_v = 0.0
			vel.x = -facing * recoil_v
			if anim_finished():
				vel.x = 0.0
				if hbeam != null:
					hbeam.stop()
					hbeam = null
				_end(DECIDE_MOVE)

func _laser_step(dt: float) -> void:
	var anims := A_LASER_UP if angled else A_LASER
	match sub:
		0:
			if anim_finished():
				play(anims[1], true)
				_laser_far = _mouth() + _head_axis() * LASER_FAR   # +0xf408 / +0xf40c, stored when the charge starts (0x82293218 sub 1; 0x82293f00..0x8229408c)
				_laser_start = _mouth() + _head_axis() * LASER_START_K   # beam +0x2c / +0x30 (0x82293e08..0x82293ef0)
				_charge_beam()
				sub = 1
				timer = 0.0
		1:
			if timer >= LASER_CHARGE:
				play(anims[2], false)
				_fire_beam()
				recoil_v = LASER_RECOIL_V
				recoil_t = 0.0
				sub = 2
		2:
			if recoil_v > 0.0:   # MEASURED recoil: vx 120 backwards, falling by 512 t^2 per tick, ends at the sign change
				recoil_t += dt
				recoil_v -= LASER_RECOIL_K * recoil_t * recoil_t * dt
				if recoil_v <= 0.0:
					recoil_v = 0.0
				vel.x = -facing * recoil_v
			if anim_finished():
				vel.x = 0.0
				_end(DECIDE_MOVE)

# The mouth joint (+0x40 of the joint table = joint 16): the vacuum point, the laser origin and the state 6 beam origin (0x82294348, 0x82293218, 0x8228f3b8).
func _mouth() -> Vector2:
	if jp != null and not jp.wx.is_empty():
		return position + jp.joint_pos(MOUTH_JOINT)
	return position + Vector2(MOUTH.x * facing, MOUTH.y)

func _target_pt() -> Vector2:   # the target point +0x60 (the player's body middle)
	if target == null:
		return position
	return target.target_point() if target.has_method("target_point") else target.position

func _make_hbeam() -> void:
	if not spawn_shot.is_valid():
		hbeam = null
		return
	var b := EnemyGergothHBeam.new()
	b.setup(facing, atk * 1.5, is_solid, beam_row)   # power ATK x 1.5 (+0x110 = ATK x 0x821c67c8)
	b.follow = Callable(self, "_mouth")
	b.soul.position = _mouth() + Vector2(EnemyGergothHBeam.OFFSET.x * facing, EnemyGergothHBeam.OFFSET.y)
	hbeam = b
	_shots.append(b)
	spawn_shot.call(b)

# Laser aim (0x82293218, CONFIRMED structure from the listing; no target involved): at the charge start the head axis d0 = unit(joint 15 - joint 10) is read
# and a far point F = mouth + d0 x 4096 is stored at +0xf408; at the shot +0x19c = unit(F - P) with P = object + joint 10 + 24 (joint 15 - joint 10) (the
# constants 0x821f8950 = 24, 0x821f91c0 = 4096). F lies on the axis of the charge pose and P near the head, so the beam follows the head pose of the anim
# (0x24 / 0x2f variants), not the player. Lanes decoded 2026-11-12 (fix list G-F1): F = object + joint 16 + 1 x d0 + 4096 x d0 = mouth + 4097 d0, the beam start
# = mouth + 48 d0, every term collinear with d0.
const LASER_FAR := 4097.0
const LASER_START_K := 48.0
var _laser_start := Vector2.ZERO
const LASER_P_K := 24.0
var _laser_far := Vector2.ZERO

func _head_axis() -> Vector2:
	if jp == null or jp.wx.is_empty():
		return Vector2(facing, 0.0)
	var d := jp.joint_pos(15) - jp.joint_pos(10)
	return d.normalized() if d.length() > 0.0 else Vector2(facing, 0.0)

# Charge start (0x82293218 sub 1): the beam object gets +0x164 (2 when the facing flag is set, s = +1), +0x19c = the head axis d0, start +0x2c = charge point
# +0x1a8 = mouth + 48 d0, start 0x824e1558, +0x188 = 1, +0x189 = 1 (the thin harmless charge strip). docs/enemies/gergoth.md "Beam charge effect".
var _laser_beam: EnemyGergothBeam = null
func _charge_beam() -> void:
	var b := EnemyGergothBeam.new()
	b.position = _laser_start if _laser_start != Vector2.ZERO else _mouth()
	b.dir = _head_axis()
	b.k = 1 if facing > 0 else -1   # +0x164 = 2 when the anim facing flag +0x28 is set (s = +1)
	b.atk = atk * 1.5   # beam object power ATK x 1.5 (docs/enemies/gergoth.md "Beam object")
	b.trace_charge = true
	b.is_solid = is_solid
	_laser_beam = b
	_shots.append(b)
	if spawn_shot.is_valid():
		spawn_shot.call(b)
		b.start_charge()
	else:
		b.free()
		_laser_beam = null

# The shot (sub 2 at 2.5 s): +0x164, +0x19c = unit(F - P), flags 0x40000001, fire 0x824e1620.
func _fire_beam() -> void:
	var dir := Vector2(facing, 0)
	if jp != null and not jp.wx.is_empty() and _laser_far != Vector2.ZERO:
		var p := position + jp.joint_pos(10) + (jp.joint_pos(15) - jp.joint_pos(10)) * LASER_P_K
		if (_laser_far - p).length() > 0.0:
			dir = (_laser_far - p).normalized()
	if _laser_beam == null or not is_instance_valid(_laser_beam) or _laser_beam.dead:
		_laser_start = _laser_start if _laser_start != Vector2.ZERO else _mouth()
		_charge_beam()
	var b := _laser_beam
	if b == null:
		return
	b.dir = dir
	b.k = 1 if facing > 0 else -1   # +0x164 = 2 when the anim facing flag +0x28 is set (s = +1)
	b.flags = 0x40000001
	b.fire()
	beams_n += 1

func _vacuum_step(dt: float) -> void:
	_vac_step(dt)   # 0x8229be10 runs from the first update after the state starts
	match sub:
		0:
			if anim_finished():
				play(A_VACUUM[1], true)
				sub = 1
				timer = 0.0
		1:
			if timer > VAC_EMIT_T:
				vac_emit = false
			if timer <= VAC_TIME:
				_inhale(timer)
			else:
				play(A_VACUUM[2], false)
				sub = 2
		2:
			if not fx_done and jp.step >= BITE_STEP:
				fx_done = true
				_sound(SE_BITE)
			if anim_finished():
				_end(DECIDE_MOVE)

# Vacuum particles (0x8229bc08 init, 0x8229be10 update, drawn in state 10 by the Draw slot with p_com00 frame rand(0, 6) + 5 = "brock05..10"): 16 of them, each
# waits frand(0.01, 0.5) s, then is drawn flying from a point mouth + (s x frand(50, 300), frand(-300, 300)) (s = the facing sign) to the mouth with
# factor k t^2 (k = frand(1, 2), capped at 1) and a spin frand(0, pi) x s rad/s; within 16 px of the mouth it respawns (wait frand(0, 0.05)); no respawn after
# the first 2 s of the inhale (+0xf464). Path: quadratic Bezier 0x825c1e60 via mouth + (128 s, 0); drawn with palette shift 0x73 (holder +0xf42c).
var vac_p: Array = []
var vac_emit := false              # +0xf464
func _vac_init() -> void:
	_vac_clear()
	var m := _mouth()
	for i in VAC_N:
		var d := {"on": false, "wait": rng.randf_range(0.01, 0.5), "t": 0.0, "ang": 0.0, "spr": null}
		_vac_respawn(d, m)
		vac_p.append(d)

func _vac_respawn(d: Dictionary, m: Vector2) -> void:
	d.start = m + Vector2(facing * rng.randf_range(50.0, 300.0), rng.randf_range(-300.0, 300.0))
	d.pos = d.start
	d.k = rng.randf_range(1.0, 2.0)
	d.spin = rng.randf_range(0.0, PI) * facing
	d.frame = rng.randi_range(0, 5) + 5
	d.t = 0.0
	d.ang = 0.0

func _vac_step(dt: float) -> void:
	var m := _mouth()
	for d in vac_p:
		if not d.on:
			if not vac_emit:   # +0xf464 off: only the ones already flying finish
				continue
			d.wait -= dt
			if d.wait > 0.0:
				continue
			d.on = true
		if d.pos.distance_to(m) >= VAC_ARRIVE:
			d.t += dt
			var f := minf(d.k * d.t * d.t, 1.0)
			d.ang += d.spin * dt
			var c := m + Vector2(VAC_CTRL * facing, 0.0)   # quadratic Bezier 0x825c1e60: start -> control (mouth + (128 s, 0), 0x821f91e0) -> mouth
			d.pos = d.start * (1.0 - f) * (1.0 - f) + c * 2.0 * (1.0 - f) * f + m * f * f
			if d.spr == null:
				d.spr = Dust.frame_sprite(get_parent(), d.frame, d.pos)
				var pm := Dust.shift_material(GergothRocks.PAL_SHIFT)
				if d.spr != null and pm != null:
					d.spr.material = pm
			if d.spr != null:
				d.spr.position = d.pos
				d.spr.rotation = -d.ang
		else:
			d.on = false
			d.wait = rng.randf_range(0.0, 0.05)
			if d.spr != null:
				d.spr.queue_free()
				d.spr = null
			_vac_respawn(d, m)

func _vac_clear() -> void:
	for d in vac_p:
		if d.spr != null and is_instance_valid(d.spr):
			d.spr.queue_free()
	vac_p.clear()

# Vacuum pull (0x82?? message 0x205, docs): unit vector toward the mouth, strength |dx|/256 x t^2 (INFERRED: units and per-frame use).
func _inhale(t: float) -> void:
	if target == null:
		return
	var mouth := _mouth()
	var tp := _target_pt()
	var d := mouth - tp   # CONFIRMED: |dx| and |dy| are measured from the mouth joint to the target point (the pull ends where the target reaches the mouth x)
	if absf(d.x) <= 0.0 or absf(d.x) >= VAC_DX or absf(d.y) >= VAC_DY:
		return
	# message 0x205 (0x82294348, CONFIRMED): x = unit(d.x, 0).x x (|d.x| / 256) x t^2 = d.x t^2 / 256 px per frame, y = 0; the player adds it to its position
	# once per frame (0x82460e80 -> +0x9d8, 0x82458448). The logs' "constant 98 px/s" was V's own walking (player walk speed 90..95, state 5) on top of a small pull.
	last_pull = Vector2(d.x * t * t * VAC_PULL_K, 0.0)
	if on_pull.is_valid():
		on_pull.call(target, last_pull)
	elif "pull_acc" in target:
		target.pull_acc += last_pull   # the player applies it once per frame (Player._physics_process)

func _lash_step(_dt: float) -> void:
	if lash_on and sub >= 3:
		_spit()
	# MEASURED V Xenia log (2 lashes, 531 ticks each): 0x26 once (54), 0x27 squat hold 3.0 s (180), 0x28 once (56), 0x29 hold 3.0 s (180, the +0xf434
	# window is its first 1.5 s: ticks 292..380 of the state), 0x2a once (61).
	match sub:
		0:
			if anim_finished():
				play(A_LASH[1], true)
				sub = 1
				timer = 0.0
		1:
			if timer >= (SQUAT_T_HARD if hard else SQUAT_T):
				play(A_LASH[2], false)
				sub = 2
		2:
			if anim_finished():
				play(A_LASH[3], true)
				sub = 3
				timer = 0.0
		3:
			lash_on = timer < LASH_FLAG_T
			if timer >= LASH_T:
				lash_on = false
				play(A_LASH[4], false)
				sub = 4
		4:
			if anim_finished():
				lash_on = false
				_end(DECIDE_MOVE)

# Organ lash (vt+0x6c 0x8228f3b8, the +0xf434 block; re-read 2026-11-03): one tongue per update, class 0x824ac220 = the Cave Troll's tongue
# (EnemyCaveTrollTongue, drawn from p_cyupa frame 0x22). Start point = a random point on the segment between joints 17 and 19 (+0x44 / +0x4c);
# direction = (object + joint 5 + (80 s, 16)) - start point, turned by -t x s radians (t = the lash timer +0xf3f0, 0..1.5 s: the fan sweeps
# up); max length frand(0.5, 1) x 192 x 0.0625 = 6..12 units of 16 px; life +0x1d8 = 1.0; flags 0x40000001; power ATK x 0.5.
# Rotation sense: INFERRED from the FAQ (the lash goes upward); the joint order of the segment is read as A + (B - A) x r (INFERRED).
func _tongue_assets() -> Dictionary:
	if tongue_art.is_empty():
		var dir := asset_dir.get_base_dir() + "/cyupa"
		var frame := {}
		var mat: Material = null
		if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dir)):
			var tsf := OpdLoader.load_object(dir)
			if tsf != null and tsf.has_meta("frames"):
				frame = tsf.get_meta("frames")[0x22]
				mat = OpdLoader.make_material(dir)
		tongue_art = {"dir": dir, "frame": frame, "mat": mat}
	return tongue_art

func _spit() -> void:
	var a := position + jp.joint_pos(LASH_JOINT_A)
	var b := position + jp.joint_pos(LASH_JOINT_B)
	var p := a + (b - a) * rng.randf()
	var ref := position + jp.joint_pos(5) + Vector2(LASH_AIM.x * facing, LASH_AIM.y)
	var d := (ref - p)
	if d.length() < 0.001:
		d = Vector2(facing, 0)
	d = d.normalized().rotated(-timer * facing)
	var s := EnemyCaveTrollTongue.new()
	s.position = p
	s.dir = d
	s.max_len = LASH_TONGUE_MAX * rng.randf_range(0.5, 1.0)
	s.life = 1.0
	s.atk = atk * SPIT_POWER
	var art := _tongue_assets()
	s.setup(art.dir, art.frame, art.mat)
	s.spr.flip_v = d.x < 0.0
	spits_n += 1
	_shots.append(s)
	if spawn_shot.is_valid():
		spawn_shot.call(s)
	else:
		s.free()

# State 17 (MEASURED gergoth2, 3 runs): anim 5, at its step 3 the jump back (vy0 -288, vx = the exe aim vector length (_aim_back)); anim 0x21 from vy -144;
# landing -> crouch 0x2b until its last step (105 ticks); slide 0x2c from 236 px/s slowing 90 px/s^2 until the body centre is 80 px off the wall
# ahead (it stops dead with ~110 px/s left: x 3214.6 / 3416.7 / 3415.3); stand up 0x2d until its last step (120 ticks); then the 0.5 s wait.
func _slide_step(dt: float, landed: bool) -> void:
	match sub:
		0:   # jump back when the room behind allows it
			if jp.step >= JUMP_CUE_STEP:
				if _aim_ok:
					_sound(SE_JUMP)
					_jump(_jump_back_vx(), JUMP_VY)
					_risen = false
					sub = 1
				else:
					_slide_crouch()
		1:
			if not _risen and vel.y >= -144.0:
				play(A_RISE, false)
				_risen = true
			if landed and _risen:   # +0xf44a: only once anim 0x21 has started
				_land()
				_sound(SE_CHAKUTI)
				_slide_crouch()
		4:   # crouch
			vel.x = 0.0
			if anim_finished():
				play(A_SLIDE[1], true)
				cmag = SLIDE_V_HARD if hard else SLIDE_V
				sub = 2
		2:
			_run_dust(dt)
			cmag -= SLIDE_DECEL * dt
			if cmag <= 0.0 or _slide_stop_due():
				cmag = 0.0
				vel.x = 0.0
				play(A_SLIDE[2], false)
				sub = 3
			else:
				vel.x = 0.0
				position.x += facing * cmag * dt   # 0x82297470 tail: the slide moves +0x58 itself (x += +0xf468 dt); the velocity stays 0 (log velx 0.0), so no wall probes are registered
		3:   # stand up
			vel.x = 0.0
			if anim_finished():
				_end(DECIDE_MOVE)   # MEASURED: the wait after the slide is 31..32 ticks like every other move (DECIDE_CHARGE was INFERRED here)

func _slide_crouch() -> void:
	play(A_SLIDE[0], false)
	sub = 4

# Aim of the jump back (state 17 sub 0 / 1, 0x82297470) and of the first shatter leap (state 12 sub 1 / 2, 0x82295d68), CONFIRMED from the listing:
# sub 0 takes the anchor contact (a, b) = (int(anchor joint x), int(ground y)) (0x823cf748), casts a ray from (a, b - 16) along the facing (dir (1, 0)) and
# against it (0x8224e890: 4096 px, mode 3, the integer point of the first solid cell on the 16 px sampling of the line walk; distance = |hit - origin|);
# the distance behind him (right for facing 0) must be >= 64, else he does not jump; aim A = (a + dist - 80, b - 16) for facing 0, (a - dist + 80, b - 16)
# for facing 1, stored at +0xf46c. At the launch frame (anim 5 frame 0x1f): d = A - object point; vx = sign(d.x) x |d| (the whole vector length, not |d.x|),
# vy = -288 (state 17) / -320 (state 12). Fits of both Xenia logs: aim x 3161 / 3154 / 3466 / 3468 are integers, = hit x +- 80.
var _aim := Vector2.ZERO
var _aim_ok := false

func _aim_back() -> void:
	_aim_ok = false
	if hit == null:
		return
	var a := roundf(position.x + AIM_ANCHOR_AHEAD * facing)
	var p0 := Vector2(a, position.y + 1.0 - AIM_RAY_UP)   # b = ground contact 1 px below the floor row top (353 on floor 368; 352 once in the logs)
	var h: Vector2 = hit.ray_cast(p0, p0 + Vector2(-facing * AIM_RAY_LEN, 0.0), 3)
	var dist := 0.0 if h == Vector2.INF else p0.distance_to(h)
	if dist < AIM_MIN_ROOM:
		return
	_aim = Vector2(a - facing * dist + facing * AIM_OFF_WALL, p0.y)
	_aim_ok = true

func _jump_back_vx() -> float:
	if not _aim_ok:
		return 0.0
	return _aim_vx(_aim.x, _aim.y, INF)

# Slide stop (CONFIRMED 0x82297470 tail): the probe pos.x + joint 15 x + 16 s must stay within 3100..3530 (hard-coded world x).
func _slide_stop_due() -> bool:
	var px := position.x + jp.joint_pos(SLIDE_PROBE_JOINT).x + SLIDE_PROBE_DX * facing
	return px < SLIDE_X_MIN or px > SLIDE_X_MAX

# Charge and slide: a dust effect every 10 frames at the feet (docs states 6 / 17; puff count INFERRED 1).
func _run_dust(dt: float) -> void:
	_dust_t += dt
	while _dust_t >= DUST_PERIOD:
		_dust_t -= DUST_PERIOD
		_dust3(position + jp.joint_pos(5) + Vector2(0.0, rng.randf_range(-32.0, 0.0) + 32.0))   # 0x8229a038 at joint 5 + (0, frand(-32, 0) + 32)

# Floor break (state 12, docs/enemies/gergoth.md "28b"): jump back, run to the far side, leap to the middle, stomp.
func _shatter_step(landed: bool) -> void:
	match sub:
		0:   # leap away from the target (anim 5, cue at step 3): MEASURED vx 172.9, vy0 -320 (landed 185 px away at 1.07 s)
			if jp.step >= JUMP_CUE_STEP:
				_sound(SE_JUMP)
				_jump(_jump_back_vx(), SHATTER_JUMP_VY)
				_risen = false
				sub = 1
		1:
			if not _risen and vel.y >= -144.0:   # anim 0x21 once vy >= -144 (as state 2; MEASURED at vy -139)
				play(A_RISE, false)
				_risen = true
			if landed and _risen:   # case 3: probe hit, vy >= 0 and +0xf44a
				_land()
				play(A_LAND, false)   # MEASURED: anim 0x22 (65 ticks) before 0x1b
				_sound(SE_CHAKUTI)
				_shake(0.75, 0.5)
				_dust3(position)
				sub = 7
		7:
			if anim_finished():
				play(A_SHATTER[0], false)
				sub = 2
		2:
			if anim_finished():
				play(A_SHATTER[1], true)
				jp.speed = maxf(jp.speed, 1.2)   # anim speed 1.2 (sub 6)
				facing = -1 if position.x > STOMP_X else 1   # MEASURED: he ran from the far side (x 3473) back across the arena to 3172, still facing the target
				_place_sprite()
				timer = 0.0
				sub = 3
		3:
			if timer >= RUN_T and not _centre():   # MEASURED: 3.4 s = 3 s, outside the band, then the next anim step (foot event 3)
				if _cut_step < 0:
					_cut_step = jp.step
				elif jp.step != _cut_step:
					vel.x = 0.0
					play(A_SHATTER[2], false)
					sub = 8
		8:   # jump wind-up: the leap at frame 0x5d = anim 0x1d step 1 (MEASURED 17.5 ticks at 1.2)
			if jp.step >= 1:
				_sound(SE_JUMP)
				_jump(-facing * absf(position.x - STOMP_MID), STOMP_VY)   # CONFIRMED 0x82295d68 case 8: vx = -|x - 3320| s, vy = -350
				sub = 4
		4:
			if landed:   # case 10: probe hit and vy >= 0
				_land()
				play(A_SHATTER[3], false)
				_sound(SE_FUMITSUKE)
				_shake(1.0, 0.5)
				_dust3(position)
				broken_under = _stomp_floor()
				sub = 5
		5:
			if anim_finished():
				if broken_under:
					play(A_SHATTER[4], false)
					sub = 6
				else:
					_end(DECIDE_MOVE)
		6:
			_crack_below()   # state 12 sub 12 (0x82297128 case 0xc): 0x82299d10 every frame while anim 0x1f plays
			if anim_finished():
				_enter(S_FALL)

# Floor under him: 0x823c2d80 at 100 px below, message 0x207 byte 1 (stomp). Returns true when a floor was found.
func _stomp_floor() -> bool:
	var f = _floor_at(position, 100.0)
	if f == null:
		return false
	f.message(1, position)
	return true

# Floor 192 px below: message 0x207 byte 0 (cracked from above).
func _crack_below() -> bool:
	var f = _floor_at(position, 192.0, true)
	if f == null:
		return false
	f.message(0, position)
	return true

# 0x82299ec8 / 0x82299d10 search downward from his feet: the nearest intact floor whose row lies within depth px below p
# (the one he stands on counts; a broken one is skipped, so the crack search finds the next one down).
func _floor_at(p: Vector2, depth: float, stomped_too := false) -> Node:
	var best: Node = null
	var best_y := INF
	for f in fafni_floors:
		if not is_instance_valid(f):
			continue
		var r: Rect2 = f.rect()
		if p.x < r.position.x or p.x > r.end.x or r.end.y < p.y or r.position.y > p.y + depth:
			continue
		if f.state != 0 and not (stomped_too and f.state == GimmickFafniFloor.STOMPED):   # the crack ray finds a stomped floor's own quads first
			continue
		if r.position.y < best_y:
			best_y = r.position.y
			best = f
	return best

# State 13: fall to FALL_Y with the base fall formula, landing (broken = phase 2), then the head.
func _fall_step(dt: float) -> void:
	if sub == 0:
		_crack_below()   # state 13 sub 1 (0x822951a8): 0x82299d10 every frame, so every floor he falls past (within 192 px below) cracks
		# 0x822951a8 sub 1: vx = 0 and no probes (the lists were cleared, no anchor in anims 0x15), so no gravity: the vy carried from anim 0x1f
		# is moved by the capped mover (480 px/s, MEASURED 8.0 px per tick); the fall ends once object + joint 5 + (0, 32) reaches y 1968 (0x821e0198).
		vel.x = 0.0
		vel.y = maxf(vel.y, fall_v)
		if int(position.y + jp.joint_pos(5).y + LAND_PROBE_DY) >= int(FALL_Y):
			broken = true
			position.y = FALL_Y
			vel.y = 0.0
			_sound(SE_CHAKUTI)
			_shake(1.0, 0.5)
			_dust3(position)
			play(A_FALL_LAND, false)
			sub = 1
	elif sub == 1:
		vel.y = 0.0
		if anim_finished():
			play(A_FALL_STAND, true)   # loop (flags 0x62), MEASURED held 240.7 ticks
			timer = 0.0
			sub = 2
			if rocks != null and jp != null:
				rocks.spawn(position + jp.joint_pos(10), facing)   # 0x8229b018 + 0x8229b418
			_head_ev = -1
	elif sub == 2:
		if timer >= FALL_STAND_T:
			play(A_HEAD, false)
			_sound(SE_HEAD)
			sub = 3
	elif sub == 3:
		if rocks != null and jp.step != _head_ev:   # anim 0x18 step events (state 13 sub 4)
			_head_ev = jp.step
			if jp.step == 1:
				rocks.launch_floor(position + jp.joint_pos(10))
			elif jp.step == 4:
				rocks.launch_held(facing)
		if anim_finished():
			if rocks != null:
				rocks.launch_held(facing)   # sub 5: any held rock still in the mouth goes now
			_end(DECIDE_MOVE)

func _wake() -> void:
	armed = false
	_clear_bubbles()
	_enter(S_WAKE)
	boss_fight_started.emit()   # BgmPlayer switches to the boss cue (main.gd watch)

# vt+0x54 (0x82290db0): the wake event arms a 30 s clock. Who calls it is not identified (GAP).
func arm() -> void:
	armed = true
	arm_t = 0.0

# Online copy (COOP.md "What a full enemy port must replicate" 4): the skeleton's play state comes from the base (net_skeleton); the part state
# that is not in it is the OPD turn part, the leggings and their armour pools.
func net_extra() -> Array:
	return [turn_vis, leg_a_broken, leg_b_broken, armour_a, armour_b]

func net_apply_extra(a: Array) -> void:
	if a.size() < 5 or jp == null:
		return
	turn_vis = bool(a[0])
	var was := leg_a_broken
	leg_a_broken = bool(a[1])
	leg_b_broken = bool(a[2])
	if leg_a_broken and not was:   # the leggings come off here too (override frames, debris, cue)
		_leggings_off()
	elif not leg_a_broken and was:
		_init_legs()
	armour_a = float(a[3])
	armour_b = float(a[4])
	_place_sprite()

func _on_hit_alive() -> void:   # vt+0x84: a hit wakes him at once
	if state == S_ASLEEP:
		_wake()

# Beam / spit objects he spawned (the exe keeps the beam in +0xf420 and frees it with the enemy; the spit is a free object, INFERRED to vanish too).
var _shots: Array = []
var death_n := 0   # +0xf474: updates of state 11

# vt+0x88 0x82290f48: dies at once unless he is turning (state 1) or falling (state 13); then +0xf3c0 is set and the next state change is the death.
func _on_death() -> void:
	if state == S_TURN or state == S_FALL:
		death_pending = true
		return
	_on_death_now()

# Shots at the death (CONFIRMED 2026-11-13, docs "Closing pass 4"): the laser beam is stopped into its 1 s fade (0x824e16e0; it keeps hurting
# while it shrinks and follows the head, _death_step); the organ-lash tongues are left alone (no handle is kept); the state 6 companion is
# cancelled (INFERRED: whether it ends without the owner's stop flag is unread).
func _on_death_now() -> void:
	vel = Vector2.ZERO
	var keep: Array = []
	for sh in _shots:
		if not is_instance_valid(sh):
			continue
		if sh is EnemyGergothBeam:
			sh.stop()
			keep.append(sh)
		elif sh is EnemyGergothHBeam:
			sh.cancel()
	_shots = keep
	death_n = 0
	_enter(S_DEATH)
	_sound(SE_OUT_BLOOD)   # sub 0 of 0x82294a98: anim 0x19 once, blood sound 0x14d and the cry cue
	_sound(SE_CRYOUT)
	boss_music_stop.emit()   # [0x8291d9d0]+0x24 = 1
	var cue := 0x10 | (rng.randi() & 1)
	if target != null:
		SePlayer.voice(cue, target.position, target)   # the local player's FINISH voice (0x82453960); target stands in for the local player
	player_voice.emit(cue)

# State 11 sub 1 (0x82294a98): at anim step 2 dust + 0x145 + rumble; when the anim ends (once) dust + 0x14f + rumble, and the enemy is
# finished (+0x1d3 = 1; here removed = true, which brings up the boss chest). Event timing = the step counter (CONFIRMED); the body vanishing at
# the end is INFERRED (what the base does with a finished enemy).
func _death_step() -> void:
	death_n += 1
	var jok := jp != null and not jp.wx.is_empty()
	if jok:   # head of 0x82294a98: every update the laser beam is aimed along joint 10 -> joint 15, its start = mouth + 40 d0
		var d0 := (jp.joint_pos(15) - jp.joint_pos(10)).normalized()
		for sh in _shots:
			if is_instance_valid(sh) and sh is EnemyGergothBeam and not sh.dead:
				sh.position = _mouth() + d0 * DEATH_BEAM_K
				sh.dir = d0
	if sub == 0 and death_n % DEATH_BLOOD_EVERY == 0 and get_parent() != null:   # +0xf478: the mouth bleeds until the thud
		BloodEffect.emitter(get_parent(), _mouth(), 6.0, 300.0, -PI / 2.0, 0.3141593, 200.0)   # 0x822287d8: r 6, 0.1 s, 100, 300, -pi/2 +- 0.1 pi, accel 200
	var dust_at := position + (jp.joint_pos(DEATH_DUST_JOINT) if jok else Vector2.ZERO)
	if sub == 0 and jp.step >= DEATH_THUD_STEP:
		sub = 1
		_dust3(dust_at)
		_sound(SE_CHAKUTI)
		_shake(DEATH_SHAKE.x, DEATH_SHAKE.y)
	if sub == 1 and anim_finished():   # once (+0xf449): the body stays in the last pose (no removal in the exe)
		sub = 2
		_dust3(dust_at)
		_sound(SE_OUT_TAORERU)
		_shake(DEATH_END_SHAKE.x, DEATH_END_SHAKE.y)
		finished = true

# 0x8229a6a8 / 0x8229a9f8: joint 6 (leg A) and 14 (leg B) show OPD frame 0x3d / 0x3e instead of their foot sprite, 8 pieces of that frame fly off, cue
# SE_EN_YOROI_SMALL_OUT. Debris launch values INFERRED (GergothLegDebris).
func _leggings_off() -> void:
	if jp == null:
		return
	jp.frame_override = {6: 0x3d, 14: 0x3e}
	for j in [6, 14]:   # the Draw slot draws the parts [1] / [2] after the skeleton (on top of every joint sprite)
		jp.sprites[j].z_index = 1
	jp._draw_sprites()
	SePlayer.play_cue("SE_EN_YOROI_SMALL_OUT", position)
	var parent := get_parent()
	if parent == null:
		return
	var mat := OpdLoader.make_material(asset_dir)
	for k in 2:
		var fr := 0x3d + k
		var path := "%s/frames/%03d.png" % [asset_dir, fr]
		if not ResourceLoader.exists(path):
			continue
		var f = jp.frames[fr]
		var d := GergothLegDebris.new()
		d.position = position + jp.joint_pos(6 if k == 0 else 14)
		var jj := 6 if k == 0 else 14
		var ja := float(jp.wa[jj]) * TAU / 65536.0
		d.setup(load(path), Vector2(f.ox, f.oy), mat, jp.flip, rng, -ja if jp.flip else ja, k, Callable(self, "_solid"))
		parent.add_child(d)
		leg_debris += 1

func _init_legs() -> void:
	if jp != null:
		jp.frame_override = {}
		for j in [6, 14]:
			if jp.sprites.size() > j:
				jp.sprites[j].z_index = 0
	leg_a_broken = false
	leg_b_broken = false
	armour_a = max_hp * (ARMOUR_FRAC_HARD if hard else ARMOUR_FRAC)
	armour_b = armour_a
	hit_part = -1

func _break_legs() -> void:   # 0x8229a6a8 + 0x8229a9f8: both leggings come off together 
	if leg_a_broken and leg_b_broken:
		return
	leg_a_broken = true
	leg_b_broken = true
	_leggings_off()
	legs_broken.emit()

# Hit on a leg (0x8229ceb8): the attack value is halved for the formula (fixed-% hits are not), x4 once that leg's armour is
# broken, at least 1; the damage also comes off that leg's armour pool and either pool at 0 breaks both.
func _leg_damage(d_full: float, flags: int, power: float, part: int, dragon_helm: Array, berserker: Array) -> float:
	var d := d_full
	if not (flags & CvDamage.FLAG_PERCENT):
		d = CvDamage.player_hits_enemy(power * LEG_HALF, flags, def, max_hp, resist, dragon_helm, berserker, petrified)
	var is_a := part == LEG_A
	if (is_a and leg_a_broken) or (not is_a and leg_b_broken):
		d *= LEG_BROKEN_MULT
	if d > 0.0 and d < 1.0:
		d = 1.0
	if is_a and not leg_a_broken:
		armour_a -= d
	elif not is_a and not leg_b_broken:
		armour_b -= d
	if (is_a and not leg_a_broken and armour_a <= 0.0) or (not is_a and not leg_b_broken and armour_b <= 0.0):
		_break_legs()
	return d

# Player hit (0x82290dd8 path): the phase rule keeps HP at 50 % or more until the floor break. Otherwise the same as EnemyBase.receive_hit.
func receive_hit(power: float, flags := 0, dragon_helm: Array = [], berserker: Array = []) -> float:
	if removed or hp <= 0.0:
		return 0.0
	var d := CvDamage.player_hits_enemy(power, flags, def, max_hp, resist, dragon_helm, berserker, petrified)
	if hit_part == LEG_A or hit_part == LEG_B:
		d = _leg_damage(d, flags, power, hit_part, dragon_helm, berserker)
	hit_part = -1
	if not broken:   # phase rule (docs/enemies/gergoth.md): clamp after damage, 0x82290dd8 / 0x8229d354
		d = minf(d, maxf(hp - max_hp * FLOOR_HP, 0.0))
	hp = clampf(hp - d, 0.0, max_hp)
	if int(d) > 0:
		var hb := hurt_boxes()
		var at := position + Vector2(0, -40)
		if not hb.is_empty():
			at = Vector2(hb[0].get_center().x, hb[0].position.y)
		DamageNumber.spawn(get_parent(), at, int(d))
		SaveData.record_damage(int(d))   # Grimoire "Damage Dealt" (0x82248e90)
		SePlayer.play_cue(SePlayer.hit_cue(flags), at)
		var hp_at: Vector2 = hb[0].get_center() if not hb.is_empty() else at
		var hdir := Vector2(1.0 if target == null or position.x >= target.position.x else -1.0, 0.0)
		if BloodEffect.spawn(get_parent(), hp_at, hdir, flags, int(stats.get("record", {}).get("o4a", -1))) == null:   # 0x82228938 (EnemyBase.receive_hit)
			HitSpark.spawn(get_parent(), hp_at, flags)
	if hp > 0.0:
		_apply_ailments(flags)
	if hp <= 0.0:
		kill()
	else:
		_on_hit_alive()
	return d

# Boxes (vt+0x9c 0x82298250 -> attachment points 0x823cf090, docs/enemies/gergoth.md "Attack boxes"). One box per
# j_fafni.jnt2 pts8 record; every record has flags 3 = 0x40000009 (body + attack), so each box is hurt and contact
# with the same power, ATK x 1.0. Gone when dead.
func boxes() -> Array:
	if state == S_DEATH or jp == null or jp.wx.is_empty():
		return []
	if turn_vis:
		return _turn_boxes()
	var out: Array = []
	for r in jp.sk.points8:
		out.append(_pts_box(r))
	return out

func hurt_boxes() -> Array:   # every box takes hits (flags bit 3 set on all)
	return boxes()

func contact_boxes() -> Array:   # every box touches (flags bit 0 set on all)
	return boxes()

# Boxes of the OPD turn part (0x82298250, decoded from the VMX listing 2026-11-03 with tools/ghidra/vmx128.mjs; the pts8 loop runs only while the skeleton
# is visible): with the part at (X, Y) = its position: part frames 0x11..0x16 give one box (X - 48, Y - 104) .. (X + 48, Y) (`0x821f89e0` = 48, `0x821f9440` = 104);
# every other frame gives two boxes (X - 64, Y - 112) .. (X, Y) and (X, Y - 112) .. (X + 64, Y) (`0x821f8af0` = 64, `0x821f9320` = 112). All flags 0x40000009.
# The part position (0x82299a80, every update): object + (32 s, anchor contact y - object y) (`0x821f8d20` = -32 for facing 0, `0x821f8ec0` = 32 for facing 1;
# the anchor contact from 0x823cf748); the facing-1 branch's first box is (X, Y - 112) .. (X + 64, Y) = the mirror of facing 0 (listing 0x82298a90..).
const TURN_FRAMES := {"a000": [17, 18, 19, 20, 21, 22, 23, 24, 25], "a002": [50, 51, 52, 53, 54, 55, 56, 57, 58]}
const TURN_PART_X := 32.0   # 0x821f8d20 / 0x821f8ec0
func _turn_origin() -> Vector2:
	return position + Vector2(TURN_PART_X * facing, 0.0)

func _turn_boxes() -> Array:
	var o := _turn_origin()
	var k := clampi(spr.frame, 0, 8)
	var fr: int = TURN_FRAMES.get(String(spr.animation), TURN_FRAMES["a000"])[k]
	if fr >= 0x11 and fr <= 0x16:
		return [Rect2(o + Vector2(-48.0, -104.0), Vector2(96.0, 104.0))]
	return [Rect2(o + Vector2(-64.0, -112.0), Vector2(64.0, 112.0)), Rect2(o + Vector2(0.0, -112.0), Vector2(64.0, 112.0))]

# One pts8 record (8 bytes, big-endian as read by 0x823cf090): u16 angle offset, byte 2 distance from the joint,
# byte 3 width, byte 4 height (a plain height), byte 5 joint, byte 6 flags.
# CONFIRMED (0x823cf090, 2026-11-13): centre = joint + (sx cos th, sy sin th) x dist, th = joint world angle (facing negates it) + pts angle,
# half extents (width >> 1, height >> 1) x object scale (1); sx = -1 when the facing mirror XOR the joint's flags bit 3, sy = -1 for its
# flags bit 4 (jnt2 joint table byte 2 = skeleton.json flipX / flipY; none set on fafni's box joints). Not pts8 byte 4 (the old reading).
func _pts_box(r: Array) -> Rect2:
	var j := int(r[5])
	var flip: bool = jp.flip
	var jx: float = jp.joint_pos(j).x
	var a: float = -float(jp.wa[j]) if flip else float(jp.wa[j])
	var th := a * TAU / 65536.0 + float((int(r[0]) << 8) | int(r[1])) * TAU / 65536.0
	var b4 := int(r[4])
	var jf: Dictionary = jp.sk.joints[j]
	var sx := -1.0 if flip != bool(jf.get("flipX", false)) else 1.0
	var sy := -1.0 if bool(jf.get("flipY", false)) else 1.0
	var d := float(r[2])
	var cx := position.x + jx + sx * cos(th) * d
	var cy := position.y + jp.joint_pos(j).y + sy * sin(th) * d
	var hw := float(int(r[3]) >> 1)
	var hh := float(b4 >> 1)
	return Rect2(cx - hw, cy - hh, hw * 2.0, hh * 2.0)

func _reset() -> void:
	_init_legs()
	spits_n = 0
	broken = false
	broken_under = false
	armed = false
	arm_t = 0.0
	ai_last = 0
	decide_t = 0.0
	fall_v = 0.0
	air_t = 0.0
	_was_air = false
	sounds.clear()
	vel = Vector2.ZERO
	_snap_floor()
	_enter(S_ASLEEP)

# EnemyAimPoint (AIM-4): the exe position P (part +0x108[0] frame 0 has no box): the object point = position + anchor offset.
func aim_point() -> Vector2:
	return position + Vector2(0.0, _obj_off())
