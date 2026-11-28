# Headless test: godot --headless --path godot --script res://tests/characters/maria_char_test.gd
# Maria character checklist (docs/characters/maria.md "Routines table" .. "Body ..."): base record (player_maria.def), DLL rect vt+0x290 from her origin
# 22 px above the feet, sprite origin, shared movement through her anim table 0x83482180 (double jump 0x20 = OPD 10, back-dash 0x2a = OPD 14, slide
# 0x18 = OPD 15 with SE 5 by vt+0x248 = 1), dive kick allowed (vt+0x258 = 1), look-up state 0x21 PROVOC voice at her 3.42 s, death anim 0x46 = OPD 25,
# voices from the DLL cue table (VX_MAR_). Doves / beasts / Xuan Wu: maria_test. Prints PASS/FAIL per check.
extends SceneTree
const FLOOR := 480
var p: Player
var fails := 0

func _init() -> void:
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3   # solid floor row
	var def: CharacterDef = load("res://characters/maria/maria.tres")
	p = Player.new()
	p.def = def
	p.hit = h
	p.use_script = true
	p.fx = 320.0; p.fy = FLOOR; p.on_ground = true
	root.add_child(p)
	await physics_frame
	# --- step 2: player_maria.def record
	_check("record: char id 9, HP 300, MP 100", def.char_id * 1000000 + def.hp * 1000 + def.mp, 9300100.0, 0)
	_check("record: STR 5 INT 6 CON 2 MND 6 LCK 8", def.str_stat * 10000 + def.int_stat * 1000 + def.con * 100 + def.mnd * 10 + def.lck, 56268.0, 0)
	_check("slot bits 0x4ffc", def.slot_bits, 0x4ffc, 0)
	var gear: Dictionary = ItemCatalog.START_EQUIPMENT["Maria"]
	_check("start gear 128 / 747 / 2215 / 2212 / 2211 / 2213 / RB 2214 in slots 0 / 3 / 8..12", 1.0 if gear == {0: 128, 3: 747, 8: 2215, 9: 2212, 10: 2211, 11: 2213, 12: 2214} else 0.0, 1.0, 0)
	_check("max HP + MP 400", p.max_hp + p.max_mp, 400, 0)
	# --- steps 3 / 8: DLL rect -4,-10,4,21 (low 7..21) from her origin 22 px above the feet (record +0x10 = -22, vt+0x25c -21)
	_check("body box -4,-10,4,21 from the origin = -4,-32,8,31 from the feet", 1.0 if def.body_box == Rect2(-4, -32, 8, 31) else 0.0, 1.0, 0)
	_check("low box -4,7,4,21 = -4,-15,8,14 from the feet", 1.0 if def.low_box == Rect2(-4, -15, 8, 14) else 0.0, 1.0, 0)
	_check("sprite origin 22 px above the feet", def.sprite_origin.y, -22.0, 0)
	var idle := String(p.spr.animation)
	var io: Vector2 = p.spr.sprite_frames.get_meta("offsets")[idle][0]
	var it := p.spr.sprite_frames.get_frame_texture(idle, 0)
	_check("idle frame bottom row at the box bottom (feet - 1; the offsets include sprite_origin)", io.y + it.get_height() - 1, -1.0, 0)
	# --- step 4: dive kick allowed (vt+0x258 = li r3, 1)
	_check("dive kick allowed (vt+0x258 = 1)", 1.0 if def.dive_kick else 0.0, 1.0, 0)
	# --- steps 3 / 4 / 8: shared movement through her table
	p.script_in = Vector3(0, 1, 0); await physics_frame
	for i in 10: await physics_frame
	p.script_in = Vector3.ZERO; await physics_frame
	p.script_in = Vector3(0, 1, 0); await physics_frame
	_check("double jump anim 0x20 -> OPD 10", 1.0 if p.air_jump_used and p.spr.animation == "a%03d" % def.opd_of(0x20) and def.opd_of(0x20) == 10 else 0.0, 1.0, 0)
	_check("double jump vy -203 (held)", p.vel.y, -203.0 + 580.0 / 60.0, 0.5)
	var f := 0
	while not p.on_ground and f < 300:
		await physics_frame; f += 1
	p.script_in = Vector3.ZERO
	for i in 60: await physics_frame
	# slide: Enter 0x83491958 sets anim 0x18 (OPD 15 SLIDING2; no 0x17 in her table), helper 0x8349beb8 pushes SE 5 since vt+0x248 = 1
	SePlayer.played.clear()
	p.script_in = Vector3(0, 0, 1); await physics_frame
	p.script_in = Vector3(0, 1, 1); await physics_frame
	_check("slide entry 270 px/s", p.slide_vx, 270.0 * p.facing, 0.01)
	_check("slide SE 5 SE_PL_SLIDE2 (vt+0x248 = 1)", 1.0 if "SE_PL_SLIDE2" in SePlayer.played and not "SE_PL_SLIDE1" in SePlayer.played else 0.0, 1.0, 0)
	var all15 := true
	for i in 30:
		all15 = all15 and (p.slide_t < 0.0 or p.spr.animation == "a015")
		await physics_frame
	_check("slide plays OPD 15 (anim 0x18; the slow-phase 0x1b = OPD 16 is a shared gap)", 1.0 if all15 and def.opd_of(0x18) == 15 and def.opd_of(0x17) < 0 else 0.0, 1.0, 0)
	p.script_in = Vector3.ZERO
	for i in 60: await physics_frame
	p.script_dash = true; await physics_frame
	_check("back-dash anim 0x2a -> OPD 14", 1.0 if p.spr.animation == "a014" else 0.0, 1.0, 0)
	p.script_dash = false
	for i in 40: await physics_frame
	# --- state 0x21: Up held in idle -> anim 6 (OPD 18); PROVOC voice (variant 0xe) once at 3.42 s (her Enter 0x83492490 overwrites +0x14 with [0x83482140] = 3.42)
	SePlayer.played.clear()
	p.script_up = true
	var at := -1
	var n_provoc := 0
	for i in 480:
		await physics_frame
		if "VX_MAR_PROVOC" in SePlayer.played:
			if at < 0: at = i + 1
			n_provoc += SePlayer.played.count("VX_MAR_PROVOC")
			SePlayer.played.clear()
	p.script_up = false
	_check("look up: anim 6 -> OPD 18", def.opd_of(6), 18, 0)
	_check("look up: PROVOC once at 3.42 s (frame ~205)", at, 205, 2)
	_check("look up: PROVOC only once per hold", n_provoc, 1, 0)
	await physics_frame
	# --- steps 6 / 9: death anim and voices
	_check("death anim 0x46 -> OPD 25", def.opd_of(0x46), 25, 0)
	_check("petrify anims 0x41 / 0x40 -> OPD 43 / 42 (shared code, no own look pick)", def.opd_of(0x41) * 100 + def.opd_of(0x40), 4342, 0)
	_check("hurt / death voices from the DLL cue table", 1.0 if SePlayer.voice_cue(7, p) == "VX_MAR_DAM1" and SePlayer.death_cue(p).begins_with("VX_MAR_OUT") else 0.0, 1.0, 0)
	_check("attack voices 5 / 6 empty in her table (no cue), 1..4 play", 1.0 if SePlayer.stream(SePlayer.voice_cue(5, p)) == null and SePlayer.stream(SePlayer.voice_cue(1, p)) != null else 0.0, 1.0, 0)
	p.die(1)
	await physics_frame
	_check("die(): death anim a025 plays", 1.0 if p.dead and p.spr.animation == "a025" else 0.0, 1.0, 0)
	print("DONE fails=", fails)
	quit(1 if fails else 0)

func _check(name: String, got: float, want: float, tol: float) -> void:
	var ok: bool = abs(got - want) <= tol
	print("%s %s: got %.3f want %.3f" % ["PASS" if ok else "FAIL", name, got, want])
	if not ok:
		fails += 1
