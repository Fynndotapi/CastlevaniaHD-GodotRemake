# Soma (and any character through `def`, roadmap M2/05): walk / jump / crouch with pixel-exact collision against StageHit.
# Units: px and px/s, dt = 1/60. Movement values from dllSoma.dll, see docs/PLAYER_PHYSICS.md.
class_name Player extends Node2D
const DT := 1.0 / 60.0   # nominal physics step
const DT_MAX := 2.0 / 59.94   # exe main loop 0x82222c08 clamps the measured frame time to this (roadmap M1/08)
const WALK := 90.0       # px/s
const JUMP_V := -290.0   # px/s, state 0xb Enter ctrl+0x1c (overwrites the -300 of 0x830ae0d8; INFERRED, roadmap M1/06)
const GRAVITY := 580.0   # px/s^2
# jump states 0xb..0xe, jump block ctor 0x830ad490 (docs/PLAYER_PHYSICS.md "Jump behaviour", CHARACTER_PHYSICS.md "Double jump")
const CUT_TIME := 0.45   # ctrl+0x14: releasing jump before this -> state 0xe
const CUT_VY := -50.0    # ctrl+0x28: state 0xe caps the rise
const CUT_GRAVITY := 630.0  # ctrl+0x2c: state 0xe gravity
const FALL_VY := -8.0    # ctrl+0x20: rise ends (-> fall) once vy >= this
const DJ_VY := -203.0    # ctrl+0x24: double jump (state 0xc)
const DAMP_VY := -32.0   # DAT_83092218: state 0xd damps only while vy < this
const DAMP_RATE := 12.0  # DAT_830921f8: vy -= vy * 12 * dt
const DJ_HOLD := 0.05   # ctrl+0x18: state 0xc keeps vy while jump is held this long
enum Air { NONE, RISE, CUT, DOUBLE, FALL, KICK, CUT_FALL, DAMP }   # 0xb, 0xe, 0xc, 0xf, 0x16, 0x10, 0xd
const CUT_FALL_GRAVITY := 627.2   # DAT_830921ec: state 0x10 Enter 0x830ad380 (after a cut); 0x10 always lands light 0x11
# dive kick = state 0x16 (air, down + jump after the double jump), Enter 0x830adec0 / Update 0x830ae0d8
const KICK_VX := 260.0     # DAT_830921b0, digital direction (analog stick scaling not built)
const KICK_VY := 450.0     # DAT_830921b4, no gravity while kicking
const KICK_BOUNCE_HOLD := 0.5   # 0x830ae0d8: the bounce rise counts as held for 0.5 s (past CUT_TIME, so it is never cut)
const KICK_BOUNCE_VY := -300.0  # DAT_830921c0: kick hit something (obj+0x27c set by the exe hit code 0x8244b258) -> state 0xb
# slide = state 0xa (crouch + jump on solid floor), Enter 0x830acc18 / Update 0x830acd70 (CHARACTER_PHYSICS.md "Slide")
const SLIDE_SPEED := 3.0   # x base speed P+0x13c (x (1 + 0.01*Slick Boots %) P+0x18c, not built)
const SLIDE_DECEL := 6.0   # x base speed, against the slide
const SLIDE_TIME := 0.6    # s, DAT_83092284
# back-dash, shared by all characters: Enter 0x830ac838 / Update 0x830ac970 (CHARACTER_PHYSICS.md "Back-dash")
const DASH_SPEED := 3.0    # x base speed, backwards; x (1 + 0.01*Moonwalkers P+0x190, not built)
const DASH_BRAKE := 9.0    # x base speed
const DASH_TIME := 0.4     # s
const DASH_ATTACK_BRAKE := 24.0   # x base speed (DAT_830921fc): brake once a swing starts in the dash
const DASH_JUMP_AX := 12.0  # x base speed (DAT_830921f8): jump out of a dash, ax toward facing
const MAX_FALL := 480.0  # px/s
# Soma OPD animation indices (see docs/SPRITES.md; guessed from preview contact sheet)
const A_IDLE := 0
const A_WALK := 1
const A_CROUCH := 5
# Axe swing body anims: DLL anim ids 0x91/0x92/0x93 -> p_soma 54/55/56 "yoko", 68 ticks each, no recovery anim (ATTACK_AND_CANDLES.md 1c, CONFIRMED)
const A_ATTACK := 54
const A_CROUCH_ATTACK := 55
const A_ATTACK_AIR := 56
# Body box, px from the feet: the character DLL's default rect (vt+0x290, copied to +0x980..+0x98c; PLAYER_PHYSICS.md "Hitboxes", CONFIRMED). It is both the hurt
# box and the tile collision box (the mover adds it to the probe position). Per character in CharacterDef.body_box / low_box; these are Soma's.
const BODY_BOX := Rect2(-4, -40, 8, 39)
const LOW_BOX := Rect2(-4, -16, 8, 15)
# MP regeneration (COMBAT.md "MP", P::Update 0x830a7e40): base 1.0 MP/s; equipment adds 0.2*v, 1/3*v while walking
const MP_REGEN := 1.0
const A_JUMP := 11       # "suityoku" = vertical jump, 6 steps, last one held
const A_DOUBLE_JUMP := 10   # "nida" second-jump flip (CHARACTER_PHYSICS.md; DLL anim id 0x20 -> OPD mapping open)
# Hurt anims: DLL anim ids 0x32 (hit type 1) / 0x36 (flinch 0x1a) / 0x38 (hop 0x1c) -> p_soma 30 / 32 / 33 via animmap.json (table 0x830922e0, CONFIRMED), mode 0 = no loop
const A_HURT_T1 := 30
const A_HURT := 32
const A_HURT_HOP := 33
# Hit types 3 / 4 = state 0x1b (Enter 0x830a8bd0): anim 0x37 -> p_soma 31, motion mode 1 (low posture: low body box) for the same flinch time; its Update
# 0x830a8cf0 then clears the hit type and enters the crouch state 8 (0x1a's 0x830a8b68 enters idle 1). CONFIRMED (characters/soma.md step 5).
const A_HURT_LOW := 31
# Death = DLL state 0x1f (Enter 0x830a93b0, Update 0x830a9668, landing 0x830a9708; dllSoma TU, docs/PLAYER_DEATH.md): anim 0x46 -> p_soma 35
# "yarare" (mode 0, held on its last step); every character's table maps 0x46, the remap picks its own OPD anim.
const A_DEATH := 35
const DEATH_VX := 24.0        # DAT_830921fc: odd hit types away from facing, even toward it, other types 0
const DEATH_VY := -64.0       # DAT_83092220
const DEATH_GRAVITY := 78.4   # UNK_83092254
const A_SLIDE := 22    # Soma OPD 22 `sura` = his DLL anim 0x17 (flat slide; the other characters reach their own flat slide anim through soma_remap); his 0x18 = OPD 23 is the steep-downhill slope anim (SLOPE_SLIDE_ANIM)
## Slope slide anim (characters/soma.md "Slope slide", FACTS): DLL anim id of the steep-downhill slide per character key (Soma 0x18 = OPD 23, Julius 0x1b = OPD 29, Yoko 0x1b = OPD 21, Maria 0x1b);
## Jonathan, Charlotte, Shanoa, Alucard, Richter, Simon, Fuma have no switch in their slide Update.
const SLOPE_SLIDE_ANIM := {"Soma": 0x18, "Julius": 0x1b, "Yoko": 0x1b, "Maria": 0x1b}
const SLOPE_LIMIT := PI * 0.125   # 0.125 x obj+0x2c8 (= pi)
# landing states 0x11..0x14, picked by state 0xf Update 0x830ad220 (PLAYER_AUDIT.md rows 20, 21, 30, 35; CONFIRMED)
const LAND_MID_VY := 200.0    # DAT_830921e4: vy at touch-down >= this -> 0x12
const LAND_HARD_VY := 400.0   # DAT_830921e8: >= this -> hard landing 0x13 / 0x14
const LAND_FAST_VX := 135.0   # 1.5 x walk: |vx| above -> 0x14
const LAND_BRAKE := 480.0     # 0x13 brake, px/s^2 (0x830ae630)
const LAND_BRAKE_FAST := 960.0   # 0x14 brake (0x830ae918)
const LAND_LOCK := 21.0 / 60.0   # 0x13 ends with anim 0x26 (21 ticks)
const LAND_LOCK_FAST := 36.0 / 60.0   # 0x14 ends with anim 0x27 "kaitenn" (36 ticks)
const KICK_LAND_LIGHT := 0.1  # dive kick shorter than this lands in 0x11
const KICK_LAND_MID := 0.15   # shorter than this -> 0x12, else 0x13 / 0x14
# landing anims: DLL anim ids 0x23 / 0x25 / 0x26 / 0x27 -> p_soma 19 / 12 / 13 / 36 via animmap.json
const A_LAND := 19
const A_LAND_MID := 12
const A_LAND_HARD := 13
const A_LAND_ROLL := 36
# DLL anim 0x22, CONFIRMED (title-update dllSoma; dllFuma the same): written by the 0xb -> 0xd change 0x830ad6c8, the 0xe -> 0x10 change
# 0x830ad790 and every 0xf Update (0x830ad128), each only while no attack request runs (obj+0x260 == 6). The 0xd Enter (0x830a2a90,
# dllFuma 0x836493e0) and Update write no anim, and 0xc -> 0xd is a plain ChangeState: after a double jump anim 0x20 keeps running in 0xd.
const A_FALL := 9
const A_JUMP_WALK := 8    # DLL anim 0x1f: state 0xb Enter 0x830ad788 with a direction / velocity (else 0x1c = A_JUMP)
const A_KICK := 40        # DLL anim 0x2d (straight down), animmap Soma[0x2d] = OPD 40 (Enter 0x830adec0)
const A_KICK_ANGLED := 39 # DLL anim 0x2e (angled), animmap Soma[0x2e] = OPD 39
const A_BACKDASH := 21    # DLL anim 0x2a (back-dash Enter 0x830ac838 writes obj+0x248 = 0x2a, CONFIRMED); animmap Soma[0x2a] = OPD 21, plays once. (0xe9/0xea = OPD 85/86 are a different state)
const A_TURN := 3        # DLL anim 0x11, state 5 (0x830ab7d0), 26 ticks, cancellable
const TURN_TIME := 26.0 / 60.0

