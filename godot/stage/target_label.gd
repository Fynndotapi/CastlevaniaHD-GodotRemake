# Boss "Target" label (docs/enemies/puppet.md "Re-read 2026-11-15" item 6, fix PT3; exe draw 0x825b2fa8, texture data/menu/target.dds).
# 256 x 128 px quad (1080-line design space, scaled to the window like the HUD) whose bottom centre sits on the focus enemy's screen point
# (position + aim point, aim (0, 0) by default). Shown from the stage intro start to its end, or while the camera is in Full Screen mode;
# hidden once the enemy is killed / removed / freed and while the tree is paused.
class_name TargetLabel extends CanvasLayer
const W := 256.0; const H := 128.0; const DESIGN_H := 1080.0
const ROW_ENGLISH := 1    # rows: 0 Japanese, 1 English, 2 French, 3 German, 4 Italian, 5 Spanish (0x82931b84); other languages 1
var cam: PlayerCamera = null
var enemy: EnemyBase = null
var row := ROW_ENGLISH
var spr: Sprite2D = null

static func create(p_cam: PlayerCamera, p_enemy: EnemyBase) -> TargetLabel:
	var t := TargetLabel.new()
	t.cam = p_cam
	t.enemy = p_enemy
	t.layer = 45
	t.spr = Sprite2D.new()
	t.spr.texture = load("res://assets/ui/menu/target.png")
	t.spr.centered = false
	t.spr.region_enabled = true
	t.spr.region_rect = Rect2(0, ROW_ENGLISH * H, W, H)
	t.spr.visible = false
	t.add_child(t.spr)
	return t

func enemy_alive() -> bool:
	return enemy != null and is_instance_valid(enemy) and not enemy.killed and not enemy.removed

func want_visible() -> bool:
	if cam == null or not is_instance_valid(cam) or not enemy_alive():
		return false
	if get_tree() != null and get_tree().paused:
		return false
	return cam.intro_state != 6 or cam.fit

func aim_point() -> Vector2:   # +0x8c / +0x90: (0, 0) unless the class sets it
	return enemy.target_aim() if enemy.has_method("target_aim") else Vector2.ZERO

func screen_point() -> Vector2:   # world -> viewport px (camera top-left anchored, zoom z)
	return (enemy.position + aim_point() - cam.global_position) * cam.z

func _process(_dt: float) -> void:
	var on := want_visible()
	spr.visible = on
	if not on:
		return
	var s := get_viewport().get_visible_rect().size.y / DESIGN_H
	spr.scale = Vector2(s, s)
	spr.position = screen_point() - Vector2(W * 0.5, H) * s
