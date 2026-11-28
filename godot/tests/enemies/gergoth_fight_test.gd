# Headless test: godot --headless --path godot --script res://tests/enemies/gergoth_fight_test.gd   (roadmap M7/05)
# Scripted fight in the real stage 00_00: Soma (a stationary stand-in player) vs Gergoth. Damage is driven straight into receive_hit()
# (hit_part as the attackers set it), time is stepped by hand at 60 Hz, so the whole fight runs in a few seconds.
# Path: wake -> 75 % (floor shatter, floors break, fall to y 1968) -> 50 % clamp lifted -> leg armour -> death -> chest -> stage clear.
extends SceneTree
var fails := 0
const DT := 1.0 / 60.0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

var so: StageObjects
var g: EnemyGergoth
var states: Array = []   # distinct states in order of first entry

var trace := false
# Smoothness (M7/11): per-frame travel of the body joint and of the anchor (leg) joint, in world space, per state, without anim cuts.
const SMOOTH_MAX := 4.5   # px per 60 Hz frame; the fastest ground move is the charge at 120 px/s = 2 px, a leg swinging in the walk about 2.5 px
var _prev_body := Vector2.INF
var _prev_foot := Vector2.INF
var _prev_foot2 := Vector2.INF
var _prev_anim := -1
var move_d := {}   # state -> max body travel per frame
var foot_d := {}   # state -> max anchor joint travel per frame
func _track() -> void:
	var body := g.position + g.jp.joint_pos(0)
	var foot := g.position + g.jp.joint_pos(5)
	var foot2 := g.position + g.jp.joint_pos(13)
	var air := g.state == EnemyGergoth.S_JUMP or g.state == EnemyGergoth.S_SHATTER or g.state == EnemyGergoth.S_FALL or g.state == EnemyGergoth.S_SLIDE or g._was_air
	if _prev_body != Vector2.INF and g.jp.anim == _prev_anim and not (g.jp.step == 0 and g.jp.timer <= g.jp.speed) and not air and g.state != EnemyGergoth.S_DEATH:
		move_d[g.state] = maxf(move_d.get(g.state, 0.0), (body - _prev_body).length())
		foot_d[g.state] = maxf(foot_d.get(g.state, 0.0), maxf((foot - _prev_foot).length(), (foot2 - _prev_foot2).length()))
		if (body - _prev_body).length() > SMOOTH_MAX:
			print("JUMP state ", g.state, " sub ", g.sub, " anim ", g.jp.anim, " step ", g.jp.step, " pose ", g.jp.from_pose, "->", g.jp.to_pose, " timer ", g.jp.timer, " speed ", g.jp.speed, " off ", g.jp.anchor_off, " d ", body - _prev_body, " pos ", g.position)
	_prev_body = body
	_prev_foot = foot
	_prev_foot2 = foot2
	_prev_anim = g.jp.anim

func _step() -> void:
	so._physics_process(DT)
	g._physics_process(DT)
	g.jp._process(DT)   # the skeleton animation ticks in _process
	_track()
	if trace and Engine.get_physics_frames() % 1 == 0:
		print("st=%d sub=%d pos=%s vel=%s air=%s anim=%d" % [g.state, g.sub, g.position, g.vel, g._was_air, g.jp.anim])
	if states.is_empty() or states[-1] != g.state:
		states.append(g.state)

# Steps until cond is true; returns the simulated seconds (max_s when it never became true).
func _run(cond: Callable, max_s: float) -> float:
	var t := 0.0
	while t < max_s and not cond.call():
		_step()
		t += DT
	return t