var hit: StageHit
var vel := Vector2.ZERO
var fx := 0.0            # sub-pixel position of feet (bottom centre)
var fy := 0.0
var on_ground := false
var facing := 1
var crouching := false
var down_held := false
var down_input := false   # real down input (down_held is forced during a crouch swing)
var spr := AnimatedSprite2D.new()
var cur_anim := ""
var jump_held := false
var air := Air.NONE
var air_t := 0.0         # time in the current jump state (obj+0x238)
# In water (live Xenia log 2026-10-24, docs/gimmicks/sluice.md "Soma in water"): DLL flag +0x2d4. Walk 45 (half), falling speed halved on entry and capped 240,
# gravity about half (held jump rises ~140 px vs 72), jump impulses unchanged, air jump repeatable (0x830aba30), dive kick refused (0x830ab978).
# Flag writer read 2026-11-15 (0x82446ad8 -> DLL vt+0x1b4 -> 0x823c2340): the probe point is the body-box centre (0x82448730), tile water (bit 0x08) or a sluiceWater volume; run speed halving untested (walk only).
const WATER_MAX_FALL := 240.0
const WATER_GRAVITY := 0.5
var in_water_at: Callable = Callable()   # stage hook: point -> bool (GimmickSluiceWater.is_water)
var water := false
var air_jump_used := false   # obj+0x256, cleared on landing
var gravity := GRAVITY   # P+0x15c
var slide_t := -1.0      # >= 0 while sliding
var slide_vx := 0.0
var drop_y := -1         # feet row of the one-way platform being dropped through (obj+0x30c); its tiles are ignored
var kick_vx := 0.0
var dash_t := -1.0       # >= 0 while back-dashing
var dash_vx := 0.0
var dash_held := false
var script_dash := false
var kick_bounced := false   # obj+0x27c; set by kick_hit()
var rise_hold := 0.0     # state 0xb treats jump as held while air_t < this (kick bounce 0.5 s)
var jump_walk := false   # 0xb entered with a direction / vx (anim 0x1f)
var turn_t := 0.0        # > 0 while the turn anim (state 5) runs
var land := 0           # landing state 0x11..0x14, 0 = none
var land_t := 0.0
var land_len := 0.0      # lock (0x13/0x14) or anim length (0x11/0x12)
var land_vx := 0.0       # 0x13/0x14 keep vx and brake it
var air_mvx := 0.0       # air vx P+0x150, px/s (air control 0x830ab2e8)
var air_ax := 0.0        # air ax P+0x158 (back-dash jump), cleared when vx reaches 0
var air_vx := 0.0        # horizontal speed of the last airborne frame, px/s

func kick_hit() -> void:   # call when the dive kick's attack box hits a target (exe 0x8244b258 -> vt+0x1d4(1))
	if air == Air.KICK:
		kick_bounced = true
		kick_hits = mini(kick_hits + 1, 100)
var variant := 0
## Comrade panel portrait (HUD.md): the "bust up" frame of this character's sprite set; the HUD reads bust_dir / bust_frame by name.
var bust_dir: String:
	get:
		return def.sprite_dir if def != null else "res://assets/soma"
var bust_frame: int:
	get:
		return def.bust_frame if def != null else 424
## HUD portrait g_faceNN: the character id - 1 (HUD.md); the HUD reads it by name.
var face_id: int:
	get:
		return maxi(def.char_id - 1, 0) if def != null else 0
# scripted input for --selftest (dir, jump, down)
var script_in := Vector3.ZERO
var use_script := false
var hp := 300.0          # player_default.def Soma (COMBAT.md table)
var max_hp := 300.0
var con := 5.0           # CON -> DEF = 0.5*CON
var mnd := 5.0
var lck := 5.0           # player_default Soma LCK (COMBAT.md table; label INFERRED); block roll and drops
var equip_def := 0.0     # 0x8245aa88: weapons (rec+0x20, both hands) + armour (rec+0x3c); EquipStats.fold "def"
var con_bonus := 0.0     # armour o32 / o34 / o36 -> vt+0x314 / 0x318 / 0x31c (bonus half of CON, MND, LCK)
var mnd_bonus := 0.0
var lck_bonus := 0.0
var hurt_anim := 32      # OPD anim of the running flinch (A_HURT; type 1 -> A_HURT_T1)
var hurt_t := 0.0       # remaining flinch lock (player_damage.gd)
var hurt_low := false   # the running flinch is state 0x1b (hit types 3 / 4): low posture
var in_maiden := false     # DLL +0x2c (vt+0x3b0 / 0x3b4): inside an iron maiden: not drawn (0x824476b8), no damage (0x8244bf10 returns -1), not targeted (gimmick_iron_maiden.gd)
var held_by: Node = null # host +0x97c: held by an enemy (Succubus kiss, 0x82449328: DLL state 0x20, input lock vt+0x218(1)); no input / motion until released (0x824493f0)
var look_up_t := 0.0     # time in state 0x21 (obj+0x238): the PROVOC voice fires once at CharacterDef.look_up_voice_time
var look_up := false     # DLL state 0x21 (shared core Enter 0x8325e8c8 in dllShanoa): idle with Up held, anim id 6; Up released -> idle
var script_up := false   # tests / scripts: Up held
var vacuum := false      # DLL state 0x1d: caught by Persephone's vacuum (host 0x8244b018 sends hit type 0xd, enemies/pros.md "Suction"); no input / motion
var vacuum_hold := false # state 0x1d Update: the host's 0xd of the last frame is cleared first, so the player leaves one update after the last catch
var held_hit_t := 0.0    # state 0x20: a hit while held plays anim 0x32 for 0.2 s (timer state +0x14), then 0xfc again
var possessed_by: Node = null   # host +0x93c: an Imp controls this player (docs/enemies/imp.md, state 6 sub 5/6); cleared by the Imp
var ailments: PlayerAilments = null   # poison / curse / stone (docs/PLAYER_AILMENTS.md), host bits behind DLL vt+0x140 / 0x148
var _forcing_input := false
var pull_acc := Vector2.ZERO    # host +0x9d8 / +0x9dc: summed message 0x205 vectors (Gergoth's vacuum), added to the position once per frame by 0x82458448 and cleared
var forced_dir := 0             # host +0x940 forced left / right input bit (control object 0x822e9f58): -1 / +1 replaces the stick x, 0 = none
# --- hurt: state 0x1c knockback hop (Enter 0x830a8c08, velocity 0x830ab498, Update 0x830a8cc8; launch dllSoma) ---
var knock := false       # in state 0x1c: no control until landing
var knock_vx := 0.0
var knock_field := 0.0   # object +0x18 (0x825bd588 = 0; written only by the body box-1 weapon attack 0x8244a450): read by the guard reactions that rescale a velocity (AL-P2-4, shield.md "Own handlers")

func knockback(hit_type: int) -> void:   # hit types 5..10 only; others do nothing (FUN_830ab498 returns)
	if hit_type < 5 or hit_type > 10:
		return
	var v := 128.0 if hit_type <= 6 else 96.0   # DAT_83092224 / DAT_8309221c
	vel.y = -128.0 if hit_type <= 6 else -64.0   # DAT_83092228 / DAT_83092220
	# odd types: away from facing; even: toward facing (obj+0x250 == 0 is +x = our facing 1)
	knock_vx = (-v if hit_type % 2 == 1 else v) * facing
	knock = true
	slide_t = -1.0; dash_t = -1.0
	on_ground = false
	_air(Air.FALL)
	gravity = GRAVITY   # Enter leaves P+0x15c as it was (INFERRED: the normal 580)
# --- end hurt ---
var dead := false        # DLL vt+0x9c: P+0x134 != 0 (set when HP drops below 1, 0x830a8378)
var down := false        # DLL vt+0xa0: P+0x134 == 2, the death hop has landed (co-op grave / skeleton timer starts here, COOP.md)
var death_vx := 0.0

# State 0x1f Enter 0x830a93b0. The hurt check every state runs first (0x830ab1b0) sends a dead player here instead of a hurt state.
func die(hit_type: int) -> void:
	# grounded in a motion-mode-1 state (crouch 8, slide 0xa, hard landing 0x13 / 0x14) and obj+0x254 clear (INFERRED: always): no hop
	var still := on_ground and (crouching or slide_t >= 0.0 or hard_landing())
	if stone:   # state 0x1f Enter: event 6 off (the dust of the break), the stone anim clock is released
		StoneDust.burst(self, true)
		spr.speed_scale = 1.0
	if ailments != null:   # AIL-3: the three ailment bits are cleared silently at death (P+0x130 = 0)
		ailments.clear_at_death()
	dead = true
	down = false
	hurt_t = 0.0
	knock = false; knock_vx = 0.0
	slide_t = -1.0; dash_t = -1.0; land = 0
	air_ax = 0.0; air_mvx = 0.0
	if attack != null:
		attack.cancel()
	if soul != null:
		soul.cancel()
	spr.modulate.a = 1.0
	death_vx = 0.0
	if hit_type >= 1 and hit_type <= 12:   # obj+0x2b4 switch: odd 1..0xb away from facing (obj+0x250 == 0 is +x), even 2..0xc toward it
		death_vx = DEATH_VX * (-facing if hit_type % 2 == 1 else facing)
	if still:
		death_vx = 0.0
		vel = Vector2.ZERO
	else:   # P+0x134 = 3: velocity (vx, -64), acceleration (0, 78.4)
		vel = Vector2(death_vx, DEATH_VY)
		gravity = DEATH_GRAVITY
		on_ground = false
		air = Air.FALL
		air_t = 0.0

# State 0x1f Update 0x830a9668: no control; once vy >= 0 on the ground, 0x830a9708 zeroes the velocity and sets P+0x134 = 2 (down).
func _dead_step(dt: float) -> void:
	var x := int(floor(fx))
	var y := int(floor(fy))
	if not down:
		var target := fx + death_vx * dt
		while int(floor(target)) != x:
			var nx := x + (1 if target > x else -1)
			if _blocked(nx, y):
				target = x; death_vx = 0.0
				break
			x = nx
		fx = target
		if on_ground and not _floor_below(x, y, true):
			on_ground = false
		if not on_ground:
			var ty := fy + vel.y * dt
			vel.y = minf(vel.y + gravity * dt, MAX_FALL)
			var ny := y
			while int(floor(ty)) != ny:
				if ty > ny:
					ny += 1
					if _floor_below(x, ny, true):
						on_ground = true; ty = ny
						break
				else:
					if _blocked(x, ny - 1):
						vel.y = 0.0; ty = ny
						break
					ny -= 1
			y = ny
			fy = ty
		if on_ground and vel.y >= 0.0:
			down = true
			vel = Vector2.ZERO
			death_vx = 0.0
			fy = float(y)
	position = Vector2(x, y)
	_play("a%03d" % A_DEATH)
	_place_sprite()
var save: SaveData = SaveData.new()   # this player's save (docs/SAVE.md); main.gd sets SaveData.current() for the local player
var gold: int:                        # save +0x348c (block +0x2474), clamp 0..99 999 999
	get: return save.gold()
	set(v): save.set_gold(v)
var mp := 100.0          # stand-in Soma start values (COMBAT.md table); equipment/save not built
var max_mp := 100.0
var mp_recovery := 0.0   # GetStat 0x1f (scales heart pickups only, NOT the per-second regen)
var mp_regen_equip := 0.0    # block[1] of the equipment regen (Sage Ring 1, Chaos Ring / Robe Decollete 2 each) -> x0.2 MP/s
var mp_regen_walk := 0.0     # block[3] -> x1/3 MP/s while walking
var equip_stat := {}         # EquipStats.fold(worn armour)["stat"]: effect type t -> value (EQUIPMENT_EFFECTS.md 3); set by apply_equip
var hp_regen_equip := 0.0    # block[0] (t 7) -> x0.2 HP/s (no item has it)
var enchant_stat := {}       # Soma's enchant soul (SomaSouls.enchant_stats(): S+0x50 / 54 resist, 0x60 / 0x64 regen, 0x70 Succubus, 0x74 Mimic), added by apply_equip (SO-P1..P4)
var succubus_heal := 0.0     # P+0xb6c: HP per damaging hit (message 0x114, 0x82460b38)
var hurt_coins := 0          # P+0xb70: coins dropped on every hurt (0x82452df0)
var _last_fold := {}
var hp_regen_walk := 0.0     # block[2] (t 9, Healing Mail 1) -> x1/3 HP/s while walking
var kick_hits := 0           # obj+0x258: kick hits since leaving the ground (cap 100), Combo Boots
var astral_ring := false     # GetStat 0x0f: 'MP' is HP-1 and costs are paid in HP, never below 1 HP
var moving := false          # obj+0x2ed: walk state and x changed this frame
var exe_state := 1          # DLL state vt+0x3c0 (+0x23c) of the shared ground / air states, tracked by _track_exe_state (diffusionFloor reads it, docs/gimmicks/diffusionFloor.md pass 2)
var exe_prev_state := 0     # vt+0x3c4 (+0x240): the state before the current one
var _exe_t := 0.0           # time in the current exe state
var walk_dir := 0           # walking state held (state 0x3c0 = 2 / 3 / 0x15 in the exe) even when a wall blocks x: the PushBox push sender 0x82458d18 reads it (gimmick_push_box.gd)
var damage: PlayerDamage
var attack: CharacterAttack   # optional weapon swing (X / Y); while swinging, the player stands still (state 0x25 is ground-only)
var soul: CharacterSpells   # optional B-button casts (souls, dark magic, ...): cast state stand 0x17 / air overlay 0x19 with a spell kind

