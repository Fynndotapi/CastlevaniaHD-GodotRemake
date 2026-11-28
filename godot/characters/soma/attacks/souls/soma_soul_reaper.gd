# Soma's R. Grim Reaper soul (RB toggle, DLC local 0x4e, class 14; SO-B2-31, docs/attacks/soul/r-grim-reaper.md): `dllshotSoulFCdeath`, soul role. An invisible emitter (no part, no
# box): position = Soma's body middle every frame; its clock += dt, past the interval table [4.0, 3.625, 3.25, 2.875, 2.5, 2.125, 1.75, 1.375, 1.0][level - 1] (clock -= interval)
# it pushes one scythe (SomaSoulReaperScythe) at the owner point + (frand(-48, 48), frand(-48, 48)), facing = the owner's facing. RB release / MP out -> the emitter is removed at
# once; the scythes already out live on. Row values: flags 0x80000022, knock 100, re-hit 1 f. Rule 9: BREAKABLE NO (no part, no hurt record).
class_name SomaSoulReaper extends SomaDllShot
const INTERVALS := [4.0, 3.625, 3.25, 2.875, 2.5, 2.125, 1.75, 1.375, 1.0]
var on_shot := Callable()       # (Node2D) -> void: hands a new scythe to the host
var clock := 0.0
var emitted := 0
var released := false
var rng := RandomNumberGenerator.new()
var scythes: Array = []

func _init() -> void:
	self_step = false
	shown = false

func interval() -> float:
	return INTERVALS[clampi(rank, 0, 8)]

func _init_soul() -> void:
	box_on = false
	tag(SomaSoulReaperScythe.FLAGS, 100.0)

func hit_rects() -> Array:
	return []

func release() -> void:
	released = true

func _update(dt: float) -> void:
	if owner_point.is_valid():
		var c = owner_point.call()
		if c != null:
			position = c
	if released:
		remove()
		return
	clock += dt
	if clock > interval():
		clock -= interval()
		var s := SomaSoulReaperScythe.new()
		s.setup_soul(level, owner_facing.call() if owner_facing.is_valid() else dir, power)
		s.position = position + Vector2(rng.randf_range(-48.0, 48.0), rng.randf_range(-48.0, 48.0))
		s.stage_hit = stage_hit
		s.is_solid = is_solid
		s.targets = targets
		s.self_step = false
		s.rng = rng
		s.owner_point = owner_point
		scythes.append(s)
		emitted += 1
		if on_shot.is_valid():
			on_shot.call(s)
		elif get_parent() != null:
			get_parent().add_child(s)
