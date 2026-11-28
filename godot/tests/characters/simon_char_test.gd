# Headless test: godot --headless --path godot --script res://tests/characters/simon_char_test.gd
# Simon character checklist (docs/characters/simon.md "Routines table" .. "Body ..."): base record (player_simon.def), DLL rect vt+0x290 -4,-30,4,-1
# from the feet (vt+0x25c writes 1.0), shared movement through his anim table 0x835a1dd0 (double jump 0x20 = OPD 4, back-dash 0x2a = OPD 24, slide
# 0x18 = OPD 7 throughout with SE 4 by vt+0x248 = 0), dive kick allowed (vt+0x258 = 1; 0x2d / 0x2e = OPD 8 / 9), look-up state 0x21 (anim 6 = OPD 25,
# the PROVOC variant 0xe has no cue in his table), death anim 0x46 = OPD 15, voices from the DLL cue table (vt+0x450 0x835a2650: variants 6..0xb =
# VX_CIM_DAM, everything else silent). Lash / subweapons / weapon skill: simon_test. Prints PASS/FAIL per check.
extends SceneTree
const FLOOR := 480
var p: Player
var fails := 0

func _init() -> void:
	GameInput.setup()
	var world := Node2D.new()
	root.add_child(world)
	var h := StageHit.new()
	h.w = 80; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3   # solid floor row
	var kit := CharacterRegistry.kit(10)
	var def: CharacterDef = kit.player_def()
	p = Player.new()
	p.def = def
	p.hit = h
	p.use_script = true
	p.fx = 320.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(320, FLOOR)
	world.add_child(p)
	kit.build(p, null, SaveData.new())
	await physics_frame
	await physics_frame
	# --- step 2: player_simon.def (DLC pack 15)
	_check("record: char id 10, HP 300, MP 100", def.char_id * 1000000 + def.hp * 1000 + def.mp, 10300100.0, 0)
	_check("record: STR 7 INT 7 CON 5 MND 4 LCK 4", def.str_stat * 10000 + def.int_stat * 1000 + def.con * 100 + def.mnd * 10 + def.lck, 77544.0, 0)
	_check("slot bits 0x4ffc", def.slot_bits, 0x4ffc, 0)
	var gear: Dictionary = ItemCatalog.START_EQUIPMENT["Simon"]
	_check("start gear Vampire Killer 194 / Leather Plate 714 / Bible, Axe, Cross, Holy Water / no RB", 1.0 if gear == {0: 194, 3: 714, 8: 1556, 9: 1552, 10: 1554, 11: 1553} else 0.0, 1.0, 0)
	_check("HUD face g_face09 (char id - 1)", p.face_id, 9, 0)
	# --- steps 3 / 8: DLL rect -4,-30,4,-1 / low -4,-16,4,-1 from the feet (vt+0x25c writes 1.0 = record +0x10)
	_check("body box -4,-30,4,-1", 1.0 if def.body_box == Rect2(-4, -30, 8, 29) else 0.0, 1.0, 0)
	_check("low box -4,-16,4,-1", 1.0 if def.low_box == Rect2(-4, -16, 8, 15) else 0.0, 1.0, 0)
	_check("sprite origin at the feet", def.sprite_origin.y, 0.0, 0)
	var idle := String(p.spr.animation)
	var io: Vector2 = p.spr.sprite_frames.get_meta("offsets")[idle][0]
	var it := p.spr.sprite_frames.get_frame_texture(idle, 0)
	_check("idle frame bottom row at the box bottom (feet - 1)", io.y + it.get_height() - 1, -1.0, 1)
	_check("vacuum anim 0xfd unmapped (state 0x1d unreachable: vt+0x248 = 0)", def.opd_of(0xfd), -1, 0)
	# --- step 4: dive kick allowed (vt+0x258 = li r3, 1)
	_check("dive kick allowed (vt+0x258 = 1)", 1.0 if def.dive_kick else 0.0, 1.0, 0)
	_check("dive kick anims 0x2d / 0x2e -> OPD 8 / 9", def.opd_of(0x2d) * 100 + def.opd_of(0x2e), 809, 0)
	# --- steps 3 / 4 / 8: shared movement through her table
	p.script_in = Vector3(0, 1, 0); await physics_frame
	for i in 10: await physics_frame
	p.script_in = Vector3.ZERO; await physics_frame
	p.script_in = Vector3(0, 1, 0); await physics_frame
	_check("double jump anim 0x20 -> OPD 4", 1.0 if p.air_jump_used and p.spr.animation == "a%03d" % def.opd_of(0x20) and def.opd_of(0x20) == 4 else 0.0, 1.0, 0)
	_check("double jump vy -203 (held)", p.vel.y, -203.0 + 580.0 / 60.0, 0.5)
	var f := 0
	while not p.on_ground and f < 300:
		await physics_frame; f += 1
	p.script_in = Vector3.ZERO
	for i in 60: await physics_frame
	# slide: Enter 0x835b8ae0 = the shared slide Enter (anim 0x18 = OPD 7 'sly'; no 0x17 in his table), SE 4 since vt+0x248 = 0
	SePlayer.played.clear()
	p.script_in = Vector3(0, 0, 1); await physics_frame
	p.script_in = Vector3(0, 1, 1); await physics_frame
	_check("slide entry 270 px/s", p.slide_vx, 270.0 * p.facing, 0.01)
	_check("slide SE 4 SE_PL_SLIDE1 (vt+0x248 = 0)", 1.0 if "SE_PL_SLIDE1" in SePlayer.played and not "SE_PL_SLIDE2" in SePlayer.played else 0.0, 1.0, 0)
	var all7 := true
	for i in 30:
		all7 = all7 and (p.slide_t < 0.0 or p.spr.animation == "a007")
		await physics_frame
	_check("slide plays OPD 7 throughout (anim 0x18)", 1.0 if all7 and def.opd_of(0x18) == 7 and def.opd_of(0x17) < 0 else 0.0, 1.0, 0)
	p.script_in = Vector3.ZERO
	for i in 60: await physics_frame
	p.script_dash = true; await physics_frame
	_check("back-dash anim 0x2a -> OPD 24", 1.0 if p.spr.animation == "a024" else 0.0, 1.0, 0)
	p.script_dash = false
	for i in 40: await physics_frame
	# --- state 0x21: Up held in idle -> anim 6 (OPD 25 'ue b'); the shared Update writes variant 0xe at 1.5 s, which his cue table leaves empty
	SePlayer.played.clear()
	p.script_up = true
	var looked := false
	for i in 120:
		await physics_frame
		looked = looked or p.spr.animation == "a025"
	var heard := SePlayer.played.duplicate()
	p.script_up = false
	await physics_frame
	_check("look up: anim 6 -> OPD 25 plays", 1.0 if looked and def.opd_of(6) == 25 else 0.0, 1.0, 0)
	_check("look up: no voice past 1.5 s (variant 0xe empty in his table)", 1.0 if heard.filter(func(c): return String(c).begins_with("VX_")).is_empty() else 0.0, 1.0, 0)
	_check("no glyph absorb (vt+0x254 = 0)", 0.0 if p.absorbs_glyphs() else 1.0, 1.0, 0)
	for i in 10: await physics_frame
	# --- steps 6 / 9: death anim and voices
	_check("death anim 0x46 -> OPD 15", def.opd_of(0x46), 15, 0)
	_check("petrify anims 0x41 / 0x40 -> OPD 14 / 13", def.opd_of(0x41) * 100 + def.opd_of(0x40), 1413, 0)
	_check("held anim 0xfc -> OPD 10", def.opd_of(0xfc), 10, 0)
	_check("hurt voices 7..10 = VX_CIM_DAM", 1.0 if [7, 8, 9, 10].all(func(v): return SePlayer.voice_cue(v, p) == "VX_CIM_DAM") else 0.0, 1.0, 0)
	_check("attack variants 1..5 silent, 6 = VX_CIM_DAM (his table)", 1.0 if [1, 2, 3, 4, 5].all(func(v): return SePlayer.voice_cue(v, p) == "") and SePlayer.voice_cue(6, p) == "VX_CIM_DAM" else 0.0, 1.0, 0)
	_check("RECOVER / PROVOC / CONDITION silent", 1.0 if [0xd, 0xe, 0xf].all(func(v): return SePlayer.voice_cue(v, p) == "") else 0.0, 1.0, 0)
	var deaths := {}
	for i in 40: deaths[SePlayer.death_cue(p)] = true
	_check("death voice: 0xb = VX_CIM_DAM, 0xc empty", 1.0 if deaths.keys().all(func(c): return c == "VX_CIM_DAM" or c == "") and deaths.size() == 2 else 0.0, 1.0, 0)
	_check("VX_CIM_DAM wave loads", 1.0 if SePlayer.stream("VX_CIM_DAM") != null else 0.0, 1.0, 0)
	p.die(1)
	await physics_frame
	_check("die(): death anim a015 plays", 1.0 if p.dead and p.spr.animation == "a015" else 0.0, 1.0, 0)
	print("DONE fails=", fails)
	quit(1 if fails else 0)

func _check(name: String, got: float, want: float, tol: float) -> void:
	var ok: bool = abs(got - want) <= tol
	print("%s %s: got %.3f want %.3f" % ["PASS" if ok else "FAIL", name, got, want])
	if not ok:
		fails += 1
