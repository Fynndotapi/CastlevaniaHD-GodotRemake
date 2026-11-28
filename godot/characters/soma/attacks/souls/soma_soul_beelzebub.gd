# Soma's Beelzebub soul (DLC local 0x3b; SO-B2-11 + the correction SO-B2-11b, docs/attacks/soul/beelzebub.md "CORRECTION"): the player mode of the P_BEL fly (dllshotPsBeelSoul).
# SomaSoulAttack pushes a SPAWNER at the cast point + (15 dir, 0) (no box, nothing drawn); every 0.21 s it makes one fly (child index n + 1, at the spawner + the offset table
# (0, 0), (0, -8), (0, 8), (0, -16), (0, 16)) until it has made COUNTS[level - 1] = 1, 2, 2, 3, 3, 4, 4, 4, 5 flies (the DLL rank byte = level - 1 after the host sync), then frees itself.
# Fly (SomaSoulBeelFly): P_BEL anim 4, palette row 1, layer 5 depth 25000, flip h facing left. 0 .. 0.25 s: k = 4 t, alpha k, scale 1.5 (1 - k) + 0.5 k, offset (1 - k) 48 (cos c dir, sin c)
# with c = index x 2 pi / 5 + pi k + pi / 2; then anim 2, v = (300 dir, 0); at 2 s from its creation or a blocking tile: box off, vx brakes 300 px/s^2 to 0, alpha 1 - 4 t, freed at 0.5 s.
# The fly's box (the P_BEL frame box (12, 13, 40 x 31), pivot (32, 32), while on) hurts ENEMIES with the soul row (flags 0x80000022, soul power, re-hit 12 f, knock 100); it never hurts
# co-op partners (the first reading took the registry values 0x40000042 / 10 / 3 s: superseded by the host sync). Rule 9: BREAKABLE NO (no HP read, no hurt box; flags bit 3 clear).
class_name SomaSoulBeelzebub extends Node2D
const DIR := "res://assets/enemies_dlc/01/dll_psbeel/bel"
const PIVOT := Vector2(32.0, 32.0)
const SPAWN_OFFSET := Vector2(15.0, 0.0)
const DELAY := 0.21
const COUNTS := [1, 2, 2, 3, 3, 4, 4, 4, 5]
const OFFSETS := [Vector2(0, 0), Vector2(0, -8), Vector2(0, 8), Vector2(0, -16), Vector2(0, 16)]
const GROW := 0.25
const SPEED := 300.0
const LIFE := 2.0
const BRAKE := 300.0
const FADE_RATE := 4.0
const FREE_AT := 0.5
const FLAGS := 0x80000022
const KNOCK := 100.0
const BOX := Rect2(12.0, 13.0, 40.0, 31.0)

var dir := 1
var t := 0.0
var made := false
var dead := false
var is_solid := Callable()
var stage_hit: StageHit = null
var on_shot := Callable()    # hands a made fly to the host (tags + rehit)
var flies: Array = []
var power := 0.0
var level := 1
var n_made := 0
var timer := 0.0
var targets := Callable()

static func count_for(lv: int) -> int:
	return COUNTS[clampi(lv - 1, 0, 8)]

func setup_soul(lv: int, p_facing: int, dmg: float) -> void:
	level = lv
	dir = -1 if p_facing < 0 else 1
	power = dmg

func place(cast_point: Vector2) -> void:
	position = cast_point + Vector2(SPAWN_OFFSET.x * dir, SPAWN_OFFSET.y)

func hit_rects() -> Array:   # no box
	return []

func remove() -> void:
	dead = true
	queue_free()

func step(dt: float) -> void:
	if dead:
		return
	t += dt
	timer += dt
	while timer >= DELAY and n_made < count_for(level):
		timer -= DELAY
		var f := SomaSoulBeelFly.new()
		f.dir = dir
		f.index = n_made + 1
		f.power = power
		f.is_solid = is_solid
		f.stage_hit = stage_hit
		f.position = position + OFFSETS[n_made]
		f.set_meta("hit_flags", FLAGS)
		f.set_meta("knock_speed", KNOCK)
		if on_shot.is_valid():
			on_shot.call(f)   # the host adds it to the world
		elif get_parent() != null:
			get_parent().add_child(f)
		flies.append(f)
		n_made += 1
	if n_made >= count_for(level):
		dead = true
		queue_free()

func _physics_process(dt: float) -> void:
	step(minf(dt, Player.DT_MAX))
