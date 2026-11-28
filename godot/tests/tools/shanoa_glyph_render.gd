# Debug render (not headless): godot --path godot --fixed-fps 60 --script res://tests/tools/shanoa_glyph_render.gd -- <out_prefix> <glyph>
# Shanoa glyph checklist step 12 (docs/attacks/glyph/{ignis,grando,fulgur,nitesco,lapiste,pneuma,magnes}.md, SH-R1): one 960 x 540 image per snapshot, four stage strips
# (top row = variant A, bottom row = variant B; left column = cast facing right, right column = cast facing left), the caster stand-in = green feet line + red body box.
#   ignis    A open, B wall 160 px ahead              | snapshots 0.3 / 0.6 / 1.0 s
#   grando   A open, B wall ahead (shatter + shards)  | 0.7 / 1.2 / 2.2 s
#   fulgur   A with a dummy enemy 120 px ahead, B none | 0.12 / 0.2 / 0.6 s
#   nitesco  A open, B wall 11 px ahead (squeeze)     | 0.4 / 1.0 / 1.2 s
#   lapiste  A X hand, B Y hand                       | 0.1 / 0.3 / 0.5 s
#   pneuma   A ground cast, B air cast                | 0.1 / 0.4 / 0.9 s
#   magnes   A search ring (RB held), B link field at 48 px | 0.1 / 0.3 / 0.6 s (link released at 0.4 s)
extends SceneTree
const TILE := 16
const MODES := {
	"ignis": [0.3, 0.6, 1.0], "grando": [0.7, 1.2, 2.2], "fulgur": [0.12, 0.2, 0.6], "nitesco": [0.4, 1.0, 1.2],
	"lapiste": [0.1, 0.3, 0.5], "pneuma": [0.1, 0.4, 0.9], "magnes": [0.1, 0.3, 0.6],
}
const WALLS := {"nitesco": [[-1, -1], [9, 20]], "ignis": [[-1, -1], [20, 9]], "grando": [[-1, -1], [20, 9]], "fulgur": [[-1, -1], [-1, -1]]}
var mode := "nitesco"
var prefix := "user://shanoa_glyph"
var frames := 0
var t := 0.0
var shot := 0
var times: Array = []
var rooms: Array = []
var objs: Array = []
var released := false
var ctrls: Array = []

## One stage strip. The background / tiles are drawn by a child at an absolute z far behind everything (the glyph layers sit at z -1 .. 50), the caster stand-in by one far in front.
class Room extends Node2D:
	var h: StageHit
	var caster := Vector2.ZERO

	class Layer extends Node2D:
		var room: Node2D
		var front := false
		func _init(r: Node2D, f: bool) -> void:
			room = r
			front = f
			z_as_relative = false
			z_index = 500 if f else -1000
		func _draw() -> void:
			if front:
				var feet: Vector2 = room.caster + Vector2(0, 21.5)
				draw_line(feet + Vector2(-12, 0), feet + Vector2(12, 0), Color.GREEN, 1.0)
				draw_rect(Rect2(room.caster + Vector2(-4, -21.5), Vector2(8, 43)), Color.RED, false, 1.0)
				return
			draw_rect(Rect2(0, 0, 480, 270), Color(0.12, 0.12, 0.18))
			for ty in room.h.h:
				for tx in room.h.w:
					if room.h.type_at(tx, ty) == 3:
						draw_rect(Rect2(tx * TILE, ty * TILE, TILE, TILE), Color(0.35, 0.3, 0.25))

	func _ready() -> void:
		add_child(Layer.new(self, false))
		add_child(Layer.new(self, true))

class Dummy extends Node2D:
	var removed := false
	var hp := 100.0
	var aim := Vector2.ZERO
	func hurt_boxes() -> Array:
		return [Rect2(aim - Vector2(14, 20), Vector2(28, 40))]
	func aim_point() -> Vector2:
		return aim
	func _draw() -> void:
		draw_rect(Rect2(Vector2(-14, -20), Vector2(28, 40)), Color(0.7, 0.2, 0.2, 0.6))

## Magnes stand-in controller: the ring follows the stand-in point, the link reads `mag`.
class FakeCtrl extends ShanoaMagnes:
	var point := Vector2.ZERO
	var state := 1
	func centre() -> Vector2:
		return point
	func ring_state() -> int:
		return state

