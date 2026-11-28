## Cast object of the no-swing weapon rows 0x11 (Valmanway) and 0x8b: one slash of a chain of four. Each stage fades and shrinks over 0.1 s,
## hits with two boxes for 0.09 s and, after 0.08 s, asks for the next stage at the owner's current cast point (next_requested).
## Facts and addresses: ATTACK_AND_CANDLES.md 3b and "Code notes: WeaponSlash".
class_name WeaponSlash extends Node2D

## The chain delay ran out on a stage below 3: build the next stage at the owner's current cast point; `excess` = the delay overshoot.
signal next_requested(excess: float)

const SPR_DIR := "res://assets/fx/weapon/ar/arsw01"
const LIFE := 0.1
const HIT_END := 0.09
const CHAIN_DELAY := 0.08
const OFFSET_X := -24.0
const SPRITE_SHIFT := Vector2(-20.0, -25.0)   # frame 0 box centre (75, 25) -> box 1 centre (55, 0)

var dir := 1
var stage := 0
var t := 0.0
var timer := 0.0              # +0x18c: chain delay, starts with the excess handed down by the parent
var spawned := false          # +0x188: the next stage was requested
var state := 0                # +0x1a4: 0 running, 1 faded
var scale0 := 1.0
var scale1 := 0.3
var cur_scale := 1.0
var dead := false
var done: Dictionary = {}     # candles / bones hit by this slash (once)
var spr: Sprite2D = null

static func place_x(cast_x: float, p_dir: int) -> float:
	return cast_x + OFFSET_X * float(p_dir)

func setup(p_dir: int, p_stage: int, excess := 0.0) -> void:
	dir = -1 if p_dir < 0 else 1
	stage = p_stage
	timer = excess
	scale0 = 1.0 if (stage == 0 or stage == 3) else 0.6
	cur_scale = scale0

func _ready() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(SPR_DIR + "/object.json"))
	var fr = data.frames[0]
	spr = Sprite2D.new()
	spr.material = OpdLoader.make_material(SPR_DIR)
	spr.texture = load(SPR_DIR + "/" + fr.png)
	spr.centered = true
	spr.flip_h = dir < 0
	spr.flip_v = (stage & 1) == 1
	var c := Vector2(float(fr.ox) + float(fr.w) * 0.5, float(fr.oy) + float(fr.h) * 0.5) + SPRITE_SHIFT
	spr.position = Vector2(c.x * dir, -c.y if (stage & 1) == 1 else c.y)
	add_child(spr)
	z_index = DrawOrder.WEAPON
	_apply()

func _apply() -> void:
	if spr == null:
		return
	spr.scale = Vector2(cur_scale, cur_scale)
	spr.modulate.a = 1.0 - clampf(t / LIFE, 0.0, 1.0) if state == 0 else 0.0

# One update (0x8258f690): returns nothing; the chain request fires from here.
func step(dt: float) -> void:
	if dead:
		return
	if state == 1:
		dead = true
		queue_free()
		return
	t += dt
	if t >= LIFE:
		cur_scale = scale1
		state = 1
		t = 0.0
	else:
		var f := clampf(t * 10.0, 0.0, 1.0)
		cur_scale = scale0 * (1.0 - f) + scale1 * f
	if stage < 3 and not spawned:
		timer += dt
		if timer > CHAIN_DELAY:
			timer -= CHAIN_DELAY
			spawned = true
			next_requested.emit(timer)
	_apply()

func _physics_process(dt: float) -> void:
	step(minf(dt, Player.DT_MAX))

# Hit boxes (registration 0x8258f8c0): none after t >= 0.09 or once faded.
func hit_rects() -> Array:
	if dead or state != 0 or t >= HIT_END:
		return []
	var sy := cur_scale * (-1.0 if (stage & 1) == 1 else 1.0)
	var d := float(dir)
	var p := position
	return [
		_rect(p.x + 38.0 * d, p.y - 25.0 * sy, p.x + 72.0 * d, p.y + 25.0 * sy),
		_rect(p.x + 8.0 * d, p.y - 38.0 * sy, p.x + 38.0 * d, p.y - 18.0 * sy),
	]

static func _rect(x0: float, y0: float, x1: float, y1: float) -> Rect2:
	return Rect2(minf(x0, x1), minf(y0, y1), absf(x1 - x0), absf(y1 - y0))
