# Headless test: godot --headless --path godot --script res://tests/characters/alucard_weapon_rows_test.gd
# Roadmap M2/06: Alucard's crouch 0x18 / air 0x19 Enters (body anims), the weapon stroke pick vt+0x414 (rec+0x40 + posture / direction offset), the chapter 1
# special rows (Tonfa 0x4b, Takemitsu 0xe, Blue Knuckles 0x39 cast, Bare Knuckles 0x79 lock), spells in the air (only Summon / Tetra Spirit, no pose, 1 s slot
# cooldown) and Mist (15 MP at the press, host init 0x82445d78 -> personalskillset row 0 o08; 0.2 s re-use). Values: CHARACTERS.md "Alucard weapon rows", CHARACTER_PHYSICS.md "Alucard". Prints PASS/FAIL per check.
extends SceneTree
const FLOOR := 480
var fails := 0

class Dummy extends Node2D:
	var hp := 1000.0
	var removed := false
	var got: Array = []
	func hurt_boxes() -> Array:
		return [Rect2(position + Vector2(-8, -48), Vector2(16, 48))]
	func receive_hit(power: float, _flags := 0) -> float:
		got.append(power)
		return power

func _player(world: Node2D) -> Player:
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	var p := Player.new()
	p.def = load("res://characters/alucard/alucard.tres")
	p.hit = h
	p.use_script = true
	p.fx = 320.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(320, FLOOR)
	world.add_child(p)
	return p

func _weapon(atk: AlucardAttack, row: int) -> void:
	atk.cooldowns = [0.0, 0.0]
	atk.set_hands(ItemDef.of(51 + row), null)

# One swing from a set posture: stance "stand" / "crouch" / "rise" / "fall", aim = held direction (x, y +1 = down).
func _swing(p: Player, atk: AlucardAttack, stance: String, aim := Vector2.ZERO) -> bool:
	atk.cancel()
	atk.cooldowns = [0.0, 0.0]
	atk.script_aim = aim
	p.on_ground = stance in ["stand", "crouch"]
	p.crouching = stance == "crouch"
	p.down_input = stance == "crouch" or aim.y > 0.0
	p.air = Player.Air.NONE if p.on_ground else (Player.Air.FALL if stance == "fall" else Player.Air.RISE)
	return atk.request(0)

