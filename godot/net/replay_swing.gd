# The plain sword swing replayed on the copy of the swinging player (docs/SURVIVAL.md RP-1, first build): the owner's weapon animation only as hit regions.
# Record args = [weapon OPD folder, power, flags, re-hit, stance offset y, facing, air, crouch, item id] (AttackReplay.record_swing). The boxes are the weapon frame boxes at the
# copy's position (as CharacterAttack.boxes); the object frees itself when the weapon animation is over. Not drawn (the owner's VIS stream draws the weapon sprite).
# INFERRED: the swing is not cut early when the owner is hurt (the record has no end message), it plays its weapon animation out.
class_name ReplaySwing extends Node2D
var copy: Player = null
var sf: SpriteFrames = null
var anim: StringName = &""
var facing := 1
var dy := 0.0
var tick := 0.0
var item_id := 0

func setup_swing(p: Player, a: Array) -> void:
	copy = p
	sf = OpdLoader.load_object(String(a[0]))
	var names := sf.get_animation_names()
	if not names.is_empty():
		anim = names[0]
	dy = float(a[4])
	facing = int(a[5])
	item_id = int(a[8])

func _step() -> int:   # weapon anim step at the current tick, -1 after its last step (CharacterAttack._step)
	if sf == null or anim == &"":
		return -1
	var t := 0.0
	for i in sf.get_frame_count(anim):
		t += sf.get_frame_duration(anim, i)
		if tick < t:
			return i
	return -1

## World hit boxes of the current weapon frame (x mirrored by the facing), as CharacterAttack.boxes().
func boxes() -> Array:
	var out := []
	var st := _step()
	if st < 0 or not is_instance_valid(copy):
		return out
	for b in HitCheck.frame_boxes(sf, anim, st):
		out.append(SpriteFlip.box(b, copy.position, facing < 0, 0.0, Vector2(0.0, dy)))
	return out

func _physics_process(dt: float) -> void:
	if _step() < 0:
		queue_free()
		return
	tick += minf(dt, Player.DT_MAX) * 60.0
