# Headless test: godot --headless --path godot --script res://tests/characters/julius_char_test.gd
# Julius character checklist (docs/characters/julius.md "Routines table" .. "Body ..."): base record (player_julius.def), DLL rect vt+0x290 -4,-40,4,-1
# (low -4,-16,4,-1, no state exception) from the host position = the feet (origin-relative OPD frames), shared movement through his anim table 0x832d22b8
# (double jump 0x20 = OPD 10, back-dash 0x2a = OPD 20, slide 0x18 = OPD 21 with SE 4 by vt+0x248 = 0), dive kick allowed (vt+0x258 = 1; 0x2d / 0x2e = OPD
# 32 / 31) and its Enter voice vt+0x47c = 4, look-up state 0x21 (anim 6 = OPD 30, PROVOC voice 0xe), death anim 0x46 = OPD 28, voices from the DLL cue
# table (vt+0x450 0x832d2b58: VX_JUL_ATK1..4, DAM1..4, OUT1/2, RECOVER, PROVOC, CONDITION, ETC3 for the Omnia Vanitas). Lash / swing / arts: julius_test.
# Prints PASS/FAIL per check.
extends SceneTree
var th := TestHarness.new(self)
const FLOOR := 480
var p: Player

func _init() -> void:
	GameInput.setup()
	var world := Node2D.new()
	root.add_child(world)
	var h := StageHit.new()
	h.w = 80; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3   # solid floor row
	var kit := CharacterRegistry.kit(4)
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
	# --- step 2: player_julius.def (DLC pack 11)
	th.check_near("record: char id 4, HP 300, MP 100", def.char_id * 1000000 + def.hp * 1000 + def.mp, 4300100.0, 0)
	th.check_near("record: STR 7 INT 7 CON 4 MND 4 LCK 5", def.str_stat * 10000 + def.int_stat * 1000 + def.con * 100 + def.mnd * 10 + def.lck, 77445.0, 0)
	th.check_near("slot bits 0x4ffc", def.slot_bits, 0x4ffc, 0)
	var gear: Dictionary = ItemCatalog.START_EQUIPMENT["Julius"]
	th.check_near("start gear Vampire Killer 174 / Cloth Tunic 712 / Knife / RB Swing Whip 8323", 1.0 if gear == {0: 174, 3: 712, 8: 1551, 12: 8323} else 0.0, 1.0, 0)
	th.check_near("HUD face g_face03 (char id - 1)", p.face_id, 3, 0)
	# --- steps 3 / 8: DLL rect -4,-40,4,-1 / low -4,-16,4,-1 from the host position = the feet
	th.check_near("body box -4,-40,4,-1", 1.0 if def.body_box == Rect2(-4, -40, 8, 39) else 0.0, 1.0, 0)
	th.check_near("low box -4,-16,4,-1", 1.0 if def.low_box == Rect2(-4, -16, 8, 15) else 0.0, 1.0, 0)
	th.check_near("sprite origin at the feet", def.sprite_origin.y, 0.0, 0)
	var idle := String(p.spr.animation)
	var io: Vector2 = p.spr.sprite_frames.get_meta("offsets")[idle][0]
	var it := p.spr.sprite_frames.get_frame_texture(idle, 0)
	var img := it.get_image()
	var low := 0
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.0:
				low = y
	print("idle ", idle, " offset ", io, " h ", it.get_height(), " lowest opaque row ", low)
	th.check_near("idle frame's lowest opaque row at the box bottom (feet - 1)", io.y + low, -1.0, 1)
	th.check_near("standing: body box", 1.0 if p._posture_box() == def.body_box else 0.0, 1.0, 0)
	# --- step 4: dive kick allowed (vt+0x258 = li r3, 1), anims 0x2d / 0x2e = OPD 32 / 31
	th.check_near("dive kick allowed (vt+0x258 = 1)", 1.0 if def.dive_kick else 0.0, 1.0, 0)
	th.check_near("dive kick anims 0x2d / 0x2e -> OPD 32 / 31", def.opd_of(0x2d) * 100 + def.opd_of(0x2e), 3231, 0)
	th.check_near("dive kick Enter voice vt+0x47c = 4 (Soma / Jonathan 3, Richter 0)", def.dive_kick_voice * 100.0, 400.0, 0)
	# --- steps 3 / 4 / 8: shared movement through his table
	p.script_in = Vector3(0, 1, 0); await physics_frame
	for i in 10: await physics_frame
	p.script_in = Vector3.ZERO; await physics_frame
	p.script_in = Vector3(0, 1, 0); await physics_frame
	th.check_near("double jump anim 0x20 -> OPD 10", 1.0 if p.air_jump_used and p.spr.animation == "a%03d" % def.opd_of(0x20) and def.opd_of(0x20) == 10 else 0.0, 1.0, 0)
	th.check_near("double jump vy -203 (held)", p.vel.y, -203.0 + 580.0 / 60.0, 0.5)
	var f := 0
	while not p.on_ground and f < 300:
		await physics_frame; f += 1
	p.script_in = Vector3.ZERO
	for i in 60: await physics_frame
	# slide: the shared slide Enter (anim 0x18 = OPD 21 `sly`), SE 4 since vt+0x248 = 0
	SePlayer.played.clear()
	p.script_in = Vector3(0, 0, 1); await physics_frame
	p.script_in = Vector3(0, 1, 1); await physics_frame
	th.check_near("slide entry 270 px/s", p.slide_vx, 270.0 * p.facing, 0.01)
	th.check_near("slide SE 4 SE_PL_SLIDE1 (vt+0x248 = 0)", 1.0 if "SE_PL_SLIDE1" in SePlayer.played and not "SE_PL_SLIDE2" in SePlayer.played else 0.0, 1.0, 0)
	var slid := true
	for i in 30:
		slid = slid and (p.slide_t < 0.0 or p.spr.animation == "a021")
		await physics_frame
	th.check_near("slide plays OPD 21 on the flat (anim 0x18; 0x1b = OPD 29 on a steep down slope: not built)", 1.0 if slid and def.opd_of(0x18) == 21 and def.opd_of(0x1b) == 29 else 0.0, 1.0, 0)
	p.script_in = Vector3.ZERO
	for i in 60: await physics_frame
	p.script_dash = true; await physics_frame
	th.check_near("back-dash anim 0x2a -> OPD 20", 1.0 if p.spr.animation == "a020" else 0.0, 1.0, 0)
	p.script_dash = false
	for i in 40: await physics_frame
	# --- state 0x21: Up held in idle -> anim 6 (OPD 30 `tyouhatsu`); the shared Update writes variant 0xe at 1.5 s = VX_JUL_PROVOC
	SePlayer.played.clear()
	p.script_up = true
	var looked := false
	for i in 120:
		await physics_frame
		looked = looked or p.spr.animation == "a030"
	var heard := SePlayer.played.duplicate()
	p.script_up = false
	await physics_frame
	th.check_near("look up: anim 6 -> OPD 30 plays", 1.0 if looked and def.opd_of(6) == 30 else 0.0, 1.0, 0)
	th.check_near("look up: PROVOC voice past 1.5 s", 1.0 if "VX_JUL_PROVOC" in heard else 0.0, 1.0, 0)
	th.check_near("no glyph absorb (vt+0x254 = 0)", 0.0 if p.absorbs_glyphs() else 1.0, 1.0, 0)
	for i in 10: await physics_frame
	# --- steps 6 / 9: death anim and voices
	th.check_near("death anim 0x46 -> OPD 28", def.opd_of(0x46), 28, 0)
	th.check_near("petrify anims 0x41 / 0x40 -> OPD 42 / 41", def.opd_of(0x41) * 100 + def.opd_of(0x40), 4241, 0)
	th.check_near("held anim 0xfc -> OPD 26", def.opd_of(0xfc), 26, 0)
	th.check_near("attack variants 1..4 = VX_JUL_ATK1..4", 1.0 if [1, 2, 3, 4].all(func(v): return SePlayer.voice_cue(v, p) == "VX_JUL_ATK%d" % v) else 0.0, 1.0, 0)
	th.check_near("hurt variants 7..10 = VX_JUL_DAM1..4", 1.0 if [7, 8, 9, 10].all(func(v): return SePlayer.voice_cue(v, p) == "VX_JUL_DAM%d" % (v - 6)) else 0.0, 1.0, 0)
	th.check_near("RECOVER / PROVOC / CONDITION cues", 1.0 if SePlayer.voice_cue(0xd, p) == "VX_JUL_RECOVER" and SePlayer.voice_cue(0xe, p) == "VX_JUL_PROVOC" and SePlayer.voice_cue(0xf, p) == "VX_JUL_CONDITION" else 0.0, 1.0, 0)
	var deaths := {}
	for i in 40: deaths[SePlayer.death_cue(p)] = true
	th.check_near("death voice: 0xb / 0xc = VX_JUL_OUT1 / OUT2", 1.0 if deaths.keys().all(func(c): return c == "VX_JUL_OUT1" or c == "VX_JUL_OUT2") and deaths.size() == 2 else 0.0, 1.0, 0)
	th.check_near("no Soma voice left", 1.0 if not SePlayer.voice_cue(7, p).begins_with("VX_SOM") else 0.0, 1.0, 0)
	th.check_near("VX_JUL_ATK1 / DAM1 / OUT1 waves load", 1.0 if SePlayer.stream("VX_JUL_ATK1") != null and SePlayer.stream("VX_JUL_DAM1") != null and SePlayer.stream("VX_JUL_OUT1") != null else 0.0, 1.0, 0)
	th.check_near("variants 5 / 6 name no wave (empty in his table)", 1.0 if SePlayer.stream(SePlayer.voice_cue(5, p)) == null and SePlayer.stream(SePlayer.voice_cue(6, p)) == null else 0.0, 1.0, 0)
	th.check_near("Omnia Vanitas Enter voice 0x48 = VX_JUL_ETC3 (0x832ef7a0 from 0x832e2758)", 1.0 if SePlayer.voice_cue(0x48, p) == "VX_JUL_ETC3" and SePlayer.stream("VX_JUL_ETC3") != null else 0.0, 1.0, 0)
	var arts := p.skill as BelmontArts
	var vrows := arts.table.filter(func(r): return r.has("voice"))
	th.check_near("only the Omnia Vanitas row names a voice (0x48)", 1.0 if vrows.size() == 1 and int(vrows[0]["art"]) == 7 and int(vrows[0]["voice"]) == 0x48 else 0.0, 1.0, 0)
	# the dive kick Enter plays variant 4
	SePlayer.played.clear()
	p.script_in = Vector3(0, 1, 0); await physics_frame
	for i in 6: await physics_frame
	p.script_in = Vector3.ZERO; await physics_frame
	p.script_in = Vector3(0, 1, 0); await physics_frame   # double jump
	p.script_in = Vector3.ZERO
	f = 0
	while p.vel.y < 0.0 and f < 200:
		await physics_frame; f += 1
	SePlayer.played.clear()
	p.script_in = Vector3(0, 1, 1); await physics_frame   # jump + down in the air after the double jump -> state 0x16
	await physics_frame
	p.script_in = Vector3.ZERO
	th.check_near("dive kick Enter plays VX_JUL_ATK4 and SE_PL_JUMP_KICK", 1.0 if "VX_JUL_ATK4" in SePlayer.played and "SE_PL_JUMP_KICK" in SePlayer.played else 0.0, 1.0, 0)
	f = 0
	while not p.on_ground and f < 300:
		await physics_frame; f += 1
	p.die(1)
	await physics_frame
	th.check_near("die(): death anim a028 plays", 1.0 if p.dead and p.spr.animation == "a028" else 0.0, 1.0, 0)
	th.finish()

