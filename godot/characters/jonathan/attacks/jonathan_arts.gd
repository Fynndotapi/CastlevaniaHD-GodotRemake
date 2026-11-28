## Jonathan's martial-art rows for BelmontArts (JONATHAN.md 5, CONFIRMED values; the units are px/s and px/s^2, "forward" = the facing).
## A row: "art" martialartsset index, "state" the DLL state id, "command" newest step first, "cost" the MP fallback (the item record o22 wins),
## "kind" the motion, "anim" the DLL anim id, "se" the DLL sound id, "invuln" [from, to] seconds after the Enter.
class_name JonathanArts extends RefCounted

const B := BelmontCommands.BACK
const F := BelmontCommands.FWD
const U := BelmontCommands.UP
const D := BelmontCommands.DOWN
const Y := BelmontCommands.Y

static func table() -> Array:
	return [
		# Uppercut (down, up, Y): state 0x28, anim 0x21 (45 ticks), ground start, rises 77.6 px, then the fall 0xf (air jump spent); invulnerable 0.25025 s.
		# SE 2, voice 0x23 = VX_JON_WAZA16 (uppercut.md).
		{"art": 0, "state": 0x28, "command": [Y, U, D], "cost": 5.0, "kind": "rise", "anim": 0x21, "se": 2, "voice": 0x23,
			"vy": -300.0, "gravity": 580.0, "invuln": [0.0, 0.25025], "spend_air_jump": true},
		# Danger Knee (back, down, forward, Y): state 0x25, anim 0xda (71 ticks); the host hit flag (a box of the kick hit something, once) turns the forward
		# hop into the backward one (never a jump press). Ends when vx reaches 0 or at the anim end. Invulnerable until 0.5 s. SE 1, voice 0x24 = VX_JON_WAZA17.
		{"art": 4, "state": 0x25, "command": [Y, F, D, B], "cost": 5.0, "kind": "knee", "anim": 0xda, "se": 1, "voice": 0x24,
			"speed": 300.0, "accel": -450.0, "vy": -100.0, "gravity": 550.0,
			"back_speed": -200.0, "back_accel": 400.0, "back_vy": -50.0, "back_gravity": 600.0, "back_on_hit": true, "invuln": [0.0, 0.5],
			"anim_end": "end", "spend_air_jump": true},
		# Sonic Strike (up, back, down, forward, Y): state 0x26, wind-up anim 0xe0 (30 ticks) standing, then 400 px/s forward for 0.1335 s, then anim 0xe2
		# (dust kind 2) and ax -1500; idle 0.5 s after the dash start. Invulnerable from the dash start to 0.2669 s. SE 0x20 at the dash start, no voice, no trail.
		{"art": 5, "state": 0x26, "command": [Y, F, D, B, U], "cost": 15.0, "kind": "strike", "anim": 0xe0, "se": -1, "dash_se": 0x20, "trail": false,
			"windup": 30.0 / 60.0, "speed": 400.0, "dash_time": 0.1335, "anim2": 0xe2, "accel": -1500.0, "total": 0.5,
			"invuln": [30.0 / 60.0, 30.0 / 60.0 + 0.2669]},
		# Forward Roll (forward, down, back, forward, Y): state 0x27, anim 0xd9 (28 ticks), 400 px/s forward with ax -1000 until 0.3337 s (then the brake is
		# off and he coasts to the anim end), invulnerable 0.3337 s. SE 5, dust kind 1 at the Enter, no voice, no trail.
		{"art": 8, "state": 0x27, "command": [Y, F, B, D, F], "cost": 10.0, "kind": "roll", "anim": 0xd9, "se": 5, "trail": false, "enter_dust": 1,
			"speed": 400.0, "accel": -1000.0, "phase_time": 0.3337, "invuln": [0.0, 0.3337]},
	]
