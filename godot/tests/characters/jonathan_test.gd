# Headless test: godot --headless --path godot --script res://tests/characters/jonathan_test.gd
# Jonathan character checklist (docs/characters/jonathan.md "Routines table" .. "Body ..."): base record 0x1f8, DLL rect vt+0x290 from the feet,
# sprite origin, shared movement through his anim table 0x83122298 (double jump 0x20 = OPD 10, back-dash 0x2a = OPD 14, slide 0x18 = OPD 15 for the
# whole slide), death anim 0x46 = OPD 25, voices from the DLL cue table. Prints PASS/FAIL per check.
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
	var def: CharacterDef = load("res://characters/jonathan/jonathan.tres")
	p = Player.new()
	p.def = def
	p.hit = h
	p.use_script = true
	p.fx = 320.0; p.fy = FLOOR; p.on_ground = true
	root.add_child(p)
	await physics_frame
	# --- step 2: player_default.def record 0x1f8
	_check("record: char id 3, HP 300, MP 100", def.char_id * 1000000 + def.hp * 1000 + def.mp, 3300100.0, 0)
	_check("record: STR 5 INT 3 CON 7 MND 4 LCK 6", def.str_stat * 10000 + def.int_stat * 1000 + def.con * 100 + def.mnd * 10 + def.lck, 53746.0, 0)
	_check("slot bits 0x4ffc", def.slot_bits, 0x4ffc, 0)
	var gear: Dictionary = ItemCatalog.START_EQUIPMENT["Jonathan"]
	_check("start gear 174 / 712 / 1551 / 2231 in slots 0 / 3 / 8 / 12", 1.0 if gear == {0: 174, 3: 712, 8: 1551, 12: 2231} else 0.0, 1.0, 0)
	_check("max HP + MP 400", p.max_hp + p.max_mp, 400, 0)
	# --- steps 3 / 8: DLL rect -4,-43,4,-1 (low -16) from the feet; the body sprite hangs off the feet (vt+0x25c writes 1.0 as Soma's)
	_check("body box -4,-43,4,-1", 1.0 if def.body_box == Rect2(-4, -43, 8, 42) else 0.0, 1.0, 0)
	_check("low box -4,-16,4,-1", 1.0 if def.low_box == Rect2(-4, -16, 8, 15) else 0.0, 1.0, 0)
	var idle := String(p.spr.animation)   # the idle anim playing now (his table has no id 1)
	var io: Vector2 = p.spr.sprite_frames.get_meta("offsets")[idle][0]
	var it := p.spr.sprite_frames.get_frame_texture(idle, 0)
	_check("idle frame bottom row at the box bottom (feet - 1)", io.y + it.get_height() - 1 + def.sprite_origin.y, -1.0, 0)
	# --- steps 3 / 4 / 8: shared movement through his table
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
	# slide: Enter sets anim 0x18 (no 0x17 in his table, no switch in his Update 0x831391c8) -> OPD 15 for the whole slide
	SePlayer.played.clear()
	p.script_in = Vector3(0, 0, 1); await physics_frame
	p.script_in = Vector3(0, 1, 1); await physics_frame
	_check("slide entry 270 px/s", p.slide_vx, 270.0 * p.facing, 0.01)
	_check("slide SE 4 SE_PL_SLIDE1 (vt+0x248 = 0)", 1.0 if "SE_PL_SLIDE1" in SePlayer.played else 0.0, 1.0, 0)
	var all15 := true
	for i in 30:
		all15 = all15 and (p.slide_t < 0.0 or p.spr.animation == "a015")
		await physics_frame
	_check("slide plays OPD 15 throughout", 1.0 if all15 and def.opd_of(0x18) == 15 and def.opd_of(0x17) < 0 else 0.0, 1.0, 0)
	p.script_in = Vector3.ZERO
	for i in 60: await physics_frame
	p.script_dash = true; await physics_frame
	_check("back-dash anim 0x2a -> OPD 14", 1.0 if p.spr.animation == "a014" else 0.0, 1.0, 0)
	p.script_dash = false
	for i in 40: await physics_frame
	# --- steps 6 / 9: death anim and voices
	_check("death anim 0x46 -> OPD 25", def.opd_of(0x46), 25, 0)
	_check("hurt / death voices from the DLL cue table", 1.0 if SePlayer.voice_cue(7, p) == "VX_JON_DAM1" and SePlayer.death_cue(p).begins_with("VX_JON_OUT") else 0.0, 1.0, 0)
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
