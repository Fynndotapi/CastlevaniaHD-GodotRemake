# Headless test: godot --headless --path godot --script res://tests/characters/richter_test.gd
# Roadmap M2/16: Richter (docs/RICHTER.md): registry, lobby row, kit parts, data (anim map, body rect, wp74 whip, 6-id mastery list), the lash
# (no diagonal stroke, no recovery), the 16-link held whip, and the five arts: RB Spin Kick (no item needed, once per air), LB Somersault in the air,
# Sliding Kick from the slide (+ jump -> half-speed Somersault), Tackle and Uppercut commands (also in the air; an air Tackle blocks further air commands).
extends SceneTree
var th := TestHarness.new(self)
const FLOOR := 480
const B := BelmontCommands.BACK
const F := BelmontCommands.FWD
const U := BelmontCommands.UP
const D := BelmontCommands.DOWN
const Y := BelmontCommands.Y
const L := BelmontCommands.LEFT
const R := BelmontCommands.RIGHT
var p: Player
var arts: BelmontArts
var save: SaveData

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	# --- registry, def, lobby
	th.check_eq("registry has Richter (5)", CharacterRegistry.has(5), true)
	var kit := CharacterRegistry.kit(5)
	th.check_eq("kit: RichterKit, char 5", [kit is RichterKit, kit.char_id], [true, 5])
	var def: CharacterDef = kit.player_def()
	th.check_eq("def: key, stats STR 8 INT 5 CON 5 MND 5 LCK 4", [def.key, def.str_stat, def.int_stat, def.con, def.mnd, def.lck], ["Richter", 8.0, 5.0, 5.0, 5.0, 4.0])
	th.check_eq("def: body rect from the feet (DLL -4,-20,4,23 with the origin 24 px up)", [def.body_box, def.low_box], [Rect2(-4, -44, 8, 43), Rect2(-4, -15, 8, 14)])
	th.check_eq("anim map: lash 0xbb/0xbc/0xbd -> OPD 10/11/12, no recovery 0xbf", [def.opd_of(0xbb), def.opd_of(0xbc), def.opd_of(0xbd), def.opd_of(0xbf)], [10, 11, 12, -1])
	th.check_eq("anim map: arts 0xd9 Tackle 34, 0xda Spin Kick 15, 0xfe Somersault 9, 0x19 Sliding Kick 32, 0x21 Uppercut 35",
		[def.opd_of(0xd9), def.opd_of(0xda), def.opd_of(0xfe), def.opd_of(0x19), def.opd_of(0x21)], [34, 15, 9, 32, 35])
	th.check_eq("start gear: Vampire Killer, Cloth Tunic, Knife, RB Spin Kick", ItemCatalog.START_EQUIPMENT.get("Richter", {}), {0: 174, 3: 712, 8: 1551, 12: 2223})
	var cur := SaveData.current()
	var lob := SoloLobby.new()
	root.add_child(lob)
	await process_frame
	lob._enter(SoloLobby.Mode.CHARS)
	var row := -1
	for i in SoloLobby.CHARACTERS.size():
		if SoloLobby.CHARACTERS[i].id == 5:
			row = i
	th.check_eq("lobby: Richter row present and enabled", row >= 0 and lob.list.is_enabled(row), true)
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
	var atk := p.attack as RichterAttack
	arts = p.skill as BelmontArts
	th.check_eq("kit parts: RichterAttack, BelmontSubweapons, BelmontArts over the held whip", [atk != null, p.soul is BelmontSubweapons, arts != null, arts.inner is BelmontHeldWhip], [true, true, true, true])
	th.check_eq("HUD portrait: g_face%02d (character id - 1), not Soma's" % 4, p.face_id, 4)
	th.check_eq("start whip row 123, sprite wp74 (rec+0x60)", [atk.weapon_row, atk.weapon_dir], [123, "res://assets/fx/weapon/wp/wp74"])
	th.check_eq("mastery list = 6 subweapons 1551..1556", atk.skill_ids(), [1551, 1552, 1553, 1554, 1555, 1556])
	var whip := arts.inner as BelmontHeldWhip
	th.check_eq("held whip: 16 links, hand (26, -30), crouch -14", [whip.links, whip.hand_stand, whip.hand_crouch_y], [16, Vector2(26, -30), -14.0])
	th.check_eq("throw anims 0xef / 0xf0 -> OPD 13 / 14", [def.opd_of((p.soul as BelmontSubweapons).stand_anim), def.opd_of((p.soul as BelmontSubweapons).air_anim)], [13, 14])
	# --- lash: horizontal only, also jump + down
	atk.script_aim = Vector2(0, 1)
	p.on_ground = false
	p.air = Player.Air.FALL
	th.check_eq("air lash requested", atk.request(0), true)
	th.check_eq("air lash: stroke 0 (vt+0x414 returns 0), body OPD 12 rising and falling", [atk.stroke, atk.body_ids[2]], [0, 12])
	atk.cancel()
	atk.script_aim = Vector2.ZERO
	p.on_ground = true
	p.air = Player.Air.NONE
	await _settle()
	# ground lash: the wp74 crack box (frame 7: -2,-40 77x12 from the feet) comes out
	atk.cooldowns = [0.0, 0.0]
	th.check_eq("ground lash requested, body OPD 10", [atk.request(0), atk.body_ids[0]], [true, 10])
	var crack := false
	for i in 30:
		for b in atk.boxes():
			if (b as Rect2).size == Vector2(77, 12) and (b as Rect2).position - p.position == Vector2(-2, -40):
				crack = true
		await physics_frame
	th.check_eq("lash crack box -2,-40 77x12 from the feet", crack, true)
	atk.cancel()
	await _settle()
	# --- Spin Kick (RB): no item needed, 0 MP, airborne hop 200 forward, ends on the floor
	p.facing = 1
	arts.script_rb = true
	await physics_frame
	th.check_eq("RB: Spin Kick starts (art 2) without owning an item", [arts.running >= 0, arts.art_id()], [true, 2])
	th.check_eq("Spin Kick: 0 MP, anim 0xda", [p.mp, String(p.spr.animation)], [100.0, "a%03d" % def.opd_of(0xda)])
	th.check_eq("Spin Kick: forward and up (vx > 0, vy < 0)", [arts.vx > 0.0, arts.vy < 0.0], [true, true])
	th.check_eq("Spin Kick: no invulnerability", arts.invulnerable(), false)
	th.check_eq("Spin Kick power: int(125 % x weapon ATK 5.375) = 6", arts.art_damage(2), 6.0)
	# V's Xenia log 2026-10-28: a landed hit (enemy, candle, destructible wall) flings him backwards at 150 px/s (the jump-press values)
	arts.hit_landed = true
	await physics_frame
	th.check_eq("Spin Kick recoil on a hit: switched, flying back (vx < 0 facing right)", [arts.switched, arts.vx < 0.0], [true, true])
	await _until_idle()
	th.check_eq("Spin Kick ended on the floor", [arts.running, p.on_ground], [-1, true])
	# --- once per air: from a fall, RB starts one Spin Kick, a second RB in the same air time does nothing
	await _lift(100.0)
	arts.script_rb = true
	await physics_frame
	th.check_eq("air RB: Spin Kick starts", arts.art_id(), 2)
	var guard_n := 0
	while arts.running >= 0 and guard_n < 120:
		await physics_frame
		guard_n += 1
	if not p.on_ground:
		arts.script_rb = true
		await physics_frame
		th.check_eq("second air RB refused (obj+0x34a once per air)", arts.running, -1)
	else:
		th.check_eq("second air RB check needs an air frame", false, true)
	await _until_idle()
	# --- Somersault (LB in the air): needs art 6; back flip, invulnerable 0.2 s, ends at the landing
	await _lift(60.0)
	arts.script_lb = true
	await physics_frame
	th.check_eq("LB in the air without the art: nothing", arts.running, -1)
	await _until_idle()
	save.acquire(BelmontArts.ITEM_BASE + 6, 1)
	arts.script_lb = true
	await physics_frame
	th.check_eq("LB on the ground: no Somersault (back-dash button)", arts.running, -1)
	await _lift(60.0)
	arts.script_lb = true
	await physics_frame
	th.check_eq("LB in the air: Somersault (art 6)", [arts.art_id(), arts.vx < 0.0, arts.invulnerable()], [6, true, true])
	var inv := await _count_invuln()
	th.check_eq("Somersault invulnerable ~12 frames (0.2 s)", absi(inv - 12) <= 1, true)
	await _until_idle()
	# --- Sliding Kick: jump early in a slide (art 9); a jump during it -> Somersault at half speed, no invulnerability
	save.acquire(BelmontArts.ITEM_BASE + 9, 1)
	p.slide_t = 0.1
	p.script_in.y = 1.0   # the jump button is held from the press
	arts.script_jump = true
	await physics_frame
	th.check_eq("jump in the slide: Sliding Kick (art 9), 300 forward, up", [arts.art_id(), snappedf(arts.vx, 1.0) <= 300.0 and arts.vx > 250.0, arts.vy < 0.0], [9, true, true])
	th.check_eq("Sliding Kick power: int(125 % x 5.375) = 6", arts.art_damage(9), 6.0)
	await physics_frame
	await physics_frame
	arts.script_jump = true
	await physics_frame
	th.check_eq("a jump press alone does not turn the Sliding Kick", arts.art_id(), 9)
	arts.hit_landed = true   # the kick connected while the jump is held (hit flag and held byte)
	await physics_frame
	th.check_eq("hit while the jump is held during the Sliding Kick: Somersault, backward ~100 px/s, no invulnerability", [arts.art_id(), arts.vx < -80.0 and arts.vx > -101.0, arts.invulnerable()], [6, true, false])
	p.script_in.y = 0.0
	await _until_idle()
	p.slide_t = 0.7
	arts.script_jump = true
	await physics_frame
	th.check_eq("jump after 0.5 s of slide: no Sliding Kick", arts.running, -1)
	p.slide_t = -1.0
	await _settle()
	# --- Tackle: up, back, down, forward, Y; 15 MP; level dash
	for a in [0, 1]:
		save.acquire(BelmontArts.ITEM_BASE + a, 1)
	p.mp = 100.0
	p.facing = 1
	await _settle()
	var x0 := p.position.x
	await _input([U, U | L, L, L | D, D, D | R, R, R | Y])
	th.check_eq("Tackle starts (art 1)", arts.art_id(), 1)
	th.check_eq("Tackle pays 15 MP", snappedf(p.mp, 0.1), 85.0)
	th.check_eq("Tackle power: int(175 % x 5.375) = 9", arts.art_damage(1), 9.0)
	arts.script_keys = 0
	var pre := 0
	for i in 6:
		if arts.invulnerable():
			pre += 1
		await physics_frame
	var r = p.attack_rect()
	th.check_eq("Tackle spin frame: box 1 = -19,-42 44x43 from the feet (facing right)", r is Rect2 and (r as Rect2).position - p.position == Vector2(-19, -42) and (r as Rect2).size == Vector2(44, 43), true)
	inv = pre + await _count_invuln()
	th.check_eq("Tackle invulnerable ~30 frames (0.5 s)", absi(inv - 30) <= 2, true)
	var dx := p.position.x - x0
	th.check_eq("Tackle dashed forward ~90 px (%s)" % dx, dx > 75.0 and dx < 100.0, true)
	await _settle()
	# --- air commands: Uppercut in the air works; after an air Tackle the next air command is refused
	p.mp = 100.0
	await _lift(120.0)
	await _input([D, 0, U, 0, Y])
	th.check_eq("air Uppercut starts (art 0)", arts.art_id(), 0)
	arts.script_keys = 0
	await _until_idle()
	p.mp = 100.0
	await _lift(150.0)
	await _input([U, U | L, L, L | D, D, D | R, R, R | Y])
	th.check_eq("air Tackle starts, holds its height", [arts.art_id(), arts.vy], [1, 0.0])
	arts.script_keys = 0
	var n := 0
	while arts.running >= 0 and n < 120:
		await physics_frame
		n += 1
	if not p.on_ground:
		await _input([D, 0, U, 0, Y])
		th.check_eq("air Uppercut after an air Tackle refused (obj+0x349)", arts.running, -1)
	else:
		th.check_eq("air Tackle ended in the air", false, true)
	await _until_idle()
	th.finish()

func _input(words: Array) -> void:
	for w in words:
		arts.script_keys = int(w)
		await physics_frame

func _settle() -> void:
	arts.script_keys = 0
	arts.commands.clear()
	for i in 5:
		await physics_frame
	p.land = 0
	await physics_frame

func _until_idle() -> void:
	arts.script_keys = 0
	var n := 0
	while (arts.running >= 0 or not p.on_ground) and n < 400:
		await physics_frame
		n += 1
	await _settle()

# Puts the player `up` px above the floor in the fall state.
func _lift(up: float) -> void:
	p.fy = FLOOR - up
	p.position.y = p.fy
	p.on_ground = false
	p.vel = Vector2.ZERO
	p._air(Player.Air.FALL)
	await physics_frame

func _count_invuln() -> int:
	var c := 0
	var n := 0
	while arts.running >= 0 and n < 300:
		if arts.invulnerable():
			c += 1
		await physics_frame
		n += 1
	return c

