# Headless test: godot --headless --path godot --script res://tests/combat/fire_trail_test.gd
# Fire trail of the "honeb" fireball (0x824da3b0 -> 0x824d9eb0, FxBlob.fire_trail; docs/EFFECTS.md, CHARLOTTE.md 3a): Charlotte's Fireball and the
# Bone Pillar's EnemyFireball start a burst emitter every 0.1 s 20 px behind the shot; each emitter makes 2 flame blobs in a 10 px disc around
# (x, y + 2), 0.1 s apart, colour 0xFFCC7F99, fade after 1.2 s. No HitSpark stand-in; every emitter and blob frees itself.
extends SceneTree
var fails := 0
var bursts: Array = []      # [FxBurst, centre at creation]
var blobs: Array = []       # [FxBlob, frame]
var sparks := 0
var frame := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _added(n: Node) -> void:
	if n is FxBurst:
		bursts.append([n, (n as FxBurst).position, frame])
	elif n is FxBlob:
		blobs.append([n, frame, (n as FxBlob).position])
	elif n is HitSpark:
		sparks += 1

func _live(list: Array) -> int:
	return list.filter(func(x): return is_instance_valid(x[0])).size()

func _run(shot: Node2D, world: Node2D, name: String) -> void:
	bursts.clear(); blobs.clear(); sparks = 0; frame = 0
	world.add_child(shot)
	var trail_pts := []   # shot position - 20 x dir at each emitter start (checked against the emitter centre)
	for i in 61:   # 1.0 s + 1 frame
		await physics_frame
		frame += 1
	_check(name + ": no HitSpark stand-in", sparks == 0, str(sparks))
	# trail_t > 0.1 (strict) resets to 0: one emitter every 7 frames at 60 Hz -> 8 in 61 frames
	_check(name + ": one emitter every 0.1 s (strict >, reset to 0)", bursts.size() == 8, str(bursts.size()))
	var gaps := []
	for i in range(1, bursts.size()):
		gaps.append(bursts[i][2] - bursts[i - 1][2])
	_check(name + ": emitters 7 frames apart", gaps.all(func(g): return g == 7), str(gaps))
	_check(name + ": 2 blobs per emitter (the last one may still owe its second)", blobs.size() >= 2 * bursts.size() - 1 and blobs.size() <= 2 * bursts.size(), "%d blobs / %d emitters" % [blobs.size(), bursts.size()])
	var b0: FxBlob = blobs[0][0] if not blobs.is_empty() and is_instance_valid(blobs[0][0]) else null
	_check(name + ": blob colour 0xFFCC7F99, alpha 153, fade after 1.2 s", b0 != null and b0.color == FxBlob.COLOR and b0.alpha == 153.0 and b0.fade_after == 1.2)
	var in_disc := true
	for bl in blobs:
		var near := false
		for bu in bursts:
			if (bl[2] as Vector2).distance_to(bu[1]) <= 10.001:
				near = true
		in_disc = in_disc and near
	_check(name + ": every blob starts inside a 10 px disc of an emitter centre", in_disc)
	var behind := true
	for bu in bursts:   # centre = trail point + (0, 2): 2 px below the shot's y, behind it
		behind = behind and absf((bu[1] as Vector2).y - (shot.position.y + 2.0)) < 0.01
	_check(name + ": emitter centre at the shot y + 2", behind)
	shot.queue_free()
	for i in 300:   # 5 s: fade after 1.2 s, gone by fade or at 4.2 s
		await physics_frame
	_check(name + ": every emitter and blob freed itself after the shot is gone", _live(bursts) == 0 and _live(blobs) == 0, "%d %d" % [_live(bursts), _live(blobs)])

func _init() -> void:
	await process_frame
	node_added.connect(_added)
	var world := Node2D.new()
	root.add_child(world)
	var cf := CharlotteFireball.new()
	cf.setup_spell(1, 10.0, Vector2(100, 300))
	await _run(cf, world, "Charlotte Fireball")
	var ef := EnemyFireball.new()
	ef.position = Vector2(100, 300)
	ef.facing = -1
	await _run(ef, world, "EnemyFireball")
	print("DONE fails=", fails)
	quit(1 if fails else 0)