func _init() -> void:
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	var world := Node2D.new()
	root.add_child(world)
	var p := _player(world)
	var d := Dummy.new()
	d.position = Vector2(340, FLOOR)
	world.add_child(d)
	var atk := AlucardAttack.new()
	p.add_child(atk)
	atk.setup_alucard(p, null, p.def)
	atk.enemies = [d]
	p.attack = atk
	await physics_frame
	# --- re-hit: Alucard uses byte 1 of rec+0x28 (vt+0x200 = 1), byte 0 when it is 0xff (PLAYER_SYSTEMS.md 5)
	var differ := 0
	var rehit_ok := true
	for row in 140:
		var it := ItemDef.of(51 + row)
		if it == null or it.kind != 3 or not _has_anims(atk._weapon_dir(it)):
			continue
		var o28 := int(it.row.get("o28", 0))
		var b0 := (o28 >> 8) & 0xff
		var b1 := o28 & 0xff
		atk.set_hands(it, null)
		var want := float(b0 if b1 == 0xff else b1) / 59.94
		rehit_ok = rehit_ok and absf(atk.rehit_time - want) < 0.0001
		differ += 1 if (b1 != 0xff and b1 != b0) else 0
	_eq("re-hit time = byte 1 for every weapon row (rows that differ from byte 0: %d)" % differ, 1 if rehit_ok and differ > 0 else 0, 1)
	atk.set_hands(ItemDef.of(51 + 47), null)
	# --- stroke offset table vt+0x414 (0x830115a0 / 0x830116c8 / 0x83011788)
	var none := Vector2.ZERO
	var down := Vector2(0, 1)
	var diag := Vector2(1, 1)
	_eq("generic stand 0", AlucardWeaponTable.stroke_offset(47, 4, 0, none), 0)
	_eq("generic crouch 1, diagonal 2", AlucardWeaponTable.stroke_offset(47, 4, 1, down) * 10 + AlucardWeaponTable.stroke_offset(47, 4, 1, diag), 12)
	_eq("generic rising 3", AlucardWeaponTable.stroke_offset(47, 4, 2, down), 3)
	_eq("generic falling 4, down 5", AlucardWeaponTable.stroke_offset(47, 4, 3, none) * 10 + AlucardWeaponTable.stroke_offset(47, 4, 3, down), 45)
	_eq("knuckles / Takemitsu = posture", AlucardWeaponTable.stroke_offset(14, 8, 3, down) * 10 + AlucardWeaponTable.stroke_offset(59, 10, 1, diag), 31)
	_eq("Tonfa falling down 4", AlucardWeaponTable.stroke_offset(0x4b, 0x14, 3, down), 4)
	_eq("Baselard crouch diag 3, falling down 5", AlucardWeaponTable.stroke_offset(0x6f, 2, 1, diag) * 10 + AlucardWeaponTable.stroke_offset(0x6f, 2, 3, down), 35)
	_eq("Estoc 0", AlucardWeaponTable.stroke_offset(0x73, 6, 3, down), 0)
	# --- Alucart Sword (row 47): body and weapon anim per stance
	var cases := [["stand", none, 47, "SS00_TACHI"], ["crouch", none, 51, "SS00_SHITA"], ["crouch", diag, 52, "SS00_NANAME"],
		["rise", none, 54, "SS00_J_UE"], ["fall", none, 55, "SS00_J_OCHI"], ["fall", down, 56, "SS00_J_SHITA"]]
	for c in cases:
		_swing(p, atk, c[0], c[1])
		_eq("Alucart %s %s: body OPD" % [c[0], c[1]], p.def.opd_of(atk.body_id), c[2])
		_ok("Alucart %s %s: weapon %s" % [c[0], c[1], c[3]], _wname(atk) == c[3], _wname(atk))
	_swing(p, atk, "crouch")
	_eq("crouch recovery 0x84 -> OPD 53", atk.recovery_ids[1], 53)
	_swing(p, atk, "fall")
	_eq("no air recovery", atk.recovery_ids[0], 0)
	# --- SS01 set: Saber (row 42, rec+0x40 = 6)
	_weapon(atk, 42)
	_swing(p, atk, "stand")
	_ok("Saber stand: SS01_TACHI", _wname(atk) == "SS01_TACHI", _wname(atk))
	_swing(p, atk, "fall", down)
	_ok("Saber falling down: SS01_J_SHITA", _wname(atk) == "SS01_J_SHITA", _wname(atk))
	# --- Takemitsu (row 0xe, 4 anims): falling with down = J_DOWN (index 3), body never NANAME / J_SHITA
	_weapon(atk, 14)
	_swing(p, atk, "fall", down)
	_ok("Takemitsu falling: SS11_J_DOWN", _wname(atk) == "SS11_J_DOWN", _wname(atk))
	_eq("Takemitsu falling down keeps body 0x7c", atk.body_id, 0x7c)
	_swing(p, atk, "crouch", diag)
	_eq("Takemitsu crouch diag keeps body 0x7a", atk.body_id, 0x7a)
	# --- Tonfa (row 0x4b): its own body anims
	_weapon(atk, 0x4b)
	_swing(p, atk, "stand")
	_eq("Tonfa stand body 0x49 -> OPD 79", p.def.opd_of(atk.body_id), 79)
	_ok("Tonfa stand weapon SS0E_TACHI", _wname(atk) == "SS0E_TACHI", _wname(atk))
	_swing(p, atk, "fall", down)
	_eq("Tonfa falling down body 0x52 -> OPD 85", p.def.opd_of(atk.body_id), 85)
	_ok("Tonfa falling down weapon SS0E_J_SHITA", _wname(atk) == "SS0E_J_SHITA", _wname(atk))
	# --- Baselard (row 0x6f, type 2): fist body, knife strokes
	_weapon(atk, 0x6f)
	_swing(p, atk, "stand")
	_eq("Baselard stand body 0xa3", atk.body_id, 0xa3)
	_swing(p, atk, "fall", none)
	_eq("knife falls with 0xa5", atk.body_id, 0xa5)
	_ok("Baselard falling weapon SS0C_J_UP", _wname(atk) == "SS0C_J_UP", _wname(atk))
	# --- Bare Knuckles (row 0x79): fist anims + 5-frame lock
	_weapon(atk, 0x79)
	_swing(p, atk, "stand")
	_eq("Bare Knuckles body 0xa3", atk.body_id, 0xa3)
	_near("Bare Knuckles lock 0.0834 s", atk.lock_t, 0.0834, 0.001)
	# --- Blue Knuckles (row 0x39): body 0xd7, cooldown 0.5 s, the uppercut cast hits
	_weapon(atk, 0x39)
	d.got.clear()
	_swing(p, atk, "stand")
	_eq("Blue Knuckles body 0xd7 -> OPD 63", p.def.opd_of(atk.body_id), 63)
	_near("Blue Knuckles cooldown 0.5 s", atk.cooldowns[0], 0.5, 0.001)
	_eq("one cast object", atk.casts.size(), 1)
	var bk: AlucardBlueKnuckles = atk.casts[0]
	_near("cast starts at the feet - 8 (BK-P1 start offset added to the feet point)", bk.position.y, p.position.y - 8.0, 0.01)
	_ok("second press refused by the cooldown", not atk.request(0))
	var top := 0.0
	var out := 0.0
	for i in 12:
		await physics_frame
		if is_instance_valid(bk):
			top = minf(top, bk.offset.y)
			out = maxf(out, bk.offset.x * p.facing)
	_near("uppercut rises about 50 px (semi-implicit steps: 55 px analytic minus the first-step lag, BK-P1)", -top, 50.4, 2.0)
	_near("uppercut reaches about 25 px forward (semi-implicit steps, BK-P1)", out, 25.0, 2.0)
	_ok("uppercut hit the dummy", d.got.size() >= 1, str(d.got))
	for i in 30: await physics_frame
	_ok("cast gone after the trail (0.2 + 0.3 s)", not is_instance_valid(bk) or bk.dead)
	atk.cancel()
	atk.cooldowns = [0.0, 0.0]
	_swing(p, atk, "fall")
	_ok("Blue Knuckles in the air: cast only, no swing", not atk.attacking and atk.casts.size() == 1)
	atk.cancel()
	for c in atk.casts:
		c.queue_free()
	atk.casts.clear()
	p.on_ground = true; p.air = Player.Air.NONE; p.crouching = false; p.down_input = false
	_weapon(atk, 47)
	for i in 10: await physics_frame
	# --- spells in the air: only Summon / Tetra Spirit, no pose, 1 s slot cooldown
	var save := SaveData.new_game()
	save.init_character(2, ItemCatalog.START_EQUIPMENT["Alucard"])
	save.acquire(AlucardSpells.HELLFIRE, 1)
	save.set_equip(2, 9, AlucardSpells.HELLFIRE)
	var sp := AlucardSpells.new()
	p.add_child(sp)
	sp.setup_alucard(p, world, p.def, atk, save)
	p.soul = sp
	p.mp = 100.0
	p.on_ground = false; p.air = Player.Air.FALL
	_ok("Hellfire refused in the air", not sp.request(SomaSouls.SLOT_B + 1))
	_near("no MP paid for it", p.mp, 100.0, 0.01)
	_ok("Summon Spirit accepted in the air", sp.request(SomaSouls.SLOT_B))
	_ok("no cast pose in the air", not sp.casting)
	_eq("spirit pushed", sp.shots.size(), 1)
	_near("B slot cooldown 1 s", sp.cooldowns[0], 1.0, 0.001)
	_ok("second air cast refused", not sp.request(SomaSouls.SLOT_B))
	p.on_ground = true; p.air = Player.Air.NONE
	_ok("cooldown also refuses on the ground", not sp.request(SomaSouls.SLOT_B))
	for i in 62: await physics_frame
	p.on_ground = true; p.air = Player.Air.NONE
	_ok("after 1 s the slot casts again", sp.request(SomaSouls.SLOT_B))
	for s in sp.shots:
		s.queue_free()
	sp.cancel()
	for i in 90: await physics_frame
	# --- Mist: 15 MP (obj+0x2fc = personalskillset row 0 o08, written by the host init) and 0.2 s before the next one
	var mist := AlucardMist.new()
	p.add_child(mist)
	mist.setup(p, p.def)
	p.mp = 50.0
	mist.script_press = true
	await physics_frame
	_ok("mist entered", mist.busy())
	_near("mist costs 15 MP", p.mp, 35.0, 0.1)
	while mist.busy():
		await physics_frame
	mist.script_press = true
	await physics_frame
	_ok("re-press within 0.2 s refused", not mist.busy())
	for i in 13: await physics_frame
	mist.script_press = true
	await physics_frame
	_ok("re-press after 0.2 s accepted", mist.busy())
	print("DONE fails=", fails)
	quit(1 if fails else 0)

func _eq(name: String, got: int, want: int) -> void:
	_ok(name, got == want, "got %d want %d" % [got, want])

func _near(name: String, got: float, want: float, tol: float) -> void:
	_ok(name, absf(got - want) <= tol, "got %.4f want %.4f" % [got, want])

func _ok(name: String, ok: bool, info := "") -> void:
	print("%s %s %s" % ["PASS" if ok else "FAIL", name, info])
	if not ok:
		fails += 1

func _wname(atk: AlucardAttack) -> String:   # OPD anim name of the running stroke (OpdLoader names them a000..)
	var data = JSON.parse_string(FileAccess.get_file_as_string(atk.weapon_dir + "/object.json"))
	var names: Array = data.anims.map(func(a): return a.name)
	return names[atk.stroke] if atk.stroke < names.size() else "?"

func _has_anims(dir: String) -> bool:   # "" = no weapon sprite (fine); else the OPD folder must list an anim
	if dir == "":
		return true
	var data = JSON.parse_string(FileAccess.get_file_as_string(dir + "/object.json"))
	return data is Dictionary and not data.get("anims", []).is_empty()
