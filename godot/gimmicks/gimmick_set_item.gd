# setItem (set.dat class; create 0x823a4eb8, vtable 0x821e7428, init 0x823a4f88). docs/STAGES.md "setItem".
# Not a visible object: at init it spawns one persistent item pickup per 12-byte param triple {x, y, packed item}
# via 0x82377e78(x, y, id, flags = 1) and then does nothing (update slot 0x823a5000 only flags it dead).
#   GimmickSetItem.add_to(stage_objects, set_dat_object) -> Array of Pickup
# Gaps: item sprite (icon atlas cells not decoded; placeholder disc), pickup lifetime/blink for normal drops (flag 1 = never expires),
# inventory/collect sound/name popup (item goes to player.inventory when it exists). Co-op (no online slot, checklist run 1): every console keeps its own copy of each
# item and the collect handler 0x82374ed0 applies it to the local player only: online (`StageObjects.net_act` set) only the local player takes it (`Pickup.local_only_of`).
class_name GimmickSetItem extends RefCounted

const BASE := GimmickChest.BASE              # 0x821d4878, id = BASE[packed >> 16] + (packed & 0xffff)
const FLAGS := 1                             # bit 0: no despawn timer (0x82374718 state 4 skips the timer when flags & 1)

# Items to place: [[x, y, item id], ...] from the u32 triples of the params (BE, the json keeps them as ints).
static func entries(params: Array) -> Array:
	var out := []
	for i in params.size() / 3:
		var packed := int(params[i * 3 + 2])
		var cat := (packed >> 16) & 0xffff
		var id: int = BASE[cat] + (packed & 0xffff) if cat < BASE.size() else 0
		out.append([int(params[i * 3]), int(params[i * 3 + 1]), id])   # id 0 is skipped by the original
	return out

# 0x82377e78 placement check (flag 0x10 clear): a point more than 16 px inside solid ground is pushed out
# (floor probe 0x823c2d80 result added to y); when it cannot be pushed out (ceiling probe 0x823c29c8 >= 16) nothing spawns.
# Probe distances are modelled with StageHit.solid. INFERRED.
static func place(hit: StageHit, x: int, y: int) -> int:
	if hit == null:
		return y
	var up := BodyProbe.lift_out(hit.point, Vector2(x, y), 16)
	return y - up if up >= 0 else -1

static func add_to(so: Node, o: Dictionary) -> Array:
	var made := []
	for e in entries(o.params):
		if e[2] == 0:
			continue
		var y := place(so.hit, e[0], e[1])
		if y < 0:
			continue
		var pk := Pickup.new()
		pk.id = e[2]
		pk.persistent = true
		pk.position = Vector2(e[0], y)
		pk.players = so.players
		pk.local_only_of = so
		pk.hit = so.hit
		so.add_child(pk)
		made.append(pk)
	return made
