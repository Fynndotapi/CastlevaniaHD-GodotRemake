# Headless test: godot --headless --path godot --script res://tests/characters/walk_crouch_anims_test.gd --fixed-fps 60
# Walk start / stop and crouch in / out anims (roadmap M2/23, PLAYER_PHYSICS.md "Anim end -> state change"): states 2 (anim 9) -> 3 (0xc), walk stop 4 (0xd) -> idle,
# crouch down 7 (0x14) -> 8 (0x15), stand up 9 (0x16) -> idle; through each character's own anim table. Also: exe_state keeps 2 / 3 / 1 / 8 for diffusionFloor.
extends SceneTree
const FLOOR := 480
var fails := 0
var world: Node2D

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	world = Node2D.new()
	root.add_child(world)
	for cid in [CharacterRegistry.SOMA, CharacterRegistry.JONATHAN, CharacterRegistry.FUMA]:
		await _run(cid)
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)

func _make(cid: int) -> Player:
	var kit := CharacterRegistry.kit(cid)
	var h := StageHit.new()
	h.w = 60; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((FLOOR >> 4) * h.w + tx) * 2 + 1] = 3
	var p := Player.new()
	p.def = kit.player_def()
	p.hit = h
	p.use_script = true
	p.fx = 480.0; p.fy = FLOOR; p.on_ground = true
	p.position = Vector2(480, FLOOR)
	world.add_child(p)
	kit.build(p, null, SaveData.new())
	return p

# anim sequence over n frames with the given input
func _seq(p: Player, input: Vector3, n: int, seq: Array) -> void:
	p.script_in = input
	for i in n:
		await physics_frame
		var a := String(p.spr.animation)
		if seq.is_empty() or seq[-1] != a:
			seq.append(a)

func _run(cid: int) -> void:
	var p := _make(cid)
	var d: CharacterDef = p.def
	var nm: String = d.key
	await physics_frame
	await physics_frame
	var n := func(id: int) -> String: return "a%03d" % d.opd_of(id)
	var idle := String(p.spr.animation)
	# walk start then loop
	var s: Array = []
	await _seq(p, Vector3(1, 0, 0), 90, s)
	_eq(nm + " walk: start 0x9 once, then loop 0xc", s, _dd([n.call(9), n.call(0xc)]))
	_eq(nm + " exe_state 3 while walking", p.exe_state, 3)
	# walk stop
	s = []
	await _seq(p, Vector3.ZERO, 90, s)
	_eq(nm + " release: stop 0xd once, then idle", s, _dd([n.call(0xd), idle]))
	# a direction during the stop goes back to walk start
	await _seq(p, Vector3(1, 0, 0), 60, [])
	s = []
	await _seq(p, Vector3.ZERO, 3, s)
	await _seq(p, Vector3(1, 0, 0), 5, s)
	_eq(nm + " direction during the stop = walk start 0x9", s[-1], n.call(9))
	await _seq(p, Vector3.ZERO, 120, [])
	# crouch in / out
	s = []
	await _seq(p, Vector3(0, 0, 1), 90, s)
	_eq(nm + " crouch: down 0x14 once, then 0x15", s, _dd([n.call(0x14), n.call(0x15)]))
	_eq(nm + " exe_state 8 crouching", p.exe_state, 8)
	s = []
	await _seq(p, Vector3.ZERO, 90, s)
	_eq(nm + " stand up: 0x16 once, then idle", s, _dd([n.call(0x16), idle]))
	# a jump during the crouch in leaves the one-shot
	p.queue_free()

func _dd(a: Array) -> Array:   # tables that map two ids to one OPD (Fuma walk, crouch) show one anim
	var o: Array = []
	for x in a:
		if o.is_empty() or o[-1] != x:
			o.append(x)
	return o

func _eq(label: String, got, want) -> void:
	if str(got) != str(want):
		fails += 1
		print("FAIL ", label, " got=", got, " want=", want)
	else:
		print("ok   ", label)
