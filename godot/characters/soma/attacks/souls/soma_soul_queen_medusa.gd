# Soma's R. Queen Medusa soul (DLC local 0x4b; SO-B2-29, docs/attacks/soul/r-queen-medusa.md): `dllshotSoulFCmedusa`, soul role. The cast object is a SUMMONER with no box: p_FCmedusa
# anim 1 looped, art faces right (x mirror when dir <= 0), palette row 1, layer 5, at the cast point + (30 dir, -10), flickering (the shown byte toggles every update). On its first
# update it pushes count snake PAIRS (1 for levels 1..4, 2 for 5..8, 3 for 9; (vx, vy) table (60, 0), (120, -100), (60, -250): the first of a pair goes left (-vx, vy), the second
# right (+vx, vy), whatever Soma's facing) at its own point, then lives 1.0 s and is removed. Snakes: SomaSoulMedusaSnake. Row values: flags 0x80008042, knock 100, re-hit 1 f.
# Rule 9: BREAKABLE NO (the player snakes' flags have no hurt bit 8; no hurt record).
class_name SomaSoulQueenMedusa extends SomaDllShot
const COUNTS := [1, 1, 1, 1, 2, 2, 2, 2, 3]
const TABLE := [Vector2(60, 0), Vector2(120, -100), Vector2(60, -250)]
const LIFE := 1.0
var on_shot := Callable()       # (Node2D) -> void: hands a new snake to the host
var snakes: Array = []
var pushed := false
var clock := 0.0

func _init() -> void:
	sheet = "res://assets/enemies_dlc/02/dll_fcmedusa/fcmedusa"
	anim = 1
	palette_row = 1
	spawn_offset = Vector2(30, -10)

func _init_soul() -> void:
	flip_x = dir <= 0
	box_on = false
	tag(SomaSoulMedusaSnake.FLAGS, 100.0)

func pairs() -> int:
	return COUNTS[clampi(rank, 0, 8)]

func hit_rects() -> Array:   # the summoner never hits
	return []

func _update(dt: float) -> void:
	shown = not shown   # flickers every update
	if not pushed:
		pushed = true
		for k in pairs():
			for side in [-1, 1]:   # facing word 1 first (-vx), then 0 (+vx)
				var s := SomaSoulMedusaSnake.new()
				s.setup_soul(level, side, power)
				s.vel = Vector2(float(side) * TABLE[k].x, TABLE[k].y)
				s.position = position
				s.stage_hit = stage_hit
				s.is_solid = is_solid
				s.targets = targets
				if on_shot.is_valid():
					on_shot.call(s)
				elif get_parent() != null:
					get_parent().add_child(s)
				snakes.append(s)
		return
	clock += dt
	if clock >= LIFE:
		shown = false
		remove()
