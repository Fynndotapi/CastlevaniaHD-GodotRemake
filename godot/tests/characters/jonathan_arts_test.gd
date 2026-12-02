# Headless test: godot --headless --path godot --script res://tests/characters/jonathan_arts_test.gd
# Roadmap M2/07 J5: the host input history, the command matcher (BelmontCommands) and Jonathan's four arts (BelmontArts + JonathanArts, JONATHAN.md 5):
# each command string starts its art, the opposite direction aborts, MP is paid, the invulnerable windows, the motion of each art, the Guard still works.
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
var guard: BelmontGuard
var dmg: PlayerDamage

func _init() -> void:
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	_matcher_tests()
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	p = Player.new()
	p.def = load("res://characters/jonathan/jonathan.tres")
	p.hit = h
	p.use_script = true
	p.fx = 480.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(480, FLOOR)
	root.add_child(p)
	var save := SaveData.new()
	guard = BelmontGuard.new()
	p.add_child(guard)
	guard.setup(p, p.def)
	arts = BelmontArts.new()
	p.add_child(arts)
	arts.setup_arts(p, JonathanArts.table(), save, guard)
	dmg = PlayerDamage.new()
	dmg.player = p
	p.max_hp = 300.0; p.hp = 300.0
	await physics_frame
	await physics_frame
	th.check_eq("skill is the arts part, wrapping the guard", [p.skill, arts.inner], [arts, guard])
	# --- not owned: nothing starts
	await _input([D, 0, U, 0, Y, 0])
	th.check_eq("Uppercut not owned: nothing starts", [arts.running, p.mp], [-1, 100.0])
	for a in [0, 4, 5, 8]:
		save.acquire(BelmontArts.ITEM_BASE + a, 1)
	# --- Uppercut: down, up, Y; 5 MP; rises 77.6 px then falls
	await _wait_idle()
	await _input([D, 0, U, 0, Y])
	th.check_eq("Uppercut starts", [arts.running >= 0, arts.art_id()], [true, 0])
	th.check_eq("Uppercut pays 5 MP", snappedf(p.mp, 0.1), 95.0)
	th.check_eq("Uppercut anim 0x21", p.spr.animation, "a%03d" % p.def.opd_of(0x21))
	arts.script_keys = 0
	var inv := await _count_invuln(true)
	th.check_eq("Uppercut invulnerable ~15 frames (0.2503 s)", absi(inv - 15) <= 1, true)
	th.check_eq("Uppercut rises about 77.6 px, Euler steps add ~2.5 (%s)" % (FLOOR - top_y), absf((FLOOR - top_y) - 77.6) <= 4.0, true)
	th.check_eq("Uppercut ends in the fall state, vx 0", [p.air, p.vel.x], [Player.Air.FALL, 0.0])
	await _land()
	# --- Danger Knee: back, down, forward, Y; 5 MP; forward 300 / ax -450
	p.mp = 100.0
	p.facing = 1
	await _wait_idle()
	var x0 := p.position.x
	await _input([L, L | D, D, D | R, R, R | Y])
	th.check_eq("Danger Knee starts", [arts.running >= 0, arts.art_id()], [true, 4])
	th.check_eq("Danger Knee pays 5 MP", snappedf(p.mp, 0.1), 95.0)
	arts.script_keys = 0
	inv = await _count_invuln()
	th.check_eq("Danger Knee invulnerable ~30 frames (0.5 s)", absi(inv - 30) <= 1, true)
	th.check_eq("Danger Knee ended", arts.running, -1)
	var dx := p.position.x - x0
	th.check_eq("Danger Knee moved forward (100 px, a third of the rest after the landing)", dx > 50.0 and dx < 110.0, true)
	await _land()
	# --- Danger Knee, jump press: backward hop
	p.mp = 100.0
	await _wait_idle()
	await _input([L, L | D, D, D | R, R, R | Y])
	arts.script_keys = 0
	for i in 3:
		await physics_frame
	arts.script_jump = true
	await physics_frame
	await physics_frame
	th.check_eq("a jump press does NOT turn the knee (vt+0x1d8 is the hit flag)", arts.vx > 0.0, true)
	arts.hit_landed = true   # the host hit flag (a box of the kick hit something)
	await physics_frame
	await physics_frame
	th.check_eq("hit flag: the knee goes backward, once", arts.vx < 0.0 and arts.switched, true)
	await _count_invuln()
	await _land()
	# --- Forward Roll: forward, down, back, forward, Y; 10 MP; 400 px/s stopping in 80 px, invulnerable 0.3337 s
	p.mp = 100.0
	await _wait_idle()
	x0 = p.position.x
	await _input([R, R | D, D, D | L, L, R, R | Y])
	th.check_eq("Forward Roll starts", [arts.running >= 0, arts.art_id()], [true, 8])
	th.check_eq("Forward Roll pays 10 MP", snappedf(p.mp, 0.1), 90.0)
	arts.script_keys = 0
	inv = await _count_invuln()
	th.check_eq("Forward Roll invulnerable ~20 frames (0.3337 s)", absi(inv - 20) <= 1, true)
	th.check_eq("Forward Roll about 80 px (plus the input frames)", absf((p.position.x - x0) - 80.0) <= 14.0, true)
	th.check_eq("Forward Roll ends on the floor, idle", [p.on_ground, arts.running], [true, -1])
	# --- Sonic Strike: up, back, down, forward, Y; 15 MP; wind-up, dash, idle after 0.5 s
	p.mp = 100.0
	await _wait_idle()
	x0 = p.position.x
	await _input([U, U | L, L, L | D, D, D | R, R, R | Y])
	th.check_eq("Sonic Strike starts", [arts.running >= 0, arts.art_id()], [true, 5])
	th.check_eq("Sonic Strike pays 15 MP", snappedf(p.mp, 0.1), 85.0)
	arts.script_keys = 0
	for i in 20:
		await physics_frame
	th.check_eq("wind-up: stands still, anim 0xe0, not invulnerable", [p.position.x - x0 < 30.0, String(p.spr.animation), arts.invulnerable()], [true, "a%03d" % p.def.opd_of(0xe0), false])
	inv = await _count_invuln()
	th.check_eq("Sonic Strike invulnerable ~16 frames (0.2669 s)", absi(inv - 16) <= 2, true)
	th.check_eq("Sonic Strike travelled forward (0.1335 s x 400 + 400^2 / 3000 = ~107 px)", absf((p.position.x - x0) - 107.0) <= 20.0, true)
	# --- MP too low: nothing starts
	p.mp = 4.0
	await _wait_idle()
	await _input([D, 0, U, 0, Y, 0])
	th.check_eq("Uppercut without 5 MP: nothing starts", arts.running, -1)
	# --- an invulnerable window refuses hits; after it hits land
	p.mp = 100.0
	await _wait_idle()
	await _input([R, R | D, D, D | L, L, R, R | Y])
	th.check_eq("hit refused during the roll window", dmg.invincible(), true)
	arts.script_keys = 0
	await _count_invuln()
	await physics_frame
	th.check_eq("hit accepted after the roll", dmg.invincible(), false)
	# --- without a weapon swing host there is no weapon attack to take a percent of (the damage numbers: jonathan_art_damage_test)
	th.check_eq("art damage is 0 without a swing host", arts.art_damage(4), 0.0)
	# --- the Guard still works through the wrapper
	await _wait_idle()
	guard.script_press = true
	guard.script_held = true
	await physics_frame
	th.check_eq("Guard through the wrapper: half damage", [guard.guarding, arts.damage_factor(), arts.busy()], [true, 0.5, true])
	guard.script_held = false
	await physics_frame
	th.check_eq("guard released", arts.busy(), false)
	th.finish()

