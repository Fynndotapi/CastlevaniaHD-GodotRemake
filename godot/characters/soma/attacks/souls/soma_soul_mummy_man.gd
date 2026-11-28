# Soma's R. Mummy Man soul (DLC local 0x4c; SO-B2-30, docs/attacks/soul/r-mummy-man.md): `dllshotSoulFCmummy`, soul role. The cast object is a SUMMONER with no box: p_FCmummy anim 0
# looped, art faces left (x mirror when dir > 0), **palette row 2**, layer 5, at the cast point + (25 dir, 20), flickering. On its first update it pushes count bandage orbs (1 for
# levels 1..4, 2 for 5..8, 3 for 9; directions (1, 0), (1, -0.3), (1, -0.6), x times dir) at its point - (0, 24), then lives 1.0 s and is removed. Orbs: SomaSoulMummyOrb.
# Row values: flags 0x80002082, knock 100, re-hit 1 f. Rule 9: BREAKABLE NO (the player orbs' flags have no hurt bit 8).
class_name SomaSoulMummyMan extends SomaDllShot
const COUNTS := [1, 1, 1, 1, 2, 2, 2, 2, 3]
const DIRS := [Vector2(1, 0), Vector2(1, -0.3), Vector2(1, -0.6)]
const LIFE := 1.0
var on_shot := Callable()       # (Node2D) -> void: hands a new orb to the host
var orbs: Array = []
var pushed := false
var clock := 0.0

func _init() -> void:
	sheet = "res://assets/enemies_dlc/02/dll_fcmummy/fcmummy"
	anim = 0
	palette_row = 2
	spawn_offset = Vector2(25, 20)

func _init_soul() -> void:
	flip_x = dir > 0
	box_on = false
	tag(SomaSoulMummyOrb.FLAGS, 100.0)

func count() -> int:
	return COUNTS[clampi(rank, 0, 8)]

func hit_rects() -> Array:
	return []

func _update(dt: float) -> void:
	shown = not shown
	if not pushed:
		pushed = true
		for i in count():
			var b := SomaSoulMummyOrb.new()
			b.setup_soul(level, dir, power)
			b.set_dir(DIRS[i])
			b.position = position - Vector2(0, 24)
			b.begin()
			b.stage_hit = stage_hit
			b.is_solid = is_solid
			b.targets = targets
			if on_shot.is_valid():
				on_shot.call(b)
			elif get_parent() != null:
				get_parent().add_child(b)
			orbs.append(b)
		return
	clock += dt
	if clock >= LIFE:
		shown = false
		remove()
