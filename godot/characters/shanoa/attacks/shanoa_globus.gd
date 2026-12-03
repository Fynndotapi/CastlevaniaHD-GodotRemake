## Globus (glyphset DLC row 0, 2066; docs/attacks/glyph/globus.md "Routines table", DLL dllshotGlyphGlobus). One cast throws TWO balls (index 0 / 1) from the cast point
## + (28 d, -10), 15 deg below / above the facing line, at 400 px/s (from the second update). They bounce off tiles (reflection on the shot contact normal 0x82483d08, a spark
## per bounce), pierce enemies and breakable shots, end after 4.5 s + 0.25 x level byte, on a guard region, or when the probe sits in a wall for more than 4 updates in a row,
## then fade out in 1 s. GL-1 / GL-2 / GL-3. GL-4 (pass 3): afterimage = AfterimageTrail of the anim part (bound_ball) life 0.3 / scale0 0.8 / interval 0.02, colour 0xFFFFFF7F,
## just behind the ball; bounce spark = p_com00 anim 0x3f `hit` once at the probe point (HitSpark type 0); index 0 only: a p_ram13 anim 0 `partic` loop for 2.0 s at the throw
## point, alpha 1 -> 0, not moving, just in front of the ball (vt+0x4ac).
class_name ShanoaGlobus extends ShanoaDlcShot

const SPEED := 400.0                 # 0x84781d08
const START := Vector2(28.0, -10.0)  # 0x84781d00 / 0x84781cf8
const ANGLE := PI / 12.0             # table 0x847b14f4: +pi/12 (index 0, below), -pi/12 (index 1, above)
const PROBE_LEN := 10.0              # probe offset +0x6c / +0x70 = direction x 10
const LIFE_BASE := 4.5               # 0x84781d14
const LIFE_PER_LEVEL := 0.25         # 0x84781d18
const ALPHA := 127.0 / 255.0         # colour 0xFFFFFF7F
const FADE := 1.0
const WALL_PROBES := [-5.6, -11.2, -16.8, -22.4]   # x offsets x d, y -10 (0x84781d68..74)
const AFTER_LIFE := 0.3              # vt+0x494: life 0.3, scale0 0.8, interval 0.02 (0x84781d4c..54)
const AFTER_SCALE0 := 0.8
const AFTER_EVERY := 0.02
const PARTIC_LIFE := 2.0             # vt+0x4ac (index 0): p_ram13 anim 0 loop, alpha 1 -> 0
const BOX_FRAME := 8                 # OPD box (-8, -8) 16 x 16

var direction := Vector2.RIGHT
var probe := Vector2.ZERO
var life := 0.0
var bounce_run := 0                  # +0x344
var _cell := Vector2i(-99999, -99999)
var _first_vel := true
var parts: Array = []
var trail: AfterimageTrail = null
var partic: Node2D = null
var sparks := 0                      # bounces made

func start_offset() -> Vector2:
	return START

func _ready() -> void:
	var a := ANGLE if index == 0 else -ANGLE
	direction = Vector2(cos(a) * dir, sin(a))
	probe = direction * PROBE_LEN
	for fr in [8, 9]:
		parts.append(new_frame(fr, false))
	parts.append(new_part(1, true, false))   # anim 1 bound_ball, looped
	for p: CanvasItem in parts:
		p.modulate.a = ALPHA
	trail = AfterimageTrail.new()
	trail.setup(sf, 1, mat)
	trail.colour = Color8(255, 255, 255, 0x7f)
	trail.show_behind_parent = true
	add_child(trail)
	if index == 0:
		_partic()

