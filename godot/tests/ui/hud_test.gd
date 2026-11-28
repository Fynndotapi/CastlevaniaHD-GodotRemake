# Visual check of hud.gd with fake players: godot --path godot res://tests/ui/hud_test.tscn -- (saves _hud_test.png)
extends Node2D
class FakeP extends Node2D:
	var hp := 338.0
	var max_hp := 500.0
	var mp := 79.0
	var max_mp := 100.0
	var dead := false
	var variant := 0
func _ready() -> void:
	var ps := []
	for i in 4:
		var p := FakeP.new()
		p.position = Vector2(640, 360) + Vector2(2000 if i == 3 else 0, 0)
		p.hp = 338.0 - i * 60
		p.dead = (i == 2)
		add_child(p)
		ps.append(p)
	var h := Hud.create(ps)
	add_child(h)
	h.elapsed = 1800.0 - (27 * 60 + 35.18)
	await get_tree().create_timer(0.3).timeout
	ps[0].hp = 200.0
	await get_tree().create_timer(0.1).timeout
	get_viewport().get_texture().get_image().save_png("res://_hud_test.png")
	get_tree().quit()
