# Headless test: godot --headless --path godot --script res://tests/characters/jonathan_held_whip_replay_test.gd
# Roadmap M2/07 J2: replays the presses of V's live Xenia recording of the original held whip (tools/ce/whip_log.py, JONATHAN.md 3, MEASURED) through BelmontHeldWhip's rope and
# compares the links 4 / 7 / 13 (log links 3 / 6 / 12) with the recorded positions. Data: [steps since the event, [x4, y4, x7, y7, x13, y13]] (px from the hand, facing right).
# Events: "start" = the crouch hold begins (rope out forward), "right" / "up" / "left" = one press on a limp rope. The tip is chaotic after a fling, so only the first
# steps and the settled rope are held to a tight tolerance; the max error per sample is printed.
extends SceneTree
const DATA := {
	"start": [[2, [15.76, 1.44, 27.76, 1.44, 51.76, 1.44]], [5, [12.97, 6.34, 24.97, 6.36, 48.97, 6.36]], [10, [0.77, 15.26, 11.87, 19.12, 35.87, 19.37]], [15, [-6.07, 14.22, -8.22, 25.68, 11.85, 35.6]], [20, [-2.46, 15.02, -12.99, 20.74, -21.73, 41.29]], [30, [2.54, 15.59, 6.2, 26.66, -13.88, 23.97]], [45, [0.84, 15.98, -2.39, 27.47, 14.0, 29.92]], [60, [0.67, 15.99, 2.31, 27.79, -6.97, 40.37]]],
	"right": [[2, [15.59, -3.44, 27.51, -2.55, 45.27, 12.26]], [5, [8.69, -12.75, 14.32, -23.35, 29.11, -42.13]], [10, [1.71, -8.37, -1.22, -20.01, -9.36, -42.57]], [15, [-0.98, -0.06, -7.47, -10.1, -22.9, -28.42]], [30, [1.27, 15.81, 5.21, 26.94, -8.75, 38.81]], [45, [0.1, 15.98, 1.35, 27.89, 12.65, 39.25]], [60, [0.79, 15.98, 1.53, 27.92, -2.6, 49.47]], [90, [0.75, 15.98, 1.33, 27.97, 1.39, 51.73]], [110, [0.75, 15.98, 1.31, 27.97, 1.96, 51.91]]],
	"up": [[15, [1.04, -5.52, 1.54, -13.43, 0.89, -37.24]], [20, [0.5, 7.44, 2.21, 2.06, 1.48, -21.72]], [30, [-0.12, 15.93, -4.75, 26.91, 2.71, 16.62]], [45, [0.92, 15.96, 4.31, 27.34, -6.7, 33.93]], [60, [0.87, 15.98, 0.62, 27.96, 7.68, 43.6]], [90, [0.74, 15.98, 1.42, 27.96, 0.7, 51.88]], [110, [0.75, 15.98, 1.33, 27.97, 3.04, 51.85]]],
	"left": [[2, [-15.59, -3.44, -27.51, -2.54, -45.22, 12.32]], [5, [-8.57, -12.91, -14.22, -23.5, -29.07, -42.22]], [30, [0.72, 15.91, -6.68, 25.32, -1.18, 45.35]], [45, [0.86, 15.97, 3.37, 27.28, -4.38, 39.04]], [60, [0.64, 15.99, 1.82, 27.91, 4.87, 45.78]], [110, [0.75, 15.98, 1.3, 27.97, 1.39, 51.88]]],
}
var fails := 0

func _init() -> void:
	var p := Player.new()
	for tag in DATA:
		var rows: Array = DATA[tag]
		var w := BelmontHeldWhip.new()
		w.player = p
		w._lay_rope(tag == "start")
		w.timer = 0.0 if tag == "start" else BelmontHeldWhip.LIMP_TIME
		var dirs := 0
		match tag:
			"right": dirs = BelmontHeldWhip.BIT_RIGHT
			"up": dirs = BelmontHeldWhip.BIT_UP
			"left": dirs = BelmontHeldWhip.BIT_LEFT
		var n := 0
		var worst := ""
		for row in rows:
			while n < int(row[0]):
				n += 1
				var dv: Array = []
				if n == 1 and dirs != 0:
					dv = w._press(dirs)
				w._step(1.0 / 60.0, dv)
			var e := 0.0
			var want: Array = row[1]
			for j in 3:
				var q: Vector2 = w.pos[[4, 7, 13][j]]
				e = maxf(e, q.distance_to(Vector2(want[j * 2], want[j * 2 + 1])))
			worst += " n%d:%.1f" % [n, e]
			var tol := 4.5 if n <= 10 else (8.0 if n <= 20 else (30.0 if n < 90 else 8.0))
			if e > tol:
				fails += 1
				print("FAIL ", tag, " n=", n, " max link error ", e, " > ", tol)
		print(tag, " max link error:", worst)
		var ok := true
		for i in range(1, 14):
			ok = ok and absf((w.pos[i] as Vector2).distance_to(w.pos[i - 1]) - 4.0) < 0.01
		if not ok:
			fails += 1
			print("FAIL ", tag, " links not 4 px apart")
	# the limp rule: the step with the timer already >= 1.87 lays the rope straight (log: last moving frame at t = 1.8705, limp at 1.888)
	var w2 := BelmontHeldWhip.new()
	w2.player = p
	w2._lay_rope(true)
	w2.timer = 0.0
	var moving := 0
	for i in 140:
		w2._step(1.0 / 60.0, [])
		if (w2.pos[13] as Vector2) != Vector2(0, 52):
			moving = i + 1
	print("rope moves until step ", moving, " (limp 1.87 s = step ", 1.87 * 60.0, ")")
	if moving < 111 or moving > 113:
		fails += 1
		print("FAIL limp step ", moving)
	print("jonathan_held_whip_replay_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	p.free()
	quit(fails)
