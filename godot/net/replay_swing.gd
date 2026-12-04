# A weapon swing / weapon-object art replayed on the copy of the attacking player (docs/SURVIVAL.md RP-1): the owner's weapon animation as hit regions and as the drawn weapon sprite
# (the owner's VIS stream no longer draws a recorded swing, AttackReplay.record_swing marks its weapon sprite).
# Record args = [weapon OPD folder, power, flags, re-hit, weapon offset (Vector2), facing, air, crouch, item id, anim name, pivot origin (Vector2 or null), speed, loop]
# (AttackReplay.record_swing / record_art). The boxes are the weapon frame boxes at the copy's position (as CharacterAttack.boxes); the object frees itself when the weapon
# animation is over, or when the owner's console cut the swing (hurt, landing, back-dash, weapon change, a new press: the CUT record, AttackReplay.cut).
class_name ReplaySwing extends Node2D
const SPEED_DT := 60.0
var copy: Player = null
var sf: SpriteFrames = null
var anim: StringName = &""
var facing := 1
var off := Vector2.ZERO
var tick := 0.0
var speed := 1.0
var loop := false
var item_id := 0
var spr: AnimatedSprite2D = null

func setup_swing(p: Player, a: Array) -> void:
	copy = p
	sf = OpdLoader.load_object(String(a[0]), a[10] != null, a[10] if a[10] != null else Vector2.ZERO)
	var names := sf.get_animation_names()
	anim = StringName(a[9]) if sf.has_animation(StringName(a[9])) else (names[0] if not names.is_empty() else &"")
	off = a[4]
	facing = int(a[5])
	item_id = int(a[8])
	speed = float(a[11])
	loop = bool(a[12])
	z_index = DrawOrder.WEAPON
	spr = AnimatedSprite2D.new()
	spr.centered = false
	spr.sprite_frames = sf
	spr.material = OpdLoader.make_material(String(a[0]))
	add_child(spr)
	_show()

func _total() -> float:
	var t := 0.0
	for i in sf.get_frame_count(anim):
		t += sf.get_frame_duration(anim, i)
	return t

func _step() -> int:   # weapon anim step at the current tick, -1 after its last step (CharacterAttack._step)
	if sf == null or anim == &"":
		return -1
	var t := 0.0
	for i in sf.get_frame_count(anim):
		t += sf.get_frame_duration(anim, i)
		if tick < t:
			return i
	return -1

func _show() -> void:
	var st := _step()
	spr.visible = st >= 0
	if st < 0:
		return
	spr.animation = anim
	spr.frame = st
	SpriteFlip.place(spr, sf.get_meta("offsets")[anim][st] + off, facing < 0)

## World hit boxes of the current weapon frame (x mirrored by the facing), as CharacterAttack.boxes().
func boxes() -> Array:
	var out := []
	var st := _step()
	if st < 0 or not is_instance_valid(copy):
		return out
	for b in HitCheck.frame_boxes(sf, anim, st):
		out.append(SpriteFlip.box(b, copy.position, facing < 0, 0.0, off))
	return out

func _physics_process(dt: float) -> void:
	if loop and sf != null and anim != &"" and tick >= _total() and _total() > 0.0:
		tick = fmod(tick, _total())
	if _step() < 0:
		queue_free()
		return
	_show()
	tick += minf(dt, Player.DT_MAX) * SPEED_DT * speed
