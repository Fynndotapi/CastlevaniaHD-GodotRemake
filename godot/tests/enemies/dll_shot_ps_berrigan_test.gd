# Headless test: godot --headless --path godot --script res://tests/enemies/dll_shot_ps_berrigan_test.gd   (docs/enemies/DLL_PSberrigan.md "Shots")
# DllShotPsBerrigan = dllshotPSberriganshot (0xb, 2): the thrown spear, 400 px/s straight, bursts on a tile / player contact / player attack (breakable), one puff, frees itself and its effect.
extends SceneTree
const DT := 1.0 / 60.0
var fails := 0
var wall_x := 1.0e9

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _solid(p: Vector2) -> bool:
	return p.x >= wall_x or p.x <= -wall_x

func _spawn(spec: Dictionary, parent: Node = null) -> DllShotPsBerrigan:
	var s := DllShotPsBerrigan.make(spec, RandomNumberGenerator.new())
	s.is_solid = _solid
	(parent if parent != null else root).add_child(s)
	s._build()
	return s

func _step(s: Node, n: int) -> void:
	for i in n:
		if not is_instance_valid(s) or s.dead:
			return
		s._physics_process(DT)

func _init() -> void:
	var base := {"pos": Vector2(100, 50), "flags": 0x4000010a, "power": 24.0}
	var s := _spawn(base)
	_check("init: dir +1, mirrored, v = (400, 0), hit box on, anim 0xf", s.dir == 1.0 and s.vel == Vector2(400, 0) and s.harmful and s.spr.animation == &"a015" and s.spr.flip_h, str(s.vel))
	var l := _spawn({"pos": Vector2.ZERO, "face_left": true, "flags": 0x4000010a, "power": 1.0})
	_check("facing flag -> dir -1, v (-400, 0), not mirrored", l.dir == -1.0 and l.vel == Vector2(-400, 0) and not l.spr.flip_h)
	_check("breakable: flags bit 3 + hurt_rect + take_player_hit", (s.flags & 8) != 0 and s.has_method("take_player_hit") and s.has_method("hurt_rect"))
	_check("hit box from the frame", s.hit_rects().size() == 1, str(s.hit_rects()))
	_step(s, 30)
	_check("flies straight at 400 px/s", absf(s.position.x - (100.0 + 200.0)) < 2.0 and absf(s.position.y - 50.0) < 0.01, str(s.position))
	# burst on a tile
	wall_x = 500.0
	var n := 0
	while not s.dead and n < 200:
		_step(s, 1)
		n += 1
	_check("tile contact bursts it: one puff, removed", s.dead and s.puffs == 1 and s.position.x >= 500.0 and s.position.x < 520.0, "%s n %d" % [s.position, n])
	wall_x = 1.0e9
	# player contact
	var c := _spawn(base)
	_step(c, 3)
	c.on_player_hit()
	_check("player contact: hit box off at once", not c.harmful and c.hit_rects().is_empty())
	_step(c, 1)
	_check("contact: burst next update, one puff", c.dead and c.puffs == 1)
	# player attack (breakable)
	var b := _spawn(base)
	_step(b, 3)
	var r: float = b.take_player_hit(5.0, 1, Vector2.ZERO)
	_check("attack: take_player_hit bursts it", not b.harmful and r == 0.0)
	_step(b, 1)
	_check("broken spear freed", b.dead)
	# spec life 5 s removes a stray shot (nothing solid, flying away)
	var f := _spawn({"pos": Vector2.ZERO, "flags": 0x4000010a, "power": 1.0, "life": 0.5})
	_step(f, 40)
	_check("spec life 0.5 s removes it", f.dead)
	# the puff effect frees itself
	var holder := Node2D.new()
	root.add_child(holder)
	var p := _spawn(base, holder)
	_step(p, 2)
	p.on_player_hit()
	_step(p, 1)
	var fx: Node = null
	for k in holder.get_children():
		if k is FxSprite:
			fx = k
	_check("burst spawns a p_com00 puff in the stage", fx != null)
	for i in 120:
		await physics_frame
	_check("the puff frees itself", fx == null or not is_instance_valid(fx) or fx.is_queued_for_deletion())
	# frees with its owner node
	var stage := Node2D.new()
	root.add_child(stage)
	var o := _spawn(base, stage)
	stage.free()
	_check("shot frees with its owner node", not is_instance_valid(o))
	print("RESULT ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails > 0 else 0)