## vt+0x4ac of index 0: one p_ram13 anim 0 `partic` looping 2.0 s at the throw point, alpha 1 -> 0, not moving, layer 5 just in front of the ball. Lives in the world (frees itself).
func _partic() -> void:
	partic = Node2D.new()
	partic.position = position
	partic.z_index = z_index + 1
	var w: Node = get_parent() if get_parent() != null else self
	w.add_child.call_deferred(partic)
	new_part(0, true, false, partic)
	var tw := partic.create_tween()
	tw.tween_property(partic, "modulate:a", 0.0, PARTIC_LIFE).from(1.0)
	tw.tween_callback(partic.queue_free)

func max_life() -> float:
	return LIFE_BASE + LIFE_PER_LEVEL * float(level_byte)

func hit_rects() -> Array:
	if dead or not hit_on or state == 3:
		return []
	return frame_box(BOX_FRAME, position)

func _on_solid() -> void:   # guard region: end (state 2), hit off
	if state < 2:
		state = 2
		t = 0.0
		hit_on = false

## 0x823c3150: room id of the tile under a pixel (integer coordinates); 0 without stage data.
func _room_px(p: Vector2) -> int:
	return stage_hit.room_px(Vector2(int(p.x), int(p.y))) if stage_hit != null else 0

func _physics_process(delta: float) -> void:
	if dead:
		return
	var dt := minf(delta, Player.DT_MAX)
	_after_step(dt)
	match state:
		0:
			life += dt
			if life > max_life():
				state = 2
				t = 0.0
				return
			# SH-P1-5 (globus.md pass 5): the first update stores the launch room = room at (position + probe); a wall probe ends the throw only when the ball's room differs
			var launch_room := _room_px(position + probe)
			for px: float in WALL_PROBES:   # thrown inside a wall: ends only across a room border
				if blocking_at(position + Vector2(px * float(dir), -10.0)) and _room_px(position) != launch_room:
					state = 2
					t = 0.0
					return
			state = 1
		1:
			life += dt
			if life > max_life():
				state = 2
				t = 0.0
				return
			if _first_vel:
				if blocking_at(position + probe):   # tile response before the first velocity -> end
					state = 2
					t = 0.0
					return
				_first_vel = false
				vel = direction * SPEED
			position += vel * dt
			_tile_step()
			if bounce_run > 4:
				state = 2
				t = 0.0
		2:
			vel = Vector2.ZERO
			if trail != null:
				trail.stop()
			t += dt
			var a := clampf(1.0 - t / FADE, 0.0, 1.0) * ALPHA
			for p: CanvasItem in parts:
				p.modulate.a = a
			if t >= FADE:
				for p: CanvasItem in parts:
					p.visible = false
				state = 3
		3:
			_end()

## Tile response 0x847924e0 (state 1): fires while the probe point sits in a blocking tile; a new 16 px cell reflects the direction.
func _tile_step() -> void:
	var pp := position + probe
	var fired := blocking_at(pp)
	bounce_run = bounce_run + 1 if fired else 0
	if not fired:
		return
	var c := Vector2i(int(floor(pp.x)) >> 4, int(floor(pp.y)) >> 4)
	if c == _cell:
		return
	_cell = c
	var n := BelmontShot.normal_at(stage_hit, pp, vel)
	var k := vel.dot(n)
	if absf(k) < 1e-5:
		return
	_spark(pp)   # at the probe point = position + the old direction x 10
	direction = (vel - 2.0 * k * n).normalized()
	vel = direction * SPEED
	probe = direction * PROBE_LEN
	sparks += 1

## Bounce spark (vt+0x4a0, pass 3): p_com00 anim 0x3f `hit` once at the probe point, normal blend, frees itself at its anim end (HitSpark type 0).
func _spark(at: Vector2) -> void:
	AttackFx.hit_spark(get_parent() if get_parent() != null else self, at, 0)

## Afterimage of the anim part (vt+0x494): recording from the first velocity while flying.
func _after_step(_dt: float) -> void:
	if trail == null:
		return
	if state == 1 and not _first_vel and not trail.shown:
		trail.start(AFTER_LIFE, AFTER_SCALE0, AFTER_EVERY)
	trail.record(global_position)
