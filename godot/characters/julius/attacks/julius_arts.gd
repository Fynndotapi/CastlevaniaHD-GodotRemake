## Julius's martial-art rows for BelmontArts (JULIUS.md 4, CONFIRMED values from dllJulius; px/s and px/s^2, "forward" = the facing). Row keys as
## JonathanArts / RichterArts; the Omnia Vanitas dash adds "turn_at" (seconds after the Enter when he turns round), "end_time" (fixed end -> idle),
## "fall_after_phase" (false: no fall check after the brake phase) and "attack_cut" (an X / Y / B request ends it into that attack, state slot 3 = 1).
class_name JuliusArts extends RefCounted

const B := BelmontCommands.BACK
const F := BelmontCommands.FWD
const U := BelmontCommands.UP
const D := BelmontCommands.DOWN
const Y := BelmontCommands.Y

static func table() -> Array:
	return [
		# Omnia Vanitas (forward, back, down, forward, Y; command list 0x832d2b18): state 0x25 (Enter 0x832e2758, Update 0x832e2888), anim 0x28 (OPD 10):
		# a level dash 400 forward braked by 500, no gravity, invulnerable from the start; at 0.2 s he turns round (facing flips, the dash goes on), at 0.7 s
		# the brake becomes x1.2 and the invulnerability ends, at 0.8 s idle; vx stops at 0. Voice variant 0x48 = VX_JUL_ETC3 (his cue table vt+0x450 0x832d2b58, Enter 0x832e2758 writes it). No damage (o1c 0).
		{"art": 7, "state": 0x25, "command": [Y, F, D, B, F], "cost": 5.0, "kind": "dash", "anim": 0x28, "se": -1, "voice": 0x48,
			"speed": 400.0, "accel": -500.0, "phase_time": 0.7, "accel_mult": 1.2, "invuln": [0.0, 0.7],
			"turn_at": 0.2, "end_time": 0.8, "fall_after_phase": false, "attack_cut": true},
		# Uppercut (down, up, Y; list 0x832d2b30): state 0x26 (Enter 0x832e2a10, Update 0x832e2b10), anim 0x21 (OPD 11, fist box 1), vx 0, vy -300,
		# gravity 580, the fall at the apex or a ceiling; invulnerable until 0.25025 s (0x8330115c). SE 2. Ground only (the shared takes).
		{"art": 0, "state": 0x26, "command": [Y, U, D], "cost": 5.0, "kind": "rise", "anim": 0x21, "se": 2,
			"vy": -300.0, "gravity": 580.0, "invuln": [0.0, 0.25025], "spend_air_jump": true},
	]
