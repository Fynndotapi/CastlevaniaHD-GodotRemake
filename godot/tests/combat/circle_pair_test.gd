# Shape dispatcher 0x823c5528: circle/circle uses centre distance and summed radii.
extends SceneTree
var th := TestHarness.new(self)
func _init() -> void:
	var a := HitCircle.new(Vector2.ZERO, 1.0)
	var corner := HitCircle.new(Vector2(1.5, 1.5), 1.0)
	th.check("overlapping bounds do not imply circle contact", not HitCheck.overlap(a, corner))
	th.check("circle pair rejection is symmetric", not HitCheck.overlap(corner, a))
	th.check("tangent circles touch inclusively", HitCheck.overlap(a, HitCircle.new(Vector2(2, 0), 1.0)))
	th.check("small circle gap stays clear", not HitCheck.overlap(a, HitCircle.new(Vector2(2.001, 0), 1.0)))
	th.check("contained circle overlaps", HitCheck.overlap(a, HitCircle.new(Vector2(0.25, 0), 0.25)))
	th.finish()
