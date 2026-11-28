# Co-op grave (docs/COOP.md "Grave object", M5/04 CONFIRMED 2026-11-15, roadmap M5/08).
# Exe: spawn 0x823784c8(player id, pointA, pointB), ctor 0x82375510 (vtable 0x821e57e8: +0x10 point copy 0x82375c98, +0x1c update 0x82375cc8,
# +0x24 draw 0x823762c8; no hit / hurt slot = NO collision, INFERRED from the stub slots), files data/gimmick/cemet00/.
# Two parts (one per point, 0x7c B each): each point is settled on the ground (up to 4 steps of 16 px upward while the tiles at x - 24 / x + 24 are
# floor, else scanned down 16 px at a time for a floor; a part without ground is off). The first part with ground is the active one; part B is switched
# off when it lies within 24 px of part A. Update: the active part falls with 500 px/s^2 (at most 14 px per step) until a floor is under x - 24 / x / x + 24
# (landed); a landed part that is lost moves the active part to B, else to none (respawn point = INF, the exe's +0x134 = -1).
# INFERRED: the exe's "floor tile (flag 4, not 8, not 0xc0)" is read as StageHit.solid() here (the hit-map type byte of this port is not the exe's tile
# word); the draw position (feet at the part point), the sprite sets of `look` (cemet00_00..02: which picture is which was not looked at in the exe).
class_name Grave extends Node2D

const HALF := 24            # tile probes at x - 24 / x / x + 24
const STEP_UP := 16
const MAX_UP := 4
const GRAVITY := 500.0      # 0x821cbb08
const MAX_STEP := 14.0      # 0x821da734, px per step
const MERGE := 24.0         # part B off when within this of part A
const LOOK_EVERY := 13      # look 2 when count % 13 == 12
const SPR_DIR := "res://assets/gimmicks/cemet00/cemet00_%02d.png"

var hit: StageHit = null
var player_id := 0          # slot of the dead player
var look := 0               # 0..2 (cemet00 sprite set)
var parts: Array = [{"on": false, "pos": Vector2.ZERO, "landed": false}, {"on": false, "pos": Vector2.ZERO, "landed": false}]
var active := -1            # +0x38: index of the active part, -1 = none
var vy := 0.0
var spr: Sprite2D = null

# Look rule (+0x34): 2 every 13th grave of the list or the character id 0xb; 1 when DLL vt+0x248 (the DLC flag, INFERRED name); else 0.
static func look_for(count_before: int, char_id: int, dlc: bool) -> int:
	if count_before % LOOK_EVERY == LOOK_EVERY - 1 or char_id == 0xb:
		return 2
	return 1 if dlc else 0

func setup(p_hit: StageHit, p_player: int, a: Vector2, b: Vector2, p_look: int) -> void:
	hit = p_hit
	player_id = p_player
	look = p_look
	var pa := settle(a)
	var pb := settle(b)
	parts[0] = {"on": pa != Vector2.INF, "pos": pa, "landed": false}
	parts[1] = {"on": pb != Vector2.INF, "pos": pb, "landed": false}
	if parts[0].on and parts[1].on and parts[0].pos.distance_to(parts[1].pos) < MERGE:
		parts[1].on = false
	active = 0 if parts[0].on else (1 if parts[1].on else -1)
	_sync()

func _floor_at(x: int, y: int) -> bool:
	return hit != null and hit.solid(x, y)

# Ground of a point: up to 4 steps of 16 px upward while the tiles at x +- 24 are floor, then scanned down 16 px at a time for a floor
# (the point itself is kept when it is already above one). INF = no ground.
func settle(p: Vector2) -> Vector2:
	if hit == null:
		return p
	var x := int(p.x)
	var y := int(p.y)
	for _i in MAX_UP:
		if _floor_at(x - HALF, y) or _floor_at(x + HALF, y):
			y -= STEP_UP
		else:
			break
	var bottom := hit.h * StageHit.TILE
	while y < bottom:
		if _floor_at(x - HALF, y + 1) or _floor_at(x, y + 1) or _floor_at(x + HALF, y + 1):
			return Vector2(x, y)
		y += 16
	return Vector2.INF

# Respawn point (+0x138 / +0x13c copied from the active part, vt+0x10); INF when none (the exe's +0x134 == -1, 0x82378650 skips it).
func respawn_point() -> Vector2:
	return parts[active].pos if active >= 0 else Vector2.INF

func is_valid() -> bool:
	return active >= 0

func _physics_process(dt: float) -> void:
	step(minf(dt, Player.DT_MAX))

func step(dt: float) -> void:
	if active < 0:
		return
	var part: Dictionary = parts[active]
	if part.landed:
		return
	vy += GRAVITY * dt
	var dy := minf(vy * dt, MAX_STEP)
	var x := int(part.pos.x)
	var y: float = part.pos.y
	var target := y + dy
	while int(y) < int(target):   # one pixel at a time so a thin floor is not skipped
		y += 1.0
		if _floor_at(x - HALF, int(y) + 1) or _floor_at(x, int(y) + 1) or _floor_at(x + HALF, int(y) + 1):
			part.landed = true
			vy = 0.0
			break
	part.pos = Vector2(x, y if part.landed else target)
	_sync()

# A landed part that is lost (0x82379c78(.., 4, 6, 2), meaning unread) passes the grave to part B, else to none.
func lose_active() -> void:
	if active == 0 and parts[1].on:
		active = 1
	else:
		active = -1
	vy = 0.0
	_sync()

func _sync() -> void:
	if spr == null:
		spr = Sprite2D.new()
		var path := SPR_DIR % clampi(look, 0, 2)
		if ResourceLoader.exists(path):
			spr.texture = load(path)
		spr.centered = false
		add_child(spr)
		z_index = 3
	spr.visible = active >= 0
	if active >= 0:
		position = parts[active].pos
		if spr.texture != null:
			spr.position = Vector2(-spr.texture.get_width() * 0.5, -spr.texture.get_height())   # feet at the point (INFERRED)
