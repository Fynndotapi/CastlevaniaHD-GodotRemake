# Headless test: godot --headless --path godot --script res://tests/enemies/enemy_flip_test.gd
# V playtest 2026-10-18: some enemies "teleported" when turning (mirror about the canvas origin, not the body). Every enemy class, every anim
# frame: flipping facing keeps the body box (box 0) centre where it is and mirrors the drawn sprite rect about the same axis; plus
# damage numbers appear on a damaging hit (docs/ENEMY_AI.md "Hit feedback").
extends SceneTree
const CLS := {"zombi": preload("res://enemies/zombie/enemy_zombie.gd"), "sf_bor": preload("res://enemies/ghost/enemy_ghost.gd"),
	"armc02": preload("res://enemies/bat/enemy_bat.gd"), "ya_skl": preload("res://enemies/skeleton/enemy_skeleton.gd"), "axe_am": preload("res://enemies/axe_knight/enemy_axe_knight.gd"),
	"eye": preload("res://enemies/eye/enemy_eye.gd"), "nirus": preload("res://enemies/fleaman/enemy_fleaman.gd"), "fm68": preload("res://enemies/merman/enemy_merman.gd"),
	"honeb": preload("res://enemies/bone_pillar/enemy_bone_pillar.gd"), "mino_hd": preload("res://enemies/minotaur/enemy_minotaur.gd"),
	"amala": preload("res://enemies/sniper/enemy_sniper.gd"), "boosk": preload("res://enemies/spittle_bone/enemy_spittle_bone.gd")}
var fails := 0
# Classes the exe mirrors about the OPD frame pivot (the object point), not the body box centre: the body box is mirrored about that axis.
const PIVOT_MIRROR := ["sf_bor", "amala", "axe_am", "ya_skl", "armc02", "fm68", "nirus", "honeb"]

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var origin := Node2D.new()
	root.add_child(origin)
	for n: String in CLS:
		var dir := "res://assets/enemies/" + n
		var json = JSON.parse_string(FileAccess.get_file_as_string(dir + "/enemy.json"))
		var e: EnemyBase = CLS[n].new()
		e.position = Vector2(500, 500)
		origin.add_child(e)
		e.setup(dir, json, null)
		e.set_physics_process(false)
		var bad := []
		var frames_seen := 0
		for an: StringName in e.sf.get_animation_names():
			if e.sf.get_frame_count(an) == 0:
				continue
			e.spr.animation = an
			for i in e.sf.get_frame_count(an):
				e.spr.frame = i
				var tex := e.sf.get_frame_texture(an, i)
				var fr = e.sf.get_meta("frames")[int(e.sf.get_meta("steps")[an][i])]
				e.facing = e.art_dir
				var p0 := e.spr.position
				var b0: Array = e.boxes()
				e.facing = -e.art_dir
				var p1 := e.spr.position
				var b1: Array = e.boxes()
				frames_seen += 1
				if not b0.is_empty() and b0.size() == b1.size():
					var c0: Vector2 = b0[0].get_center()
					var c1: Vector2 = b1[0].get_center()
					if n in PIVOT_MIRROR:
						if absf((c0.x + c1.x) * 0.5 - (e.position.x + e._pivot_x())) > 0.01 or absf(c0.y - c1.y) > 0.01:
							bad.append("%s/%d body box not mirrored about the pivot %.1f / %.1f" % [an, i, c0.x, c1.x])
					elif c0.distance_to(c1) > 0.01:
						bad.append("%s/%d body box %.1f -> %.1f" % [an, i, c0.x, c1.x])
				if tex != null and not fr.boxes.is_empty():
					var w := float(tex.get_width())
					var axis: float = e.position.x + e._pivot_x()
					var cx0 := e.position.x + p0.x + w * 0.5
					var cx1 := e.position.x + p1.x + w * 0.5
					if absf((cx0 + cx1) * 0.5 - axis) > 0.01 or absf(p0.y - p1.y) > 0.01:
						bad.append("%s/%d sprite centre %.1f / %.1f axis %.1f" % [an, i, cx0, cx1, axis])
		_check("%s flip keeps body box and mirrors sprite about it (%d frames)" % [n, frames_seen], bad.is_empty(), str(bad.slice(0, 3)))
		e.queue_free()
	# damage number on a damaging hit
	var z: EnemyBase = CLS["ya_skl"].new()
	var zd := "res://assets/enemies/ya_skl"
	z.position = Vector2(500, 500)
	origin.add_child(z)
	z.setup(zd, JSON.parse_string(FileAccess.get_file_as_string(zd + "/enemy.json")), null)
	z.set_physics_process(false)
	var before := origin.get_child_count()
	var d := z.receive_hit(5.0)
	_check("damaging hit spawns a damage number + hit spark", int(d) > 0 and origin.get_child_count() == before + 2, "dmg=%s children %d -> %d" % [d, before, origin.get_child_count()])
	print("DONE fails=", fails)
	quit(1 if fails else 0)
