# Headless: godot --headless --path godot --script res://tests/enemies/dracula_pass7_test.gd
# Fix lists "pass 7" of docs/enemies/x1dr00.md (looping SE play, the pillar's looping fire SE), x1dr01.md (fireball burst = 5 smoke puffs, beam stop()) and DRA3.md (circle kinds / colours,
# ray spark sprite + spread, gust rows, wing grey vertices, victory voice, zone clear).
extends SceneTree
var fails := 0
const DIR := "res://assets/enemies/boss_dra3"
const STUB := """extends Node2D
var dead := false
var def = {"slide_se2": false, "char_id": 1, "key": "Soma"}
func target_point() -> Vector2: return position + Vector2(0, -20.5)
func body_rect() -> Rect2: return Rect2(position + Vector2(-4, -39), Vector2(8, 39))
"""
const BOSS := """extends Node2D
var removed := false
var boss := true
"""
const FOE := """extends Node2D
var removed := false
var boss := false
var active := true
"""
var shots: Array = []

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _mk(src: String) -> Node2D:
	var gs := GDScript.new()
	gs.source_code = src
	gs.reload()
	var n: Node2D = gs.new()
	root.add_child(n)
	return n

func _solid(p: Vector2) -> bool:
	return p.y >= 700.0 or p.x < 0.0 or p.x > 800.0

func _spawn(n: Node) -> void:
	shots.append(n)
	root.add_child(n)

func _form(tg: Node2D, hard := false) -> DraculaForm3:
	var f := DraculaForm3.new()
	f.position = Vector2(320, 400)
	root.add_child(f)
	f.is_solid = _solid
	f.players = [tg]
	f.spawn_shot = _spawn
	f.room_at = func(_p: Vector2) -> int: return 1
	f.setup(DIR, JSON.parse_string(FileAccess.get_file_as_string(DIR + "/enemy.json")), tg, hard)
	f._ensure_init()
	f.active = true
	f.visible = true
	f.modulate.a = 1.0
	f._to(DraculaForm3.S_IDLE)
	return f

func _init() -> void:
	call_deferred("_run")

func _circles_last(f: DraculaForm3) -> Node:
	f.circles = f.circles.filter(func(c): return is_instance_valid(c))
	return f.circles.back() if not f.circles.is_empty() else null

