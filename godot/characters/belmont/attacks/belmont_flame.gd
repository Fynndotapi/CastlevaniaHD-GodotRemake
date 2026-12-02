## One Holy Water flame (ctor 0x8252a900, vtable 0x821ef220): its own shot (category 1, row 2 = the Holy Water damage and re-hit), part
## uy01 anim 0 (12 frames x 3 ticks), hurts with each frame's box and is gone when the anim ends (5 s cap); sound 0xab when it starts.
## Flames pierce; the target re-hit list (key = slot) is shared by all flames of the throw. JONATHAN.md 4.
class_name BelmontFlame extends BelmontShot

const LIFE := 5.0

func _start() -> void:
	set_anim("uy01", 0)
	Player.attack_se(self, 0xab, position)   # SE_EN_FIRE_OUT

func _update(dt: float) -> void:
	_anim_step(dt, false)
	if anim_done or age > LIFE:
		remove()
