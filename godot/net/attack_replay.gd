# Online attack replay, Survival (docs/SURVIVAL.md "Sonnet fix list: replication" RP-1..6, "RP build notes"). The exe replays every player's attack records on every console
# (real objects owned by the copy, 0x8244ca98 / 0x824626f0) and judges the damage on the VICTIM's console. Here:
# - the owner's attack code calls `record_*` / `record` (a recorded class sets REPLAYED on its own object: the attacker-side PvpTarget path is off for it);
# - NetSession sends up to MAX_PER_TICK records per PLAYER tick in the reliable ordered ATK message [ATK, slot, [record, ...]], the host relays it when the roster is above 2;
# - the receiver calls `apply`: the registry `type -> Callable(copy, record)` spawns the same class on the copy. The object is hidden (the owner's VIS stream still draws it), listed in
#   `stage.bones` (local attacks break it, RP-3, sending nothing) and carries a ReplayVictim: it tests only the LOCAL player, calls Pvp.victim_hit and sends PVP_REPORT (RP-2).
# Unregistered classes keep the VIS visual and the attacker-side PvpTarget path. Record = [id, type, kind, slot, args].
class_name AttackReplay extends RefCounted
enum { SWING = 1, BONE, SCYTHE }          # record types
const MAX_PER_TICK := 32
const OWNED := "replayed"                 # meta on the owner's own object: this attack was recorded (its attacker-side PvpTarget hits are off)
const COPY := "replay_copy"               # meta on a replayed object on the receiving console: PlayerDamage skips it (ReplayVictim judges it through Pvp.victim_hit)
const BONE_FLAGS := 0x80000009            # INFERRED: a player-owned bone = the enemy bone's 0x40000009 with owner bit 0x80000000 (struck() bursts it in Survival only)

var net: NetSession = null
var queue: Array = []                     # records not sent yet
var registry := {}                        # type -> Callable(copy: Player, rec: Array) -> void
var received := 0                         # records applied here (tests)
var max_batch := 0                        # the largest ATK batch received (tests)
var _next_id := 0

func _init() -> void:
	registry[SWING] = _spawn_swing
	registry[BONE] = _spawn_bone
	registry[SCYTHE] = _spawn_scythe

func setup(p_net: NetSession) -> void:
	net = p_net
	queue.clear()

# ---- owner side
## Queues one record of `player`'s attack. false = nothing recorded (offline, not Survival, a copy): the caller keeps its attacker-side path.
static func record(player: Player, type: int, kind: int, args: Array) -> bool:
	var r: AttackReplay = player.replay if player != null else null
	if r == null or r.net == null or player.use_script:
		return false
	r.queue.append([r._next_id, type, kind, r.net.local_slot, args])
	r._next_id += 1
	return true

## The plain sword swing (item type SWORD): weapon folder, power, flags, re-hit, stance offset, facing, air / crouch.
static func record_swing(a: CharacterAttack) -> bool:
	if not a.attacking or a.sf == null or a.weapon_dir == "" or a.art_mode != 0 or a.item_type != WeaponTypes.SWORD or not a.replayable():
		return false
	return record(a.player as Player, SWING, a.kind, [a.weapon_dir, a.power(), a.flags, a.rehit_time, a.weapon_offset_y(), a._facing(), a.air, a.crouch, a.weapon_id])

## A bone (the Skeleton soul's, also the skeleton form's): tier, facing, power, re-hit, spin, launch point. Marks the owner's bone.
static func record_bone(player: Node, b: SomaSoulShot, rehit: float, key: int) -> void:
	if record(player as Player, BONE, key, [b.position, b.facing, b.type, b.power, rehit, absf(b.spin)]):
		b.set_meta(OWNED, true)

## A Death soul scythe (variant 1): start point, heading, spin side, power, direction, re-hit. Marks the owner's scythe.
static func record_scythe(player: Node, s: CharlotteDeathscythe, rehit: float) -> void:
	if record(player as Player, SCYTHE, 1, [s.position, s.heading, s.flipped, s.power, s.dir, rehit]):
		s.set_meta(OWNED, true)

## Up to MAX_PER_TICK queued records (the rest wait for the next PLAYER tick).
func take() -> Array:
	var n := mini(queue.size(), MAX_PER_TICK)
	var out := queue.slice(0, n)
	queue = queue.slice(n)
	return out