var def: CharacterDef = null   # character data (roadmap M2/05, CHARACTERS.md "Godot"); the kit's def is set before _ready; a bare Player (tests, tools) gets soma.tres there
var _remap := {}               # Soma OPD anim name -> this character's (CharacterDef.soma_remap)
var _colour_off := {}         # own OPD names drawn with palette row 0 (CharacterDef.colour_off_opds)
var _colour_shown := true     # the running anim uses the colour (DLL vt+0x3a0)
var skill: CharacterSkill = null   # RB personal skill that owns the frame while busy (Alucard's Mist)
var guard_shield: Node = null   # SH-O1: a raised shield (AlucardShield) the damage entry asks for guard_rect() before the body query

func _casting() -> bool:
	return soul != null and soul.casting

func _swinging() -> bool:   # weapon swing or soul cast: the attack states 0x17 / 0x18 / 0x19
	return (attack != null and attack.attacking) or _casting()

func _ready() -> void:
	if def == null:
		def = load("res://characters/soma/soma.tres") as CharacterDef
	var dir := def.sprite_dir
	_remap = def.soma_remap()
	_colour_off = def.colour_off_opds()
	hp = def.hp; max_hp = def.hp; mp = def.mp; max_mp = def.mp
	con = def.con; mnd = def.mnd; lck = def.lck
	var sf := OpdLoader.load_object(dir, def.use_pivot, def.sprite_origin)
	spr.sprite_frames = sf
	spr.material = OpdLoader.make_material(dir)
	spr.centered = false
	add_child(spr)
	spr.frame_changed.connect(_place_sprite)
	spr.animation_changed.connect(_place_sprite)
	_play("a%03d" % A_IDLE)
	ailments = PlayerAilments.new()
	ailments.setup(self)
	add_child(ailments)

## Puts the playing anim at `ticks` OPD ticks from its start (clamped to the last frame).
func _seek_ticks(ticks: float) -> void:
	var n: StringName = spr.animation
	var left := ticks
	var count: int = spr.sprite_frames.get_frame_count(n)
	for i in count:
		var d: float = spr.sprite_frames.get_frame_duration(n, i)
		if left < d or i == count - 1:
			spr.set_frame_and_progress(i, clampf(left / d, 0.0, 1.0) if d > 0.0 else 0.0)
			return
		left -= d

# Colour variant 0-7 (palette rows 0-7 of the character's .col; CharacterDef "Colour variants"): host +0x58, set at the player spawn 0x8247b9d0
# from the character select (solo: save byte 0x42e0 + char id) or the lobby entry byte +2; Axe Armor is forced to 0.
func set_variant(n: int) -> void:
	variant = posmod(n, CharacterDef.COLOURS)
	if def != null and def.char_id == CharacterDef.AXE_ARMOR_ID:
		variant = 0
	_apply_colour()

func _apply_colour() -> void:   # 0x82449c30: sprite +0x54 = host +0x58 when vt+0x3a0(anim), else 0
	var m := spr.material as ShaderMaterial
	if m != null:
		m.set_shader_parameter("palette_offset", variant if _colour_shown else 0)

func _set_colour_shown(on: bool) -> void:
	if on != _colour_shown:
		_colour_shown = on
		_apply_colour()

func _play(n: String, raw := false) -> void:   # raw: a name of this character's own OPD (not remapped)
	if raw and not _remap.is_empty():   # Soma's table is the identity (empty remap): raw and remapped names are the same anim, one path
		if cur_anim == "!" + n:
			return
		cur_anim = "!" + n
		spr.sprite_frames.set_animation_loop(n, not (attack != null and n in attack.body_names()) and not (soul != null and n == soul.body_anim()))
		_set_colour_shown(not _colour_off.has(n))
		spr.play(n)
		return
	if cur_anim == n:
		return
	cur_anim = n
	var loop := not (attack != null and n in attack.body_names()) and not n in CharacterSpells.cast_anim_names() and not n in ["a%03d" % A_JUMP, "a%03d" % A_DOUBLE_JUMP, "a%03d" % A_ATTACK, "a%03d" % A_CROUCH_ATTACK, "a%03d" % A_ATTACK_AIR, "a%03d" % A_HURT, "a%03d" % A_HURT_T1, "a%03d" % A_HURT_HOP, "a%03d" % A_DEATH, "a%03d" % A_LAND, "a%03d" % A_LAND_MID, "a%03d" % A_LAND_HARD, "a%03d" % A_LAND_ROLL, "a%03d" % A_TURN, "a%03d" % A_JUMP_WALK, "a%03d" % A_BACKDASH]
	# Double jump (DLL 0x20) and fall (0x22) loop or hold by this character's own table mode (2 = loop, else play once and hold).
	# Soma and every other character have mode 0 for both except Fuma's spin (0x20 mode 2); the fall used to loop for all of them.
	if def != null and not _remap.is_empty():
		if n == "a%03d" % A_DOUBLE_JUMP:
			loop = def.mode_of(0x20) == 2
		elif n == "a%03d" % A_FALL:
			loop = def.mode_of(0x22) == 2
	n = _remap.get(n, n)
	spr.sprite_frames.set_animation_loop(n, loop)
	_set_colour_shown(not _colour_off.has(n))
	spr.play(n)

## Host floor angle 0x824553f0 (obj+0x50): floor pushes (0x823c2d80) at (x + rect x1, feet + rect y2 + 1) and (x + rect x2, same y) of the standing rect,
## dh = (-push right) - (-push left) (> 0 = the floor is higher on the right), atan2(dh, x2 - x1), 0 when |dh| > 2 (x2 - x1) (a step).
func floor_angle() -> float:
	if hit == null:
		return 0.0
	var r := _stand_box()
	var y := int(position.y + r.end.y + 1.0)
	var pl := hit.floor_ofs(int(position.x + r.position.x), y)
	var pr := hit.floor_ofs(int(position.x + r.end.x), y)
	var dh := float((-pr) - (-pl))
	var w := r.end.x - r.position.x
	if absf(dh) > 2.0 * w:
		return 0.0
	return atan2(dh, w)

## Slide Update anim pick (every update): the slope anim while the floor falls away in the facing direction by more than pi/8, else the flat slide anim.
func slope_slide() -> bool:
	if def == null or not SLOPE_SLIDE_ANIM.has(def.key):
		return false
	var ang := floor_angle()
	return ang <= -SLOPE_LIMIT if facing > 0 else ang >= SLOPE_LIMIT

func _play_slide_anim() -> void:
	if slope_slide():
		_play_dll(int(SLOPE_SLIDE_ANIM[def.key]))
	else:
		_play("a%03d" % A_SLIDE)

# DLL vt+0x254: true only for Shanoa (dllShanoa 0x832514b0: current state obj+0x23c == 0x21), 0 for every other character: the
# player an enemy glyph (Aliorumnas's spell object 0x82230150) flies to.
func absorbs_glyphs() -> bool:
	return look_up and def != null and def.key == "Shanoa"

# Plays a DLL anim id through this character's table (animmap.json); mode 2 loops, others play once and hold.
func _play_dll(id: int) -> void:
	var d: CharacterDef = def
	var o := d.opd_of(id) if d != null else -1
	if o < 0 and d == null:
		var m: Array = CharacterDef.animmap().get("Soma", {}).get("map", [])
		o = int(m[id][0]) if id < m.size() and m[id] != null else -1
	if o < 0:
		return
	var n := "a%03d" % o
	if cur_anim == "#" + n:
		return
	cur_anim = "#" + n
	spr.sprite_frames.set_animation_loop(n, (d.mode_of(id) if d != null else 0) == 2)
	_set_colour_shown(d.colour_on(id) if d != null else not (id >= 0x40 and id <= 0x45))
	spr.play(n)

func _air(s: Air) -> void:   # ChangeState for the jump family
	air = s
	air_t = 0.0
	rise_hold = 0.0
	if s == Air.RISE or s == Air.DOUBLE:
		gravity = GRAVITY

func _land(vy: float) -> void:   # touch-down: state 0xf Update 0x830ad220 picks the landing state, FUN_830aba10
	SePlayer.play(0xe, position)   # SE_PL_LANDING: INFERRED (the DLL only queues landing effect type 1, 0x830ad068; host consumer not found)
	var st := 0x11
	if knock:   # 0x1c landing 0x830a8cc8: vx kept, 0x13 (0x12 if vt+0xa8: not built)
		st = 0x13
	elif air == Air.CUT_FALL:   # 0x10 Update 0x830ad3d0
		st = 0x11
	elif air == Air.KICK:   # 0x830ae0d8: by kick time
		st = 0x11 if air_t < KICK_LAND_LIGHT else (0x12 if air_t < KICK_LAND_MID else (0x13 if abs(air_vx) <= LAND_FAST_VX else 0x14))
	elif vy >= LAND_HARD_VY:
		st = 0x13 if abs(air_vx) <= LAND_FAST_VX else 0x14
	elif vy >= LAND_MID_VY:
		st = 0x12
	_set_land(st, knock_vx if knock else air_vx)
	air_ax = 0.0; air_mvx = 0.0
	air = Air.NONE
	air_jump_used = false
	gravity = GRAVITY
	drop_y = -1

func _set_land(st: int, vx: float) -> void:
	land = st
	land_t = 0.0
	land_vx = vx if st >= 0x13 else 0.0   # 0x11/0x12 zero vx and vy
	if st == 0x13:
		land_len = LAND_LOCK
	elif st == 0x14:
		land_len = LAND_LOCK_FAST
	if st == 0x13 or st == 0x14:
		_dust_start(st)   # Enters 0x830ae700 / 0x830ae9b8: effect event 0xc param 0 -> dust kind 5 / 6
	else:
		land_len = _anim_len("a%03d" % (A_LAND if st == 0x11 else A_LAND_MID))

func _anim_len(n: String) -> float:
	n = _remap.get(n, n)
	var sf := spr.sprite_frames
	if sf == null or not sf.has_animation(n) or sf.get_animation_speed(n) <= 0.0:
		return 0.0
	var t := 0.0
	for i in sf.get_frame_count(n):
		t += sf.get_frame_duration(n, i)
	return t / sf.get_animation_speed(n)