func _run() -> void:
	get_root().get_tree().create_timer(120.0, true, false, true).timeout.connect(func(): print("WATCHDOG"); quit(2))
	var dt := 1.0 / 60.0
	SePlayer._get_host()
	await physics_frame
	await physics_frame
	# ---- x1dr00 item 1: looping play
	var cue: Dictionary = SePlayer._load()["cues"].get("SE_GM_HIBASIRA_FIRE", {})
	_check("se.json: SE_GM_HIBASIRA_FIRE carries its loop point [rate, oggLoopStart]", cue.has("loops") and int(cue.loops[0][0]) == 21990 and int(cue.loops[0][1]) == 3840, str(cue))
	var h := SePlayer.play_loop(0x114, Vector2(100, 100))
	_check("play_loop returns a playing handle, ogg.loop = true, loop_offset = oggLoopStart / rate", h != null and h.playing and h.stream is AudioStreamOggVorbis and h.stream.loop and absf(h.stream.loop_offset - 3840.0 / 21990.0) < 1e-4, str(h))
	SePlayer.stop(h)
	await physics_frame
	_check("stop(handle) ends it", not is_instance_valid(h) or h.is_queued_for_deletion() or not h.playing)
	# ---- x1dr00 item 2: the pillar's fire SE loops from state 4 until state 5 and stops when freed
	var boss := _mk(BOSS)
	var psolid := func(q: Vector2) -> bool: return q.y >= 700.0 or q.y <= 100.0
	var p := DraculaPillarCtl.DraculaPillar.new()
	p.boss = boss
	p.base_pt = Vector2(300, 690)
	p.is_solid = psolid
	root.add_child(p)
	p.start()
	var guard := 0
	while p.state < 4 and guard < 600:
		p._physics_process(dt)
		guard += 1
	_check("pillar state 4: the fire SE handle plays (loop)", p.state == 4 and p.fire_loop != null and is_instance_valid(p.fire_loop) and p.fire_loop.playing and p.fire_loop.stream.loop, str(p.state, " ", p.fire_loop))
	var hd := p.fire_loop
	p.end()
	await physics_frame
	_check("state 5: the loop is stopped", (not is_instance_valid(p) or p.fire_loop == null) and (not is_instance_valid(hd) or hd.is_queued_for_deletion() or not hd.playing))
	var p2 := DraculaPillarCtl.DraculaPillar.new()
	p2.boss = boss
	p2.base_pt = Vector2(400, 690)
	p2.is_solid = psolid
	root.add_child(p2)
	p2.start()
	guard = 0
	while p2.state < 4 and guard < 600:
		p2._physics_process(dt)
		guard += 1
	var hd2 := p2.fire_loop
	var had := hd2 != null
	p2.queue_free()
	await physics_frame
	await physics_frame
	_check("the loop stops when the pillar is freed", had and (not is_instance_valid(hd2) or hd2.is_queued_for_deletion() or not hd2.playing))
	# ---- x1dr01 item 1: the fireball's tile burst = 5 p_com00 smoke puffs
	var par := Node2D.new()
	root.add_child(par)
	var cf := DraculaCastFireball.new()
	cf.boss = boss
	cf.position = Vector2(200, 300)
	cf.is_solid = func(q: Vector2) -> bool: return q.y >= 300.0
	par.add_child(cf)
	cf._hit_tile()
	await create_timer(0.42).timeout
	var puffs := par.get_children().filter(func(c): return c is FxSprite and is_instance_valid(c))
	var blobs := par.get_children().filter(func(c): return c is FxBlob)
	var grey := puffs.size() > 0
	var rising := puffs.size() > 0
	for n in puffs:
		grey = grey and absf(n.modulate.r - 0.8) < 0.01 and absf(n.modulate.g - 0.8) < 0.01
		rising = rising and n.vel.y < 0.0 and n.vel.length() >= 30.0 - 0.01 and n.vel.length() <= 70.0 + 0.01 and absf(n.rotation) <= PI / 4.0 + 0.001
	_check("burst: 5 smoke puffs (anim 0x21), grey 0.8, rising in a cone, rotation = the cone angle, no flame blobs", puffs.size() == 5 and grey and rising and blobs.is_empty(), str(puffs.size(), " ", blobs.size()))
	var pf := DraculaCastFireball.smoke_puff(par, Vector2.ZERO)
	_check("puff: life 0.5 s, scale 1.6..2.0 growing x 1.2", pf != null and pf.life == 0.5 and pf.scale.x >= 1.6 and pf.scale.x <= 2.0 and absf(pf.grow * 0.5 / pf.scale.x - 0.2) < 0.001, str(pf.life if pf != null else null))
	# ---- x1dr01 item 2/3: beam stop()
	var bm := EnemyGergothBeam.new()
	bm.hold_t = -1.0
	bm.position = Vector2(100, 100)
	bm.dir = Vector2.RIGHT
	root.add_child(bm)
	for i in int(round(2.0 / dt)):
		bm._physics_process(dt)
	_check("beam holds past Gergoth's 70 ticks without an owner stop (full width 48 at 2.0 s)", not bm.dead and absf(bm.half_width() - 48.0) < 0.01, str(bm.half_width()))
	bm.stop()
	for i in 30:
		bm._physics_process(dt)
	_check("0.5 s after stop(): still harmful, half width ~23", not bm.dead and bm.harmful and not bm.hit_rects().is_empty() and absf(bm.half_width() - 23.0) < 1.0, str(bm.half_width()))
	for i in 34:
		bm._physics_process(dt)
	_check("1.0 s after stop(): strip gone, harmless (after-glow state 6)", bm.dead or (bm.state == EnemyGergothBeam.S_AFTER and bm.hit_rects().is_empty()))
	var gb := EnemyGergothBeam.new()
	root.add_child(gb)
	_check("Gergoth's own beam keeps its 70 tick hold", absf(gb.hold_t - 70.0 / 60.0) < 1e-6)
	# ---- DRA3 item 1: circle kinds / colours / speeds per state
	var tg := _mk(STUB)
	tg.position = Vector2(500, 400)
	var f := _form(tg)
	f._circle(1.0, Color8(255, 0, 255), 0)
	var c := _circles_last(f)
	_check("circle at P with the given kind meta", c != null and c.position.is_equal_approx(f.position) and int(c.get_meta("kind")) == 0)
	var cases := [["S6 charm", DraculaForm3.S_CHARM, 0, 0, 1.0, Color8(255, 0, 255)], ["S7", DraculaForm3.S_MEGIDDO, 1, 4, 1.0, Color.WHITE], ["S8", DraculaForm3.S_S8, 1, 0, 1.0, Color.WHITE],
		["S9 start", DraculaForm3.S_FIRE, 0, 2, 1.0, Color.WHITE], ["S10 start", DraculaForm3.S_HUNT, 1, 2, 5.0, Color.WHITE]]
	for cs in cases:
		var g := _form(tg)
		g._to(cs[1])
		g.sub = cs[2]
		g.position.x = DraculaForm3.ARENA_X
		var before := g.circles.size()
		match cs[1]:
			DraculaForm3.S_CHARM: g._s_charm(dt)
			DraculaForm3.S_MEGIDDO: g._s_megiddo(dt)
			DraculaForm3.S_S8: g._s_s8(dt)
			DraculaForm3.S_FIRE: g._s_fire(dt)
			DraculaForm3.S_HUNT: g._s_hunt(dt)
		var cc := _circles_last(g)
		var ok: bool = cc != null and g.circles.size() > before and int(cc.get_meta("kind")) == cs[3] and absf(cc.speed_scale - cs[4]) < 0.001 and cc.modulate.is_equal_approx(cs[5]) and cc.position.is_equal_approx(g.position)
		_check("circle " + cs[0] + ": kind %d speed %.0f colour %s at P" % [cs[3], cs[4], str(cs[5])], ok, str(cc.get_meta("kind") if cc != null else null, " ", cc.speed_scale if cc != null else null, " ", cc.modulate if cc != null else null))
	var gl := _form(tg)
	gl.latch = "fire"
	gl.circles.clear()
	gl._aux()
	_check("S9 normal latch: a kind 2 circle", gl.circles.size() == 1 and int(gl.circles[0].get_meta("kind")) == 2)
	var gh := _form(tg, true)
	gh.latch = "fire"
	gh._aux()
	var kinds := gh.circles.filter(func(x): return is_instance_valid(x)).map(func(x): return int(x.get_meta("kind")))
	_check("S9 Hard latch: kind 2 (fireballs) + kind 0 (Thor's Hammers)", kinds.has(2) and kinds.has(0), str(kinds))
	var gp := _form(tg)
	gp.hunt_target = tg
	gp.latch = "pillar"
	gp.circles.clear()
	gp._aux()
	_check("S10 each hunting pillar: kind 2", gp.circles.size() == 1 and int(gp.circles[0].get_meta("kind")) == 2)
	_check("kind != 0 shifts the palette (shift_all, palette_offset = kind)", DraculaForm3.circle_material(4).get_shader_parameter("palette_offset") == 4 and DraculaForm3.circle_material(4).get_shader_parameter("shift_all") == true)
	# ---- DRA3 item 2: ray sparks from p_sp08, spread pi/2
	_check("SPARK_W = pi / 2 and the sparks use p_sp08", absf(DraculaRayFan.SPARK_W - PI / 2.0) < 1e-6 and DraculaRayFan.SPR8.ends_with("sp08"))
	var fan := DraculaRayFan.new()
	fan.boss = boss
	fan.atk = 100.0
	fan.position = Vector2(320, 300)
	fan.is_solid = _solid
	fan.room_at = func(_p: Vector2) -> int: return 1
	fan.spawn_shot = _spawn
	root.add_child(fan)
	var ray := DraculaRayFan.FanRay.new()
	ray.boss = boss
	ray.atk = 100.0
	ray.position = Vector2(320, 300)
	ray.angle = PI / 2.0
	ray.is_solid = _solid
	root.add_child(ray)
	var spread_ok := ray.sparks.size() == 8
	var mat_ok := true
	for s in ray.sparks:
		mat_ok = mat_ok and int(s.part.cur) in [0xd, 0xe, 0xf] and s.part.dir == DraculaRayFan.SPR8   # pass 8: frame parts 13..15 (0x82483918)
		var hd_ang: float = s.vel.angle()
		var want := DraculaRayFan.dir_of(ray.angle + PI).angle()
		spread_ok = spread_ok and absf(wrapf(hd_ang - want, -PI, PI)) <= PI / 4.0 + 0.01 and s.vel.length() >= 16.0 - 0.01 and s.vel.length() <= 32.0 + 0.01
	_check("ray: 8 sparks from p_sp08 (frames 13..15), |heading - (a + pi)| <= pi / 4, speed 16..32", spread_ok and mat_ok, str(ray.sparks.size()))
	# ---- DRA3 item 3: gust rows
	var r := DraculaGust.rows(128.0, 1.0 / 60.0, 0.05)
	_check("gust rows at age 0.05 (s = 0.1, h = 128): top up dt h s 36, middle down dt h s 24, v 0.04 / 0.06, alpha 0 / 229 / 0.9",
		absf(r.top_y + (1.0 / 60.0) * 128.0 * 0.1 * 36.0) < 1e-4 and absf(r.mid_y - (1.0 / 60.0) * 128.0 * 0.1 * 24.0) < 1e-4 and absf(r.v_top - 0.04) < 1e-6 and absf(r.v_mid - 0.06) < 1e-6 and r.v_bot == 1.0 and r.a_top == 0.0 and absf(r.a_mid - 229.0 / 255.0) < 1e-6 and r.bot_y == 128.0, str(r))
	# ---- DRA3 item 4: wing grey vertices
	var wm := DraculaWingMesh.new()
	var gv_ok := true
	var info := ""
	for sw in [0.2, -0.2]:
		var g := clampf(255.0 - 800.0 * absf(sw), 0.0, 255.0) / 255.0
		for w in 2:
			var tris: Array = wm.triangles(w, sw)
			var a: float = -(-1.0 if w == 0 else 1.0) * sw   # the fold angle sign before the tri 0 correction
			var opening: bool = (w == 0 and a >= 0.0) or (w == 1 and a <= 0.0)
			var greys := tris.slice(0, 4).map(func(t): return t[1].map(func(col): return col.r < 0.999))
			gv_ok = gv_ok and greys[0] == [false, false, true]
			if opening:
				gv_ok = gv_ok and greys[1] == [false, true, false] and greys[2] == [false, false, false] and greys[3] == [false, false, false]
			else:
				gv_ok = gv_ok and greys[1] == [false, true, true] and greys[2] == [false, true, true] and greys[3] == [false, true, true]
			info += " %s/%d:%s" % [str(sw), w, str(greys)]
			gv_ok = gv_ok and absf(tris[0][1][2].r - g) < 0.002
	_check("wing grey vertices: tri 0 3rd; closing tri 1..3 2nd + 3rd; opening tri 1 2nd only, tri 2 / 3 white", gv_ok, info)
	# ---- DRA3 item 5: victory voice FINISH1 / FINISH2 for the killer's bank
	_check("SePlayer.voice_cue(0x10 / 0x11) = FINISH1 / FINISH2 under the bank", SePlayer.voice_cue(0x10) == "VX_SOM_FINISH1" and SePlayer.voice_cue(0x11) == "VX_SOM_FINISH2")
	var sh := _mk(STUB)
	sh.position = Vector2(500, 400)
	sh.def = {"slide_se2": true, "char_id": 7, "key": "Shanoa"}
	var fv := _form(sh)
	SePlayer.played.clear()
	fv._on_death()
	fv._think(dt)
	_check("S12 sub 0: the killer (Shanoa) says VX_SHA_FINISH1 / 2", fv.killer_cue in [0x10, 0x11] and SePlayer.played.any(func(cn): return cn == "VX_SHA_FINISH1" or cn == "VX_SHA_FINISH2"), str(SePlayer.played))
	# ---- DRA3 item 6: zone clear
	var zcleared := [0]
	var fz := _form(tg)
	fz.zone_clear_hook = func() -> void: zcleared[0] += 1
	fz.clear_hook = func() -> Array: return []
	fz._clear_non_boss()
	_check("_clear_non_boss also clears the zones (hook)", zcleared[0] == 1)
	var so := StageObjects.new()
	var foe := _mk(FOE)
	var zone := StageObjects.Zone.new()
	zone.members.append(foe)
	zone.waits[foe] = 1.0
	so.zones.append(zone)
	var n := so.clear_zones()
	_check("StageObjects.clear_zones: members removable, zone list emptied (nothing respawns), all_enemies() empty", n == 1 and foe.removed and not foe.active and so.zones.is_empty() and so.all_enemies().is_empty())
	print("FAILS ", fails)
	quit(fails)
