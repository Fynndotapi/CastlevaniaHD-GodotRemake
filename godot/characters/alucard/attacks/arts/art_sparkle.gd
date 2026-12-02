## A small effect object of the weapon arts (docs/attacks/art/weapon-art-alucard.md): a p_com00 static frame (Moon Rod sparkles) or anim (charge sparks), optional additive blend and palette
## row, own velocity braked by a factor (vel = v0 x max(0, 1 - brake x age)), optional spin and an optional square hit box (the Agni charge sparks carry the art power). Frees itself
## at the end of its life (or of its anim when life is 0) and with its owner when it has one.
class_name ArtSparkle extends AlucardCastObject

var part := WeaponArtPart.new()
var vel0 := Vector2.ZERO
var brake := 0.0
var spin := 0.0
var half := 0.0            # box half size, 0 = no box
var frame := -1            # static frame of com00, or
var anim := -1             # anim of com00
var additive := false
var row := 0
var se := -1
## OPD source (default p_com00); Daybreak uses P_ARSW08 frame 102 sparkles and p_x1dr00 anim 10 puffs.
var src_base := WeaponArtPart.COM
var src_part := "com00"
var pivoted := false   # draw with the frame's OPD pivot (p_x1dr00)
var start_rot := 0.0
## Alpha 1 -> 0 linear over `life` (0x822338e0(life, 1): mode 1 = alpha fade; Moon Rod sparkles, pass 3).
var fade := false

func _ready() -> void:
	if se >= 0:
		Player.attack_se(self, se, position)
	if additive:
		part.blend = OpdLoader.BLEND_ADD
	part.use_pivot = pivoted
	var ok := false
	if frame >= 0:
		ok = part.play_frame(self, src_base, src_part, frame, dir)
	elif anim >= 0:
		ok = part.play(self, src_base, src_part, anim, dir)
	if ok and row != 0:
		part.set_row(row)
	if part.pivot != null:
		part.pivot.rotation = start_rot

func _update(dt: float) -> void:
	position += vel0 * maxf(0.0, 1.0 - brake * age) * dt
	if part.pivot != null:
		part.pivot.rotation += spin * dt
		if fade and life > 0.0:
			part.pivot.modulate.a = clampf(1.0 - age / life, 0.0, 1.0)
	if anim >= 0 and part.advance(dt) and life <= 0.0:
		finish()

func hit_rects() -> Array:
	if dead or half <= 0.0:
		return []
	return [Rect2(position - Vector2(half, half), Vector2(half, half) * 2.0)]

func finish() -> void:
	part.free_part()
	super.finish()
