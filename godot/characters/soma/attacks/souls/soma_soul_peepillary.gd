# Soma's Peepillary soul (DLC local 0x54; SO-B2-36, docs/attacks/soul/peepillary.md): `dllshotSoulFumaKetsugan`. A chain of eye pillars: the first link at the cast point + (20 dir, -48),
# each link p_ketsugan anim 1 ("atack 1") once, flip x when dir <= 0 (the doc: flip 0 when dir > 0, else 2), palette row 1, layer 5 depth 25000; it blinks in for 0.2 s (shown toggles
# every update). The link is the chain's last when its index >= [0, 1, 1, 1, 2, 2, 2, 2, 3][rank] (1 link at level 1, 2 at levels 2..4, 3 at 5..8, 4 at level 9); a link that is not
# the last pushes the next one after 0.2 s at x + 32 dir, **unless** one of its four probes found terrain and the next point lies in another room (room callback `room_of`, the
# room index at a point). State 0: when the part's frame reaches 5 -> anim 3 ("atack 1 end") once, state 1; at its end the puff p_fumacom anim 5 at the link and the link is removed.
# Post-init probes (SO-G11, CONFIRMED): floor (32 dir, 0), ceiling (8 dir, 0), left wall (16 dir, 0), right wall (24 dir, 0). Flags 0x80000082 (row), knock 100, re-hit
# 20 f. Pierces enemies; no tile / guard reaction. Rule 9: BREAKABLE NO (no hurt record).
class_name SomaSoulPeepillary extends SomaDllLife
const FLAGS := 0x80000082
const LAST := [0, 1, 1, 1, 2, 2, 2, 2, 3]
const STEP := 32.0
const PUSH_AFTER := 0.2
const BLINK := 0.2
var index := 0
var on_shot := Callable()
var room_of := Callable()       # (Vector2) -> int: the room index at a point (stage_hit.room_px)
var pushed := false
var is_last := false
var terrain := false
var next_link: SomaSoulPeepillary = null

func _init() -> void:
	box_mode = BoxMode.QUAD   # SO-G5: the DLL calls vt+0x17c once
	sheet = "res://assets/enemies_dlc/03/dll_ketsugan/ketsugan"
	anim = 1
	anim_loop = false
	palette_row = 1
	spawn_offset = Vector2(20, -48)

func _init_soul() -> void:
	flip_x = dir <= 0
	tag(FLAGS, 100.0)
	is_last = index >= int(LAST[clampi(rank, 0, 8)])

func _on_solid() -> void:   # no guard reaction
	pass

func _probes() -> bool:
	return probe_floor(Vector2(32.0 * dir, 0)) or probe_ceil(Vector2(8.0 * dir, 0)) or probe_left(Vector2(16.0 * dir, 0)) or probe_right(Vector2(24.0 * dir, 0))

func _room(p: Vector2) -> int:
	return int(room_of.call(p)) if room_of.is_valid() else 0

func _update(_dt: float) -> void:
	if state == 0 and not pushed and not is_last and t >= PUSH_AFTER:
		pushed = true
		is_last = true
		terrain = _probes()
		var np := position + Vector2(STEP * dir, 0)
		if not (terrain and _room(np) != _room(position)):
			var n := SomaSoulPeepillary.new()
			n.index = index + 1
			n.setup_soul(level, dir, power)
			n.position = np
			n.stage_hit = stage_hit
			n.is_solid = is_solid
			n.targets = targets
			n.room_of = room_of
			n.on_shot = on_shot
			if on_shot.is_valid():
				on_shot.call(n)
			elif get_parent() != null:
				get_parent().add_child(n)
			next_link = n
	if t < BLINK:
		shown = not shown
	else:
		shown = true
	match state:
		0:
			if cur_frame >= 5:
				play(3, false)
				state = 1
		1:
			if anim_ended():
				state = 2
				shown = false
				box_on = false
				var host := get_parent()
				if host != null:
					SomaDllShot.puff(host, position, 5, FUMACOM)
		2:
			remove()
