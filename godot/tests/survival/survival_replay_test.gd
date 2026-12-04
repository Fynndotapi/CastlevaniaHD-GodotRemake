# Headless test: godot --headless --path godot --script res://tests/survival/survival_replay_test.gd
# Survival online attack replay (docs/SURVIVAL.md RP-1..6, roadmap M5/28): the owner records an attack, the reliable ordered ATK message (at most 32 records per PLAYER tick, relayed
# by the host above 2 consoles) carries it, the receiver spawns the same class on the copy, judges it on the VICTIM's console (Pvp.victim_hit + PVP_REPORT), and breaks bones / scythes
# of other players locally. The Gergoth soul beam stops at another player's shield guard region in Survival only. Three consoles over localhost ENet in one SceneTree.
extends SceneTree
var th := TestHarness.new(self)
var port := 25100

func _round(p: int) -> Array:
	var t := [th.net_node("H%d" % p), th.net_node("C%d_1" % p), th.net_node("C%d_2" % p)]
	t[0].char_id = 1
	t[0].host_lobby({"max": 3, "hard": false, "survival": true}, p)
	for i in 2:
		var c: NetSession = t[1 + i]
		c.char_id = 1
		c.join_lobby("127.0.0.1", p)
		await th.wait_until(func(): return t[0].roster.size() == 2 + i and c.in_team)
	t[0].finalize()
	await th.wait_until(func(): return t.all(func(x): return x.state == NetSession.State.FINALIZED))
	for x in t:
		x.set_ready(true)
	await th.wait_until(func(): return t[0].all_ready())
	t[0].try_start()
	await th.wait_until(func(): return t.all(func(x): return x.started))
	var ld := []
	for n in t:
		var specs := []
		for r in n.roster:
			specs.append({"char": int(r[NetSession.R_CHAR]), "color": 0})
		seed(n.start_seed)
		StageSession.play_mode = n.play_mode()
		var l := StageLoader.new()
		l.build(n.get_parent(), "00_00", specs, n.local_slot)
		n.attach(l.players, l.objs, l.session, l.chests())
		ld.append(l)
	return [t, ld]

func _bone(at: Vector2, power := 40.0) -> SomaSoulShot:
	var b := SomaSoulShot.new()
	b.position = at
	b.facing = 1
	b.type = 0
	b.power = power
	b.spin = 5.0
	return b

func _copies(l: StageLoader) -> Array:   # the replayed objects of this console's stage
	return l.objs.bones.filter(func(b): return is_instance_valid(b) and b.has_meta(AttackReplay.COPY))

func _swings(l: StageLoader) -> Array:   # replayed swings on the copy of A
	return l.players[0].get_children().filter(func(n): return n is ReplaySwing)

func _clear(l: StageLoader) -> void:
	for b in _copies(l):
		b.queue_free()
	l.objs.bones = l.objs.bones.filter(func(b): return is_instance_valid(b) and not b.is_queued_for_deletion())

func _heal(p: Player) -> void:   # the victim: no invincibility left, full HP
	p.damage.post_inv = 0.0
	p.hurt_t = 0.0
	p.knock = false
	p.hp = p.max_hp

func _swing(p: Player) -> ItemDef:   # starts a swing with the first sword that really swings (a casting row does not); returns it
	for r in 400:
		var d := ItemDef.of(51 + r)
		if d != null and d.kind == ItemDef.KIND_WEAPON and d.weapon_type() == WeaponTypes.SWORD and d.soma_opd() >= 0:
			p.attack.set_weapon(d)
			if p.attack.request(0) and p.attack.attacking:
				return d
			p.attack.cancel()
			p.attack.cooldowns = [0.0, 0.0]
	return null