# Length in s of a DLL anim id through this character's table (the host's anim-ended flag, PLAYER_PHYSICS.md "Anim end -> state change"); fallback when unknown.
func _dll_len(id: int, fallback := 0.0) -> float:
	var o := def.opd_of(id) if def != null else -1
	if o < 0 and def == null:
		var m: Array = CharacterDef.animmap().get("Soma", {}).get("map", [])
		o = int(m[id][0]) if id < m.size() and m[id] != null else -1
	var sf := spr.sprite_frames if spr != null else null
	var n := "a%03d" % o
	if o < 0 or sf == null or not sf.has_animation(n) or sf.get_animation_speed(n) <= 0.0:
		return fallback
	var t := 0.0
	for i in sf.get_frame_count(n):
		t += sf.get_frame_duration(n, i)
	return t / sf.get_animation_speed(n)

# Walk stop (state 4, anim 0xd) and crouch in / out (states 7 / 9, anims 0x14 / 0x16): timers of the one-shot anims, run by the anim-end handlers
# (slot 2: 4 -> 1, 7 -> 8, 9 -> 1). They sit beside exe_state (which keeps reporting 1 / 8 for diffusionFloor).
var _stop_t := 0.0      # > 0: state 4 running
var _cin_t := 0.0       # > 0: state 7 running
var _cout_t := 0.0      # > 0: state 9 running
var _was_walk := false
var _was_crouch := false

func _ground_posture_anims(crouch_now: bool, walk_now: bool, free: bool, dir: int) -> void:
	var dt := get_physics_process_delta_time()
	if free and not walk_now and _was_walk and not crouch_now:
		_stop_t = _dll_len(0xd)
	if free and crouch_now and not _was_crouch:
		_cin_t = _dll_len(0x14)
		_cout_t = 0.0
		_stop_t = 0.0
	if free and not crouch_now and _was_crouch:
		_cout_t = _dll_len(0x16)
		_cin_t = 0.0
	if not free or not on_ground:   # hurt, swing, jump, landing... leave the one-shots (a state change)
		_stop_t = 0.0
		_cin_t = 0.0
		_cout_t = 0.0
	if crouch_now:
		_cout_t = 0.0
	else:
		_cin_t = 0.0
	if walk_now or dir != 0:   # a direction goes back to walk start (4 -> 2) / leaves stand up
		_stop_t = 0.0
		_cout_t = 0.0
	_was_walk = walk_now
	_was_crouch = crouch_now
	_stop_t = maxf(_stop_t - dt, 0.0)
	_cin_t = maxf(_cin_t - dt, 0.0)
	_cout_t = maxf(_cout_t - dt, 0.0)

## PB-2b (piercing-beam.md): the beam origin takes the body-centre-x / feet point (0x82448998) instead of the body centre while the DLL state is 7 crouch-in, 8 crouch, 0xa slide,
## 0x13 heavy landing (vy >= 400, |vx| <= 135), 0x18 crouching swing / cast or 0x1b crouching hurt. Not in the list: crouch walk 0x15, stand-up 9, 0x14 / 0x11 / 0x12 landings, Bound Spells' 0x26.
func beam_feet_state() -> bool:
	if crouching or land == 0x13:   # `crouching` = states 7 / 8 / 0xa (slide included)
		return true
	if attack != null and attack.attacking and attack.crouch:
		return true
	return hurt_t > 0.0 and hurt_low

## PB-2b: x of the feet point = the body box centre x, y = the feet (position).
func beam_feet_point() -> Vector2:
	return Vector2(body_rect().get_center().x, position.y)

## BA-L1: art touch-down landing SE (DLL 0x8337ce10 / 0x8313d118, heavy 0): floor kind obj+0x2d8 = 3 when standing and the feet point is water
## (host 0x8244db98) -> SE_PL_LAND_4 (0xb), else 0 -> SE_PL_LAND_1 (8). The heavy SE_PL_LANDING (0xe) is out of water only; the arts push heavy 0.
func art_landing_se() -> int:
	if on_ground and in_water_at.is_valid() and in_water_at.call(beam_feet_point()):
		return 0xb
	return 8

func hard_landing() -> bool:   # 0x13 / 0x14: locked squat
	return land >= 0x13

# --- body / attack boxes (PLAYER_PHYSICS.md "Hitboxes", CONFIRMED): OPD box 0 = body, box 1 = attack; frames without boxes use the default rect ---
func _frame_boxes() -> Array:
	return HitCheck.frame_boxes(spr.sprite_frames, spr.animation, spr.frame)

func _world_box(b: Dictionary) -> Rect2:
	return SpriteFlip.box(b, position, facing < 0)

func _air_swing() -> bool:   # while the air attack overlay 0x19 runs, double jump and dive kick are blocked (obj+0x260 != 6)
	return (attack != null and attack.attacking and attack.air) or (_casting() and soul.cast_air)

# Enemy target point (+0x60, written each frame by 0x82448730): player position + centre of the default body rect copied to
# +0x980..+0x98c ((l+r)/2, (t+b)/2, const 2.0 at 0x821f8940): standing 20.5 px above the feet, low posture 8.5 (CONFIRMED).
func target_point() -> Vector2:
	return position + _posture_box().get_center() + draw_offset

func body_rect() -> Rect2:
	var bs := _frame_boxes()
	if bs.size() > 0:
		return _world_box(bs[0])
	var r := _posture_box()
	return Rect2(position + r.position, r.size)

# Motion mode 1 (obj+0x134 == 1, vt+0x28c): crouch 7/8, crouch attack 0x18, slide 0xa, hurt 0x1b, hard landing 0x13/0x14. Read by the body rect and by
# the hit-type resolver 0x8244c6f8 (a non-strong hit in mode 1 is type 3 / 4 = state 0x1b).
func low_posture() -> bool:
	return crouching or hard_landing() or (hurt_t > 0.0 and hurt_low) or (skill != null and skill.low_posture())

# Default body rect for the current posture; low posture: crouch 7/8, crouch attack 0x18, slide 0xa, hurt 0x1b, hard landing 0x13/0x14 (motion mode 1, obj+0x134 == 1).
func _posture_box() -> Rect2:
	var low := low_posture()
	if def == null:
		return LOW_BOX if low else BODY_BOX
	return def.low_box if low else def.body_box

# Tile collision box, px from the feet. Same rect as the body box; slide counts as low posture (crouching includes slide_t >= 0).
# How the game applies the x edges to the floor / wall probes is not read yet (M1/64), so the edges are probed as x1, centre, x2 (INFERRED).
func col_box() -> Rect2:
	return _posture_box()

func attack_rect() -> Variant:   # OPD box 1 (slide / dive kick frames); null without one. Dive kick damage: _kick_touches()
	var bs := _frame_boxes()
	return _world_box(bs[1]) if bs.size() > 1 else null

# Dive kick hit (exe 0x8244b258: attack box vs target, sets obj+0x27c): the kick's attack box (OPD box 1 of anim 40 / 39) overlaps an enemy
# hurt box or a candle. Which target classes count (hit-flag 0x18 test) is INFERRED: enemies and candles. Damage: kick_power(), flags KICK_FLAGS,
# re-hit 0.1 s per target (attack info 0x830a63d0, CHARACTER_PHYSICS.md "Dive kick"); every overlapped target is hit, the first hit bounces.
const KICK_FLAGS := 0x40 | 0x20000   # attack-info element bit 1 -> table 0x821ca1e4[1] = 0x40; out[5] = 0x32 != 0 adds 0x20000 (like a weapon's rec+0x0c)
## Fuma's double-jump spin (dllFuma vt+0x3e4 filter 0x83641238: anim id 0x20 = OPD 7 "jump 2", frames with a 32x32 box 1): attack info power = int(STR) + 1
## (CONFIRMED: f1 is the host's STR, 0x82452658 = vt+0x30c + vt+0x2c4, host call 0x8244a450 line `Function_82452658; vt+0x3e4`; NOT the kick power), re-hit 0.1668 s
## (CONFIRMED constant). V 2026-10-28: Fuma's jump does damage.
const SPIN_REHIT := 0.1668
const KICK_REHIT := 0.1              # DAT_83092230, attack-info out[2]

func kick_power() -> float:   # 0x830a63d0: int((1 + 0.01 k) x (0.25 STR + 1)), k = s3 + s4 x kick hits (kick_equip_mult)
	return float(int(kick_equip_mult() * (0.25 * attack.strength + 1.0)))

func spin_power() -> float:   # 0x83641238: (int) f1 + 1, f1 = STR
	return float(int(attack.strength)) + 1.0

func _kick_touches(power := -1.0, rehit := KICK_REHIT) -> bool:   # the shared target walk (CharacterAttack.hit_targets): the contact is the bounce (0x8244b258)
	var a = attack_rect()
	if a == null or attack == null:
		return false
	return attack.hit_targets([a], {}, kick_power() if power < 0.0 else power, KICK_FLAGS, attack.rehit, rehit, true)

# --- MP (COMBAT.md "MP: cost, regeneration"): vt+0x90 / vt+0x94 ---
func mp_available() -> float:
	return maxf(hp - 1.0, 0.0) if astral_ring else mp

func spend_mp(c: float) -> void:   # accepted attack: cost is taken at once
	if dead:
		return
	if astral_ring:
		hp = maxf(hp - c, 1.0)
	else:
		mp = clampf(mp - c, 0.0, max_mp)

func _regen_mp(dt: float) -> void:   # every frame while alive, no delay: MP += (1.0 + 0.2*b1 + (walking ? b3/3 : 0)) * dt, clamp 0..max
	if dead:
		return
	mp = clampf(mp + (MP_REGEN + mp_regen_equip * 0.2 + (mp_regen_walk / 3.0 if moving else 0.0)) * dt, 0.0, max_mp)

func _regen_hp(dt: float) -> void:   # P::Update 0x830a8228: HP += (S+0x28 base 0 + 0.2*b0 + (walking ? b2/3 : 0)) * dt, clamp to max HP
	if dead or (hp_regen_equip == 0.0 and hp_regen_walk == 0.0):
		return
	hp = clampf(hp + (hp_regen_equip * 0.2 + (hp_regen_walk / 3.0 if moving else 0.0)) * dt, 0.0, max_hp)

# --- Equipment stats (EquipStats.fold of the worn armour; EQUIPMENT_EFFECTS.md 3-4, COMBAT.md "Player stats") ---
# Sets the stat block the walk / dash / slide / damage / regen code reads. Called with the fold of the equipped rows.
func apply_equip(fold: Dictionary) -> void:
	_last_fold = fold
	equip_stat = fold.get("stat", {})
	if ailments != null:
		var rb: Array = (fold.get("ailment_resist", [0, 0, 0]) as Array).duplicate()   # armour resist columns (vt+0x2fc..0x304)
		rb[PlayerAilments.POISON] = int(rb[PlayerAilments.POISON]) + int(enchant_stat.get(SomaSouls.OFF_POISON_RESIST, 0))   # Zombie (S+0x54) / Ectoplasm (S+0x50), SO-P2
		rb[PlayerAilments.CURSE] = int(rb[PlayerAilments.CURSE]) + int(enchant_stat.get(SomaSouls.OFF_CURSE_RESIST, 0))
		ailments.resist_bonus = rb
	mp_regen_equip = float(equip_stat.get(6, 0)) + float(enchant_stat.get(SomaSouls.OFF_MP_REGEN, 0))   # block[1] (t 6) + Treant: x0.2 MP/s, see _regen_mp
	mp_regen_walk = float(equip_stat.get(8, 0))    # block[3] (t 8): x1/3 MP/s while moving
	hp_regen_equip = float(equip_stat.get(7, 0)) + float(enchant_stat.get(SomaSouls.OFF_HP_REGEN, 0))   # block[0] (t 7) + The Creature: x0.2 HP/s, see _regen_hp
	succubus_heal = float(enchant_stat.get(SomaSouls.OFF_SUCCUBUS, 0.0))
	hurt_coins = int(enchant_stat.get(SomaSouls.OFF_COINS, 0))
	hp_regen_walk = float(equip_stat.get(9, 0))    # block[2] (t 9): x1/3 HP/s while moving
	equip_def = float(fold.get("def", 0))
	var b: Dictionary = fold.get("bonus", {})
	con_bonus = float(b.get("CON", 0))
	mnd_bonus = float(b.get("MND", 0))
	lck_bonus = float(b.get("LCK", 0))
	astral_ring = equip_stat.has(0x0f)             # Astral Ring (t 0x0f, +30): costs paid from HP, COMBAT.md "MP" (CONFIRMED)

