extends SceneTree
var th := TestHarness.new(self)

class ShapeEnemy extends EnemyBase:
	func hurt_boxes() -> Array:
		return [Rect2(0, 0, 100, 100)]
	func contact_boxes() -> Array:
		return [Rect2(0, 0, 100, 100)]
	func hurt_shapes() -> Array:
		return [HitQuad.new(PackedVector2Array([Vector2(0, 5), Vector2(5, 0), Vector2(10, 5), Vector2(5, 10)]))]
	func contact_shapes() -> Array:
		return [HitCircle.new(Vector2(30, 40), 7.0)]

func _init() -> void:
	var d := DebugOverlay.new()
	var e := ShapeEnemy.new()
	d._node_boxes(e)
	var b := d.boxes()
	th.check("enemy hurt region retains actual quad", b.size() == 2 and b[0].has("pts") and b[0].rect == Rect2(0, 0, 10, 10), str(b))
	th.check("enemy contact region retains actual circle", b.size() == 2 and b[1].get("center") == Vector2(30, 40) and b[1].get("radius") == 7.0, str(b))
	e.spr.free(); e.free(); d.free()
	th.finish()
