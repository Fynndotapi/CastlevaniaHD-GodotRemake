# Headless test: godot --headless --path godot --script res://tests/characters/julius_test.gd
# Roadmap M2/15: Julius (docs/JULIUS.md): registry, lobby row, kit parts, data (anim map, body rect, wpa9 whip, 6-id mastery list), the nine lash strokes
# (vt+0x414), the held whip started in the lash direction, the RB lash that latches onto a magnet, the pendulum swing and the launch, and the two command
# arts (Omnia Vanitas, Uppercut).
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
var atk: JuliusAttack
var save: SaveData

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	# --- registry, def, lobby
	th.check_eq("registry has Julius (4)", CharacterRegistry.has(4), true)
	var kit := CharacterRegistry.kit(4)
	th.check_eq("kit: JuliusKit, char 4", [kit is JuliusKit, kit.char_id], [true, 4])
	var def: CharacterDef = kit.player_def()
	th.check_eq("def: key, stats STR 7 INT 7 CON 4 MND 4 LCK 5", [def.key, def.str_stat, def.int_stat, def.con, def.mnd, def.lck], ["Julius", 7.0, 7.0, 4.0, 4.0, 5.0])
	th.check_eq("def: body rect from the feet (DLL -4,-40,4,-1 / crouch -4,-16,4,-1)", [def.body_box, def.low_box], [Rect2(-4, -40, 8, 39), Rect2(-4, -16, 8, 15)])
	th.check_eq("anim map: lashes 0xbb/0xbc/0xbd/0xc1/0xc2/0xc3/0xc4/0x4b/0x4c -> OPD 14/16/18/34/35/36/37/38/39",
		[0xbb, 0xbc, 0xbd, 0xc1, 0xc2, 0xc3, 0xc4, 0x4b, 0x4c].map(func(i): return def.opd_of(i)), [14, 16, 18, 34, 35, 36, 37, 38, 39])
	th.check_eq("anim map: recoveries 0xbf/0xc0 -> 15/17, swing 0x102/0x103/0x104 -> 43/44/45, Omnia 0x28 -> 10, Uppercut 0x21 -> 11",
		[0xbf, 0xc0, 0x102, 0x103, 0x104, 0x28, 0x21].map(func(i): return def.opd_of(i)), [15, 17, 43, 44, 45, 10, 11])
	th.check_eq("start gear: Vampire Killer, Cloth Tunic, Knife, RB personal skill 2", ItemCatalog.START_EQUIPMENT.get("Julius", {}), {0: 174, 3: 712, 8: 1551, 12: 8323})
	var lob := SoloLobby.new()
	root.add_child(lob)
	await process_frame
	lob._enter(SoloLobby.Mode.CHARS)
	var row := -1
	for i in SoloLobby.CHARACTERS.size():
		if SoloLobby.CHARACTERS[i].id == 4:
			row = i
	th.check_eq("lobby: Julius row present and enabled", row >= 0 and lob.list.is_enabled(row), true)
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
	atk = p.attack as JuliusAttack
	arts = p.skill as BelmontArts
	var whip := arts.inner as JuliusHeldWhip
	var swing := whip.inner as JuliusSwing if whip != null else null
	th.check_eq("kit parts: JuliusAttack, BelmontSubweapons, BelmontArts > JuliusHeldWhip > JuliusSwing", [atk != null, p.soul is BelmontSubweapons, arts != null, whip != null, swing != null], [true, true, true, true, true])
	th.check_eq("HUD portrait: g_face%02d (character id - 1), not Soma's" % 3, p.face_id, 3)
	th.check_eq("start whip row 123, sprite wpa9 (rec+0x5c)", [atk.weapon_row, atk.weapon_dir], [123, "res://assets/fx/weapon/wp/wpa9"])
	th.check_eq("mastery list = 6 subweapons 1551..1556", atk.skill_ids(), [1551, 1552, 1553, 1554, 1555, 1556])
	th.check_eq("held whip: 16 links", whip.links, 16)
	th.check_eq("throw anims 0xef / 0xf0 -> OPD 22 / 22", [def.opd_of((p.soul as BelmontSubweapons).stand_anim), def.opd_of((p.soul as BelmontSubweapons).air_anim)], [22, 22])
	# --- strokes (vt+0x414)
	var cases := [[true, Vector2.ZERO, 0, 14], [true, Vector2(0, -1), 3, 34], [true, Vector2(1, -1), 4, 35], [true, Vector2(1, 0), 0, 14],
		[false, Vector2.ZERO, 2, 18], [false, Vector2(1, 0), 2, 18], [false, Vector2(0, -1), 5, 36], [false, Vector2(-1, -1), 6, 37],
		[false, Vector2(1, 1), 7, 38], [false, Vector2(0, 1), 8, 39]]
	for c in cases:
		await _settle()
		if not c[0]:
			await _lift(150.0)
		atk.script_aim = c[1]
		atk.cooldowns = [0.0, 0.0]
		var ok := atk.request(0)
		th.check_eq("lash %s %s: stroke %d, weapon anim, body OPD %d" % ["ground" if c[0] else "air", c[1], c[2], c[3]],
			[ok, atk.stroke, atk.anim, atk.body_ids[0 if c[0] else 2]], [true, c[2], atk.sf.get_animation_names()[c[2]], c[3]])
		atk.cancel()
	atk.script_aim = Vector2.ZERO
	await _settle()
	# crouch lash: stroke 1 (syagami anim), body OPD 16
	p.script_in = Vector3(0, 0, 1)
	for i in 4:
		await physics_frame
	atk.cooldowns = [0.0, 0.0]
	atk.request(0)
	th.check_eq("crouch lash: stroke 1, body OPD 16", [atk.stroke, atk.body_ids[1]], [1, 16])
	atk.cancel()
	p.script_in = Vector3.ZERO
	await _settle()
	# ground lash: the wpa9 crack box (tick 17: 35,-37 66x10 from the feet) comes out
	atk.cooldowns = [0.0, 0.0]
	atk.request(0)
	var crack := false
	for i in 32:
		for b in atk.boxes():
			if (b as Rect2).size == Vector2(66, 10) and (b as Rect2).position - p.position == Vector2(35, -37):
				crack = true
		await physics_frame
	th.check_eq("lash crack box 35,-37 66x10 from the feet", crack, true)
	await _settle()
	# --- held whip: an up lash with X kept down starts the hold upward (hand (0, -59), rope straight up)
	p.facing = 1
	atk.cooldowns = [0.0, 0.0]
	atk.script_aim = Vector2(0, -1)
	whip.script_x = true
	atk.request(0)
	var n := 0
	while atk.attacking and n < 60:
		await physics_frame
		n += 1
	await physics_frame
	th.check_eq("held whip after the up lash: active, stroke 3, anim 0xc1", [whip.active, whip.stroke, whip.pose()], [true, 3, "a%03d" % def.opd_of(0xc1)])
	th.check_eq("held whip hand (0, -59)", whip.hand(), Vector2(0, -59))
	whip.script_x = false
	await physics_frame
	th.check_eq("release X: hold over, stand recovery 0xbf", [whip.active, atk.recovery], [false, "a%03d" % def.opd_of(0xbf)])
	atk.script_aim = Vector2.ZERO
	await _settle()
	# --- magnet: an X lash through the magnet does not latch; an RB lash does
	var hook := GimmickMagnetHook.new()
	hook.points = [Vector2(481, FLOOR - 100)]   # inside the up lash's box (-4,-122 10x65 from the feet)
	hook.add_to_group("magnet_hooks")
	world.add_child(hook)
	atk.script_aim = Vector2(0, -1)
	atk.cooldowns = [0.0, 0.0]
	atk.request(0)
	n = 0
	while atk.attacking and n < 60:
		await physics_frame
		n += 1
	th.check_eq("X up lash through the magnet: no swing", swing.phase, JuliusSwing.Phase.NONE)
	await _settle()
	atk.cooldowns = [0.0, 0.0]
	atk.script_rb = true
	swing.script_rb = true
	n = 0
	while swing.phase == JuliusSwing.Phase.NONE and n < 60:
		await physics_frame
		n += 1
	th.check_eq("RB up lash: latches (state 0x28), lash cancelled", [swing.phase, atk.attacking], [JuliusSwing.Phase.SWING, false])
	th.check_eq("swing radius clamped to 30, hand point on the circle", [swing.radius, snappedf(swing.hand_point().distance_to(Vector2(481, FLOOR - 100)), 1.0)], [30.0, 30.0])
	th.check_eq("swing pose 0x102 (OPD 43), attacks refused", [String(p.spr.animation), p.attack.request(0)], ["a%03d" % def.opd_of(0x102), false])
	th.check_eq("hang sprite drawn from the grip: top at hand y + frame oy (-2), x at hand + frame ox (-16)", [snappedf(p.spr.position.y, 0.5), snappedf(p.spr.position.x, 0.5)], [-42.0, -16.0])
	atk.script_aim = Vector2.ZERO
	# push right from rest: the angle grows
	swing.script_right = true
	for i in 20:
		await physics_frame
	swing.script_right = false
	th.check_eq("push right: angular speed and angle > 0", [swing.w > 0.0, swing.angle > 0.0], [true, true])
	for i in 15:
		await physics_frame
	# release RB: the launch (vy at most -203)
	swing.script_rb = false
	await physics_frame
	th.check_eq("release RB: flight 0x29, vy <= -203, |vx| <= 150", [swing.phase, swing.vy <= -203.0 + 600.0 / 60.0, absf(swing.vx) <= 150.0], [JuliusSwing.Phase.FLIGHT, true, true])
	for i in 10:
		await physics_frame
	swing.script_jump = true
	await physics_frame
	th.check_eq("flight: one jump press = in-place double jump (vy back to ~-203)", [swing.dj_used, swing.vy < -190.0], [true, true])
	n = 0
	while swing.phase == JuliusSwing.Phase.FLIGHT and n < 300:
		await physics_frame
		n += 1
	th.check_eq("flight lands on the floor", [swing.phase, p.on_ground], [JuliusSwing.Phase.NONE, true])
	swing.script_rb = true
	hook.queue_free()
	await _settle()
	# --- Omnia Vanitas: forward, back, down, forward, Y (facing right: R, L, D, R, Y); 5 MP, invulnerable, turns round at 0.2 s, ~160 px
	save.acquire(BelmontArts.ITEM_BASE + 7, 1)
	save.acquire(BelmontArts.ITEM_BASE + 0, 1)
	p.mp = 100.0
	p.facing = 1
	await _settle()
	var x0 := p.position.x
	await _input([R, 0, L, 0, D, 0, R, R | Y])
	th.check_eq("Omnia Vanitas starts (art 7), 5 MP", [arts.art_id(), snappedf(p.mp, 0.1)], [7, 95.0])
	arts.script_keys = 0
	th.check_eq("Omnia Vanitas: invulnerable, no damage", [arts.invulnerable(), arts.art_damage(7)], [true, 0.0])
	n = 0
	while arts.running >= 0 and n < 120:
		await physics_frame
		n += 1
	var dx := p.position.x - x0
	th.check_eq("Omnia Vanitas: 0.8 s, ~160 px forward (%s), now facing back" % dx, [absi(n - 48) <= 3, dx > 145.0 and dx < 170.0, p.facing], [true, true, -1])
	await _settle()
	# --- Uppercut: down, up, Y; ground only
	p.facing = 1
	p.mp = 100.0
	await _input([D, 0, U, U | Y])
	th.check_eq("Uppercut starts (art 0), rises", [arts.art_id(), arts.vy < 0.0], [0, true])
	arts.script_keys = 0
	await _until_idle()
	p.mp = 100.0
	await _lift(150.0)
	await _input([D, 0, U, U | Y])
	th.check_eq("air Uppercut refused (ground take only)", arts.running, -1)
	await _until_idle()
	th.finish()

func _input(words: Array) -> void:
	for w in words:
		arts.script_keys = int(w)
		await physics_frame

func _settle() -> void:
	arts.script_keys = 0
	arts.commands.clear()
	if atk != null:
		atk.cancel()
	var k := 0
	while not p.on_ground and k < 200:
		await physics_frame
		k += 1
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

