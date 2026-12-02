## Acerbatus (glyphset DLC row 1, 2067; docs/attacks/glyph/acerbatus.md "Routines table", DLL dllshotGlyphAcerbatus). One object at the cast point + (24 f, -10): `canon start`
## (anim 0) for 0.33 s, then the body (anim 1, drawn only by the three expanding echoes) glides forward at 246.154 px/s braking 189.349 px/s^2 (floor 8) for 0.8 s, then
## `canon end` (anim 2) and a 0.3 s fade. Hits on OPD frames 6..8 (64 x 64); every enemy / breakable-shot contact in state 1 freezes it for 0.1 s; a tile or guard ends it
## (state 2 with the vx decay x 4 per s). AC-1 / AC-2 / AC-3.
class_name ShanoaAcerbatus extends ShanoaDlcShot

const START := Vector2(24.0, -10.0)   # 0x84b01cec / 0x84b01d14
const SPEED := 246.154                # 0x84b01d5c = 160 / 0.65
const BRAKE := 189.349                # 0x84b01d60 = 246.154 / 1.3
const MIN_SPEED := 8.0                # 0x84b01d04
const FLIGHT := 0.8                   # 0x84b01d54
const LIFE_CAP := 30.0                # 0x84b01d4c
const HIT_STOP := 0.1                 # 0x84b01d20
const END_DECAY := 4.0                # 0x84b01d24
const FADE := 0.3
const ALPHA := 200.0 / 255.0          # colour 0xFFFFFFC8
const ECHO_PERIOD := 0.3
const ECHO_STARTS := [0.0, -0.1, -0.2]
const ECHO_GROW := 0.5
const SPIN_RATE := 4.0 * PI           # +0x338: 2 pi x 2 rad/s (acerbatus.md pass 5)

var body: AnimatedSprite2D
var echoes: Array = []                # {node, spr, t, armed, on}
var life := 0.0
var spin := 0.0                       # +0x334 as a Godot rotation (clockwise positive): += 4 pi dir dt in states 1 and 2 only
var vx := 0.0
var ended := false                    # +0x329: ended by tile / guard / life
var end_flag := false                 # +0x328
var echo_end := false                 # +0x35c
var stopped := false                  # +0x340 hit stop
var stop_t := 0.0
var saved_vx := 0.0
var stops := 0                        # hit stops made (tests)
var _se := false

func start_offset() -> Vector2:
	return START

func _ready() -> void:
	body = new_part(0, false, dir > 0)   # the art faces left: mirrored when facing right
	body.modulate.a = ALPHA
	for i in 3:
		var h := Node2D.new()
		h.visible = false
		add_child(h)   # SH-P1-4: an ordinary child at the object point: it moves with the braking body
		var s := new_part(1, false, dir > 0, h)   # anim 1 plays once and keeps advancing while hidden: every visible echo shows its last step (frame 8)
		s.stop()
		s.frame = (sf.get_meta("steps") as Dictionary)[s.animation].size() - 1
		echoes.append({"node": h, "spr": s, "t": float(ECHO_STARTS[i]), "armed": false})

func hit_rects() -> Array:
	if dead or not hit_on:
		return []
	var f := frame_of(body)
	if f < 6 or f > 8:
		return []
	return frame_box(f, position)

func _on_solid() -> void:   # guard region: ends like a tile
	_tile_end()

func _tile_end() -> void:
	if not ended and state < 3:
		ended = true
		end_flag = true
		hit_on = false

## Contact (slot +0x44): state 1 only, while no hit stop is running: velocity saved and zeroed for 0.1 s.
func on_hit(_e: Node2D) -> void:
	if state == 1 and not stopped:
		stopped = true
		stop_t = 0.0
		saved_vx = vx
		vx = 0.0
		stops += 1

func _physics_process(delta: float) -> void:
	if dead:
		return
	var dt := minf(delta, Player.DT_MAX)
	if not _se:
		_se = true
		Player.attack_se(self, 0x162, position)
	if state < 3:
		life += dt
		if life > LIFE_CAP and not ended:
			ended = true
			end_flag = true
	if end_flag and state < 2:
		state = 2
		t = 0.0
	if stopped:
		stop_t += dt
		if stop_t > HIT_STOP:
			stopped = false
			vx = saved_vx
		return
	match state:
		0:
			if not body.is_playing():
				vx = SPEED * float(dir)
				set_anim(body, 1, true)
				body.modulate.a = 0.0   # the moving body is drawn by the echoes only
				state = 1
				t = 0.0
		1:
			t += dt
			spin += SPIN_RATE * float(dir) * dt
			_brake(dt)
			if t >= FLIGHT:
				state = 2
				t = 0.0
		2:
			spin += SPIN_RATE * float(dir) * dt
			set_anim(body, 2, false)
			body.modulate.a = ALPHA
			echo_end = true
			hit_on = false
			state = 3
		3:
			_brake(dt)
			if not body.is_playing():
				state = 4
				t = 0.0
		4:
			_brake(dt)
			t += dt
			var k := clampf(t / FADE, 0.0, 1.0)
			body.modulate = Color(1.0 - k, 1.0 - k, 1.0 - k, (1.0 - k) * ALPHA)
			if k >= 1.0:
				body.modulate.a = 0.0
				state = 5
		5:
			_end()
			return
	position.x += vx * dt
	if state < 3 and not ended and _solid(position):   # tile test (INFERRED: the object origin; the shell's probe is not read)
		_tile_end()
	vel = Vector2(vx, 0.0)
	if state >= 1 and state <= 3:
		_echoes_step(dt)
	elif state >= 4:
		for e in echoes:
			(e.node as Node2D).visible = false

## States 1..3 motion: vx += -189.349 f dt (kept at f x vx >= 8), or after an end by tile / guard / life vx -= vx x 4 dt.
func _brake(dt: float) -> void:
	if ended:
		vx -= vx * END_DECAY * dt
	else:
		vx += -BRAKE * float(dir) * dt
		if float(dir) * vx < MIN_SPEED:
			vx = MIN_SPEED * float(dir)

## 0x84b123d0: each echo is an expanding, fading copy of the body left every 0.3 s, staggered by 0.1 s.
func _echoes_step(dt: float) -> void:
	for e in echoes:
		e.t += dt
		if e.t < 0.0:
			continue
		if echo_end and e.t >= ECHO_PERIOD:
			e.node.visible = false
			e.armed = false
			e.t = -1e9
			continue
		if e.t >= ECHO_PERIOD:
			e.t -= ECHO_PERIOD
			e.armed = false
		if not e.armed:
			e.armed = true
			(e.node as Node2D).rotation = spin   # the echo keeps the angle of its arming; part 0 (the body) keeps the last one
			body.rotation = spin
		(e.node as Node2D).visible = true
		var k := clampf(e.t / ECHO_PERIOD, 0.0, 1.0)
		(e.node as Node2D).scale = Vector2.ONE * (1.0 + ECHO_GROW * k)
		(e.spr as CanvasItem).modulate.a = (1.0 - k) * ALPHA