# Message 0x114 (0x82460b38 case 0x114 -> 0x8244e268(+0xb6c)): one of the player's attacks dealt damage > 0 to an enemy. The heal applies when |value| >= 1:
# HP += int(value) (x Blessed Ankh like every positive heal, 0x8244e268), heal digits. Dead players are not healed. SO-P3.
func on_dealt_damage() -> void:
	if succubus_heal < 1.0 or dead or hp <= 0.0:
		return
	heal_int(int(succubus_heal))

## The shared positive heal 0x8244e268 (HP += amt x Blessed Ankh, heal digits): Succubus, the Persephone vacuum (SO-G12).
func heal_int(amount: int) -> void:
	if dead or hp <= 0.0 or amount < 1:
		return
	var amt := amount
	if equip_stat.get(0x25, 0) > 0:
		amt = int(float(amt) * (1.0 + 0.01 * float(equip_stat[0x25])))
	UseItem.apply_hp(self, amt)
	if get_parent() != null:
		DamageNumber.spawn_player(self, amt, DamageNumber.ROW_HEAL)

# 1 + 0.01 x block value of effect type t (the P+0x184..0x190 percents of PLAYER_PHYSICS.md).
func _boost(t: int) -> float:
	return 1.0 + 0.01 * float(equip_stat.get(t, 0))

# Walk speed 90 x (1 + 0.01 x (P.184 + P.188)): run speed max (Winged 50 / Mercury 20, t 1) and the Heavy Armor slow (min -20, t 0x1e).
# Applied everywhere the walk speed is (ground walk, air control). FACTS "Base walk speed" (CONFIRMED 0x830ab2e8).
func walk_speed() -> float:
	return WALK * (0.5 if water else 1.0) * (1.0 + 0.01 * float(equip_stat.get(1, 0) + equip_stat.get(0x1e, 0)))

# Damage taken x(1 + v/100) while the Feather Gear value v (t 0x1b) is negative: -20 -> x0.8 (0x82452198, CONFIRMED code).
func damage_taken_mult() -> float:
	return 1.0 + 0.01 * minf(float(equip_stat.get(0x1b, 0)), 0.0)

# Soma DEF (0x82451aa8): (equip DEF + 0.5 x (CON + CON bonus)) x (1 + 0.01 x t 0x22 while the Fury Plate timer runs). The timer is PlayerDamage.fury_t.
func defense() -> float:
	var fury := float(equip_stat.get(0x22, 0)) if damage != null and damage.fury_t > 0.0 else 0.0
	return CvDamage.player_def(equip_def, con + con_bonus, float(equip_stat.get(0x22, 0)), fury > 0.0)

func magic_defense() -> float:   # M = MND base + bonus (0x82452198)
	return mnd + mnd_bonus

# Block roll (resolver 0x8244bf10): blocked if RNG % 10000 < 10 x int(LCK + bonus) + int(10 x t 0x1c); no Impervious Mail = never.
func block_threshold() -> int:
	return int(lck + lck_bonus) * 10 + int(float(equip_stat.get(0x1c, 0)) * 10.0) if equip_stat.get(0x1c, 0) > 0 else 0

# Ancient Armor (t 0x1d > 0): every hit that gets through deals max HP x v x 0.01 instead of the computed damage (0x8244bf10).
func ancient_damage() -> float:
	return max_hp * float(equip_stat.get(0x1d, 0)) * 0.01

# Berserker Mail (t 0x2b > 0): damage taken x (1 + v/100) (0x8244bf10); the same stat scales damage dealt (0x8245f478), see damage_dealt_mult.
func berserker_taken_mult() -> float:
	return 1.0 + 0.01 * float(equip_stat.get(0x2b, 0)) if equip_stat.get(0x2b, 0) > 0 else 1.0

func damage_dealt_mult() -> float:   # attacker side, enemy hits (0x8245f478); not wired into SomaAttack
	return berserker_taken_mult()

func enemy_def_mult() -> float:   # Dragon Helm (t 0x29 > 0): enemy DEF x (1 - v/100) (0x8245f3c8); not wired into SomaAttack
	return 1.0 - 0.01 * float(equip_stat.get(0x29, 0)) if equip_stat.get(0x29, 0) > 0 else 1.0

# Spiked Boots (t 3) and Combo Boots (t 4 x kick hits): kick attack power x (1 + 0.01 x (s3 + s4 x obj+0x258)), anims 0x2d / 0x2e (0x830a63d0).
# Used by kick_power() (CHARACTER_PHYSICS.md "Dive kick").
func kick_equip_mult() -> float:
	return 1.0 + 0.01 * float(equip_stat.get(3, 0) + equip_stat.get(4, 0) * kick_hits)

## Draw offset (obj+0x2d / +0x30 / +0x34, weapon art row 4's hop): added to the body sprite point, the target point and the weapon object; the body, feet and hurt box stay put.
var draw_offset := Vector2.ZERO

## DLL obj+0x2c (weapon art row 6): the body sprite is not drawn and the damage path takes no hit while it is set; the DLL state-change reset clears it (WeaponArts._finish_art / _abort).
var body_hidden := false:
	set(v):
		body_hidden = v
		if spr != null:
			spr.visible = not v

func _place_sprite() -> void:
	_sprite_placed = true
	var offs: Array = spr.sprite_frames.get_meta("offsets")[spr.animation]
	var o: Vector2 = Vector2.ZERO if SkeletonForm.is_skeleton(self) else offs[spr.frame]   # skeleton form: body sprite offsets zeroed (0x82449c30, COOP.md)
	SpriteFlip.place(spr, o + draw_offset, facing < 0)

func _stand_box() -> Rect2:
	return def.body_box if def != null else BODY_BOX

var stone_anim := 0x41   # DLL anim id of the running stone look
var stone: bool:   # DLL ailment bit 2 (state 0x1e)
	get:
		return ailments != null and ailments.has[PlayerAilments.STONE]

## Apply gate 0x82455910 for the stone (= can_stand, AIL-1).
func stone_room() -> bool:
	return can_stand()

## State 0x1e Enter 0x830a8ea8: speeds and accelerations 0, hit type 0, no swing / cast / skill; in the air the fall goes on straight down (gravity 580).
func begin_stone() -> void:
	if attack != null:
		attack.cancel()
	if soul != null:
		soul.cancel()
	vel.x = 0.0
	air_mvx = 0.0
	air_ax = 0.0
	slide_t = -1.0; dash_t = -1.0; land = 0
	crouching = false
	hurt_t = 0.0
	knock = false; knock_vx = 0.0
	if damage != null:
		damage.hit_type = 0
	stone_anim = 0x41
	if def != null and def.key == "Alucard":   # his Enter 0x83014ae8 / 0x83021490 picks the look: host random >> 3, 1/64 stone3 (0x45), else 50 / 50 stone2 (0x43) or stone1 (0x41)
		var r := ailments.rng.randi() >> 3
		if r & 0x3f == 0:
			stone_anim = 0x45
		elif r & 1 == 0:
			stone_anim = 0x43
	if not on_ground:
		gravity = GRAVITY
		if air == Air.NONE or air == Air.KICK:
			_air(Air.FALL)

## Persephone's vacuum, player side (read 2026-11-15, enemies/pros.md "Suction"). Host 0x8244b018 every frame, after the body region: unless 0x82451df8
## (untouchable 0x82451e70, or any running entry in the victim re-hit list +0xb34), the target point (0x82448730) lies in an enemy suction point
## (0x823c3718, mask 0x40000000), the DLL is female (vt+0x248 = 1: Charlotte, Yoko, Maria, Shanoa = CharacterDef.slide_se2), 0x82455910 finds room to
## stand at the feet (the tile column between the rect top and the standing rect top, vt+0x290(.., 1); Godot can_stand) and the motion mode
## vt+0x28c (obj+0x134) is 0 or 1 (on the ground, crouch / slide included): DLL vt+0x214(0xd) = hit type 0xd, which the running state's hurt check
## (0x831caa40) turns into state 0x1d, and 0x8244d438 clears the two hand weapon objects (fields +0x70..+0x84; meaning not traced, Godot cancels the
## swing / cast). Enter 0x831c85b0: hurt voice 0x831c8018 (hit type 0xd -> variant vt+0x478: Charlotte 0x48 VX_CHA_ETC3, Yoko 0x4a VX_YOK_ETC5,
## Maria 0x46 VX_MAR_ETC1, Shanoa 0 = none), motion mode 0, anim 0xfd (OPD `tyaku`), speeds / accelerations 0. Update 0x831c8680: dead -> death;
## hit type 0 -> idle (vt+0x158(1)); 0xd -> cleared (stay); another hit type -> the normal hurt dispatch. No pull, no damage of its own: the player
## just stands still while the vacuum covers the target point, and Shanoa's Update also tries Magnes (Godot: the skill block runs first).
func _vacuum_step() -> bool:
	var caught := _vacuum_catch()
	if caught and not vacuum:
		_enter_vacuum()
	if not vacuum:
		return false
	if dead or hurt_t > 0.0 or knock or stone or held_by != null:   # another hit type / state took over
		vacuum = false
		return false
	if caught:
		vacuum_hold = true
	elif vacuum_hold:
		vacuum_hold = false   # the update clears the last 0xd ...
	else:
		vacuum = false        # ... and the next one returns to idle (state 1)
		return false
	vel = Vector2.ZERO
	air_mvx = 0.0
	air_ax = 0.0
	_play_dll(0xfd)
	return true

func _vacuum_catch() -> bool:
	if dead or in_maiden or def == null or not def.slide_se2 or not on_ground:
		return false
	if ailments != null and ailments.untouchable():
		return false
	if damage != null and not damage.rehit_list.is_empty():
		return false
	return SuctionPoints.hit(false, target_point()) and can_stand()

func _enter_vacuum() -> void:
	vacuum = true
	vacuum_hold = true
	if attack != null:
		attack.cancel()
	if soul != null:
		soul.cancel()
	slide_t = -1.0; dash_t = -1.0; land = 0
	crouching = false
	if damage != null:
		damage.hit_type = 0
	SePlayer.voice(int(VACUUM_VOICE.get(def.key, 0)), position, self)

const VACUUM_VOICE := {"Charlotte": 0x48, "Yoko": 0x4a, "Maria": 0x46, "Shanoa": 0}   # DLL vt+0x478 (cue tables read 2026-11-15: ETC3 / ETC5 / ETC1)

