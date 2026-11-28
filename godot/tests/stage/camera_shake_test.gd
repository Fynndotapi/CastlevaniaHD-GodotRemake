# Headless: godot --headless --path godot --script res://tests/stage/camera_shake_test.gd
# Camera shake (0x82598c40 / 0x82598ee8, docs/CAMERA.md "Screen shake"): duration, bounce bounds, stop rules,
# and the decoded amplitudes of the original's 9 direct callers (docs/CAMERA.md "Callers").
extends SceneTree
const PlayerCameraScript := preload("res://stage/player_camera.gd")
var fails := 0
func check(c: bool, msg: String) -> void:
	print(("ok   " if c else "FAIL ") + msg)
	if not c:
		fails += 1

# [label, duration s, amp (screen px x, y), n_min, n_max] from the decompiled xex (re/xe_decompiled.c, constants read from .rdata)
const CALLERS := [
	["sf_une Think, 0x822a2ab0", 1.02, Vector2(3, 10), 4, 9],
	["sf_une Think, 0x822a3680", 1.02, Vector2(10, 3), 4, 9],
	["sf_une Think, 0x822a4070", 1.02, Vector2(10, 3), 4, 9],
	["sf_une Think, 0x822a53d8", 1.02, Vector2(10, 3), 4, 9],
	["sf_une Think, 0x822a5af8", 1.02, Vector2(10, 3), 4, 9],
	["sf_une Think, 0x822a6320", 1.02, Vector2(10, 3), 4, 9],
	["buer Think, 0x822aff70 (a)", 0.3, Vector2(12, 6), 6, 10],
	["buer Think, 0x822aff70 (b)", 0.6, Vector2(24, 10), 8, 12],
	["puppet Think, 0x82288018", -1.0, Vector2.ZERO, 10, 10],   # amp not decoded (Ghidra drops the call block)
]

func step(cam, secs: float) -> void:
	for i in int(round(secs * 60.0)):
		cam._shake_step(1.0 / 60.0)

func _init() -> void:
	var cam = PlayerCameraScript.new()
	root.add_child(cam)

	# A 1.02 s shake with amp (3, 10): starts on, bounce target keeps the sign set, speed = 2 x amp x N.
	cam.shake(1.02, Vector2(3, 10), 4, 9)
	check(cam.shake_on and absf(cam.shake_dir.x) == 3.0 and absf(cam.shake_dir.y) == 10.0, "start: target = (+-3, +-10)")
	var nx: float = cam.shake_spd.x / 6.0
	var ny: float = cam.shake_spd.y / 20.0
	check(nx >= 4.0 and nx <= 9.0 and is_equal_approx(nx, roundf(nx)), "x speed = 6 x N, N in 4..9")
	check(ny >= 4.0 and ny <= 9.0 and is_equal_approx(ny, roundf(ny)), "y speed = 20 x N, N in 4..9")

	# Bounce stays within the amplitude over the whole duration and clears at the end.
	var worst := Vector2.ZERO
	for i in int(1.0 * 60.0):
		cam._shake_step(1.0 / 60.0)
		worst.x = maxf(worst.x, absf(cam.shake_off.x))
		worst.y = maxf(worst.y, absf(cam.shake_off.y))
	check(worst.x <= 3.0 + 0.001 and worst.y <= 10.0 + 0.001, "offset never exceeds amp (max %.2f, %.2f)" % [worst.x, worst.y])
	check(worst.x > 0.5 and worst.y > 0.5, "offset does move (max %.2f, %.2f)" % [worst.x, worst.y])
	step(cam, 0.1)
	check(not cam.shake_on and cam.shake_off == Vector2.ZERO, "1.02 s shake ends and clears the offset")

	# Infinite shake (-1) runs until stopped; zero duration / zero nMin stops at once.
	cam.shake(-1.0, Vector2(2, 2), 10)
	step(cam, 5.0)
	check(cam.shake_on, "duration -1 keeps shaking after 5 s")
	cam.shake(0.0, Vector2(2, 2), 10)
	check(not cam.shake_on and cam.shake_dir == Vector2.ZERO, "duration 0 stops the shake")
	cam.shake(0.5, Vector2(2, 2), 0)
	check(not cam.shake_on, "nMin 0 does not start a shake")
	cam.shake(0.5, Vector2(2, 2), 6, 3)
	check(not cam.shake_on, "nMax < nMin does not start a shake")

	# Fixed count (nMin == nMax): both axes use the same N.
	cam.shake(0.3, Vector2(12, 6), 6)
	check(is_equal_approx(cam.shake_spd.x, 2.0 * 12.0 * 6.0) and is_equal_approx(cam.shake_spd.y, 2.0 * 6.0 * 6.0), "N fixed at 6: speed (144, 72)")

	# Every decoded caller parameter set runs without error and keeps the bounds.
	for c in CALLERS:
		cam.shake(c[1], c[2], c[3], c[4])
		var ok := true
		if c[1] > 0.0:
			for i in int((c[1] + 0.1) * 60.0):
				cam._shake_step(1.0 / 60.0)
				if absf(cam.shake_off.x) > c[2].x + 0.001 or absf(cam.shake_off.y) > c[2].y + 0.001:
					ok = false
			ok = ok and not cam.shake_on
		check(ok, "caller %s: amp bound%s" % [c[0], " and end of %s s" % str(c[1]) if c[1] > 0.0 else " (until stopped, not run)"])

	cam.free()
	print("camera_shake_test: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
