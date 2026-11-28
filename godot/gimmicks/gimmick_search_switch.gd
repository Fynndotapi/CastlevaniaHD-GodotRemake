# searchSwitch (set.dat class 37, create 0x823a48e8, vtable 0x821e73a8, init 0x823a4a08, update 0x823a4d58, sensor 0x823a4bd8), docs/gimmicks/searchSwitch.md.
# Invisible sensor, no sprite, no sound: the hidden item spots of chapter 1. Rect centred on (x, y), p0 x p1 (defaults 16 x 16).
# A player inside it whose action state matches the mode p2 (0 = any) fires it once: item p4 (packed, same as setItem) appears at (p5, p6)
# as a persistent pickup (spawn flags 0x11: no ground placement, no despawn), then the object is spent (stays in the movers list, inert). A child list gets 0x209 at the
# trigger (stage00_08 #30 -> lightningWeather). Online with p3 != 0 (+0xfc) the trigger is relayed to the other consoles (0x82377978(.., 1), NOT to the parent;
# receive slot vt+0x74 0x823a4e80: kind 1 while untriggered -> +0xfe = 1 (no re-relay), +0xfd = 1): here a world event "trigger" ordered by the host, so every console's
# copy fires (its children and its own item pickup); p3 = 0 stays local (each console reacts to the players it sees).
# Mode -> player state ids (vt+0x3c0, 0x823a4bd8): 1 = 7..10 or 0x18, 2 = 0xa slide, 3 = 0x21, 4 = 0xc double jump, 5 = 0x16 dive kick,
# 6 = 0x16..0x19 or 0xa. State 0x21 = "input bit 2 held" from idle (docs/CHARACTER_PHYSICS.md): bit 0x4 is Up (INFERRED), so mode 3 = hold Up.
class_name GimmickSearchSwitch extends Node2D
signal triggered
var size := Vector2(16, 16)
var mode := 0
var coop_msg := false
var item := 0
var item_pos := Vector2.ZERO
var players: Array = []
var done := false
var local_only := true       # needs an action state only the local player has (online: StageObjects.localize_gimmicks)
var up_held: Callable = Callable()   # test hook: (player) -> bool; default = Input "up"
var _so: Node = null
var relayed := false         # +0xfe: the trigger was sent / received, no re-relay (0x823a4e80)

static func add_to(so: Node, o: Dictionary) -> GimmickSearchSwitch:
	var s := GimmickSearchSwitch.new()
	var p: Array = o.params
	if p.size() > 0 and int(p[0]) != 0:
		s.size.x = int(p[0])
	if p.size() > 1 and int(p[1]) != 0:
		s.size.y = int(p[1])
	if p.size() > 2 and int(p[2]) >= 0 and int(p[2]) < 7:
		s.mode = int(p[2])
	s.coop_msg = p.size() > 3 and int(p[3]) != 0
	if p.size() >= 7:   # item part only when the params hold 0x1c bytes
		var packed := int(p[4])
		var cat := (packed >> 16) & 0xffff
		s.item = GimmickChest.BASE[cat] + (packed & 0xffff) if cat < GimmickChest.BASE.size() else 0
		s.item_pos = Vector2(int(p[5]), int(p[6]))
	s.position = Vector2(int(o.x), int(o.y))
	s.players = so.players
	s._so = so
	so.add_child(s)
	so.movers.append(s)
	return s

func rect() -> Rect2:
	return Rect2(position - size * 0.5, size)

# Player action state id, derived from the Godot player (INFERRED mapping of the DLL states to the rebuilt movement).
func state_id(p: Node2D) -> int:
	var s = p.get("search_state")   # test stubs
	if s != null:
		return int(s)
	if float(p.get("slide_t") if p.get("slide_t") != null else -1.0) >= 0.0:
		return 0xa
	var air = p.get("air")
	var on_ground: bool = bool(p.get("on_ground"))
	if p.has_method("_swinging") and p._swinging():
		return 0x18 if bool(p.get("crouching")) else (0x17 if on_ground else 0x19)
	if not on_ground:
		if air != null and int(air) == 5:
			return 0x16
		if air != null and int(air) == 3:
			return 0xc
		return 0xb
	if bool(p.get("crouching")):
		return 7
	var up: bool = up_held.call(p) if up_held.is_valid() else (InputMap.has_action("up") and GameInput.held("up"))
	return 0x21 if up else 1

static func mode_matches(m: int, st: int) -> bool:
	match m:
		0: return true
		1: return (st >= 7 and st <= 10) or st == 0x18
		2: return st == 10
		3: return st == 0x21
		4: return st == 0xc
		5: return st == 0x16
		6: return (st >= 0x16 and st <= 0x19) or st == 10
	return false

func _inside(p: Node2D) -> bool:
	var r := rect()
	if p.has_method("body_rect"):
		return r.intersects(p.body_rect())
	return r.has_point(p.position + Vector2(0, -1))

func update(_dt: float, _players: Array) -> void:   # called by StageObjects.movers
	if done:
		return
	for p in players:
		if not is_instance_valid(p) or p.get("dead") == true:
			continue
		if _inside(p) and mode_matches(mode, state_id(p)):
			_fire()
			return

func _fire() -> void:
	if coop_msg and _so != null and "net_act" in _so and _so.net_act.is_valid():
		if not relayed:   # +0xfe: one relay; the host orders it and every console (this one too) fires from the broadcast
			relayed = true
			_so.act(self, "trigger")
		return
	net_trigger()

# 0x823a4e80 (kind 1) and the local sensor: fire once.
func net_trigger() -> void:
	if done:
		return
	relayed = true
	done = true
	triggered.emit()
	if item != 0:
		var pk := Pickup.new()
		pk.id = item
		pk.persistent = true
		pk.flags = 0x11
		pk.position = item_pos
		pk.players = players
		pk.hit = _so.hit if _so != null else null
		_so.add_child(pk)
		_so.pickups.append(pk)