## Room to stand (obj+0x254, the stone apply gate, ...): the exe test 0x82455910 (PLAYER_AILMENTS.md 2a, CONFIRMED). One tile column at int(x); rows from the
## current rect top - 1 up to the standing rect top in 1 px steps, clamped at the standing top (standing = the single head point).
func can_stand() -> bool:
	var x := int(position.x)
	var y := int(position.y)
	var top := y + int(_stand_box().position.y)
	var yy := y + int(col_box().position.y) - 1
	while true:
		yy = maxi(yy, top)
		var t: int = hit.tile_px(x, yy)
		if t & 2 != 0:
			if t & 0xc0 == 0 or hit.ceil_ofs(x, yy) != 0:
				return false
		elif t & 1 == 0 and hit.ceil_ofs(x, yy) != 0:
			return false
		if yy <= top:
			return true
		yy -= 1
	return true

func _blocked(x: int, y: int, box := Rect2()) -> bool:   # collision box with feet at (x,y) overlaps solid geometry
	var b := col_box() if box.size == Vector2.ZERO else box
	var x1 := x + int(b.position.x)
	var x2 := x + int(b.end.x)
	var top := y + int(b.position.y)
	var yy := y - 1
	while yy > top:
		if hit.solid(x1, yy) or hit.solid(x2, yy):
			return true
		yy -= 8
	return hit.solid(x1, top) or hit.solid(x2, top) or hit.solid(x, top)

func _floor_below(x: int, y: int, check_oneway: bool) -> bool:  # support directly under feet row y
	var b := col_box()
	for dx in [int(b.position.x) + 1, 0, int(b.end.x) - 1]:
		if hit.solid(x + dx, y):
			return true
		if check_oneway and y > drop_y and hit.oneway_floor(x + dx, y):   # tiles + one-way movers (stage_hit.gd)
			return true
	return false

func _on_oneway(x: int, y: int) -> bool:   # standing on a jump-through floor only (FUN_830abed0: floor type 2/7/8)
	return not _floor_below(x, y, false) and _floor_below(x, y, true)

func _input_vec() -> Vector3:
	if dead or hurt_t > 0.0 or knock or stone:
		return Vector3.ZERO
	if skill != null and skill.rooted():
		return Vector3.ZERO   # e.g. Jonathan's Guard: stands still, no walk / jump / crouch
	if attack != null and attack.attacking and attack.has_method("crouch_open") and attack.crouch_open():
		var raw := _raw_input_vec()
		var down_on: bool = raw.z > 0.5
		var jump_press: bool = (raw.y > 0.5 and not jump_held) if use_script else GameInput.just("jump")
		if jump_press and down_on:   # SW-B1: platform drop on a jump-through floor else the slide (the crouch Update below does both), the swing is left
			attack.cancel()
			return Vector3(0.0, raw.y, raw.z)
		if not down_on:   # down released: stand up (state 9), ends the swing
			attack.cancel()
			return raw
		if raw.x != 0.0:   # left / right only turn; the swing goes on
			facing = 1 if raw.x > 0.0 else -1
		return Vector3.ZERO
	if attack != null and attack.attacking and (not attack.air or (attack.locks_movement and on_ground)):
		if not (attack.idle_cancel_open() and _idle_action()):
			return Vector3.ZERO   # ground swing, or a locking weapon (axe) air swing that has landed: no steering/jump/crouch/walk; airborne swings keep air control
		attack.cancel()   # the swing ran idle's checks (Alucard 0x8301c148 -> obj+0x60 vt+4) and an idle action took over
	if _casting() and not soul.cast_air:
		return Vector3.ZERO   # stand soul cast 0x17: rooted, stands up from a crouch (0x830a1bc8 -> 0x17); the air cast keeps air control
	return _raw_input_vec()

func _raw_input_vec() -> Vector3:
	if use_script:
		return script_in
	var d := GameInput.axis("left", "right")   # Imp possession: GameInput returns the forced side only (poll 0x824495e8 replaces the whole input)
	return Vector3(d, 1.0 if GameInput.held("jump") else 0.0, 1.0 if GameInput.held("down") else 0.0)

## Idle's input checks (dllAlucard idle Update 0x83014640 -> 0x83021098) as run from a cancellable swing: down held -> crouch 7 (0x8301cd88),
## jump pressed -> 0xb (0x8301cd20), a held direction -> walk 2 / turn 5, up held -> look up 0x21 (0x8301d2f8). The back-dash has its own path.
func _idle_action() -> bool:
	if use_script:
		return script_in.x != 0.0 or script_in.z > 0.5 or (script_in.y > 0.5 and not jump_held) or script_up
	return GameInput.axis("left", "right") != 0.0 or GameInput.held("down") or GameInput.just("jump") or GameInput.held("up")

const WALK_START_T := 33.0 / 60.0   # state 2: anim 9 = OPD 2 (Soma: 33 ticks of 60 / s); the other characters' OPD 2 lengths are not read (INFERRED same)
const WALK_LAND_T := 38.0 / 60.0    # state 0x15: anim 0xb = OPD 98 (Soma: 38 ticks)
const AIR_STATE := {Air.RISE: 0xb, Air.CUT: 0xe, Air.DOUBLE: 0xc, Air.FALL: 0xf, Air.KICK: 0x16, Air.CUT_FALL: 0x10, Air.DAMP: 0xd}

## The DLL state ids of the shared ground / air states (soma.md "States"), derived from this player's own fields every tick; the previous id is kept like the exe's setter
## (+0x240 = old, +0x23c = new). Walk start 2 (OPD 2 length, then 3), the walk out of a light landing 0x15 (direction toward the facing, OPD 98 length, then 3).
func _track_exe_state(dt: float) -> void:
	var s := 1
	if not on_ground:
		s = AIR_STATE.get(air, 0xf)
	elif land != 0:
		s = land
	elif slide_t >= 0.0:
		s = 10
	elif dash_t >= 0.0:
		s = 6
	elif crouching:
		s = 8
	elif turn_t > 0.0:
		s = 5
	elif moving or walk_dir != 0:
		if exe_state == 2 and _exe_t < _dll_len(9, WALK_START_T):   # the anim-end handler 2 -> 3 (0x830afad0): anim 9 length
			s = 2
		elif exe_state == 0x15 and _exe_t < _dll_len(0xb, WALK_LAND_T):
			s = 0x15
		elif exe_state == 3 or exe_state == 2 or exe_state == 0x15:
			s = 3
		elif exe_state == 0x11 and walk_dir == facing:
			s = 0x15
		else:
			s = 2
	_exe_t += dt
	if s != exe_state:
		exe_prev_state = exe_state
		exe_state = s
		_exe_t = 0.0

# Shared dust (DLL effect event 0xc with param 0, EFFECTS.md "Player DLL effect events", CONFIRMED 2026-11-15 in dllSoma): the back-dash (state 6),
# slide (0xa) and heavy landing (0x13 / 0x14) Enters push it; the host picks the kind by the DLL state (6 -> 2, 0xa -> 1, 0x13 -> 5, 0x14 -> 6) and
# the emitter fades out and stops when the owner's state changes (fade flag 1).
const DUST_KIND := {6: 2, 0xa: 1, 0x13: 5, 0x14: 6}
var _dust: PlayerDust = null
var _dust_state := -1

func _dust_start(state: int) -> void:
	if _dust != null and is_instance_valid(_dust):
		_dust.stop()
	_dust = PlayerDust.spawn(self, int(DUST_KIND[state]))
	_dust_state = state

func _dll_ground_state() -> int:   # the DLL state of the dust users (else -1)
	if dash_t >= 0.0:
		return 6
	if slide_t >= 0.0:
		return 0xa
	if on_ground and (land == 0x13 or land == 0x14):
		return land
	return -1

func _dust_watch() -> void:
	if _dust != null and is_instance_valid(_dust) and not _dust.stopped and _dll_ground_state() != _dust_state:
		_dust.stop()

# Body afterimage trail (DLL effect event 1, EFFECTS.md "Player DLL effect events", CONFIRMED 2026-11-15): with ability bit 2 (Soma, Alucard) the idle
# Enter (dllSoma 0x830af1b0) and the 0x10 Enter (0x830ad068) push it on and nothing pushes it off; the host (0x82452f48) only turns it off while the
# Cape of Invisibility fade (host +0x6c, effect type 0x23, +-1.5 / s) is at 1.0 and on again at 0. The record gate 0x82464e20 also stops it while dead
# (vt+0xa0) or a skeleton (vt+0xa8). Life 0.4 s, sample every 0.1 s, ghosts fade toward blue (tint 0x0000ff00). V to confirm in play (roadmap M2/23).
static var body_trail_enabled := true
var body_trail: AfterimageTrail = null
var _sprite_placed := false   # BT-F1: the exe samples after the host sprite is drawn; no sample until `_place_sprite()` has run once

# BA-T1: the Cape of Invisibility fade (host +0x6c, 0x82452f48; sprite +0x4c = clamp 0..1): rises at 1.5 / s to 1.0 while equipment effect type 0x23 is active
# (GetStat 35 > 0, the worn Cape), else falls at 1.5 / s to 0. The look (CI-1): sprite +0x4c = this fade drives the optcam shader (index 5) on the body, power 0.5 (0x825ae620 -> 0x823d6ed0).
const INVIS_RATE := 1.5
var invis_fade := 0.0
var _trail_cape_off := false   # the host pushes event 1 off at fade 1.0 and on again at 0 (ability bit 2 characters)

func _invis_step(dt: float) -> void:
	invis_fade = move_toward(invis_fade, 1.0 if int(equip_stat.get(0x23, 0)) > 0 else 0.0, INVIS_RATE * dt)
	_invis_look()


var _invis_mat: ShaderMaterial = null    # CI-1: the optcam body material while invis_fade > 0
var _plain_body_mat: Material = null

## CI-1 (EQUIPMENT_EFFECTS.md "Cape of Invisibility"): while the fade is above 0 the body is drawn with the optcam shader (amount = fade, power 0.5, normal blend); at 0 the plain material returns.
## The optcam path has no palette colour offset (the shader decoded from the exe has none), so the colour variant is not shown while it is up.
func _invis_look() -> void:
	if spr == null:
		return
	if invis_fade > 0.0:
		if _invis_mat == null:
			_plain_body_mat = spr.material
			_invis_mat = Optcam.material(_plain_body_mat, 0.0, 0.5)
			spr.material = _invis_mat
		_invis_mat.set_shader_parameter("amount", clampf(invis_fade, 0.0, 1.0))
	elif _invis_mat != null:
		spr.material = _plain_body_mat
		_invis_mat = null
		_plain_body_mat = null

func _process(_dt: float) -> void:
	if _invis_mat != null:
		Optcam.update_quad(spr, _invis_mat)   # c5 each draw

func _body_trail_step() -> void:
	if invis_fade >= 1.0:
		_trail_cape_off = true
	elif invis_fade <= 0.0:
		_trail_cape_off = false
	if _trail_cape_off and body_trail != null and body_trail.shown:
		body_trail.stop()
	if _trail_cape_off:
		return
	if def == null or def.ability_mask & 2 == 0 or not body_trail_enabled or spr == null or spr.sprite_frames == null or not _sprite_placed:
		return
	if body_trail == null:
		body_trail = AfterimageTrail.new()
		body_trail.top_level = true
		body_trail.z_index = -1
		body_trail.tint_blue = true
		body_trail.colour = Color(1, 1, 1, 1)   # +0x68 = -1
		body_trail.material = _plain_body_mat if _plain_body_mat != null else spr.material   # CI-1: never the optcam body material (its quad is set per frame for the body only)
		add_child(body_trail)
		body_trail.start(0.4, 1.0, 0.1)
	if dead:
		if body_trail.shown:
			body_trail.stop()
		return
	if not body_trail.shown:
		body_trail.start(0.4, 1.0, 0.1)
	var tex := spr.sprite_frames.get_frame_texture(spr.animation, spr.frame)
	if tex != null:
		body_trail.set_frame_source(tex, spr.position, spr.flip_h, false)
		body_trail.record_frame(global_position, 0.0)

