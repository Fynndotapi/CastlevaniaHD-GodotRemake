# Soma's Ryukotsuki soul (DLC local 0x57; SO-B2-41, docs/attacks/soul/ryukotsuki.md): `dllshotFumaRyukotsusoul`. The cast object sits on Soma: position = his body middle + (5 dir,
# -15) every frame; its arm parts play p_ryukotsu anim 0xb ("ryukotuki atack (soul)") once (layer 5, flip x when dir > 0, scale 1.0): 1 arm at levels 1..4, 2 arms at 5..8 (offsets
# (0, -10), (0, +10)), 3 at level 9 (+ a third at (-10 dir, 0)). The frame boxes of every arm hurt while the anim plays (box = the part offset + the frame box). It ignores walls and
# guard regions and pierces enemies. State 0: life += dt; past 5 s -> box off, state 1; part 0's anim ended -> state 1 -> removed. SE 0x12d at the cast. Flags 0x80021042
# (row), knock 400, re-hit 30 f. Rule 9: BREAKABLE NO (no hurt record).
class_name SomaSoulRyukotsuki extends SomaDllShot
const FLAGS := 0x80021042
const SE_ARM := 0x12d
const LIFE := 5.0
var parts: Array = []            # offsets (x already times dir)
var extra: Array = []            # Sprite2D of arms 1..n
var hit_count := 0

func _init() -> void:
	box_mode = BoxMode.SCALED   # SO-G5: the DLL calls vt+0x178 once
	sheet = "res://assets/enemies_dlc/03/dll_ryukotsu/ryukotsu"
	anim = 11
	anim_loop = false
	spawn_offset = Vector2(5, -15)

static func arms_for(rank_v: int) -> int:
	return 1 if rank_v < 4 else (2 if rank_v < 8 else 3)

func _init_soul() -> void:
	flip_x = dir > 0
	tag(FLAGS, 400.0)
	var n := arms_for(rank)
	parts = [Vector2(0, 0) if n == 1 else Vector2(0, -10)]
	if n >= 2:
		parts.append(Vector2(0, 10))
	if n >= 3:
		parts.append(Vector2(-10.0 * dir, 0))

func _placed() -> void:
	Player.attack_se(self, SE_ARM, position)

func _ready() -> void:
	super._ready()
	for i in range(1, parts.size()):
		var s := Sprite2D.new()
		s.centered = false
		s.material = spr.material if spr != null else null
		add_child(s)
		extra.append(s)
	_redraw()

func _redraw() -> void:
	super._redraw()
	if spr != null and not parts.is_empty():
		spr.position = parts[0]
	for i in extra.size():
		var s: Sprite2D = extra[i]
		_set_frame(s, sheet, cur_frame, flip_x, flip_y)
		s.position = parts[i + 1]
		s.visible = shown and not dead
		s.modulate.a = clampf(alpha, 0.0, 1.0)

func box_shapes() -> Array:
	var out: Array = []
	var d := SomaSoulFx.data(sheet)
	if d.is_empty() or cur_frame < 0 or cur_frame >= d.frames.size():
		return [Rect2(position - Vector2(4, 4), Vector2(8, 8))]
	var fr: Dictionary = d.frames[cur_frame]
	for o in parts:
		for b in fr.get("boxes", []):
			var x := float(b.x) - float(fr.get("px", 0))
			var y := float(b.y) - float(fr.get("py", 0))
			var w := float(b.w)
			var h := float(b.h)
			if flip_x:
				x = -(x + w)
			out.append(Rect2(position + o + Vector2(x, y), Vector2(w, h)))
	return out

func _update(_dt: float) -> void:
	if owner_point.is_valid():
		var c = owner_point.call()
		if c != null:
			position = (c as Vector2) + Vector2(5.0 * dir, -15.0)
	if state == 0:
		if t > LIFE:
			box_on = false
			state = 1
		elif anim_ended():
			state = 1
	if state == 1:
		remove()
