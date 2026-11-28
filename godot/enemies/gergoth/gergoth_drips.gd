# Gergoth's four organ drips (`0x8229a268`, drawn by the Draw slot `0x822903b0`; docs/enemies/gergoth.md "Draw slot"). Entries at +0xf6e0, stride 0x28,
# a four-state machine (CONFIRMED from the listing 2026-11-03):
#  0 wait: `+0xf6ec` counts down from frand(0.5, 2) (Init); at 0 the entry is shown at a random point on the segment between joints 17 and 19 (world),
#          its speed `v` = frand(1, 2), t = 0, then state 1;
#  1 fall: t += dt, v += t^2 (`fmadds t, t, v`), y += v px per update (pure y); when the floor probe 0x823c2d80 finds ground the entry is set on the ground
#          (surface y) with the splash flag, state 2;
#  2 splash: a timer from 1.0 s; the entry is drawn with OPD frame 0x27 (16 x 8) instead of 0x25 (8 x 16 drop); at 0 it is hidden, state 3;
#  3 reset: t = 0, v = 0, wait = frand(0.1, 1), splash timer 1.0; back to 0 unless he is dead or in state 1 (turn), 13 (fall) or 2 (jump).
# The draw call vt+0x58 (0x8225c1d0: sprite +0x2c = y scale) takes the splash timer: 1.0 while falling, the splash flattens to 0 over its 1 s.
class_name GergothDrips extends Node2D
const FRAME_DROP := 0x25
const FRAME_SPLASH := 0x27
const N := 4

var jp: JntPlayer
var solid: Callable = Callable()
var rng := RandomNumberGenerator.new()
var _st: Array = []
var _spr: Array = []
var drops_made := 0     # entries that started falling (tests)
var splashes := 0       # entries that hit the ground (tests)

func setup(p_jp: JntPlayer, p_solid: Callable, p_rng: RandomNumberGenerator) -> void:
	jp = p_jp
	solid = p_solid
	rng = p_rng
	pass   # the entries hold positions in the owner's parent space; step() cancels the owner offset (top_level would also drop the stage offset)
	z_index = DrawOrder.ENEMY + 1
	for i in N:
		_st.append({"s": 0, "pos": Vector2.ZERO, "v": 0.0, "t": 0.0, "on": false, "splash": false, "wait": rng.randf_range(0.5, 2.0), "stimer": 1.0})
		var sp := Sprite2D.new()
		sp.centered = false
		sp.visible = false
		sp.material = jp.sprites[0].material if not jp.sprites.is_empty() else null
		add_child(sp)
		_spr.append(sp)

# owner_pos: his position; allow: the state test of state 3 (alive and not turning / falling / jumping)
func step(dt: float, owner_pos: Vector2, allow: bool) -> void:
	var o = get_parent()
	if o is Node2D:
		position = -o.position
	for i in N:
		var e: Dictionary = _st[i]
		match int(e.s):
			0:
				e.wait -= dt
				if e.wait <= 0.0:
					e.on = true
					var a: Vector2 = owner_pos + jp.joint_pos(17)
					var b: Vector2 = owner_pos + jp.joint_pos(19)
					e.pos = a + (b - a) * rng.randf()
					e.v = rng.randf_range(1.0, 2.0)
					e.t = 0.0
					e.s = 1
					drops_made += 1
			1:
				e.t += dt
				e.v += e.t * e.t
				e.pos.y += e.v * dt * 60.0
				if _solid(e.pos):
					var y: float = floorf(e.pos.y)   # the exe probes integer points (0x823c2d80 takes ints)
					var n: int = 0
					while _solid(Vector2(e.pos.x, y - 1.0)) and n < 64:
						y -= 1.0
						n += 1
					e.pos.y = y
					e.splash = true
					e.s = 2
					splashes += 1
			2:
				e.stimer -= dt
				if e.stimer <= 0.0:
					e.on = false
					e.s = 3
			3:
				e.t = 0.0
				e.v = 0.0
				e.wait = rng.randf_range(0.1, 1.0)
				e.stimer = 1.0
				e.splash = false
				if allow:
					e.s = 0
		_draw_entry(i)

func _solid(p: Vector2) -> bool:
	return solid.is_valid() and solid.call(p)

func _draw_entry(i: int) -> void:
	var e: Dictionary = _st[i]
	var sp: Sprite2D = _spr[i]
	sp.visible = e.on
	if not e.on:
		return
	var fr: int = FRAME_SPLASH if e.splash else FRAME_DROP
	var f = jp.frames[fr]
	sp.texture = f.tex
	sp.offset = Vector2(f.ox, f.oy)
	sp.position = e.pos
	sp.scale = Vector2(1.0, clampf(float(e.stimer), 0.0, 1.0))   # holder vt+0x58 = sprite +0x2c = y scale: the splash flattens over its 1 s

func clear() -> void:
	for sp in _spr:
		sp.visible = false