# The command matcher on its own: each string, the opposite direction, facing, history limits.
func _matcher_tests() -> void:
	var tab := JonathanArts.table()
	var names := {0: "Uppercut", 4: "Danger Knee", 5: "Sonic Strike", 8: "Forward Roll"}
	var seqs := {
		0: [D, U, Y],
		4: [L, L | D, D, D | R, R, R | Y],
		5: [U, U | L, L, L | D, D, D | R, R, R | Y],
		8: [R, R | D, D, D | L, L, R, R | Y]}
	var yes := func(_r): return true
	for art in seqs:
		var c := BelmontCommands.new()
		for w in seqs[art]:
			c.feed(w, 1.0 / 60.0)
		var k := c.pick(tab, 1, yes, yes)
		th.check_eq("%s command picks its art" % names[art], k >= 0 and tab[k]["art"] == art, true)
	# facing left mirrors left / right
	var c2 := BelmontCommands.new()
	for w in [R, R | D, D, D | L, L, L | Y]:
		c2.feed(w, 1.0 / 60.0)
	var k2 := c2.pick(tab, -1, yes, yes)
	th.check_eq("facing left: Danger Knee with right, down, left", k2 >= 0 and tab[k2]["art"] == 4, true)
	th.check_eq("facing right: the mirrored string is nothing", c2.pick(tab, 1, yes, yes), -1)
	# the longest command wins: the Sonic Strike string is not read as a shorter art
	var c4 := BelmontCommands.new()
	for w in seqs[5]:
		c4.feed(w, 1.0 / 60.0)
	th.check_eq("Sonic Strike string is not read as Danger Knee", tab[c4.pick(tab, 1, yes, yes)]["art"], 5)
	# the opposite direction of a step aborts: back in place of the last forward
	var c5 := BelmontCommands.new()
	for w in [L, L | D, D, D | R, R, L, L | Y]:
		c5.feed(w, 1.0 / 60.0)
	th.check_eq("Danger Knee string with back in place of the last forward: nothing", c5.pick(tab, 1, yes, yes), -1)
	var c6 := BelmontCommands.new()
	for w in [U, D, Y]:   # up then down then Y: the Uppercut wants down, up
		c6.feed(w, 1.0 / 60.0)
	th.check_eq("up, down, Y is not the Uppercut (opposite aborts)", c6.matches([Y, U, D], 1), false)
	# not owned / not affordable
	var no := func(_r): return false
	var c7 := BelmontCommands.new()
	for w in seqs[0]:
		c7.feed(w, 1.0 / 60.0)
	th.check_eq("not owned -> -1", c7.pick(tab, 1, no, yes), -1)
	th.check_eq("not affordable -> -1", c7.pick(tab, 1, yes, no), -1)
	# 0.5 s without a change clears the list; 20 entries max; repeated words add nothing
	var c8 := BelmontCommands.new()
	c8.feed(D, 0.1); c8.feed(D, 0.1); c8.feed(D, 0.1)
	th.check_eq("a held word is one entry", c8.entries.size(), 1)
	c8.feed(0, 0.3); c8.feed(0, 0.3)
	th.check_eq("0.5 s without a change clears the history", c8.entries.size(), 0)
	var c9 := BelmontCommands.new()
	for i in 30:
		c9.feed(L if i % 2 == 0 else R, 0.01)
	th.check_eq("history keeps 20 entries", c9.entries.size(), 20)
	var c10 := BelmontCommands.new()
	c10.feed(D | 0x100, 0.01)
	th.check_eq("only the low 7 bits are kept", c10.entries[0], D)

# Feeds the words one per frame (script_keys); the last one stays held on return.
func _input(words: Array) -> void:
	for w in words:
		arts.script_keys = int(w)
		await physics_frame

func _wait_idle() -> void:
	arts.script_keys = 0
	arts.commands.clear()
	var n := 0
	while (arts.running >= 0 or not p.on_ground) and n < 300:
		await physics_frame
		n += 1
	p.land = 0
	await physics_frame

func _land() -> void:
	arts.script_keys = 0
	var n := 0
	while not p.on_ground and n < 300:
		await physics_frame
		n += 1
	p.land = 0
	for i in 5:
		await physics_frame

var top_y := 0.0

# Frames in which a hit would be refused, until the art ends (track_top: also the highest y reached).
func _count_invuln(track_top := false) -> int:
	var c := 0
	var n := 0
	top_y = p.position.y
	while arts.running >= 0 and n < 300:
		if arts.invulnerable():
			c += 1
		top_y = minf(top_y, p.position.y)
		await physics_frame
		n += 1
	return c