# ---- receiver side
func apply(slot: int, recs: Array) -> void:
	if net == null or net.objs == null or slot == net.local_slot or slot < 0 or slot >= net.players.size():
		return
	var copy: Player = net.players[slot]
	max_batch = maxi(max_batch, recs.size())
	for rec in recs:
		var f: Callable = registry.get(int(rec[1]), Callable())
		if f.is_valid():
			f.call(copy, rec)
			received += 1

func local_player() -> Player:
	if net == null or net.local_slot < 0 or net.local_slot >= net.players.size():
		return null
	return net.players[net.local_slot]

func _world() -> Node2D:
	return net.objs.get_parent() as Node2D

## Marks a replayed object (never re-collected by this console's VIS stream, skipped by PlayerDamage), adds it to the world, lists it in `stage.bones` and gives it its victim walk.
func _adopt(o: Node2D, rec: Array, regions: Callable, power: float, flags: int, rehit: float) -> void:
	o.set_meta(NetVisuals.REPLICA, true)
	o.set_meta(COPY, true)
	o.visible = false
	_victim(o, rec, regions, power, flags, rehit)
	net.objs.bones = net.objs.bones.filter(func(b): return is_instance_valid(b))
	net.objs.bones.append(o)
	o.tree_exiting.connect(_forget.bind(o))

## The victim walk of a replayed object: a child that tests `regions` against the local player only (RP-2).
func _victim(o: Node, rec: Array, regions: Callable, power: float, flags: int, rehit: float) -> void:
	var v := ReplayVictim.new()
	v.replay = self
	v.attacker = int(rec[3])
	v.regions = regions
	v.power = power
	v.flags = flags
	v.rehit = TargetRehit.clamp_time(rehit)
	o.add_child(v)

func _forget(o: Node) -> void:
	net.objs.bones.erase(o)

func _spawn_swing(copy: Player, rec: Array) -> void:
	var a: Array = rec[4]
	var s := ReplaySwing.new()
	s.setup_swing(copy, a)
	s.set_meta(NetVisuals.REPLICA, true)
	_victim(s, rec, Callable(s, "boxes"), float(a[1]), int(a[2]), float(a[3]))
	copy.add_child(s)

func _spawn_bone(_copy: Player, rec: Array) -> void:
	var a: Array = rec[4]
	var b := SomaSoulShot.new()
	b.type = int(a[2])
	b.facing = int(a[1])
	b.vel = SomaSoulShot.launch_vel(b.facing, b.type)
	b.power = float(a[3])
	b.atk = b.power
	b.spin = float(a[5])
	b.flags = BONE_FLAGS
	b.position = a[0]
	var h := net.objs.hit
	if h != null:
		b.is_solid = h.point
		b.room_of = h.room_px
		b.overlay_at = h.overlay_point
		b.pre_hit = h
	_adopt(b, rec, Callable(b, "hit_rects"), b.power, 0, float(a[4]))
	_world().add_child(b)

func _spawn_scythe(copy: Player, rec: Array) -> void:
	var a: Array = rec[4]
	var s := ReplayScythe.new()
	s.variant = 1
	s.dir = int(a[4])
	s.power = float(a[3])
	s.owner_node = copy
	s.heading = a[1]
	s.flipped = bool(a[2])
	s.position = a[0]
	s.set_meta("hit_flags", SomaSoulDeath.FLAGS)
	s.set_meta("knock_speed", SomaSoulDeath.KNOCK)
	var tgt := _nearest_other(copy, s.position)
	if tgt != null:
		s.target_pt = _target_point.bind(tgt)
	_adopt(s, rec, Callable(s, "hit_rects"), s.power, SomaSoulDeath.FLAGS, float(a[5]))
	_world().add_child(s)

## Survival target of a replayed scythe: the nearest player other than its owner (from the throw point, as the owner's does).
func _nearest_other(copy: Player, from: Vector2) -> Player:
	var best: Player = null
	var bd := 100000.0   # 0x824f19d0 start distance (SomaSoulDeath._nearest)
	for p in net.players:
		if p == copy or not is_instance_valid(p):
			continue
		var d := from.distance_to(p.target_point())
		if d < bd:
			bd = d
			best = p
	return best

func _target_point(p: Player) -> Variant:
	if not is_instance_valid(p) or p.dead:
		return null
	return p.target_point()
