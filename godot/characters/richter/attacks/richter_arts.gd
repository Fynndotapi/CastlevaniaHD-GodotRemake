## Richter's martial-art rows for BelmontArts (RICHTER.md 3, CONFIRMED values from dllRichter; px/s and px/s^2, "forward" = the facing).
## Row keys as JonathanArts, plus: "trigger" (how it starts: "command" = the matcher, "rb" = RB pressed, "lb_air" = LB pressed in the air,
## "slide_jump" = jump pressed early in a slide), "air" (may start in the air), "air_flag" (the once-per-air flag it checks in the air), "sets_flag"
## (the flag its Enter sets; "air_only" = only when it starts in the air), "item" (false: no owned-item check), "cut_by" (triggers / commands that may
## start over it), "anim_end" (what the end of the body anim does).
class_name RichterArts extends RefCounted

const B := BelmontCommands.BACK
const F := BelmontCommands.FWD
const U := BelmontCommands.UP
const D := BelmontCommands.DOWN
const Y := BelmontCommands.Y

## Index of the Somersault row (the Sliding Kick's jump press goes there).
const SOMERSAULT := 3

static func table() -> Array:
	return [
		# Uppercut (down, up, Y): state 0x29, anim 0x21 (24 ticks), vy -300, gravity 580, then the fall 0xf at the apex; invulnerable 0.2503 s. SE 2.
		# Also in the air while no air Tackle was used (obj+0x349).
		{"art": 0, "state": 0x29, "command": [Y, U, D], "cost": 5.0, "kind": "rise", "anim": 0x21, "se": 2,
			"vy": -300.0, "gravity": 580.0, "invuln": [0.0, 0.25025], "air": true, "air_flag": "cmd", "spend_air_jump": true},
		# Tackle (up, back, down, forward, Y): state 0x25, anim 0xd9 (61 ticks): a level dash at 300 px/s braked by 500 (x1.2 after 0.5 s), no gravity;
		# invulnerable 0.5 s; after 0.5 s with no floor it falls; the anim end -> idle. An air Tackle sets the once-per-air flag. SE 0x18.
		{"art": 1, "state": 0x25, "command": [Y, F, D, B, U], "cost": 15.0, "kind": "dash", "anim": 0xd9, "se": 0x18, "voice": 0x1e,
			"speed": 300.0, "accel": -500.0, "phase_time": 0.5, "accel_mult": 1.2, "invuln": [0.0, 0.5],
			"air": true, "air_flag": "cmd", "sets_flag": "cmd", "flag_air_only": true, "anim_end": "idle", "spend_air_jump": true},
		# Spin Kick (RB, the start item): state 0x26, anim 0xda (24 ticks), airborne hop 200 forward braked by 350, vy -80, gravity 550; one jump press
		# turns it into the backward kick (-150, +400, vy -80, gravity 600). No invulnerability, no landing pose; the anim end on the floor plays
		# anim 2 and the brake goes on, in the air it ends. Once per air time. SE 1.
		{"art": 2, "state": 0x26, "command": [], "trigger": "rb", "item": false, "cost": 0.0, "kind": "knee", "anim": 0xda, "se": 1,
			"speed": 200.0, "accel": -350.0, "vy": -80.0, "gravity": 550.0,
			"back_speed": -150.0, "back_accel": 400.0, "back_vy": -80.0, "back_gravity": 600.0, "back_on_hit": true, "invuln": [0.0, 0.0],
			"land_anim": -1, "anim_end": "kick", "end_anim": 2, "air": true, "air_flag": "spin", "sets_flag": "spin", "spend_air_jump": true},
		# Somersault (LB in the air): state 0x27, anim 0xfe (115 ticks), back flip -200 braked by 300, vy -50, gravity 600; invulnerable 0.2 s;
		# landing -> idle, anim end -> fall; X / Y / B ends it into the fall with that attack; Spin Kick and the command arts may cut it. Once per air time.
		{"art": 6, "state": 0x27, "command": [], "trigger": "lb_air", "cost": 0.0, "kind": "flip", "anim": 0xfe, "se": -1,
			"speed": -200.0, "accel": 300.0, "vy": -50.0, "gravity": 600.0, "invuln": [0.0, 0.2], "half": 0.5,
			"air": true, "ground": false, "air_flag": "flip", "sets_flag": "flip", "anim_end": "fall", "cut_by": ["rb", "command"]},
		# Sliding Kick (jump in the first 0.5 s of a slide): state 0x28, anim 0x19 (106 ticks), kick 300 forward braked by 220, vy -210, gravity 550;
		# landing -> idle; a jump press -> the Somersault at half speed without invulnerability; X / Y / B -> fall with the attack. SE 2.
		{"art": 9, "state": 0x28, "command": [], "trigger": "slide_jump", "cost": 0.0, "kind": "dropkick", "anim": 0x19, "se": 2,
			"speed": 300.0, "accel": -220.0, "vy": -210.0, "gravity": 550.0, "invuln": [0.0, 0.0], "slide_window": 0.5,
			"anim_end": "fall", "cut_by": ["rb", "command"], "jump_to": SOMERSAULT, "land_dust": 5},
	]
