# Headless test: godot --headless --path godot --script res://tests/characters/soma_attack_test.gd
# Axe swing (roadmap M1/10, M1/11): body anims 54/55/56 (68 ticks), weapon p_wp08 at the origin, restart on re-press, no lock/lunge,
# back-dash cancel, refusals, MP cost, weapon boxes from the OPD.
extends SceneTree
class Dummy extends EnemyBase:   # fixed hurt box, ground level
	var rect := Rect2()
	func boxes() -> Array:
		return [rect]
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _init() -> void:
	var h := StageHit.new()
	h.w = 40; h.h = 40
	h.data.resize(h.w * h.h * 2)
	for tx in h.w:
		h.data[((480 >> 4) * h.w + tx) * 2 + 1] = 3
	# Watchdog: a script error aborts _init before quit() and the SceneTree would idle until the runner's 300 s timeout.
	create_timer(60.0, true, true).timeout.connect(func() -> void:
		print("FAIL watchdog: test did not finish in 60 s (script error above?)")
		quit(2))
	var wp := ProjectSettings.globalize_path("res://").path_join("../assets/json/weaponset.json")
	if not FileAccess.file_exists(wp):
		wp = "C:/Users/V/Source/ReCastlevaniaHD/assets/json/weaponset.json"   # worktree without generated assets (as chest_test)
	var wj = JSON.parse_string(FileAccess.get_file_as_string(wp))
	if wj == null:
		print("FAIL weaponset.json not found: ", wp)
		quit(1)
		return
	var w = wj.records[5]
	var z := Dummy.new()
	var ej = JSON.parse_string(FileAccess.get_file_as_string("res://assets/enemies/zombi/enemy.json"))
	z.setup("res://assets/enemies/zombi", ej)
	z.rect = Rect2(320 + 44, 480 - 20, 16, 20)   # the axe's ground-level box (step 8-10: 44,-11,16,16)
	z.visible = true
	root.add_child(z)
	var p := Player.new()
	p.hit = h
	p.use_script = true
	p.fx = 320.0; p.fy = 480.0; p.on_ground = true
	root.add_child(p)
	var a := SomaAttack.new()
	p.add_child(a)
	a.setup(p, SomaAttack.WEAPON_OPD, w, 5.0, [z])
	p.attack = a
	var hits := [0]
	a.hit_enemy.connect(func(e, d): hits[0] += 1)
	await _frames(3)
	_check("Axe record: ATK 8, cost 0", a.atk_min == 8.0 and a.mp_cost == 0.0)
	_check("weapon anim is 59 ticks", a.weapon_ticks() == 59.0, str(a.weapon_ticks()))
	_check("power = 8 + (8/64 + 0.25) * 5", absf(a.power() - 9.875) < 0.001, str(a.power()))
	# 1. start: stand swing, body anim 54, weapon at origin offset (0,0), depth marker
	_check("request accepted", a.request())
	await _frames(1)
	_check("body anim 54 (stand)", p.cur_anim == "a054", p.cur_anim)
	var o: Vector2 = a.sf.get_meta("offsets")[a.anim][a.sf.get_meta("steps")[a.anim][0]]
	_check("weapon sprite at the player origin + frame offset", a.spr.visible and a.spr.position == o and a.spr.z_index == SomaAttack.WEAPON_Z, str(a.spr.position) + str(o))
	await _frames(10)
	var x0 := p.position.x
	_check("swing step 2 (tick 9-11) box -29,-39,16,16", a.boxes().size() == 1 and a.boxes()[0] == Rect2(320 - 29, 480 - 39, 16, 16), str(a.boxes()))
	# 2. re-press mid-swing is refused, the swing keeps running (V, 2026-10-23)
	var t_before: float = a.tick
	_check("re-press refused mid-swing", not a.request())
	_check("swing not restarted", a.tick >= t_before and not a.fresh)
	await _frames(2)
	# 3. no lunge, ends at 68 ticks, no lock afterwards
	await _frames(40)
	_check("no lunge", p.position.x == x0, str(p.position.x))
	_check("hit once per swing at the ground-level box", hits[0] == 1, str(hits[0]))
	await _frames(30)
	_check("swing over after 68 ticks", not a.attacking and not a.spr.visible)
	_check("no lock: next press accepted at once", a.request())
	# 4. facing left mirrors the boxes
	await _frames(1)
	a.cancel()
	p.facing = -1
	a.request()
	await _frames(10)
	_check("mirrored box", a.boxes()[0] == Rect2(320 + 13, 480 - 39, 16, 16), str(a.boxes()))
	a.cancel()
	p.facing = 1
	# 5. crouch swing: 55, no back-dash cancel
	p.script_in = Vector3(0, 0, 1)
	await _frames(4)
	_check("crouching", p.crouching)
	a.request()
	await _frames(2)
	_check("crouch swing anim 55", a.crouch and p.cur_anim == "a055", p.cur_anim)
	_check("crouch swing cannot be back-dash cancelled", not a.can_dash_cancel())
	a.cancel()
	p.script_in = Vector3.ZERO
	await _frames(6)
	# 6. back-dash cancels a stand swing
	a.request()
	await _frames(15)
	_check("stand swing can be back-dash cancelled", a.can_dash_cancel())
	p.script_dash = true
	await _frames(2)
	_check("back-dash cancel: swing ended, dash running", not a.attacking and p.dash_t >= 0.0)
	# 7. swing out of a back-dash keeps the dash and cannot be cancelled by another one
	a.request()
	_check("swing from back-dash flagged", a.from_dash and not a.can_dash_cancel())
	p.script_dash = false
	a.cancel()
	await _frames(40)
	# 8. air swing: anim 56, blocks double jump
	p.script_in = Vector3(0, 1, 0)
	await _frames(6)
	p.script_in = Vector3.ZERO
	await _frames(3)
	_check("airborne", not p.on_ground)
	a.request()
	await _frames(2)
	_check("air swing anim 56", a.air and p.cur_anim == "a056", p.cur_anim)
	p.script_in = Vector3(0, 1, 0)
	await _frames(1)
	p.script_in = Vector3.ZERO
	_check("air swing blocks double jump", not p.air_jump_used)
	await _frames(120)
	_check("air swing over (runs to 68 ticks through landing)", p.on_ground and not a.attacking)
	# 9. refusals
	p.slide_t = 0.1
	_check("refused in slide", not a.request())
	p.slide_t = -1.0
	p.hurt_t = 0.2
	_check("refused while hurt", not a.request())
	p.hurt_t = 0.0
	# 10. MP cost
	a.mp_cost = 5.0
	p.mp = 3.0
	_check("refused without MP", not a.request())
	p.mp = 10.0
	_check("accepted with MP and cost paid at once", a.request() and absf(p.mp - 5.0) < 0.001, str(p.mp))
	print("FAILS=", fails)
	quit(1 if fails > 0 else 0)
