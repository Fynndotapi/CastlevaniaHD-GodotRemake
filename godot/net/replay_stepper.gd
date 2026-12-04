# Steps a replayed object its owner's driver steps (the Soma guardian's familiars, bats, Persephone vacuum, dragons: SomaGuardian._step_bats calls `step(dt)` on them) on the
# console that only holds a copy. A child of the replayed object (replay_shots.gd); it goes with it.
# Not a class_name script: replay_shots.gd preloads it.
extends Node

func _physics_process(dt: float) -> void:
	var o := get_parent()
	if o == null or ("dead" in o and o.dead):
		return
	o.step(minf(dt, Player.DT_MAX))
