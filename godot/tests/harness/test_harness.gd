class_name TestHarness
extends RefCounted
# Shared test harness (roadmap M10/01 step 3, docs/ARCHITECTURE.md "Test harness"). One instance per test script:
#
#   extends SceneTree
#   var t := TestHarness.new(self)
#   func _init() -> void:
#       await t.setup()                       # SePlayer off, GameInput.setup(), one process frame
#       t.check("name", cond, "info")         # "PASS name info" / "FAIL name info"
#       t.check_eq("name", got, want)         # "FAIL name: got X want Y"
#       await t.wait_until(func(): return x.ready_flag, 240, "x ready")   # fails with a message instead of hanging
#       t.finish()                            # "FAILS: n", quit(1 if n > 0 else 0)
#
# Output format is what tools/run_all_tests.mjs judges: a line starting "FAIL" (not "FAILS"), "FAILS: N" with N > 0, exit code != 0.

var tree: SceneTree
var fails := 0
var checks := 0

func _init(t: SceneTree) -> void:
	tree = t

# ---- assertions
func check(name: String, ok: bool, info := "") -> bool:
	checks += 1
	if not ok:
		fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)
	return ok

func check_eq(name: String, got, want) -> bool:
	checks += 1
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
		return false
	print("PASS ", name)
	return true

func check_near(name: String, got: float, want: float, eps := 0.001) -> bool:
	checks += 1
	if absf(got - want) > eps:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want, " (eps ", eps, ")")
		return false
	print("PASS ", name)
	return true

func fail(name: String, info := "") -> void:
	check(name, false, info)

# Ends the script: "FAILS: n" for the runner, exit code 1 when anything failed.
func finish() -> void:
	print("FAILS: ", fails)
	tree.quit(1 if fails > 0 else 0)

# ---- frames and waits
func step(n := 1) -> void:   # n physics frames
	for i in n:
		await tree.physics_frame

func step_process(n := 1) -> void:
	for i in n:
		await tree.process_frame

# Waits for `cond.call()` to turn true. Gives up (and FAILs with `what`) only when BOTH budgets are spent: max_frames physics frames
# and max_frames / 60 wall-clock seconds (game logic is frame-bound, ENet traffic is real-time-bound; a loaded machine slows frames).
# Returns whether the condition came true.
func wait_until(cond: Callable, max_frames := 240, what := "") -> bool:
	var t0 := Time.get_ticks_msec()
	var frames := 0
	while not cond.call():
		if frames >= max_frames and float(Time.get_ticks_msec() - t0) / 1000.0 >= float(max_frames) / 60.0:
			check("wait_until: " + (what if what != "" else "condition"), false, "not reached after %d frames / %.1f s" % [frames, float(Time.get_ticks_msec() - t0) / 1000.0])
			return false
		await tree.physics_frame
		frames += 1
	return true

# Same wait, but running out of time is not a failure (the caller checks the value itself).
func wait_for(cond: Callable, max_frames := 240) -> bool:
	var t0 := Time.get_ticks_msec()
	var frames := 0
	while not cond.call():
		if frames >= max_frames and float(Time.get_ticks_msec() - t0) / 1000.0 >= float(max_frames) / 60.0:
			return false
		await tree.physics_frame
		frames += 1
	return true

# A pure delay: `seconds` of both physics frames and wall clock (for "nothing must arrive within X").
func wait_seconds(seconds: float) -> void:
	var t0 := Time.get_ticks_msec()
	var frames := 0
	while frames < int(seconds * 60.0) or float(Time.get_ticks_msec() - t0) / 1000.0 < seconds:
		await tree.physics_frame
		frames += 1

# ---- stand-ins
# A player that StageObjects.setup can take: gimmicks (lever, fountain, push box, ...) read body_rect(), a bare Node2D raises SCRIPT ERRORs.
class BodyStandIn extends Node2D:
	func body_rect() -> Rect2:
		return Rect2(position + Vector2(-4, -39), Vector2(8, 39))

# ---- stage maps
# A hit map with one solid floor row (type 3) whose top is at floor_y (a multiple of 16), `tiles` tiles wide: the ground of the base terrain tests.
static func flat_floor(floor_y: int, tiles := 100) -> StageHit:
	var h := StageHit.new()
	h.w = tiles
	h.h = (floor_y >> 4) + 8
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((floor_y >> 4) * h.w + tx) * 2 + 1] = 3
	return h

# ---- common setup
func setup() -> void:   # the 4-line preamble of most tests
	SePlayer.enabled = false
	GameInput.setup()
	await tree.process_frame

func make_player(def_path := "", physics := false, parent: Node = null) -> Player:
	var p := Player.new()
	if def_path != "":
		p.def = load(def_path) as CharacterDef
	(parent if parent != null else tree.root).add_child(p)
	if not physics:
		p.set_physics_process(false)
	return p

func build_stage(stage: String, specs: Array, local_slot := 0, hard := false, host: Node = null) -> StageLoader:
	var h := host if host != null else Node2D.new()
	if h.get_parent() == null:
		tree.root.add_child(h)
	var ld := StageLoader.new()
	ld.build(h, stage, specs, local_slot, hard)
	return ld

# Two or more NetSessions over localhost ENet in one SceneTree (each in its own node with its own SceneMultiplayer).
func net_node(nm: String) -> NetSession:
	var side := Node2D.new()
	side.name = nm
	tree.root.add_child(side)
	tree.set_multiplayer(SceneMultiplayer.new(), side.get_path())
	var n := NetSession.new()
	n.my_name = nm
	side.add_child(n)
	return n
