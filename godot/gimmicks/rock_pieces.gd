# Break pieces of the Rock boulder (emitter 0x82378de0 / burst 0x82378fa0 / update 0x823794c8 / draw 0x82379828, shared with the candle break), docs/gimmicks/Rock.md.
# One piece per cell of OPD frame 10 ("breake"), each starting at the boulder with its cell offset; direction = the burst vector rotated by frand(-30, 30) deg,
# speed frand(120, 400), spin frand(2 pi, 3 pi) rad/s, gravity 250 px/s^2, fade from 3.0 s over 0.5 s, whole burst ends after 5.0 s. A piece whose next position is in
# a tile with bits 0x03 is removed with a p_com00 smoke puff (life 0.6, scale 0.5 -> 0.8, rise 10).
# STAND-IN: the cell list of frame 10 is not in the extracted json (frame header +0x29 not extracted), so the frame is cut into a 3 x 3 grid (9 pieces).
# Runs itself and frees itself (also when the boulder is gone).
class_name RockPieces extends Node2D

const GRAVITY := 250.0
const FADE_FROM := 3.0
const FADE_LEN := 0.5
const MAX_LIFE := 5.0
const SPREAD := 0.5236         # 30 deg
const GRID := 3

var hit: StageHit = null
var clock := 0.0
var pieces: Array = []         # {s, v, spin, age}
var on_tile: Callable = Callable()   # (pos) -> void: the piece callback when a piece enters a solid tile (candle: 0x82382d98 puff); default = the boulder's smoke

static func burst(parent: Node, tex: Texture2D, off: Vector2, mat: Material, at: Vector2, dir: Vector2, p_hit: StageHit) -> RockPieces:
	var b := RockPieces.new()
	b.hit = p_hit
	b.position = Vector2.ZERO
	b.z_index = DrawOrder.WEAPON + 1
	parent.add_child(b)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var cw := float(tex.get_width()) / GRID
	var ch := float(tex.get_height()) / GRID
	for iy in GRID:
		for ix in GRID:
			var s := Sprite2D.new()
			s.texture = tex
			s.region_enabled = true
			s.region_rect = Rect2(ix * cw, iy * ch, cw, ch)
			s.centered = true
			s.material = mat
			s.position = at + off + Vector2((ix + 0.5) * cw, (iy + 0.5) * ch)
			b.add_child(s)
			var d := dir.rotated(rng.randf_range(-SPREAD, SPREAD))
			b.pieces.append({"s": s, "v": d * rng.randf_range(120.0, 400.0), "spin": rng.randf_range(TAU, TAU * 1.5), "age": 0.0})
	return b

# The shared emitter with the real piece list (0x82378fa0): one piece per sprite part of OPD frame `frame` (object.json frame "parts" = [x, y, w, h] inside the frame PNG),
# each at the object position + the part's offset, speed frand(lo, hi), direction = `dir` turned by frand(-30, 30) deg. `mirror`: the candle's b4 bit 1 (x flipped).
# Frames baked without "parts" fall back to the 3 x 3 grid of `burst`.
static func burst_parts(parent: Node, sf: SpriteFrames, obj_dir: String, frame: int, mat: Material, at: Vector2, dir: Vector2, p_hit: StageHit, lo: float, hi: float, mirror := false, tile_cb := Callable()) -> RockPieces:
	var frames: Array = sf.get_meta("frames")
	if frame < 0 or frame >= frames.size() or frames[frame].png == null:
		return null
	var f: Dictionary = frames[frame]
	var tex := load(obj_dir + "/" + String(f.png)) as Texture2D
	var b := RockPieces.new()
	b.hit = p_hit
	b.on_tile = tile_cb
	b.z_index = DrawOrder.WEAPON + 1
	parent.add_child(b)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var parts: Array = f.get("parts", [])
	if parts.is_empty():
		parts = [[0, 0, int(f.w), int(f.h)]]
	var off := Vector2(float(f.ox), float(f.oy))
	for pt in parts:
		var s := Sprite2D.new()
		s.texture = tex
		s.region_enabled = true
		s.region_rect = Rect2(float(pt[0]), float(pt[1]), float(pt[2]), float(pt[3]))
		s.centered = true
		s.material = mat
		var c := off + Vector2(float(pt[0]) + float(pt[2]) * 0.5, float(pt[1]) + float(pt[3]) * 0.5)
		if mirror:
			c.x = -c.x
			s.flip_h = true
		s.position = at + c
		b.add_child(s)
		var d := dir.rotated(rng.randf_range(-SPREAD, SPREAD))
		b.pieces.append({"s": s, "v": d * rng.randf_range(lo, hi), "spin": rng.randf_range(TAU, TAU * 1.5), "age": 0.0})
	return b

func _physics_process(dt: float) -> void:
	step(minf(dt, Player.DT_MAX))

func step(dt: float) -> void:
	clock += dt
	for p in pieces.duplicate():
		var s: Sprite2D = p.s
		p.age += dt
		p.v.y += GRAVITY * dt
		var np: Vector2 = s.position + (p.v as Vector2) * dt
		if hit != null and hit.type_at(floori(np.x) >> 4, floori(np.y) >> 4) & 3 != 0:
			if on_tile.is_valid():
				on_tile.call(s.position)
			else:
				FxSprite.smoke(get_parent(), s.position, 0.6, 0.5, 0.8, 10.0, 255)
			_drop(p)
			continue
		s.position = np
		s.rotation += p.spin * dt
		if p.age >= FADE_FROM:
			var a: float = 1.0 - (float(p.age) - FADE_FROM) / FADE_LEN
			if a <= 0.0:
				_drop(p)
				continue
			s.modulate.a = a
	if pieces.is_empty() or clock >= MAX_LIFE:
		queue_free()

func _drop(p: Dictionary) -> void:
	p.s.queue_free()
	pieces.erase(p)
