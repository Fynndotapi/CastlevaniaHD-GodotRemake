# Headless test: godot --headless --path godot --script res://tests/characters/simon_test.gd
# Roadmap M2/19: Simon (docs/SIMON.md): registry, lobby row, kit parts (no held whip, no arts), data (anim map, body rect, DLC Vampire Killer row 143,
# 5-id mastery list), the lash (crouch stroke = weapon anim 1, no recovery), the whip level (wpaa / wpab / wpac by the sum of the subweapon levels)
# and the weapon skill (down, down-forward, forward + X: 5 MP, the Vampire Killer shot 0.1835 s after the Enter, 150 px/s, 1 s, then the fire end).
extends SceneTree
const FLOOR := 480
const F := BelmontCommands.FWD
const D := BelmontCommands.DOWN
const X := BelmontCommands.X
const R := BelmontCommands.RIGHT
var fails := 0
var p: Player
var skill: SimonSkill
var save: SaveData

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	# --- registry, def, lobby
	_eq("registry has Simon (10)", CharacterRegistry.has(10), true)
	var kit := CharacterRegistry.kit(10)
	_eq("kit: SimonKit, char 10", [kit is SimonKit, kit.char_id], [true, 10])
	var def: CharacterDef = kit.player_def()
	_eq("def: key, stats STR 7 INT 7 CON 5 MND 4 LCK 4", [def.key, def.str_stat, def.int_stat, def.con, def.mnd, def.lck], ["Simon", 7.0, 7.0, 5.0, 4.0, 4.0])
	_eq("def: body rect (DLL -4,-30,4,-1 / crouch -4,-16,4,-1, origin at the feet)", [def.body_box, def.low_box], [Rect2(-4, -30, 8, 29), Rect2(-4, -16, 8, 15)])
	_eq("anim map: lash 0xbb/0xbc/0xbd -> OPD 16/17/16, no recovery 0xbf, throw 0xef/0xf0 -> 18", [def.opd_of(0xbb), def.opd_of(0xbc), def.opd_of(0xbd), def.opd_of(0xbf), def.opd_of(0xef), def.opd_of(0xf0)], [16, 17, 16, -1, 18, 18])
	_eq("start gear: DLC Vampire Killer, Leather Plate, Bible / Axe / Cross / Holy Water", ItemCatalog.START_EQUIPMENT.get("Simon", {}), {0: 194, 3: 714, 8: 1556, 9: 1552, 10: 1554, 11: 1553})
	var lob := SoloLobby.new()
	root.add_child(lob)
	await process_frame
	lob._enter(SoloLobby.Mode.CHARS)
	var row := -1
	for i in SoloLobby.CHARACTERS.size():
		if SoloLobby.CHARACTERS[i].id == 10:
			row = i
	_eq("lobby: Simon row present and enabled", row >= 0 and lob.list.is_enabled(row), true)
	lob.queue_free()
	# --- the kit on a Player standing on a floor
	var world := Node2D.new()
	root.add_child(world)
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	p = Player.new()
	p.def = def
	p.hit = h
	p.use_script = true
	p.fx = 480.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(480, FLOOR)
	world.add_child(p)
	save = SaveData.new()
	kit.build(p, null, save)
	await physics_frame
	await physics_frame
	var atk := p.attack as SimonAttack
	skill = p.skill as SimonSkill
	var throws := p.soul as BelmontSubweapons
	throws.world = world
	_eq("kit parts: SimonAttack, BelmontSubweapons, SimonSkill, no held whip", [atk != null, throws != null, skill != null, atk.held_whip], [true, true, true, null])
	_eq("start whip row 143, ATK 10..60, level 0 sprite wpaa", [atk.weapon_row, atk.atk_min, atk.atk_max, atk.weapon_dir], [143, 10.0, 60.0, "res://assets/fx/weapon/wp/wpaa"])
	_eq("mastery list = 5 subweapons (no Ricochet Rock)", atk.skill_ids(), [1551, 1552, 1553, 1554, 1556])
	_eq("knife spawn shift (-8, +6)", throws.knife_shift, Vector2(-8, 6))
	# --- whip level rule
	_eq("whip level: sum 19 -> 0, 20 -> 1, 44 -> 1, 45 -> 2", [atk.level_for(19, 5), atk.level_for(20, 5), atk.level_for(44, 5), atk.level_for(45, 5)], [0, 1, 1, 2])
	# --- lash: standing = weapon anim 0, crack box 10,-28 49x14 (leather whip, frame 2); crouching = anim 1
	atk.cooldowns = [0.0, 0.0]
	_eq("ground lash requested, body OPD 16, stroke 0", [atk.request(0), atk.body_ids[0], atk.stroke], [true, 16, 0])
	var crack := false
	for i in 24:
		for b in atk.boxes():
			if (b as Rect2).size == Vector2(49, 14) and (b as Rect2).position - p.position == Vector2(10, -28):
				crack = true
		await physics_frame
	_eq("leather crack box 10,-28 49x14 from the feet", crack, true)
	atk.cancel()
	await _settle()
	# --- whip level 2 after every subweapon reaches level 9: the long chain wpac
	for id in [1551, 1552, 1553, 1554, 1556]:
		save.acquire(id, 1)
		save.set_subweapon_counter(10, id, SaveData.COUNTER_MAX)
	atk.cooldowns = [0.0, 0.0]
	atk.request(0)
	_eq("all five at level 9: whip level 2, wpac", [atk.whip_level, atk.weapon_dir], [2, "res://assets/fx/weapon/wp/wpac"])
	atk.cancel()
	await _settle()
	# --- weapon skill: down, down-forward, forward + X
	p.mp = 100.0
	p.facing = 1
	await _input([D, D | R, R, R | X])
	_eq("command starts the weapon skill (state 0x25)", [skill.running >= 0, skill.art_id()], [true, 25])
	_eq("weapon skill pays 5 MP, rooted, body OPD 16", [snappedf(p.mp, 0.1), skill.rooted(), String(p.spr.animation)], [95.0, true, "a016"])
	skill.script_keys = 0
	var n := 0
	while skill.fireball == null and n < 30:
		await physics_frame
		n += 1
	_eq("shot pushed 11-12 frames after the Enter (0.1835 s at 60 fps; %d)" % n, n >= 10 and n <= 12, true)
	var fb := skill.fireball
	_eq("shot: 150 px/s forward, spawn x +78 (whip level 2), damage > 0", [fb.vel, fb.whip_level, fb.power > 0.0], [Vector2(150, 0), 2, true])
	var x0 := fb.position.x
	for i in 30:
		await physics_frame
	_eq("shot flew ~75 px in 0.5 s", absf(fb.position.x - x0 - 75.0) < 4.0, true)
	for i in 40:
		await physics_frame
	_eq("after 1 s: stopped, harmless, fire end", [fb.vel, fb.harmful, fb.phase], [Vector2.ZERO, false, 2])
	await _settle()
	_eq("skill over", skill.running, -1)
	# --- without MP the command does nothing
	p.mp = 4.0
	await _input([D, D | R, R, R | X])
	_eq("4 MP: no weapon skill", skill.running, -1)
	print("simon_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)

func _input(words: Array) -> void:
	for w in words:
		skill.script_keys = int(w)
		await physics_frame

func _settle() -> void:
	skill.script_keys = 0
	skill.commands.clear()
	for i in 5:
		await physics_frame
	p.land = 0
	await physics_frame

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
	else:
		print("PASS ", name)
