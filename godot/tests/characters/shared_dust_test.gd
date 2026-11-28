# Headless test: godot --headless --path godot --script res://tests/characters/shared_dust_test.gd --fixed-fps 60
# Shared dust of the player core (DLL effect event 0xc, param 0; EFFECTS.md "Player DLL effect events", dllSoma back-dash Enter 0x830ac938,
# slide Enter 0x830acd18, landing Enters 0x830ae700 / 0x830ae9b8): kind by state 6 -> 2, 0xa -> 1, 0x13 -> 5, 0x14 -> 6; the emitter stops when the
# state changes.
extends SceneTree
const FLOOR := 480
var fails := 0

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	var world := Node2D.new()
	root.add_child(world)
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	var p := Player.new()
	p.hit = h
	p.use_script = true
	p.fx = 480.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(480, FLOOR)
	world.add_child(p)
	await physics_frame
	await physics_frame
	# back-dash
	p.script_dash = true
	await physics_frame
	p.script_dash = false
	_eq("back-dash: dust kind 2", [p._dust != null, p._dust.kind if p._dust != null else -1], [true, 2])
	var d1: PlayerDust = p._dust
	for i in 40:
		await physics_frame
	_eq("back-dash over: the emitter stopped", d1 == null or not is_instance_valid(d1) or d1.stopped, true)
	# slide: crouch + jump
	p.script_in = Vector3(0, 0, 0)
	p.down_held = true
	p.crouching = true
	p.slide_t = -1.0
	p._dust = null
	p._set_land(0x14, 0.0)
	_eq("landing 0x14: dust kind 6", p._dust.kind if p._dust != null else -1, 6)
	p._set_land(0x13, 0.0)
	_eq("landing 0x13: dust kind 5", p._dust.kind if p._dust != null else -1, 5)
	var d2: PlayerDust = p._dust
	p.land = 0
	await physics_frame
	_eq("landing left: the emitter stopped", d2 == null or not is_instance_valid(d2) or d2.stopped, true)
	p._dust_start(0xa)
	_eq("slide: dust kind 1", p._dust.kind, 1)
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
	else:
		print("PASS ", name)
