# An attack whose hit region is the owner's BODY animation box (OPD box 1 of the body frame: the dive kick, Fuma's double-jump spin, Richter's martial arts, Yoko's swing; docs/SURVIVAL.md RP-1)
# replayed on the copy of the attacking player. The copy's sprite is driven by the PLAYER packet (same animation and frame as the owner), so `Player.attack_rect()` of the copy is the region the
# owner's console tested. Record args = [power, flags, re-hit, body anim name]. The object waits for the copy to show that animation (the packet may lag a tick), tests while it does and frees
# itself when the animation changes (or the CUT record arrives, or the copy never shows it within WAIT seconds).
class_name ReplayBody extends Node2D   # a child of the copy: its position is the copy's (the victim walk's knock source)
const WAIT := 0.5
var copy: Player = null
var anim: StringName = &""
var swing := false   # a swing's region (Yoko): a CUT of the swing ends it too
var whole_body := false   # the region is the copy's body rect (Sonic Strike's second box), not the animation box
var life := 0.0      # > 0: also ends after this many seconds
var _seen := false
var _age := 0.0

func rects() -> Array:   # the hit regions of this frame (the Callable of the victim walk)
	if not is_instance_valid(copy) or not _seen:
		return []
	if whole_body:
		return [copy.body_rect()]
	var r: Variant = copy.attack_rect()
	return [] if r == null else [r]

func _init() -> void:
	process_physics_priority = -2   # before the victim walk reads the regions

func _physics_process(dt: float) -> void:
	_age += minf(dt, Player.DT_MAX)
	if not is_instance_valid(copy) or copy.spr == null:
		queue_free()
		return
	if life > 0.0 and _age > life:
		queue_free()
		return
	var shown := copy.spr.animation == anim
	if shown:
		_seen = true
	elif _seen or _age > WAIT:
		queue_free()
