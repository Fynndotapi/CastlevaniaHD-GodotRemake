# Headless test: godot --headless --path godot --script res://tests/enemies/gergoth_pull_test.gd
# The vacuum (state 10) through the real stage: message 0x205 adds d.x t^2 / 256 px per frame to the player's position (CONFIRMED 0x82294348,
# 0x82460e80, 0x82458448); nothing before t grows, the player moves toward the mouth and stops where it reaches the mouth x.
extends SceneTree
var fails := 0
const DT := 1.0 / 60.0
func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	GameInput.setup()
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	await process_frame   # _ready (sprite frames) only runs once the tree is processing
	_check("player setup: sprite frames loaded", p.spr.sprite_frames != null)
	if p.spr.sprite_frames == null:
		quit(1)
		return
	p.set_physics_process(false)
	var so := StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [p])
	so.set_physics_process(false)
	var g := so.boss as EnemyGergoth
	g.set_physics_process(false)
	g.jp.set_process(false)
	g.receive_hit(1.0)   # wake
	var t := 0.0
	while t < 20.0 and g.state != EnemyGergoth.S_IDLE:
		so._physics_process(DT); g._physics_process(DT); g.jp._process(DT); t += DT
	g.facing = -1
	p.position = Vector2(g.position.x - 180.0, g.position.y)
	p.fx = p.position.x
	p.fy = p.position.y
	p.on_ground = true
	g._enter(EnemyGergoth.S_VACUUM)
	var x0 := p.position.x
	var moved_1s := 0.0
	var seen_pull := false
	t = 0.0
	while t < 8.0 and g.state == EnemyGergoth.S_VACUUM:
		so._physics_process(DT); g._physics_process(DT); g.jp._process(DT); p._physics_process(DT)
		if g.last_pull.x != 0.0:
			seen_pull = true
		t += DT
		if g.sub == 1 and absf(g.timer - 1.0) < DT * 0.5:
			moved_1s = p.position.x - x0
	_check("the vacuum sent a pull vector", seen_pull, "last %s" % g.last_pull)
	var d1 := absf(p.position.x - x0)
	_check("the player was pulled toward Gergoth", p.position.x > x0 + 20.0, "moved %.1f px" % (p.position.x - x0))
	_check("the pull is slow early (t^2): the first inhale second is under 15 % of the whole pull", absf(moved_1s) < d1 * 0.15, "1 s: %.1f of %.1f" % [moved_1s, d1])
	print("fails=", fails)
	quit(1 if fails > 0 else 0)
