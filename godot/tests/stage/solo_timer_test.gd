# Headless test of the solo stage clock start (flag 0x40, docs/COOP.md "Stage timer"):
# the clock stays at 0 while the stage-intro camera runs and counts from when it ends.
# godot --headless --path godot --script res://tests/stage/solo_timer_test.gd
extends SceneTree

var fails := 0
var passes := 0

func check(name: String, ok: bool, info := "") -> void:
	if ok: passes += 1
	else: fails += 1
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var cam := PlayerCamera.new()   # not in the tree: intro state set by hand
	cam.intro_state = 0
	var hud := Hud.create([])
	hud.intro_cam = cam
	root.add_child(hud)
	await create_timer(0.4).timeout
	check("clock waits for the intro", hud.elapsed == 0.0 and not hud.timer_started, "elapsed %.3f" % hud.elapsed)
	check("remaining 30:00 during intro", hud.remaining() == 1800.0)
	cam.intro_state = 6
	await create_timer(0.5).timeout
	check("flag 0x40 set after intro", hud.timer_started)
	check("clock counts after intro", hud.elapsed > 0.25 and hud.elapsed < 0.55, "elapsed %.3f" % hud.elapsed)
	var t0 := hud.elapsed
	hud.running = false
	await create_timer(0.2).timeout
	check("clock pauses when not running", hud.elapsed == t0)
	var hud2 := Hud.create([])   # no PlayerCamera in the viewport -> starts at once
	root.add_child(hud2)
	await create_timer(0.3).timeout
	check("no intro camera -> clock starts", hud2.timer_started and hud2.elapsed > 0.1, "elapsed %.3f" % hud2.elapsed)
	cam.free()
	print("DONE %d passed, %d failed" % [passes, fails])
	quit(1 if fails > 0 else 0)