func _init() -> void:
	var hit := StageHit.load_bin("res://assets/stage00/stage00_00_hit.bin")
	GameInput.setup()
	var p := Player.new()
	p.hit = hit
	root.add_child(p)
	p.set_physics_process(false)
	so = StageObjects.new()
	root.add_child(so)
	so.setup(hit, "00_00", [p])
	so.set_physics_process(false)
	g = so.boss as EnemyGergoth
	var c: GimmickChest = so.boss_chest
	if g == null or c == null:
		_check("Gergoth and chest placed", false)
		quit(1)
		return
	g.set_physics_process(false)
	g.jp.set_process(false)
	p.position = Vector2(400, 400)   # far away: he sleeps until hit
	var pd := PlayerDamage.new()
	p.add_child(pd)
	pd.setup(p, so)
	pd.set_physics_process(false)
	p.damage = pd
	var hud := Hud.create([p])
	root.add_child(hud)
	var session := StageSession.new()
	root.add_child(session)
	session.setup(p, so, hud)
	if c.boss_chest_opened.get_connections().is_empty():
		session.hook_chests([c])
	var bgm := BgmPlayer.create("00_00")
	root.add_child(bgm)
	bgm.play_stage()
	bgm.watch(so.all_enemies())
	var start := g.position
	print("Gergoth at ", start, " facing ", g.facing, ", floors ", so.fafni_floors.size(), ", Soma at ", p.position)
	_step()
	_check("starts asleep, 1200 HP, chest dormant", g.state == EnemyGergoth.S_ASLEEP and g.max_hp == 1200.0 and c.dormant)
	var floor_y: Array = so.fafni_floors.map(func(f): return f.rect().position.y)
	_check("floors all intact", so.fafni_floors.size() > 0 and so.fafni_floors.all(func(f): return f.state == GimmickFafniFloor.INTACT), str(floor_y))

	p.position = g.position + Vector2(-120, 0)   # then in his room, in front of him; never moves (no damage is wired to Soma)
	p.fx = p.position.x
	p.fy = p.position.y
	# 1. First hit wakes him, boss music, wake -> roar -> idle.
	g.receive_hit(1.0)
	_check("hit wakes him, boss music", g.state == EnemyGergoth.S_WAKE and bgm.slot == 0)
	var t := _run(func(): return g.state == EnemyGergoth.S_IDLE or g.state > EnemyGergoth.S_ROAR and g.state != EnemyGergoth.S_WAKE, 20.0)
	_check("wake and roar end in the AI", g.state != EnemyGergoth.S_WAKE and g.state != EnemyGergoth.S_ROAR, "state=%d after %.1f s" % [g.state, t])

	# 2. Leg armour: leg hits (armour pool 120) break both leggings; after that a leg hit does 4x the halved damage.
	_check("leg armour 120 per leg", g.armour_a == 120.0 and g.armour_b == 120.0)
	var broke := [0]
	g.legs_broken.connect(func() -> void: broke[0] += 1)
	var hp0 := g.hp
	var n := 0
	while not g.leg_a_broken and n < 200:
		g.hit_part = EnemyGergoth.LEG_A
		g.receive_hit(40.0)
		n += 1
		_step()
	_check("leg A hits break both leggings once", g.leg_a_broken and g.leg_b_broken and broke[0] == 1, "after %d hits" % n)
	_check("armour phase rule: HP never below 50 % yet", g.hp >= 600.0 and g.hp < hp0, "hp=%.1f" % g.hp)
	var hp1 := g.hp
	g.hit_part = EnemyGergoth.LEG_B
	var dl := g.receive_hit(40.0)
	g.hit_part = -1
	var db := g.receive_hit(40.0)
	_check("broken leg takes 2x a body hit", absf(dl - 2.0 * db) <= 1.5 and dl > db, "leg=%.1f body=%.1f" % [dl, db])

	# 3. Phase rule: one huge hit stops at 50 % (HP 600); that is below 75 %, so his next decision is the floor shatter.
	g.receive_hit(1.0e6)
	_check("phase clamp: HP stops at 50 %", g.hp == 600.0 and not g.removed, "hp=%.1f" % g.hp)
	g.hit_part = -1
	t = _run(func(): return g.state == EnemyGergoth.S_SHATTER, 60.0)
	trace = OS.get_cmdline_user_args().has("trace")
	_check("below 75 %: floor shatter (state 12)", g.state == EnemyGergoth.S_SHATTER, "state=%d after %.1f s" % [g.state, t])
	# 4. Shatter: stomp breaks the floor under him, the next one below cracks, he falls.
	t = _run(func(): return g.state == EnemyGergoth.S_FALL, 30.0)
	_check("shatter ends in the fall state (13)", g.state == EnemyGergoth.S_FALL, "state=%d after %.1f s, x=%.0f y=%.0f" % [g.state, t, g.position.x, g.position.y])
	var broken_floors: Array = so.fafni_floors.filter(func(f): return f.state != GimmickFafniFloor.INTACT)
	print("floor states: ", so.fafni_floors.map(func(f): return [f.rect().position.y, f.state]))
	_check("stomp broke floor 1 (the rest crack during the fall)", broken_floors.size() >= 1, "%d broken" % broken_floors.size())
	t = _run(func(): return g.broken, 15.0)
	_step()   # the move of that frame lands him
	_check("falls to y >= 1968, phase 2 flag set", g.broken and g.position.y >= EnemyGergoth.FALL_Y, "y=%.1f after %.1f s" % [g.position.y, t])
	# M7/10: 0x82299d10 runs every frame in state 12 sub 12 and state 13 sub 1, so every floor he falls past breaks (1 stomped, the rest cracked)
	var fs: Array = so.fafni_floors.map(func(f): return [f.rect().position.y, f.state])
	var n_stomp := so.fafni_floors.filter(func(f): return f.state == GimmickFafniFloor.STOMPED).size()
	var n_int := so.fafni_floors.filter(func(f): return f.state == GimmickFafniFloor.INTACT).size()
	_check("all floors cracked by the end of the fall (the stomped one too: his anim-0x1f ray cracks it), none intact, no quads left", n_stomp == 0 and n_int == 0 and so.fafni_floors.size() == 5 and so.fafni_floors.all(func(f): return f.state == GimmickFafniFloor.CRACKED and f.quads.is_empty()), str(fs))
	t = _run(func(): return g.state == EnemyGergoth.S_IDLE, 15.0)
	_check("fall sequence ends, back in the AI", g.state == EnemyGergoth.S_IDLE, "state=%d" % g.state)

	# 5. Phase 2: the 50 % floor is gone; he keeps attacking from the bottom room until killed.
	var phase2 := [g.state]
	t = _run(func(): return g.state != EnemyGergoth.S_IDLE, 20.0)
	_check("phase 2 he keeps acting (attack or move)", g.state != EnemyGergoth.S_IDLE and g.state != EnemyGergoth.S_DEATH, "state=%d" % g.state)
	g.hit_part = -1
	var hp2 := g.hp
	g.receive_hit(300.0)
	_check("below 50 % allowed after the break", g.hp < hp2 - 1.0 and g.hp > 0.0, "hp=%.1f" % g.hp)
	t = _run(func(): return false, 5.0)   # five more seconds of the fight with Soma standing in front of him
	_check("still alive and not stuck out of the world", g.hp > 0.0 and g.position.y >= EnemyGergoth.FALL_Y - 4.0 and g.position.y < EnemyGergoth.FALL_Y + 200.0, "y=%.1f state=%d" % [g.position.y, g.state])

	# 6. Death: chest waits for the end of the death state, then opens and clears the stage.
	var kill0 := session.kill
	g.hit_part = -1
	g.receive_hit(1.0e7)
	_check("dead: death state, kill counted, chest dormant", g.state == EnemyGergoth.S_DEATH and session.kill > kill0 and c.dormant)
	t = _run(func(): return g.finished, 10.0)
	_step()   # the stage wakes the chest on its next update
	_check("death ends, chest appears, the body stays", g.finished and not g.removed and g.visible and c.state == GimmickChest.S_FADE and c.visible, "after %.1f s" % t)
	_check("the chest appears in the air and is falling (V 2026-10-26)", c.falling() and c.position.y < g.position.y - 16.0, "chest y=%.0f" % c.position.y)
	_check("a falling chest cannot be opened", not c.try_open(p), "")
	_run(func(): c.step(1.0 / 60.0); return not c.falling(), 8.0)   # the chest node is not stepped by the hand-driven stage
	_step()
	p.position = c.position + Vector2(8, 0)
	var cx := int(c.position.x)
	var cy := int(c.position.y)
	_check("chest stands on solid ground after the fight (his floors are gone)", so.hit.type_at(cx >> 4, cy >> 4) != 0 and so.hit.type_at(cx >> 4, (cy - 1) >> 4) == 0 and absf(c.position.y - g.position.y) <= 16.0, "chest y=%.0f him y=%.0f" % [c.position.y, g.position.y])
	p.position = c.position + Vector2(-20, 0)
	_check("chest is reachable standing beside it", c.in_area(p.position))
	p.position = c.position + Vector2(8, 0)
	_check("chest opens", c.try_open(p))
	_check("stage clear (result 1)", session.result == 1, str(session.result))
	print("states entered: ", states)
	print("max body travel per frame by state: ", move_d)
	print("max anchor-joint travel per frame by state: ", foot_d)
	_check("smooth: body and leg joint never jump between frames (all ground states)", not move_d.is_empty() and move_d.values().all(func(v): return v <= SMOOTH_MAX) and foot_d.values().all(func(v): return v <= SMOOTH_MAX))
	_check("smooth data covers walk or idle, charge or laser", move_d.size() >= 3)
	var seen := func(s: int) -> bool: return s in states
	_check("path covered wake, roar, shatter, fall, death", seen.call(EnemyGergoth.S_WAKE) and seen.call(EnemyGergoth.S_ROAR) and seen.call(EnemyGergoth.S_SHATTER) and seen.call(EnemyGergoth.S_FALL) and seen.call(EnemyGergoth.S_DEATH))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
