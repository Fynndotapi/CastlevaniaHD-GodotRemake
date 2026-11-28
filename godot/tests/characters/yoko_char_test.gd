# Headless test: godot --headless --path godot --script res://tests/characters/yoko_char_test.gd
# Yoko character checklist (docs/characters/yoko.md "Routines table" .. "Body ..."): base record (player_yoko.def), DLL rect vt+0x290 from the feet,
# sprite origin, shared movement through her anim table 0x833f21b0 (double jump 0x20 = OPD 10, back-dash 0x2a = OPD 19, slide 0x18 = OPD 20 with
# SE 5 by vt+0x248 = 1), no dive kick (vt+0x258 = 0), look-up state 0x21 PROVOC voice at the shared 1.5 s, death anim 0x46 = OPD 28,
# voices from the DLL cue table (VX_YOK_). Staff / spirits: yoko_test. Prints PASS/FAIL per check.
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
	var def: CharacterDef = load("res://characters/yoko/yoko.tres")
	p = Player.new()
	p.def = def
	p.hit = h
	p.use_script = true
	p.fx = 320.0; p.fy = FLOOR; p.on_ground = true
	root.add_child(p)
	await physics_frame
	# --- step 2: player_yoko.def record
	_check("record: char id 8, HP 300, MP 100", def.char_id * 1000000 + def.hp * 1000 + def.mp, 8300100.0, 0)
	_check("record: STR 4 INT 8 CON 4 MND 6 LCK 5", def.str_stat * 10000 + def.int_stat * 1000 + def.con * 100 + def.mnd * 10 + def.lck, 48465.0, 0)
	_check("slot bits 0x4ffc", def.slot_bits, 0x4ffc, 0)
	var gear: Dictionary = ItemCatalog.START_EQUIPMENT["Yoko"]
	_check("start gear 164 / 747 / 2161 / 2163 / 2161 / 2162 in slots 0 / 3 / 8..11", 1.0 if gear == {0: 164, 3: 747, 8: 2161, 9: 2163, 10: 2161, 11: 2162} else 0.0, 1.0, 0)
	_check("max HP + MP 400", p.max_hp + p.max_mp, 400, 0)
	# --- steps 3 / 8: DLL rect -4,-40,4,-1 (low -16) from the feet; vt+0x25c writes 1.0 as Soma's: sprite hangs off the feet
	_check("body box -4,-40,4,-1", 1.0 if def.body_box == Rect2(-4, -40, 8, 39) else 0.0, 1.0, 0)
	_check("low box -4,-16,4,-1", 1.0 if def.low_box == Rect2(-4, -16, 8, 15) else 0.0, 1.0, 0)
	var idle := String(p.spr.animation)
	var io: Vector2 = p.spr.sprite_frames.get_meta("offsets")[idle][0]
	var it := p.spr.sprite_frames.get_frame_texture(idle, 0)
	_check("idle frame bottom row at the box bottom (feet - 1)", io.y + it.get_height() - 1 + def.sprite_origin.y, -1.0, 0)
	# --- step 4: no dive kick (vt+0x258 = li r3, 0)
	_check("dive kick refused (vt+0x258 = 0)", 1.0 if not def.dive_kick else 0.0, 1.0, 0)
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
	# slide: Enter 0x83401628 -> 0x83408af8 sets anim 0x18 (OPD 20; no 0x17 in her table); SE 5 since vt+0x248 = 1
	SePlayer.played.clear()
	p.script_in = Vector3(0, 0, 1); await physics_frame
	p.script_in = Vector3(0, 1, 1); await physics_frame
	_check("slide entry 270 px/s", p.slide_vx, 270.0 * p.facing, 0.01)
	_check("slide SE 5 SE_PL_SLIDE2 (vt+0x248 = 1)", 1.0 if "SE_PL_SLIDE2" in SePlayer.played and not "SE_PL_SLIDE1" in SePlayer.played else 0.0, 1.0, 0)
	var all15 := true
	for i in 30:
		all15 = all15 and (p.slide_t < 0.0 or p.spr.animation == "a020")
		await physics_frame
	_check("slide plays OPD 20 (anim 0x18; the slow-phase 0x1b = OPD 21 is a shared gap)", 1.0 if all15 and def.opd_of(0x18) == 20 and def.opd_of(0x17) < 0 else 0.0, 1.0, 0)
	p.script_in = Vector3.ZERO
	for i in 60: await physics_frame
	p.script_dash = true; await physics_frame
	_check("back-dash anim 0x2a -> OPD 19", 1.0 if p.spr.animation == "a019" else 0.0, 1.0, 0)
	p.script_dash = false
	for i in 40: await physics_frame
	# --- state 0x21: Up held in idle -> anim 6 (OPD 22); PROVOC voice (variant 0xe) once at the shared 1.5 s (her Enter 0x8340af88 stores [0x833f20dc] = 1.5)
	SePlayer.played.clear()
	p.script_up = true
	var at := -1
	var n_provoc := 0
	for i in 420:
		await physics_frame
		if "VX_YOK_PROVOC" in SePlayer.played:
			if at < 0: at = i + 1
			n_provoc += SePlayer.played.count("VX_YOK_PROVOC")
			SePlayer.played.clear()
	p.script_up = false
	_check("look up: anim 6 -> OPD 22", def.opd_of(6), 22, 0)
	_check("look up: PROVOC once at 1.5 s (frame ~90)", at, 90, 2)
	_check("look up: PROVOC only once per hold", n_provoc, 1, 0)
	await physics_frame
	# --- steps 6 / 9: death anim and voices
	_check("death anim 0x46 -> OPD 28", def.opd_of(0x46), 28, 0)
	_check("petrify anims 0x41 / 0x40 -> OPD 38 / 37 (shared code, no own look pick)", def.opd_of(0x41) * 100 + def.opd_of(0x40), 3837, 0)
	_check("hurt / death voices from the DLL cue table", 1.0 if SePlayer.voice_cue(7, p) == "VX_YOK_DAM1" and SePlayer.death_cue(p).begins_with("VX_YOK_OUT") else 0.0, 1.0, 0)
	_check("attack voices 5 / 6 empty in her table (no cue), 1..4 play", 1.0 if SePlayer.stream(SePlayer.voice_cue(5, p)) == null and SePlayer.stream(SePlayer.voice_cue(1, p)) != null else 0.0, 1.0, 0)
	p.die(1)
	await physics_frame
	_check("die(): death anim a028 plays", 1.0 if p.dead and p.spr.animation == "a028" else 0.0, 1.0, 0)
	print("DONE fails=", fails)
	quit(1 if fails else 0)

func _check(name: String, got: float, want: float, tol: float) -> void:
	var ok: bool = abs(got - want) <= tol
	print("%s %s: got %.3f want %.3f" % ["PASS" if ok else "FAIL", name, got, want])
	if not ok:
		fails += 1