func _physics_process(delta: float) -> void:
	_dust_watch()
	_body_trail_step()
	if possessed_by != null or _forcing_input:   # host +0x93c: the Imp's control object owns the input words (+0x940 forced bit, +0x944 = 0)
		_forcing_input = possessed_by != null
		GameInput.forced_active = _forcing_input
		GameInput.forced_side = forced_dir if _forcing_input else 0
	var dt := minf(delta, DT_MAX)   # measured frame time clamped (roadmap M1/08)
	_invis_step(dt)
	if ailments != null:
		ailments.tick(dt)   # 0x8244df80 every update, also while dead / held
	if dead:
		_dead_step(dt)
		return
	if stone:   # state 0x1e Update: ten fresh presses free the player; the bit cleared from outside ends it the same way
		ailments.stone_step(dt, not use_script)
	var was_up := look_up
	look_up = false
	if held_by != null:   # held: DLL state 0x20 (Enter 0x831c8fd8 / Update 0x831c90e0 in dllCharlotte, the shared core)
		if not is_instance_valid(held_by) or held_by.get("removed") == true:
			held_by = null
		else:
			# Enter: anim 0xfc, speeds / accelerations 0, motion mode 3, input lock. Update: speeds 0 every frame; a hit (hit type not 0 / 0xd)
			# -> anim 0x32 for 0.2 s (DAT_831b22e4), then 0xfc again. No escape input: only the host release (byte +0x257) ends it.
			vel = Vector2.ZERO
			if held_hit_t > 0.0:
				held_hit_t -= dt
				_play_dll(0x32)
			else:
				_play_dll(0xfc)
			_regen_mp(dt)
			return
	if skill != null and skill.update(dt):   # e.g. Alucard's Mist (states 0x25 / 0x26) moves the player itself
		jump_held = not dead and (script_in.y > 0.5 if use_script else GameInput.held("jump"))
		vacuum = false
		_regen_mp(dt)
		return
	if _vacuum_step():
		_regen_mp(dt)
		return
	if not use_script and not dead and not stone and GameInput.just("item") and UseItem.use(self, save, SaveData.sel_char):   # LT: use one Item-slot item (M3/05)
		var m = DebugInventory.model
		if m != null:
			m.reload()
	_track_exe_state(dt)
	var inp := _input_vec()
	var dir := int(inp.x)
	var want_jump := inp.y > 0.5
	down_held = inp.z > 0.5
	down_input = not dead and (script_in.z > 0.5 if use_script else GameInput.held("down"))   # real input, even while a swing roots Soma
	if attack != null and attack.attacking and attack.crouch:
		down_held = true   # crouch swing: stay crouched until it ends
	var was_water := water
	water = in_water_at.is_valid() and in_water_at.call(position + _posture_box().get_center())   # body-box centre (0x82448730 -> 0x823c2340)
	if water and not was_water and vel.y > 0.0:
		vel.y *= 0.5   # entry: the fall speed halves within one frame (dive kick 450 -> 225)
	if water:
		air_jump_used = false   # live log: +0x256 returns to 0 in water, so a jump out of the water still has its double jump (V 2026-10-24)
	var x := int(floor(fx))
	var y := int(floor(fy))
	var raw_jump := not dead and (script_in.y > 0.5 if use_script else GameInput.held("jump"))
	var pressed := want_jump and raw_jump and not jump_held   # input word[1] bit 4 edge (0x830ab6e8): a real press, held A never re-fires after a lock
	var want_dash := not dead and not stone and hurt_t <= 0.0 and not (skill != null and skill.rooted()) and (script_dash if use_script else GameInput.held("backdash"))
	if want_dash and not dash_held and on_ground and not hard_landing() and dash_t < 0.0 and slide_t < 0.0 and (attack == null or not attack.attacking or attack.can_dash_cancel()) and (not _casting() or soul.can_dash_cancel()):
		if attack != null and attack.attacking:
			attack.cancel()   # stand swing cancelled by back-dash at any frame (0x830aab60), not a swing that came out of a back-dash
		if _casting():
			soul.cancel()     # same for the stand soul cast (0x830aac88 -> 0x830aba90)
		dash_t = 0.0
		SePlayer.play(3, position)   # Function_830AC938 pushes sound id 3 SE_PL_B_DASH (CONFIRMED)
		_dust_start(6)   # and effect event 0xc param 0 -> dust kind 2 (state 6)
		dash_vx = -DASH_SPEED * WALK * _boost(0x24) * facing   # Moonwalkers (t 0x24) x(1 + 0.01 x P.190)
	dash_held = want_dash
	if dash_t >= 0.0:   # Update 0x830ac970: no steering; brake 810, 2160 once a swing starts; jump keeps vx, crouch stops
		dash_t += dt
		var bv := (DASH_ATTACK_BRAKE * WALK * dt) if _swinging() else (DASH_BRAKE * WALK * _boost(0x24) * dt)   # the dash brake scales with Moonwalkers too (CHARACTER_PHYSICS "Back-dash"); the swing brake does not
		dash_vx = 0.0 if abs(dash_vx) <= bv else dash_vx - sign(dash_vx) * bv
		if pressed and not down_held and on_ground:   # FUN_830ab6e8: jump keeps the backward vx, ax = 1080 toward facing
			air_mvx = dash_vx
			air_ax = DASH_JUMP_AX * WALK * facing
			dash_t = -1.0
		elif dash_t >= DASH_TIME or not on_ground or (down_held and not _swinging()):
			dash_t = -1.0   # down: crouch (FUN_830ab1d8, vx 0)
		else:
			dir = 0
	if (not on_ground or air_ax != 0.0) and air != Air.KICK and not knock:   # air control 0x830ab2e8
		if air_ax != 0.0:   # brake toward facing, no steering / turning until vx reaches 0 (0x830ab250)
			if not on_ground:
				air_mvx += air_ax * dt
			if sign(air_mvx) == sign(air_ax):
				air_mvx = 0.0; air_ax = 0.0
			dir = 0
		elif not (dir != 0 and sign(air_mvx) == dir and abs(air_mvx) >= walk_speed()):   # faster same-way vx is kept
			air_mvx = dir * walk_speed()
	if slide_t >= 0.0:   # state 0xa: no steering; ends after SLIDE_TIME or when the floor is gone
		slide_t += dt
		var dv := SLIDE_DECEL * WALK * dt
		slide_vx = 0.0 if abs(slide_vx) <= dv else slide_vx - sign(slide_vx) * dv
		if slide_t >= SLIDE_TIME or not on_ground:
			slide_t = -1.0
		dir = 0
		pressed = false
	turn_t = maxf(turn_t - dt, 0.0) if on_ground and not crouching and land == 0 and not pressed else 0.0
	if land != 0:   # landing states 0x11..0x14
		land_t += dt
		if hurt_t > 0.0 or knock or dead:
			land = 0   # hurt states 0x1a / 0x1c replace the landing state
		elif _swinging():
			land = 0   # crouch attack 0x18 (hard) or any swing / soul cast (light) leaves the landing
		elif hard_landing():   # 0x830ae748 / 0x830aea30: no walk, no turn; crouch attack, slide, jump (0x13 only)
			dir = 0
			if land_t >= land_len:
				land = 0
			elif pressed and down_held:
				land = 0   # slide (below)
			elif pressed and land == 0x14:
				pressed = false
		elif land_t >= land_len or dir != 0 or pressed or down_held or dash_t >= 0.0:
			land = 0   # light landing: anim only; any action leaves it (cancel window obj+0x22c not traced)
		if not on_ground:
			land = 0
	crouching = on_ground and not hard_landing() and (down_held or slide_t >= 0.0)
	if crouching and pressed and slide_t < 0.0:   # crouch state 7 update 0x830aebc0
		pressed = false
		if _on_oneway(x, y):   # FUN_830abed0: drop through -> fall state 0xf
			drop_y = y
			on_ground = false
			crouching = false
			_air(Air.FALL)
		else:   # state 0xa slide, facing direction
			slide_t = 0.0
			_dust_start(0xa)   # Function_830ACD18: effect event 0xc param 0 -> dust kind 1 (state 0xa)
			SePlayer.play(5 if def != null and def.slide_se2 else 4, position)   # Function_830ACD18 pushes 4 SE_PL_SLIDE1, 5 SE_PL_SLIDE2 when vt+0x248 is set (CharacterDef.slide_se2; CONFIRMED ids)
			slide_vx = SLIDE_SPEED * WALK * _boost(2) * facing   # Slick Boots (t 2) x(1 + 0.01 x P.18c); decel stays on the base speed
	if dir != 0 and not crouching:
		if dir != facing and on_ground and land == 0 and slide_t < 0.0 and dash_t < 0.0:
			turn_t = TURN_TIME
		if not (def != null and def.air_swing_locks_facing and attack != null and attack.attacking and attack.air and not on_ground):
			facing = dir
	# horizontal (1 px steps; walk up slopes by lifting up to 2 px, snap back down when grounded)
	var kick_enter := not on_ground and pressed and down_held and air_jump_used and not water and air != Air.RISE and not _air_swing() and (def == null or def.dive_kick)   # FUN_830ab878 -> state 0x16 (not checked in 0xb); DLL vt+0x258 gate
	if kick_enter:
		kick_vx = KICK_VX * dir   # set before the move so the entry frame already kicks at 260 px/s
	var vx := slide_vx * dt if slide_t >= 0.0 else (0.0 if crouching else dir * walk_speed() * dt)
	if kick_enter or air == Air.KICK:
		vx = kick_vx * dt
	elif (not on_ground or air_ax != 0.0) and slide_t < 0.0:
		vx = air_mvx * dt
	elif dash_t >= 0.0:
		vx = dash_vx * dt
	if knock:   # hurt hop: constant vx
		vx = knock_vx * dt
	if hard_landing():   # keep vx, brake 480 / 960
		var lb := (LAND_BRAKE if land == 0x13 else LAND_BRAKE_FAST) * dt
		land_vx = 0.0 if abs(land_vx) <= lb else land_vx - sign(land_vx) * lb
		vx = land_vx * dt
	if not on_ground:
		air_vx = vx / dt if dt > 0.0 else 0.0
	if on_ground and pressed and not crouching:
		vel.y = JUMP_V
		on_ground = false
		land = 0
		jump_walk = dir != 0 or air_ax != 0.0
		SePlayer.play(0, position)   # SE_PL_JUMP1: INFERRED (the DLL jump Enter pushes no sound; host consumer not found)
		_air(Air.RISE)
	elif kick_enter:
		vel.y = KICK_VY
		gravity = 0.0
		SePlayer.play(2, position)   # Function_830ADF90 (dive kick Enter) pushes 2 SE_PL_JUMP_KICK (CONFIRMED)
		if def != null and def.dive_kick_voice > 0:   # the same Enter writes voice variant vt+0x47c (Julius 4 = VX_JUL_ATK4)
			SePlayer.voice(def.dive_kick_voice, position, self)
		_air(Air.KICK)
	elif not on_ground and pressed and (not air_jump_used or water) and air != Air.KICK and not _air_swing():   # FUN_830ab930 -> state 0xc
		vel.y = DJ_VY
		air_jump_used = true
		SePlayer.play(1, position)   # SE_PL_JUMP2: INFERRED (no DLL push)
		_air(Air.DOUBLE)
	elif not on_ground:
		air_t += dt
		if def != null and def.spin_jump_attack and spr != null and String(spr.animation) == "a%03d" % maxi(def.opd_of(0x20), 0):
			_kick_touches(spin_power(), SPIN_REHIT)   # Fuma: the double-jump spin (anim 0x20) hurts (see SPIN_REHIT)
		match air:
			Air.RISE:   # state 0xb update 0x830ad8d8
				if vel.y >= FALL_VY:
					_air(Air.DAMP)
				elif not want_jump and air_t < rise_hold:   # kick bounce: counts as held (0x830ad8d8)
					pass
				elif not want_jump and air_t < CUT_TIME:   # -> state 0xe, Enter 0x830add90
					vel.y = max(vel.y, CUT_VY)
					gravity = CUT_GRAVITY
					_air(Air.CUT)
				elif not want_jump:   # released after 0.45 s -> 0xd
					_air(Air.DAMP)
			Air.DOUBLE:   # state 0xc Update 0x830add38 (dllFuma 0x83649658): vy >= ctrl+0x20, a ceiling or a release -> 0xd, never 0xf
				if vel.y >= FALL_VY:
					_air(Air.DAMP)
				elif not want_jump:   # released -> 0xd (0x830adb90)
					_air(Air.DAMP)
				elif air_t < DJ_HOLD:
					vel.y = DJ_VY
			Air.DAMP:   # state 0xd update 0x830ada30: vy < -32 loses 12/s of itself; -> 0xf at vy >= 0
				if vel.y < DAMP_VY:
					vel.y -= vel.y * DAMP_RATE * dt
				if vel.y >= 0.0:
					vel.y = 0.0
					_air(Air.FALL)
			Air.CUT:   # state 0xe Update 0x830addd8 -> 0x10 at vy >= 0 (or ceiling); 0x10 Enter sets gravity 627.2
				if vel.y >= 0.0:
					gravity = CUT_FALL_GRAVITY
					_air(Air.CUT_FALL)
			Air.KICK:   # state 0x16 update: constant velocity until it lands or hits
				if not kick_bounced and _kick_touches():
					kick_hit()
				if kick_bounced:
					kick_bounced = false
					kick_vx = 0.0
					air_jump_used = false   # V's capture 2026-10-23: obj+0x256 reads 0 for the whole 0xb bounce rise -> a jump press double-jumps (0xc), the kick needs it used again
					vel.y = KICK_BOUNCE_VY
					_air(Air.RISE)   # 0xb Enter keeps the -300 when coming from 0x16
					rise_hold = KICK_BOUNCE_HOLD
					jump_walk = false
	jump_held = raw_jump
	var pull_x := pull_acc.x
	pull_acc = Vector2.ZERO
	var target := fx + vx + pull_x
	while int(floor(target)) != x:
		var nx := x + (1 if target > x else -1)
		if not _blocked(nx, y):
			x = nx
		elif on_ground and not _blocked(nx, y - 1):
			x = nx; y -= 1
		elif on_ground and not _blocked(nx, y - 2):
			x = nx; y -= 2
		else:
			target = x; vx = 0; slide_vx = 0.0; dash_vx = 0.0; land_vx = 0.0; air_mvx = 0.0
			break
	fx = target if (vx != 0.0 or pull_x != 0.0) else float(x) + (fx - floor(fx))
	# vertical
	if on_ground:
		# stick to the ground over slopes (support row = feet y; body occupies rows y-1 and up)
		var drop := 0
		while drop < 3 and not _floor_below(x, y, true):
			y += 1; drop += 1
		if _floor_below(x, y, true):
			vel.y = 0.0
		else:
			on_ground = false
			_air(Air.FALL)   # walked off a ledge: double jump still available
	if not on_ground:
		var ty := fy + vel.y * dt          # explicit Euler: old velocity moves, then accelerate
		vel.y = min(vel.y + gravity * (WATER_GRAVITY if water else 1.0) * dt, WATER_MAX_FALL if water else MAX_FALL)
		var ny := y
		while int(floor(ty)) != ny:
			if ty > ny:
				ny += 1
				if _floor_below(x, ny, true):
					on_ground = true; ty = ny
					_land(vel.y)
					vel.y = 0
					break
			else:
				if _blocked(x, ny - 1):
					vel.y = 0; ty = ny
					if air == Air.CUT:   # a ceiling ends 0xe too
						gravity = CUT_FALL_GRAVITY
						_air(Air.CUT_FALL)
					break
				ny -= 1
		y = ny
		fy = ty
	else:
		fy = float(y)
	fx = float(x) + (fx - floor(fx))
	moving = on_ground and not crouching and slide_t < 0.0 and dash_t < 0.0 and not knock and dir != 0 and x != int(position.x)   # obj+0x2ed: walk state + x changed
	walk_dir = dir if (on_ground and not crouching and slide_t < 0.0 and dash_t < 0.0 and not knock and hard_landing() == false) else 0
	position = Vector2(x, y)
	_regen_mp(dt)
	_regen_hp(dt)
	if on_ground:
		kick_hits = 0
	if knock and on_ground:   # Update 0x830a8cc8: landed -> velocities 0, hit type 0, state 0x12/0x13
		knock = false
		knock_vx = 0.0
	# animation
	_ground_posture_anims(crouching and slide_t < 0.0 and on_ground, dir != 0 and (exe_state == 2 or exe_state == 3 or exe_state == 0x15),
		not (stone or dead or knock or hurt_t > 0.0 or slide_t >= 0.0 or dash_t >= 0.0 or land != 0 or turn_t > 0.0 or _swinging() or (attack != null and attack.attacking)), dir)
	if stone:   # state 0x1e: anim 0x41 (Soma OPD 93 "stone  yure"); the 0x40 follow-up is not played anywhere in the DLL (INFERRED idle)
		_play_dll(stone_anim)
		spr.speed_scale = 1.0 if ailments.shake_t > 0.0 else 0.0   # host anim-rate step 0x82449ea4: anims 0x40..0x45 play only while obj+0x2ec (0.1 s after a press) is set
		_place_sprite()
		return
	if hurt_t > 0.0 or knock:   # states 0x1a / 0x1c override everything; hurt cancels a swing (FACTS)
		if attack != null:
			attack.cancel()
		if soul != null:
			soul.cancel()
		_play("a%03d" % (A_HURT_HOP if knock else hurt_anim))
		_place_sprite()
		return
	if skill != null and skill.pose() != "":   # a skill that does not own the frame still picks the pose (Guard)
		_play(skill.pose(), true)
		if skill.has_method("take_seek_end") and skill.take_seek_end():   # held whip landed: the stand hold starts on its last frame, not a replayed lash
			spr.set_frame_and_progress(maxi(spr.sprite_frames.get_frame_count(spr.animation) - 1, 0), 0.0)
		_place_sprite()
		return
	if attack != null and attack.attacking:
		var restart := attack.fresh
		if restart:   # new swing (also a re-press mid-swing): restart the body anim
			attack.fresh = false
			cur_anim = ""
		_play(attack.body_anim(), true)
		if restart:   # play() of the anim already running keeps its frame: without this a re-press restarted only the weapon (detached axe)
			spr.set_frame_and_progress(0, 0.0)
		elif attack.seek_body:   # an air swing landed and became the stand swing: same tick in the stand anim
			attack.seek_body = false
			_seek_ticks(attack.tick)
		_place_sprite()
		return
	if _casting():   # soul cast body anim 0xef / 0xf0 / 0xdf (p_soma 24 / 26 / 78), restarted at each new cast
		if soul.cast_fresh:
			soul.cast_fresh = false
			cur_anim = ""
			_play(soul.body_anim(), true)
			spr.set_frame_and_progress(0, 0.0)
		else:
			_play(soul.body_anim(), true)
		_place_sprite()
		return
	if attack != null:
		attack.fresh = false
		if attack.recovering(crouching, on_ground and slide_t < 0.0 and dash_t < 0.0 and land == 0 and dir == 0 and hurt_t <= 0.0 and not knock):
			_play(attack.recovery, true)   # swing ran out: recovery anim inside idle / crouched (ATTACK_AND_CANDLES.md 3b)
			_place_sprite()
			return
	if slide_t >= 0.0:
		_play_slide_anim()
	elif dash_t >= 0.0 and on_ground:
		_play("a%03d" % A_BACKDASH)
	elif land != 0 and on_ground:
		_play("a%03d" % [A_LAND, A_LAND_MID, A_LAND_HARD, A_LAND_ROLL][land - 0x11])
	elif not on_ground and air == Air.KICK:
		_play("a%03d" % (A_KICK if kick_vx == 0.0 else A_KICK_ANGLED))
	elif not on_ground and air in [Air.FALL, Air.DAMP, Air.CUT_FALL] and not (air == Air.DAMP and cur_anim == "a%03d" % A_DOUBLE_JUMP):   # 0xd keeps 0x20 (see A_FALL)
		_play("a%03d" % A_FALL)
	elif not on_ground and air == Air.RISE and jump_walk:
		_play("a%03d" % A_JUMP_WALK)
	elif not on_ground:
		_play("a%03d" % (A_DOUBLE_JUMP if air == Air.DOUBLE or (air == Air.DAMP and cur_anim == "a%03d" % A_DOUBLE_JUMP) else A_JUMP))   # 0xd writes no anim: the double jump's keeps running
	elif crouching:
		if _cin_t > 0.0:   # state 7 crouch down: anim 0x14 once, then 8 (anim 0x15 = A_CROUCH)
			_play_dll(0x14)
		else:
			_play("a%03d" % A_CROUCH)
	elif _cout_t > 0.0:   # state 9 stand up: anim 0x16 once, then idle
		_play_dll(0x16)
	elif _stop_t > 0.0:   # state 4 walk stop: anim 0xd once, then idle
		_play_dll(0xd)
	elif turn_t > 0.0 and on_ground and (dir == 0 or vx == 0.0):
		_play("a%03d" % A_TURN)
	elif dir != 0 and vx != 0.0:
		if exe_state == 3:   # state 3: the walk loop (anim 0xc)
			_play("a%03d" % A_WALK)
		elif exe_state == 0x15 or exe_state == 0x11:   # walk out of a light landing: anim 0xb
			_play_dll(0xb)
		else:   # state 2 walk start (exe_state lags one tick behind the first step): anim 9 once, then state 3
			_play_dll(9)
	elif not dead and hurt_t <= 0.0 and not knock and (script_up if use_script else GameInput.held("up")):
		# state 0x21 (request from the idle update with input bit 2 = Up): anim id 6; its update runs the idle update and goes back to idle when
		# Up is released; once its state time reaches +0x14 (1.5 s, Charlotte 5.65 s) it writes voice variant 0xe PROVOC (0x830ac380, only when not busy).
		# Shanoa's vt+0x254 is true in it: glyph absorb.
		look_up = true
		if not was_up:
			look_up_t = 0.0
		var t0 := look_up_t
		look_up_t += dt
		var t_voice: float = def.look_up_voice_time if def != null else 1.5
		if t0 < t_voice and look_up_t >= t_voice:
			SePlayer.voice(0xe, position, self)
		_play_dll(6)
	else:
		_play("a%03d" % A_IDLE)
	_place_sprite()
