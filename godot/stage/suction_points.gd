# Suction points per frame (docs/enemies/pros.md "Suction"). Stage lists of the exe (0x8291d918): 0x823c5680 adds {owner, x, y, 16}
# to list +0x1c (enemy owners) or +0x2c (player owners: owner flags bit 1 / 3); 0x823c5780(p, mask) tests a point against list
# +0x1c (mask 0x40000000) / +0x2c (mask 0x80000000). Registrations live for the frame they were made in (and the next, since the
# order of the per-frame updates is not modelled). Radius 16 = record +0xc (0x821bdd38); the circle shape of 0x823c5920 is INFERRED.
class_name SuctionPoints
const RADIUS := 16.0

static var _lists := {true: [], false: []}   # player_owned -> [[pos, physics frame], ...]

static func add(player_owned: bool, p: Vector2) -> void:
	var f := Engine.get_physics_frames()
	var l: Array = _lists[player_owned]
	l.assign(l.filter(func(e): return f - int(e[1]) <= 1))
	l.append([p, f])

static func hit(player_owned: bool, p: Vector2) -> bool:
	var f := Engine.get_physics_frames()
	for e in _lists[player_owned]:
		if f - int(e[1]) <= 1 and (e[0] as Vector2).distance_to(p) <= RADIUS:
			return true
	return false

static func clear() -> void:
	_lists = {true: [], false: []}
