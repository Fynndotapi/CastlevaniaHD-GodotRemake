# The two bracket nodes of the attack replay (docs/SURVIVAL.md "double-spark fix"). Every recorded attack object (owner side) and every replayed copy runs its physics step at
# `AttackReplay.SCOPE_PRIO`; an opening node just before and a closing node just after raise / lower `AttackFx.muted`, so the effects those objects make in their step are not
# tagged for the VIS stream (each console's own copy of the object makes them). One pair per world.
class_name ReplayScope extends Node
var opens := true

static func ensure(world: Node) -> void:
	if world == null or world.has_meta(AttackReplay.SCOPE):
		return
	world.set_meta(AttackReplay.SCOPE, true)
	for open in [true, false]:
		var n := ReplayScope.new()
		n.opens = open
		n.process_physics_priority = AttackReplay.SCOPE_PRIO - 1 if open else AttackReplay.SCOPE_PRIO + 1
		world.add_child(n)

func _physics_process(_dt: float) -> void:
	AttackFx.mute(1 if opens else -1)