func _init() -> void:
	await th.setup()
	SaveData.set_current(SaveData.new())
	var r: Array = await _round(port)
	var t: Array = r[0]
	var ld: Array = r[1]
	var a: StageLoader = ld[0]
	var b: StageLoader = ld[1]
	var c: StageLoader = ld[2]
	var ap: Player = a.players[0]
	var bp: Player = b.players[1]
	var cp: Player = c.players[2]
	for l in ld:
		l.hud.timer_started = true
	th.check("the own player of each console records, the copies do not", ap.replay == t[0].replay and bp.replay == t[1].replay and a.players[1].replay == null and a.players[2].replay == null)
	# ---- RP-1 framework: 40 records in one go, 32 per tick at most, the host relays to the third console
	for i in 40:
		AttackReplay.record_bone(ap, _bone(Vector2(-4000, -4000)), 0.4, 2)
	th.check("40 records queued on A, none lost", t[0].replay.queue.size() == 40)
	th.check("B received all 40 as copies of A's bones", await th.wait_for(func(): return _copies(b).size() == 40, 240), str(_copies(b).size()))
	th.check("C received all 40 too (relayed by the host)", await th.wait_for(func(): return _copies(c).size() == 40, 240), str(_copies(c).size()))
	th.check("no batch above 32 records", t[1].replay.max_batch <= AttackReplay.MAX_PER_TICK and t[1].replay.max_batch > 0, str(t[1].replay.max_batch))
	th.check("A's queue is empty", t[0].replay.queue.is_empty())
	_clear(b)
	_clear(c)
	# ---- RP-2: A's replayed bone on B's console hits B (judged there), the report scores A, nothing else is touched
	_heal(bp)
	var hp0 := bp.hp
	var power := 40.0
	var want := CvDamage.enemy_hits_player(power, 0, bp.defense(), bp.magic_defense(), bp.max_hp, [])
	want = floorf(maxf(want * bp.damage_taken_mult(), 1.0))
	var kill0: int = a.session.kill
	AttackReplay.record_bone(ap, _bone(bp.body_rect().get_center(), power), 0.4, 2)
	th.check("B (victim console) loses HP to A's replayed bone", await th.wait_for(func(): return bp.hp < hp0, 120), "%s -> %s" % [hp0, bp.hp])
	th.check("damage = the bone's power through B's defence (%s)" % want, int(round(hp0 - bp.hp)) == int(want), str(hp0 - bp.hp))
	th.check("hit report: A scores 10 x damage", await th.wait_for(func(): return a.session.kill == kill0 + int(want) * 10, 120), "%s" % a.session.kill)
	th.check("A and C untouched", ap.hp == ap.max_hp and cp.hp == cp.max_hp)
	th.check("A's copy of B took no damage by itself (only B's packet changes it)", a.players[1].hp == bp.hp or a.players[1].hp == a.players[1].max_hp)
	_clear(b)
	_clear(c)
	# ---- RP-1 / RP-2 plain sword swing
	_heal(bp)
	th.check("A starts a sword swing", _swing(ap) != null)
	th.check("the swing was recorded: no attacker-side PvP targets for it", ap.attack.replayed and ap.attack._targets().filter(func(e): return e is PvpTarget).is_empty())
	th.check("B spawns the replayed swing on A's copy", await th.wait_for(func(): return not _swings(b).is_empty(), 120))
	var sw := _swings(b)
	if not sw.is_empty():
		var s: ReplaySwing = sw[0]
		th.check("the swing has weapon boxes at some frame", await th.wait_for(func(): return not s.boxes().is_empty(), 60))
		var hp1 := bp.hp
		if not s.boxes().is_empty():
			bp.position += (s.boxes()[0] as Rect2).get_center() - bp.body_rect().get_center()   # B steps into the swing
		th.check("B loses HP to A's swing (judged on B)", await th.wait_for(func(): return bp.hp < hp1, 60), "%s -> %s" % [hp1, bp.hp])
		th.check("A's HP untouched", ap.hp == ap.max_hp)
	th.check("the swing replay ends with the weapon animation", await th.wait_for(func(): return _swings(b).is_empty(), 240))
	# ---- RP-3: B's own attacks break A's replayed bone and scythe locally, nothing is sent
	_heal(bp)
	var bone_at := Vector2(-3000, -3000)
	AttackReplay.record_bone(ap, _bone(bone_at), 0.4, 2)
	var sc := CharlotteDeathscythe.new()
	sc.variant = 1
	sc.heading = Vector2.RIGHT
	sc.power = 30.0
	sc.position = Vector2(-3000, -3100)
	AttackReplay.record_scythe(ap, sc, 0.5)
	th.check("B has A's replayed bone and scythe", await th.wait_for(func(): return _copies(b).size() == 2, 120))
	var cb: Array = _copies(b)
	var bone: Node = cb.filter(func(n): return n is SomaSoulShot)[0]
	var scy: Node = cb.filter(func(n): return n is ReplayScythe)[0]
	th.check("the replayed scythe is a variant-1 scythe owned by A's copy", scy.variant == 1 and scy.owner_node == b.players[0])
	th.check("Survival: a player-side bone can be struck down", EnemyBone.survival)
	bp.attack.hit_targets([(bone as SomaSoulShot).rect()], {}, 10.0, 0, {}, 0.5)
	th.check("B's weapon breaks A's replayed bone on B's console", bone.dead)
	bp.attack.hit_targets([(scy as ReplayScythe).rect()], {}, 10.0, 0, {}, 0.5)
	th.check("B's weapon bursts A's replayed scythe on B's console", scy.state == 4)
	th.check("nothing was sent: A's own scythe is not broken", sc.state != 4 and not sc.is_queued_for_deletion())
	_clear(b)
	_clear(c)
	# ---- the skeleton bone end to end: A (skeleton form) throws, B gets the same bone
	SkeletonForm.become(ap, ap.get_parent(), a.objs)
	var thr: SkeletonThrow = ap.soul
	thr._xy = true
	th.check("the skeleton throw starts", thr._request(0))
	thr.cast_t = SkeletonThrow.PUSH_AT
	var made: Array = thr._push()
	th.check("A made a bone and marked it as recorded", not made.is_empty() and (made[0] as Node).has_meta(AttackReplay.OWNED))
	th.check("B spawned the same bone for A's copy", await th.wait_for(func(): return _copies(b).size() == 1, 120))
	var cbone: SomaSoulShot = _copies(b)[0]
	th.check("same tier, facing and power", cbone.type == made[0].type and cbone.facing == made[0].facing and is_equal_approx(cbone.power, made[0].power), "%s %s" % [cbone.power, made[0].power])
	for m in made:
		m.queue_free()
	_clear(b)
	_clear(c)
	# ---- RP-4: the Gergoth soul beam stops at another player's shield guard region, in Survival only
	var gid := int(SomaSouls.table()[1].id)
	var beam := SomaSoulGergoth.new()
	beam.setup_soul(1, 1, 10.0)
	beam.position = Vector2(100, 100)
	beam.width = 0.5
	beam.state = 3
	beam._trace()
	th.check("no guard: the beam runs its full length", beam.length >= SomaSoulGergoth.MAX_LEN - 1.0, str(beam.length))
	var guard := Rect2(300, 60, 24, 100)
	beam.guard_regions = func() -> Array: return [guard]
	beam._trace()
	th.check("a guard region ahead cuts the beam at its near edge", absf(beam.length - 200.0) < 1.0, str(beam.length))
	beam.facing = -1
	beam._trace()
	th.check("a guard region behind the beam does nothing", beam.length >= SomaSoulGergoth.MAX_LEN - 1.0, str(beam.length))
	beam.free()
	# the real wiring: a Soma soul cast of Gergoth in Survival gets the other players' guard regions (the copy's sent region), in Co-op it does not
	b.players[0].remote_guard = Rect2(400, 60, 24, 100)
	a.players[1].remote_guard = Rect2(400, 60, 24, 100)
	var soul: SomaSoulAttack = ap.soul if ap.soul is SomaSoulAttack else null
	th.check("A has a soul cast host", soul != null)
	if soul != null:
		th.check("_other_guards lists B's guard region, not A's own", soul._other_guards().size() == 1 and soul._other_guards()[0] == Rect2(400, 60, 24, 100))
		soul.souls.absorbed[gid] = 1
		soul.cast_pending = {"id": gid, "slot": 0}
		var beams: Array = soul._push()
		th.check("Survival: the player-owned beam gets the guard source", not beams.is_empty() and beams[0] is SomaSoulGergoth and beams[0].guard_regions.is_valid())
		for m in beams:
			m.queue_free()
		StageSession.play_mode = StageSession.MODE_COOP
		soul.cast_pending = {"id": gid, "slot": 0}
		beams = soul._push()
		th.check("Co-op: the beam has no guard source", not beams.is_empty() and not beams[0].guard_regions.is_valid())
		for m in beams:
			m.queue_free()
		StageSession.play_mode = StageSession.MODE_SURVIVAL
	for n in t:
		n.shutdown()
	StageSession.play_mode = StageSession.MODE_SOLO
	th.finish()