func _stage(floor_row: int, wall_col: int) -> StageHit:
	var h := StageHit.new()
	h.w = 30; h.h = 17
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[(floor_row * h.w + tx) * 2 + 1] = 3
	if wall_col >= 0:
		for ty in h.h:
			h.data[(ty * h.w + wall_col) * 2 + 1] = 3
	return h

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		prefix = args[0]
	if args.size() > 1:
		mode = args[1]
	times = MODES[mode]
	for row in 2:
		for col in 2:
			var dir := 1 if col == 0 else -1
			var walls: Array = WALLS.get(mode, [[-1, -1], [-1, -1]])
			var wc: int = walls[row][col]
			var h := _stage(15, wc)
			var room := Room.new()
			room.h = h
			room.position = Vector2(col * 480, row * 270)
			var cx := 100.0 if dir > 0 else 380.0
			room.caster = Vector2(cx, 240.0 - 21.5)
			root.add_child(room)
			rooms.append(room)
			_cast(room, h, dir, row, cx)

func _cast(room: Room, h: StageHit, dir: int, row: int, cx: float) -> void:
	var body := room.caster
	match mode:
		"ignis":
			for i in 3:
				var g := ShanoaGlyphShot.new()
				g.setup_glyph(ShanoaGlyphShot.IGNIS, dir, 8.0, body, 3, i, 0)
				g.is_solid = h.point
				room.add_child(g)
		"grando":
			var g := ShanoaGlyphShot.new()
			g.setup_glyph(ShanoaGlyphShot.GRANDO, dir, 8.0, body, 1, 0, 0)
			g.is_solid = h.point
			room.add_child(g)
		"fulgur":
			var g := ShanoaGlyphShot.new()
			g.setup_glyph(ShanoaGlyphShot.FULGUR, dir, 8.0, body, 1, 0, 0)
			g.is_solid = h.point
			var list: Array = []
			if row == 0:
				var e := Dummy.new()
				e.aim = body + Vector2(120.0 * dir, -25.0)
				e.position = e.aim
				room.add_child(e)
				list.append(e)
			g.targets_fn = func() -> Array: return list
			room.add_child(g)
		"nitesco":
			var g := ShanoaGlyphShot.new()
			g.setup_glyph(ShanoaGlyphShot.NITESCO, dir, 8.0, body, 1, 0, 0)
			g.is_solid = h.point
			g.follow = func() -> Vector2: return body
			room.add_child(g)
		"lapiste", "pneuma":
			var s := ShanoaWeaponShot.new()
			var hand := row if mode == "lapiste" else 0
			s.setup_shot(ShanoaWeaponShot.LAPISTE if mode == "lapiste" else ShanoaWeaponShot.PNEUMA, dir, hand, 8.0, body)
			s.is_solid = h.point
			s.follow = func() -> Vector2: return body
			if mode == "pneuma":
				var feet := body + Vector2(0, 21.5)
				if row == 1:
					s.position = body + Vector2(0, -60)   # air cast: the cast point is above the floor
					s.set_feet(feet + Vector2(0, -120))
				else:
					s.set_feet(feet - Vector2(0, 3))   # the feet probe (feet + 3) is inside the floor
			room.add_child(s)
		"magnes":
			var c := FakeCtrl.new()
			c.point = room.position + body   # world coordinates (the ring / link are top-level)
			room.add_child(c)
			ctrls.append(c)
			if row == 0:
				var ring := ShanoaMagnes.MagnesRing.new()
				ring.ctrl = c
				c.add_child(ring)
			else:
				c.mag = room.position + body + Vector2(48.0 * dir, -14.0)
				var link := ShanoaMagnes.MagnesLink.new()
				link.ctrl = c
				c.add_child(link)
				objs.append(link)
				var hookmark := Node2D.new()
				hookmark.position = body + Vector2(48.0 * dir, -14.0)
				room.add_child(hookmark)

func _process(d: float) -> bool:
	frames += 1
	t += d
	if mode == "magnes" and not released and t > 0.4:
		released = true
		for c in ctrls:
			c.state = 2
		for o in objs:
			if is_instance_valid(o):
				o.release()
	if shot < times.size() and t >= times[shot]:
		var out := "%s_%s_%d.png" % [prefix, mode, shot]
		root.get_texture().get_image().save_png(out)
		print("saved ", out, " at t=", snappedf(t, 0.01))
		shot += 1
	return shot >= times.size()
