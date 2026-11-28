# Soma's R. Fish Man soul (DLC local 0x41; SO-B2-20, docs/attacks/soul/r-fish-man.md): `dllshotSoulFCfishman`. The cast object is a SUMMONER with no box (hit off): p_FCfishman anim 2
# looped, x mirror when dir > 0, palette row 1, at the cast point + (25 dir, 20), flickering (the shown byte toggles every update). On its first update it pushes count fireballs
# (1 for levels 1..4, 2 for 5..8, 3 for 9; directions (1, 0), (1, -0.3), (1, 0.3)) at its point - (0, 24), then lives 1.0 s and is removed.
# Fireball (SomaSoulFishManBall): p_FCfishman anim 3, v = normalize(direction with x times dir) x 150, 3 s life; pops (FCcommon anim 2) on a tile, a guard region or its first body
# contact. Row values: flags 0x80000102, knock 100, power by level, re-hit 1 f. Rule 9: BREAKABLE NO (flags have no bit 8; no hurt record).
class_name SomaSoulFishMan extends SomaDllShot
const COUNTS := [1, 1, 1, 1, 2, 2, 2, 2, 3]
const DIRS := [Vector2(1, 0), Vector2(1, -0.3), Vector2(1, 0.3)]
const LIFE := 1.0
var on_shot := Callable()       # (Node2D) -> void: hands a new fireball to the host (tagged here)
var balls: Array = []
var pushed := false
var rehit_time := 0.0

func _init() -> void:
	sheet = "res://assets/enemies_dlc/02/dll_fcfishman/fcfishman"
	anim = 2
	palette_row = 1
	spawn_offset = Vector2(25, 20)

func _init_soul() -> void:
	flip_x = dir > 0
	box_on = false
	tag(0x80000102, 100.0)

func count() -> int:
	return COUNTS[clampi(rank, 0, 8)]

func hit_rects() -> Array:   # the summoner never hits
	return []

func _update(_dt: float) -> void:
	shown = not shown   # flickers every update
	if not pushed:
		pushed = true
		for i in count():
			var b := SomaSoulFishManBall.new()
			b.setup_soul(level, dir, power)
			b.set_dir(DIRS[i])
			b.position = position - Vector2(0, 24)
			b.stage_hit = stage_hit
			b.is_solid = is_solid
			b.targets = targets
			b.set_meta("rehit_time", get_meta("rehit_time", 0.0))
			if on_shot.is_valid():
				on_shot.call(b)   # the host adds it to the world
			elif get_parent() != null:
				get_parent().add_child(b)
			balls.append(b)
	if t >= LIFE:
		shown = false
		remove()
