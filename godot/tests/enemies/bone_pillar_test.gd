# Headless test: godot --headless --path godot --script res://tests/enemies/bone_pillar_test.gd   (docs/roadmap/M1/41)
extends SceneTree
var fails := 0
const FLOOR := 300.0
var shots: Array = []
var spawn_pos: Array = []

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var target := Node2D.new()
	target.position = Vector2(1000, FLOOR)
	root.add_child(target)
	var json = JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/honeb/enemy.json"))
	var base := EnemyBonePillar.new()
	base.param = 2
	base.position = Vector2(200, FLOOR - 1)
	base.is_solid = func(p: Vector2) -> bool: return p.y >= FLOOR
	base.spawn_shot = func(f) -> void:
		root.add_child(f)
		shots.append(f)
		spawn_pos.append(f.position)
	var all := [base]
	all.append_array(base.make_stack())
	for e in all:
		root.add_child(e)
		e.setup("res://assets/enemies/honeb", json, target)
	_check("param 2 -> 2 skulls, 27 px apart", all.size() == 2 and all[1].position.y == base.position.y - 27.0, str(all.size()))
	_check("EnemyParam HP 20 ATK 10 DEF 3 per skull", all[1].max_hp == 20.0 and all[1].atk == 10.0 and all[1].def == 3.0, "%s %s %s" % [all[1].max_hp, all[1].atk, all[1].def])
	var wmin := 99.0
	var wmax := 0.0
	var hmin := 99.0
	var hmax := 0.0
	for i in 2000:
		base.hard = false
		var w: float = base._next_wait()
		wmin = minf(wmin, w); wmax = maxf(wmax, w)
		base.hard = true
		w = base._next_wait()
		hmin = minf(hmin, w); hmax = maxf(hmax, w)
	base.hard = false
	_check("wait rand(20, 40) excludes 40: 2.0..3.9 s, hard 1.5..1.9 s", wmin >= 1.99 and wmax <= 3.91 and wmax > 3.7 and hmin >= 1.49 and hmax <= 1.91 and hmax > 1.7, "%s %s %s %s" % [wmin, wmax, hmin, hmax])
	for i in 300: await physics_frame
	# V playtest 2026-10-18: pillars were invisible and still shot (docs/ENEMY_AI.md "Bone Pillar art"): opd2godot did not find the sheet "f_honeb"
	# (file f_honeb.csr) so every frame PNG was fully transparent. Every frame must have drawn pixels.
	var blank := []
	for i in int(json.frames):
		var img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/enemies/honeb/frames/%03d.png" % i))
		var any := false
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.r > 0.0 or c.g > 0.0:
					any = true
					break
			if any: break
		if not any: blank.append(i)
	_check("honeb frame PNGs have art (none blank)", blank.is_empty(), "blank frames " + str(blank))
	_check("no fire while player out of range", shots.is_empty(), str(shots.size()))
	_check("dormant (state 0) while player beyond 192 px", base.state == EnemyBonePillar.S_DORMANT)
	SePlayer.played.clear()
	target.position = Vector2(100, FLOOR)
	for i in 20: await physics_frame
	_check("wakes to idle within 192 px", base.state == EnemyBonePillar.S_IDLE)
	for i in 600: await physics_frame
	_check("fires when in range, after turn + 2-4 s wait", shots.size() >= 2, str(shots.size()))
	_check("turned to the player (left)", base.facing == -1)
	_check("fireball cue SE_EN_HONEBASHIRA_KAENDAN", SePlayer.played.has("SE_EN_HONEBASHIRA_KAENDAN"), str(SePlayer.played))
	_check("fireball origin skull + (20*facing, -14)", spawn_pos.has(base.position + Vector2(-20, -14)), str(spawn_pos))
	var f: EnemyFireball = shots[0]
	var x0 := f.position.x
	await physics_frame
	_check("fireball 300 px/s along facing", absf((x0 - f.position.x) - 5.0) < 0.6, str(x0 - f.position.x))
	_check("fireball damage = owner ATK", f.atk == 10.0)
	_check("fireball trail every 0.1 s", f.trails >= 3, str(f.trails))
	base.kill()
	var top: EnemyBonePillar = all[1]
	for i in 60: await physics_frame
	_check("upper skull drops to the floor when the lower dies", absf(top.position.y - (FLOOR - 1)) < 1.0, str(top.position.y))
	_check("dead skull: the 7 parts of frame 21 fall, then it is removed", base.parts.size() == 7 and base.dying, str(base.parts.size()))
	for i in 120: await physics_frame
	_check("dead skull gone after the scatter", base.removed)
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	var sk := EnemyBonePillar.new()
	sk.position = Vector2(100, 100)
	sk.base_slot = sk.position
	sk.placed = true
	var st := sk.column()
	hit.movers.append(st)
	_check("one skull = a solid column x +-10 from y - 27 to the slot (driver 0x82328998, kind 3)", st.rect() == Rect2(90, 73, 20, 27) and st.solid_kind() and st.active(), str(st.rect()))
	sk.free()
	print("DONE fails=", fails)
	quit(1 if fails else 0)
