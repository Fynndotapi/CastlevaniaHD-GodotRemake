# Astarte (`asyu`, boss of 00_04 = chapter 7; vtable 0x821e1cd8, factory 0x8225fab0; docs/enemies/asyu.md). Built from the exe: Think 0x82260cc8 over the
# state functions 0x82262378..0x82265d68, picker 0x82261f98, charm catch 0x82262dc0, boxes 0x82267720, draw 0x82260ff0, aux update 0x82260368.
# Two OPD parts: body anim n and the cape layer ("mant", alpha 0x80) anim n + 1, both at the object point (feet).
# BUILT: wait / idle / intro, the picker (30 % charm, else swing A / swing B / leap by the last move), walk with the wall / ledge probe, turn, charm (wave,
# 7 + 3 hearts, Hard 13 + 7: grow, 80 px burst, pause, fly back, burst past her x), the held player (input replaced like the Imp's possession; charm
# effect 0x82266a00) with dance / laugh / one chase attack, leap with triangle bolts, swing A (lunge), swing B (sand whirl, sweep box), the cape's two
# layer passes (Stage C1), the death chain (die2 kirakira, top-down wipe + statue reveal, strips 0x82266de8 into the statue, wall break into frame 2's
# 34 cells with chips 0x822673d0 + smoke, release table 0x821dd7a8), boxes, hit voice, sounds.
# NOT BUILT / INFERRED (roadmap, docs/enemies/asyu.md): the held player's charmed look and DLL events 0x5e / 0x5f / 0x46 / 0x47, the charm input
# controller 0x8225e028 in co-op (solo: input 0), whirl timing details, online paths.
class_name EnemyAsyu extends EnemyBase

# Boss music (docs/stages/00_04.md fix 1, AUDIO.md "Boss BGM switch"): the intro state 0x822625d0 calls 0x82599f08(0) on its first frame (boss cue), the death entry
# 0x82265008 sets the sound manager stop byte [0x8291d9d0]+0x24 = 1 (the boss music fades out). BgmPlayer.watch connects both.
signal boss_fight_started
signal boss_music_stop

# DLC EnemyParam01.dat record 0 (tools/enemyparam_dlc.mjs; the base file has no row): HP 3000, ATK 70, DEF 20, EXP 3000.
const STATS := {"name": "asyu", "display_name": "Astarte", "hp": 3000, "record": {
	"index": 52, "name": "asyu", "o00": 0, "o02": 49, "o04": 0, "o06": 3000, "o08": 0, "o0a": 0, "o0c": 0, "o0e": 70, "o10": 0, "o12": 20, "o14": 0, "o16": 20,
	"o18": 0, "o1a": 3000, "o1c": 0, "o1e": 0, "o20": 0, "o22": 0, "o24": 6, "o26": 0, "o28": 0, "o2a": 0, "o2c": 0, "o2e": -1, "o30": 75, "o32": -50,
	"o34": 75, "o36": 50, "o38": 50, "o3a": 50, "o3c": -50, "o3e": 50, "o40": 0, "o42": 0, "o44": 0, "o46": 0, "o48": 20, "o4a": 0, "o4c": 1, "o4e": 52}}

enum {S_WAIT, S_IDLE0, S_DELAY, S_INTRO, S_HUB, S_WALK, S_TURN, S_CH1, S_CH2, S_CH3, S_CH4, S_GRAB1, S_GRAB2, S_LEAP1, S_LEAP2, S_AIR, S_FALL, S_LAND,
	S_SWA1, S_SWA2, S_LUNGE, S_SWA_BACK, S_SWB1, S_SWB2, S_SWB3, S_SWB4, S_SWB5, S_D0, S_D1, S_D2, S_D3, S_D4}
# moves (picker +0xf430): 0 idle, 2 hub, 3 delay, 4 walk, 5 turn, 6 charm, 7 leap, 8 swing A, 9 swing B
const MOVE_STATE := {0: S_IDLE0, 2: S_HUB, 3: S_DELAY, 4: S_WALK, 5: S_TURN, 6: S_CH1, 7: S_LEAP1, 8: S_SWA1, 9: S_SWB1}

const WALK := 64.0                # 0x821d6c94
const LUNGE_V := 160.0            # 0x828f6034
const LUNGE_T := 0.5              # 0x82264a28 (decay to 0 over 0.5 s: decel 320 = 0x8291f444)
const RISE_G := 300.0             # 0x8291f43c
const FALL_G := 192.0             # 0x8291f440
const LEAP_VY := -240.0           # 0x828f602c
const LEAP_D := 150.0             # 0x821c4468
const HOLD_EXTRA := 5.96          # 0x828f6024
const SWEEP_LEN := 64.0
const SWEEP_Y0 := -44.0
const SWEEP_Y1 := -32.0
const WALL_Z := DrawOrder.STAGE_FG - 10   # wall objects: layer 2 (BG), depth 15000 / 15000.001: in front of the bg atlas, behind the fg tiles (15065.536)
const KIRA_ACC := Vector2(0, -300)        # 0x821d82c0
const KIRA_LIFE := 0.7
const STRIP_ROW_A := [[-5.0, -20.0, 0.2], [0.0, -25.0, 0.4], [10.0, -20.0, 0.5], [7.0, -10.0, 0.75], [10.0, -5.0, 1.0]]   # 0x821dd850 {a, b, thr}
const STRIP_ROW_B := [[0.0, -10.0, 0.2], [30.0, -30.0, 0.7], [0.0, -20.0, 1.0]]                                         # 0x821dd88c
const RELEASE := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 32, 33, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31]   # 0x821dd7a8
const BREAK_FRAME := 2                    # "wall hahen": the cracked wall, 34 cells

var param := 0                    # set.dat param (vt+0x4c 0x82261910): (& 0xf) x 10 s hold, 0 = 15 s
var players: Array = []           # stage players (charm targets)
var room_at: Callable = Callable()
var spawn_shot: Callable = Callable()
var on_start: Callable = Callable()   # boss intro (event 5)
var spr2 := AnimatedSprite2D.new()   # cape layer
var wall0 := Sprite2D.new()
var wall1 := Sprite2D.new()
var ent := true                   # +0xf428
var t := 0.0                      # +0xf40c
var prev_state := S_WAIT          # +0xf424
var next_state := -1              # +0xf42c
var after_walk := -1              # +0xf464
var after_turn := -1              # +0xf468
var walk_time := 0.0              # +0xf460
var walk_t := 0.0                 # +0xf45c
var directed := false             # +0xf490
var last_move := 0                # +0xf430
var can_hit := true               # +0x11d
var caught := false               # +0xf475
var held: Array = []              # [{p, timer}]
var hold_s := 15.0                # +0xf48c
var wave: Dictionary = {}         # charm wave {pos, side}
var tgt: Node2D = null            # +0xf414
var tri_t := 0.0                  # +0xf4a0
var tri_count := 0
var _home := Vector2.ZERO        # where Init placed the wall objects (they stay there while she moves)
var _w0 := Vector2.ZERO
var _w1 := Vector2.ZERO
var started := false
var _sweep := false
var _decel := 0.0                 # +0xf49c
var _lunge_t := 0.0
var _chips: Array = []            # wall chips 0x822673d0 {n, v, spin, smoke}
var _chip_t := 0.0                # die2 kirakira clock
var _shards: Array = []           # frame-2 cells {n, c, v, spin, go, stop}
var _rel_i := 0                   # next entry of RELEASE
var _rel_t := 0.0
var _fade_t := 0.0                # D4 clock after the 34th cell
var cape0 := Sprite2D.new()       # cape layer-0 cells, behind the body (depth 9999.999)
var cape1 := Sprite2D.new()       # cape layer-1 cells, in front of the body (depth 10000.001)
var _cape_cache := {}             # frame id -> [layer 0 texture, layer 1 texture]
var _gb: Sprite2D = null          # death grid: body
var _gc: Sprite2D = null          # death grid: cape (all cells)
var _gb_pos := Vector2.ZERO
var _gc_pos := Vector2.ZERO
var _reveal := 0.0                # +0xf4c0
var _strip_acc := 0.0             # +0xf4bc
var _ia := 0                      # +0xf4c8
var _ib := 0                      # +0xf4cc
var _strips: Array = []           # {n, t}
var _wall_pt := Vector2.ZERO      # the wall object's point (her point from 5.5 s)
var _release_q: Array = []        # hearts waiting for the wave's release timer: [{list, iv, t}]
var _whirl_q: Array = []          # whirl pieces waiting for the spawner (one per 0.1 s)
var _whirl_t := 0.0
var _marks: Dictionary = {}       # held player -> charm effect (AsyuCharm, 0x82266a00)

func _init() -> void:
	art_dir = -1
	boss = true
	wall_stop = true

func _se(cue: String) -> void:
	SePlayer.play_cue(cue, position)

func setup(dir: String, enemy_json: Dictionary, p_target: Node2D = null, is_hard := false) -> void:
	var j: Dictionary = enemy_json.duplicate()
	j["stats"] = STATS
	super.setup(dir, j, p_target, is_hard)
	hold_s = 15.0 if (param & 0xf) == 0 else float(param & 0xf) * 10.0
	spr2.sprite_frames = sf
	spr2.material = spr.material
	spr2.centered = false
	spr2.modulate.a = 128.0 / 255.0   # Init vt+0x8c(0xffffff80) on part 1
	spr2.z_index = -1
	add_child(spr2)
	for c in [cape0, cape1]:
		c.centered = false
		c.material = spr.material
		c.modulate.a = 128.0 / 255.0
		add_child(c)
	cape0.z_index = -1
	cape1.z_index = 1
	for w in [wall0, wall1]:
		w.centered = false
		w.material = spr.material
		w.z_as_relative = false
		add_child(w)
	wall0.z_index = WALL_Z
	wall1.z_index = WALL_Z + 1
	_wall_sprite(wall0, 0)
	_wall_sprite(wall1, 1)
	wall1.visible = false   # `+0xf43c` hidden until the death shows it
	pair(6, true)

func _hold_walls() -> void:
	wall0.position = _w0 + (_home - position)
	wall1.position = _w1 + (_home - position)

func _wall_sprite(s: Sprite2D, frame: int) -> void:
	var f = sf.get_meta("frames")[frame]
	s.texture = load("%s/%s" % [asset_dir, f.png])
	s.offset = Vector2.ZERO
	s.position = Vector2(f.ox, f.oy)

func _pivot_x() -> float:   # the part sprites flip about the frame origin (no body-box pivot)
	return 0.0

func pair(n: int, loop := true, speed := 1.0) -> void:   # Function_82261F40: anim n on part 0, n + 1 on part 1
	play(n, loop, speed)
	var nn := "a%03d" % (n + 1)
	if spr2.animation != nn or not spr2.is_playing():
		sf.set_animation_loop(nn, loop)
		spr2.speed_scale = speed
		spr2.play(nn)
	_place_cape()

func _place_cape() -> void:
	if spr2.sprite_frames == null or not sf.get_meta("offsets").has(spr2.animation):
		return
	var arr = sf.get_meta("offsets")[spr2.animation]
	if spr2.frame < arr.size():
		SpriteFlip.place(spr2, arr[spr2.frame] + origin_shift, facing != art_dir, 0.0)
	_cape_layers()

# Draw 0x82260ff0 (Stage C1): outside swing B 3 / 4 the cape goes through part vt+0xd8 twice: pass 0 = its layer-0 cells at 9999.999 (behind the body),
# pass 1 = its layer-1 cells at 10000.001 (in front), each pass one composite at alpha 0x80 (opd2godot --layer-split bakes NNN_l0 / NNN_l1). In swing B 3 / 4
# the cape is drawn normally, all cells behind the body (per-cell alpha in the exe; here the flattened frame at alpha 0x80: overlapping cells blend once, ~99 %).
func _cape_layers() -> void:
	if state >= S_D2:
		spr2.visible = false
		cape0.visible = false
		cape1.visible = false
		return
	var whole := state == S_SWB3 or state == S_SWB4
	spr2.visible = whole and spr.visible
	var tx := [null, null] if whole else _cape_tex(spr2)
	for k in 2:
		var c: Sprite2D = cape0 if k == 0 else cape1
		c.texture = tx[k]
		c.visible = tx[k] != null and spr.visible
		c.position = spr2.position
		c.flip_h = spr2.flip_h

func _cape_tex(a: AnimatedSprite2D) -> Array:
	if a.sprite_frames == null or not sf.has_meta("steps") or not sf.get_meta("steps").has(a.animation):
		return [null, null]
	var steps = sf.get_meta("steps")[a.animation]
	if a.frame >= steps.size():
		return [null, null]
	var fid := int(steps[a.frame])
	if _cape_cache.has(fid):
		return _cape_cache[fid]
	var f = sf.get_meta("frames")[fid]
	var out := [null, null]
	if f.png != null:
		var l0 := "%s/frames/%03d_l0.png" % [asset_dir, fid]
		if ResourceLoader.exists(l0):
			out = [load(l0), load("%s/frames/%03d_l1.png" % [asset_dir, fid])]
		else:   # one layer only: the whole frame goes to that pass (layer 1 -> front, anything else -> back)
			var front := true
			for pt in f.get("parts", []):
				if pt.size() < 5 or int(pt[4]) != 1:
					front = false
			var tex := load("%s/%s" % [asset_dir, f.png])
			out = [null, tex] if front and not f.get("parts", []).is_empty() else [tex, null]
	_cape_cache[fid] = out
	return out

func _go(s: int) -> void:
	prev_state = state
	state = s
	t = 0.0
	ent = true

func hittable() -> bool:
	return can_hit

func _same_area(p: Vector2) -> bool:   # 0x823c3150 room byte equal; her room = 0x822667b0 = the room at (x, y - 16); without a stage map every point is the same room
	if not room_at.is_valid():
		return true
	return room_at.call(p) == room_at.call(position + Vector2(0, -16))

## vt+0x30 0x82261958 -> 0x822619c8 (asyu.md "Hit and damage", read 2026-11-15): a hit counts only when the attacking player (the owner of a shot / summon,
## 0x82248c48) stands in her room (room at the player's body centre 0x82448730 == room at her (x, y - 16)); else the hit is swallowed.
func hittable_by(attacker: Node2D) -> bool:
	if not is_instance_valid(attacker):
		return false
	return _same_area(_pt_of(attacker))

func _free_players() -> Array:
	var out := []
	var src: Array = players if not players.is_empty() else ([target] if target != null else [])
	for p in src:
		if is_instance_valid(p) and not bool(p.get("dead")) and p.get("possessed_by") == null:
			out.append(p)
	return out

func _pick_target() -> void:   # 0x82266820: a random free player on her area
	var c := []
	for p in _free_players():
		if _same_area(_pt_of(p)):
			c.append(p)
	tgt = c[rng.randi() % c.size()] if not c.is_empty() else null

func _target_pt() -> Vector2:   # 0x822661c0: the target's point, else her own
	return _pt_of(tgt) if tgt != null and is_instance_valid(tgt) else position

func _same_target_area() -> bool:   # 0x82266250
	return _same_area(_target_pt())

func _behind(pt: Vector2) -> bool:   # not 0x82266318: the target is not in front
	return not (float(facing) * (pt.x - position.x) > 0.0)

func immune(p: Node) -> bool:   # vt+0x248 true (Charlotte-type): cannot be caught
	return p.get("def") != null and bool(p.def.slide_se2)

func catchable(p: Node) -> bool:   # 0x82262dc0 preconditions (vt+0x9c / 0xa8 busy tests = dead, INFERRED)
	return not removed and hp > 0.0 and is_instance_valid(p) and not bool(p.get("dead")) and p.get("possessed_by") == null and p.get("held_by") == null \
		and not immune(p) and not petrified

func catch_player(p: Node) -> void:   # 0x82262dc0 -> 0x82262ee0
	if not catchable(p):
		return
	p.possessed_by = self
	p.forced_dir = 0
	held.append({"p": p, "timer": hold_s + HOLD_EXTRA})
	caught = true
	_mark(p)

func _mark(p: Node) -> void:   # 0x82262ee0: the charm effect 0x82266a00 (the input controller 0x8225e028 has nothing to drive in solo: input 0)
	var m := AsyuCharm.make(p, hold_s + HOLD_EXTRA)
	var par := get_parent() if get_parent() != null else p
	par.add_child(m)
	_marks[p] = m

func _unmark(p) -> void:
	var m = _marks.get(p)
	if m != null and is_instance_valid(m):
		m.queue_free()
	_marks.erase(p)

func release_all() -> void:   # 0x82263490
	for h in held:
		_release(h.p)
	held.clear()

func _release(p) -> void:
	if is_instance_valid(p):
		if p.get("possessed_by") == self:
			p.possessed_by = null
			p.forced_dir = 0
	_unmark(p)

func _exit_tree() -> void:
	release_all()

func _held_update(dt: float) -> void:   # 0x82263140: timer, the hold ends when it runs out or the player is gone
	var i := held.size() - 1
	while i >= 0:
		var h = held[i]
		h.timer -= dt
		if h.timer <= 0.0 or not is_instance_valid(h.p) or bool(h.p.get("dead")) or removed or petrified:
			_release(h.p)
			held.remove_at(i)
		i -= 1

func _init_state() -> void:   # Init 0x8225ff18: floor drop with frame 43's box, idle anim 6, the wall objects on the floor under her
	if is_solid.is_valid():
		position.y = BodyProbe.drop_to_floor(is_solid, position)
	var f0 = sf.get_meta("frames")[0]
	_home = position
	_w0 = Vector2(float(f0.ox), float(f0.oy) + 2.0)
	var f1 = sf.get_meta("frames")[1]
	_w1 = Vector2(float(f1.ox) + 6.0 * facing, float(f1.oy) - 20.0)
	_hold_walls()
	pair(6, true)

# ---- boxes (0x82267720): box 0 = hurt + contact (0x40000009), box 1 = contact only (0x40000001), the swing's sweep box 0x40020001 contact only
func hurt_boxes() -> Array:
	return boxes().slice(0, 1)

func contact_boxes() -> Array:
	var out := boxes()
	if _sweep:
		var x0 := position.x if facing > 0 else position.x - SWEEP_LEN
		out.append(Rect2(x0, position.y + SWEEP_Y0, SWEEP_LEN, SWEEP_Y1 - SWEEP_Y0))
	return out

func contact_flags() -> int:
	return 0x40020009 if _sweep else 0x40000009

func _on_hit_alive() -> void:   # vt+0x84 0x82260dd0: hub / delay / walk, one hit in ten plays the damage voice
	if state in [S_HUB, S_DELAY, S_WALK] and rng.randi() % 10 == 0 and hp > 0.0:
		_se("VX_ASH_DAM")

func _on_death() -> void:   # vt+0x88 0x82260eb0 -> request 0x82260f50
	release_all()
	_sweep = false
	vel = Vector2.ZERO
	if state < S_D0:
		_go(S_D0)

# ---- Think (0x82260cc8) -> aux update (hearts, whirl) -> state
func _think(dt: float) -> void:
	_held_update(dt)
	_wave_update(dt)
	_whirl_update(dt)
	match state:
		S_WAIT: _s_wait()
		S_IDLE0: _s_idle0()
		S_DELAY: _s_delay(dt)
		S_INTRO: _s_intro(dt)
		S_HUB: _s_hub()
		S_WALK: _s_walk(dt)
		S_TURN: _s_turn(dt)
		S_CH1, S_CH2, S_CH3, S_CH4, S_GRAB1, S_GRAB2: _s_charm(dt)
		S_LEAP1, S_LEAP2, S_AIR, S_FALL, S_LAND: _s_leap(dt)
		S_SWA1, S_SWA2, S_LUNGE, S_SWA_BACK: _s_swing_a(dt)
		S_SWB1, S_SWB2, S_SWB3, S_SWB4, S_SWB5: _s_swing_b(dt)
		_: _s_death(dt)
	_place_cape()
	_hold_walls()

func _wt(d: float, limit: float) -> bool:   # `if limit <= timer: switch else timer += dt`
	if limit <= t:
		return true
	t += d
	return false

func _s_wait() -> void:   # 0x82262378: visible = a player in her room (or within 400 px without a stage map)
	for p in _free_players():
		if (room_at.is_valid() and _same_area(_pt_of(p))) or (not room_at.is_valid() and _pt_of(p).distance_to(position) < 400.0):
			vel = Vector2.ZERO
			_go(S_IDLE0)
			return

func _s_idle0() -> void:   # 0x822624b8
	if ent:
		pair(6, true)
		vel.x = 0.0
		ent = false
	_pick_target()
	if tgt != null and _same_target_area():
		next_state = S_INTRO
		_go(S_DELAY)

func _s_delay(dt: float) -> void:   # 0x82262798
	if ent:
		if prev_state != S_IDLE0:
			pair(10, true)
		can_hit = true
		vel.x = 0.0
		ent = false
	if _wt(dt, 1.0):
		var n := next_state
		next_state = -1
		t = 0.0
		ent = true
		prev_state = S_DELAY
		state = n

func _s_intro(dt: float) -> void:   # 0x822625d0
	if ent:
		boss_fight_started.emit()   # 0x82599f08(0): the boss cue
		pair(8, true)
		started = true
		if on_start.is_valid():
			on_start.call()
		vel.x = 0.0
		ent = false
	if _wt(dt, 1.05):
		_go(S_HUB)

func _s_hub() -> void:   # 0x822626c8
	if ent:
		pair(10, true)
		vel.x = 0.0
		ent = false
	_pick_target()
	if tgt != null and _same_target_area():
		_pick()

# Picker 0x82261f98 (CONFIRMED structure; floats from the PE)
func _pick() -> void:
	var move := 0
	var far := false
	var turn := false
	var did_charm := false
	if last_move != 6 and not _free_players().is_empty() and rng.randi() % 100 <= 29:
		move = 6
		turn = tgt != null and _behind(_pt_of(tgt))
		did_charm = true
	if not did_charm:
		var pt: Vector2
		if tgt != null and _same_target_area():
			pt = _pt_of(tgt)
		else:
			pt = position + Vector2(rng.randf_range(-128.0, 128.0), 0.0)
		var dx := absf(pt.x - position.x)
		var stop := 0.0
		match rng.randi() % 3:
			0:
				if last_move == 9:
					move = 8
					stop = 40.0
				else:
					move = 9
					stop = 180.0
			1:
				if last_move != 8:
					move = 8
					stop = 40.0
				else:
					move = 7
					stop = 50.0
			_:
				if last_move == 7:
					move = 9
					stop = 180.0
				else:
					move = 7
					stop = 50.0
		far = stop < dx
		turn = _behind(pt)
	last_move = move
	var q: int = MOVE_STATE[move]
	if far:
		after_walk = q
		q = S_WALK
	if turn:
		after_turn = q
		q = S_TURN
	next_state = q
	_go(S_DELAY)

func _blocked_ahead() -> bool:   # 0x822664a0: a 16 px ray ahead at y - 10 hits, or the 16 px ray down at x + facing x 16 finds no ground
	if not is_solid.is_valid():
		return false
	var f := float(facing)
	for i in range(1, 17):
		if is_solid.call(Vector2(position.x + f * i, position.y - 10.0)):
			return true
	var gx := position.x + f * 16.0
	for k in range(0, 16):
		if is_solid.call(Vector2(gx, position.y - 10.0 + k)):
			return false
	return true

func _s_walk(dt: float) -> void:   # 0x82262878
	if ent:
		pair(12, true)
		can_hit = true
		vel.x = float(facing) * WALK
		if not directed:
			walk_time = rng.randf_range(0.5, 1.5)
		if prev_state != S_TURN:
			walk_t = 0.0
		ent = false
	if walk_time <= walk_t:
		walk_t = 0.0
		vel.x = 0.0
		var n := after_walk
		after_walk = -1
		_go(n if n >= 0 else S_HUB)
		return
	walk_t += dt
	if _blocked_ahead():
		after_turn = S_WALK
		_go(S_TURN)

func _s_turn(dt: float) -> void:   # 0x82262a30
	if ent:
		pair(14, false)
		can_hit = true
		vel.x = 0.0
		ent = false
	if t >= 0.56:
		pair(10, true)
		facing = -facing
		var n := after_turn
		after_turn = -1
		_go(n if n >= 0 else S_HUB)
	else:
		t += dt

# ---- charm 0x82262b50 .. 0x82263db8
func _s_charm(dt: float) -> void:
	match state:
		S_CH1:
			if ent:
				pair(18, true)
				_se("VX_ASH_WAZA_D")
				vel.x = 0.0
				can_hit = true
				ent = false
				wave = {"pos": position + Vector2(float(facing) * 2.0, -45.0), "side": facing, "at": position}
				_wave_start()
			if _wt(dt, 1.84):
				_go(S_CH2)
		S_CH2:
			if ent:
				pair(20, false)
				_se("VX_ASH_TEMP")
				ent = false
				_wave_release()
			if _wt(dt, 0.78):
				_go(S_CH3)
		S_CH3:
			if ent:
				pair(22, false)
				ent = false
			if _wt(dt, 0.07):
				_go(S_CH4)
		S_CH4:
			if ent:
				pair(10, true)
				ent = false
			if t >= 3.0:
				if not caught:
					_go(S_HUB)
				else:
					caught = false
					_go(S_GRAB1)
			else:
				t += dt
		S_GRAB1:
			if ent:
				pair(34, false)
				_se("VX_ASH_WARAI")
				ent = false
			if _wt(dt, 1.33):
				_go(S_GRAB2)
		S_GRAB2:
			if ent:
				pair(36, true)
				ent = false
			if _wt(dt, 1.12):
				_chase_pick()

func _chase_pick() -> void:   # 0x82263b30 (offline): leap or swing B toward the held player, walking first
	directed = true
	var h = held[0].p if not held.is_empty() else null
	if h == null or not is_instance_valid(h) or not _same_area(_pt_of(h)):
		_go(S_HUB)
		return
	var dx: float = _pt_of(h).x - position.x
	var adx := absf(dx)
	var q: int
	var stop: float
	if adx >= 24.0 and (rng.randi() & 8) == 0:
		q = S_LEAP1
		stop = 24.0
	else:
		q = S_SWB1
		stop = 128.0
	if stop < adx:
		walk_time = (adx - stop) / 64.0
		after_walk = q
		q = S_WALK
	if float(facing) * dx < 0.0:
		after_turn = q
		q = S_TURN
	_go(q)

# ---- the charm wave (0x824fb160): every heart is created (hidden) when the wave starts (charm 1); from the kiss the wave pops them one by one
var _fans: Array = []

func _wave_start() -> void:
	if wave.is_empty():
		return
	var na := 13 if hard else 7
	var nb := 7 if hard else 3
	var power := atk * 0.5
	var list_a := []
	var list_b := []
	var f := float(wave.side)
	var p0: Vector2 = wave.get("at", position)
	var tgt_a := p0 + Vector2(20.0 * f, 20.0)            # wave +0x178
	var tgt_b := tgt_a - Vector2(4.0 * 18.0 * f, 0.0)    # +0x178.x -= 4 x 18 f = P + (-52 f, 20)
	for fan in 2:
		var n: int = na if fan == 0 else nb
		for i in n:
			var u := float(i) / float(n - 1)
			var a: float
			if fan == 0:   # behind her: -60 .. +60 deg, mirrored toward the side away from the facing
				a = (1.0 - u) * -deg_to_rad(60.0) + deg_to_rad(60.0) * u
				if wave.side > 0:
					a = PI - a
			else:          # in front: +45 .. -45 deg toward the facing
				a = (1.0 - u) * deg_to_rad(45.0) - deg_to_rad(45.0) * u
				if wave.side < 0:
					a = PI - a
			var h := AsyuHeart.make(wave.pos, Vector2(cos(a), sin(a)), tgt_a if fan == 0 else tgt_b, power, self)
			h.is_solid = is_solid
			_emit(h)
			(list_a if fan == 0 else list_b).append(h)
	_fans = [{"list": list_a, "iv": 0.7 / float(na), "t": 0.0}, {"list": list_b, "iv": 0.7 / float(nb), "t": 0.0}]

func _wave_release() -> void:   # the kiss (+0xf491): the wave state 0x824fb9f0 starts popping hearts (SE 0x137 is per heart, at its fly)
	if wave.is_empty():
		return
	_release_q = _fans
	_fans = []
	wave = {}

func _wave_update(dt: float) -> void:   # 0x824fb9f0: every interval one heart of the fan starts
	for q in _release_q:
		q.t += dt
		while q.t > q.iv and not q.list.is_empty():
			q.t -= q.iv
			var h = q.list.pop_front()
			if is_instance_valid(h):
				h.release()
	_release_q = _release_q.filter(func(q): return not q.list.is_empty())

func _emit(s: Node) -> void:
	if spawn_shot.is_valid():
		spawn_shot.call(s)
	else:
		get_parent().add_child(s)

# ---- leap 0x82263f08 .. 0x82264768
func _s_leap(dt: float) -> void:
	match state:
		S_LEAP1:
			if ent:
				pair(24, false)
				_se("SE_BS_ASH_AIR_AGE")
				can_hit = true
				ent = false
			if _wt(dt, 0.62):
				_go(S_LEAP2)
		S_LEAP2:
			if ent:
				pair(26, false)
				ent = false
			if t >= 0.37:
				_leap_start()
			else:
				t += dt
		S_AIR:
			if ent:
				pair(28, true)
				tri_t = 0.15
				ent = false
			if t >= 0.2:
				tri_t += dt
				while tri_t > 0.15:
					_triangle()
					tri_t -= 0.15
			if t >= 0.8:
				_decel = 2.0 * (0.0 - vel.x)   # 0x82264348: +0xf494 is never written (0): the horizontal speed is damped from here
				_go(S_FALL)
			else:
				vel.y += RISE_G * dt
				vel.x += _decel * dt
				t += dt
		S_FALL:
			if ent:
				vel.y = 0.0
				ent = false
			if t < 0.7:
				t += dt
				tri_t += dt
				while tri_t > 0.15:
					_triangle()
					tri_t -= 0.15
			vel.y += FALL_G * dt
			vel.x += _decel * dt   # 0x822645c8: the +0xf49c computed once at 0.8 s
			if _grounded():
				_land()
		S_LAND:
			if ent:
				pair(30, false)
				_se("SE_BS_ASH_CHAKUTI")
				vel.x = 0.0
				ent = false
			if _wt(dt, 0.37):
				_go(S_HUB)

func _grounded() -> bool:   # 0x82240348(this, 5, 0) false = landed: solid just below the feet while falling
	return is_solid.is_valid() and vel.y > 0.0 and is_solid.call(position + Vector2(0, 1))

func _land() -> void:
	vel = Vector2.ZERO
	can_hit = true
	if is_solid.is_valid():
		position.y = BodyProbe.drop_to_floor(is_solid, position - Vector2(0, 4), 16)
	_go(S_LAND)

func _leap_start() -> void:   # 0x82263fd0 at 0.37 s
	pair(28, true)
	_se("VX_ASH_ATK1" if (rng.randi() & 8) == 0 else "VX_ASH_ATK2")
	_se("SE_BS_ASH_JUMP")
	can_hit = false
	var d := LEAP_D
	if is_solid.is_valid():   # ray from (x, y - 5) backwards (-facing) over 150 px: a wall closer than that shortens the jump to hit - 16
		for i in range(1, int(LEAP_D) + 1):
			if is_solid.call(Vector2(position.x - float(facing) * i, position.y - 5.0)):
				d = float(i) - 16.0
				break
	var vx0: float = d * -float(facing) * 0.7 * 2.2727272
	vel = Vector2(vx0, LEAP_VY)
	_decel = vx0 * -1.125
	_go(S_AIR)

func _triangle() -> void:   # aux flag +0xf492 -> spawner 0x82501960
	tri_count += 1
	var b := AsyuTriangle.make(position, facing, atk)
	CharlotteBound.tag(b, self)   # BS-C2: Delta Spark 1878
	b.is_solid = is_solid
	_emit(b)

# ---- swing A 0x82264850 .. 0x82264b28: contact only through the frame boxes (hagoromo anim 42), lunge forward
func _s_swing_a(dt: float) -> void:
	match state:
		S_SWA1:
			if ent:
				pair(40, false)
				can_hit = true
				ent = false
			if _wt(dt, 0.67):
				_go(S_SWA2)
		S_SWA2:
			if ent:
				pair(42, false)
				_se("SE_BS_ASH_SODE_FURI")
				_se("VX_ASH_ATK1" if (rng.randi() & 8) == 0 else "VX_ASH_ATK2")
				ent = false
			if _wt(dt, 0.36):
				_go(S_LUNGE)
		S_LUNGE:
			if ent:
				vel.x = float(facing) * LUNGE_V
				_lunge_t = 0.0
				ent = false
			_lunge_t += dt
			vel.x = float(facing) * maxf(LUNGE_V - 320.0 * _lunge_t, 0.0)
			if _lunge_t >= LUNGE_T:
				vel.x = 0.0
				_go(S_SWA_BACK)
		S_SWA_BACK:
			if ent:
				pair(44, false)
				ent = false
			if _wt(dt, 0.47):
				_go(S_HUB)

# ---- swing B 0x82264be0 .. 0x82264f50: staff, sweep box + sand whirl
func _s_swing_b(dt: float) -> void:
	match state:
		S_SWB1:
			if ent:
				pair(46, false)
				_se("SE_BS_ASH_AIR_AGE")
				can_hit = true
				ent = false
			if _wt(dt, 0.43):
				_go(S_SWB2)
		S_SWB2:
			if ent:
				pair(48, false)
				ent = false
			if _wt(dt, 0.3):
				_go(S_SWB3)
		S_SWB3:
			if ent:
				pair(50, false)
				_se("VX_ASH_ATK1" if (rng.randi() & 8) == 0 else "VX_ASH_ATK2")
				_se("SE_BS_ASH_AIR_FURI")
				_sweep = true
				ent = false
				_whirl()
			if _wt(dt, 0.4):
				_go(S_SWB4)
		S_SWB4:
			if ent:
				pair(52, true)
				ent = false
			if _wt(dt, 0.5 - 0.4):   # +0xf4a8 (5 pieces x 0.1 s) - 0.4 s
				_sweep = false
				_go(S_SWB5)
		S_SWB5:
			if ent:
				pair(54, false)
				ent = false
			if _wt(dt, 0.27):
				_go(S_HUB)

func _whirl() -> void:   # aux flag +0xf4a4 -> spawner 0x82500728: 5 pieces, one released every 0.1 s
	var at := position + Vector2(float(facing) * 60.0, -38.0)
	_whirl_t = 0.0
	for i in 5:
		var w := AsyuWhirl.make(at, Vector2(float(facing), 0.0), atk)
		_emit(w)
		_whirl_q.append(w)

func _whirl_update(dt: float) -> void:
	if _whirl_q.is_empty():
		return
	_whirl_t += dt
	while _whirl_t > 0.1 and not _whirl_q.is_empty():
		_whirl_t -= 0.1
		var w = _whirl_q.pop_front()
		if is_instance_valid(w):
			w.release()

# ---- death 0x82265008 .. 0x82265d68 (docs/enemies/asyu.md Stage C2..C5)
func _s_death(dt: float) -> void:
	match state:
		S_D0:
			if ent:
				boss_music_stop.emit()   # [0x8291d9d0]+0x24 = 1
				pair(56, false)
				vel = Vector2.ZERO
				ent = false
			if _wt(dt, 0.33):
				_go(S_D1)
		S_D1:   # 0x82265148: die2 loop; a kirakira every 0.1 s for 1.05 s, then both parts freeze and the statue is shown
			if ent:
				pair(58, true)
				_chip_t = 0.0
				ent = false
			_chip_t += dt
			while _chip_t >= 0.1:
				_chip_t -= 0.1
				_kira()
			if t >= 1.05:
				spr.pause()
				spr2.pause()
				wall1.visible = true
				_go(S_D2)
			else:
				t += dt
		S_D2:   # 0x82265478: wipe + reveal + strips; at 5.5 s the wall breaks
			if ent:
				_se("VX_ASH_OUT")
				_se("SE_BS_ASH_OUT")
				_reveal = -1.0
				_strip_acc = 0.0
				_ia = 0
				_ib = 0
				_grids()
				ent = false
			if t < 3.0:
				_strip_acc += dt
				while _strip_acc >= 0.02:
					_strip_acc -= 0.02
					_strip()
			if _reveal < 4.0:
				_reveal += dt
			if t >= 5.5:   # the exe clock counts from this state's entry
				_break_wall()
				_go(S_D3)
			else:
				t += dt
				_wipe()
		S_D3:
			if ent:
				_se("SE_GM_KABE_KOWARERU")
				ent = false
			if _wt(dt, 1.0):
				_rel_i = 0
				_rel_t = 0.0
				_fade_t = 0.0
				_go(S_D4)
		S_D4:   # 0x82265d68: one cell of 0x821dd7a8 every 0.05 s; after the 34th the clock fades every cell (255 x (1 - t / 3)), removed at 3 s
			if _rel_i < RELEASE.size():
				_rel_t += dt
				while _rel_t >= 0.05 and _rel_i < RELEASE.size():
					_rel_t -= 0.05
					_release_cell(RELEASE[_rel_i])
					_rel_i += 1
			elif _fade_t >= 3.0:
				removed = true
				visible = false
			else:
				_fade_t += dt
				for c in _shards:
					c.n.modulate.a = clampf(1.0 - _fade_t / 3.0, 0.0, 1.0)
	_strip_update(dt)
	_shard_update(dt)
	_chip_update(dt)

func _local(world: Vector2) -> Vector2:
	return world - position

# 0x82265148: effect 0x82233840 (p_asyu anim 4 / 5) at P + (frand(-25, 25), frand(-40, 0)), acceleration (0, -300), life 0.7 s fading, layer 2, depth 15000
func _kira() -> void:
	AsyuFx.kira(self, Vector2(rng.randf_range(-25.0, 25.0), rng.randf_range(-40.0, 0.0)), KIRA_ACC, KIRA_LIFE, WALL_Z + 1, rng)

# 0x82265478 draw (Stage C2): body, cape and statue as 1 x 1 grids. Godot: Sprite2D copies of the frozen frames, cropped by region.
func _grids() -> void:
	_gb = _grid_of(spr, 0)
	_gc = _grid_of(spr2, -1)   # the cape grid draws all its cells (no layer passes in this state)
	_gc.modulate.a = 128.0 / 255.0
	_gb_pos = _gb.position
	_gc_pos = _gc.position
	spr.visible = false
	spr2.visible = false
	cape0.visible = false
	cape1.visible = false

func _grid_of(a: AnimatedSprite2D, z: int) -> Sprite2D:
	var g := Sprite2D.new()
	g.texture = a.sprite_frames.get_frame_texture(a.animation, a.frame)
	g.centered = false
	g.material = spr.material
	g.position = a.position
	g.offset = a.offset
	g.flip_h = a.flip_h
	g.z_index = z
	add_child(g)
	return g

# crop: rows [top k0 .. k1] of the texture stay (top v = k0: the image is cut away, not squashed)
func _crop(g: Sprite2D, base: Vector2, k0: float, k1: float) -> void:
	if g == null or g.texture == null:
		return
	var w := float(g.texture.get_width())
	var h := float(g.texture.get_height())
	var y0 := clampf(k0, 0.0, 1.0) * h
	var y1 := clampf(k1, 0.0, 1.0) * h
	g.region_enabled = true
	g.region_rect = Rect2(0.0, y0, w, maxf(y1 - y0, 0.0))
	g.position = base + Vector2(0.0, y0)
	g.visible = y1 > y0

func _wipe() -> void:
	_crop(_gb, _gb_pos, clampf(t / 3.0, 0.0, 1.0), 1.0)                       # body: 0x821df680 = 1/3
	_crop(_gc, _gc_pos, clampf((t - 1.2) * 0.952381, 0.0, 1.0), 1.0)          # cape: 1.2 .. 2.25 s
	_hold_walls()
	_crop(wall1, wall1.position, 0.0, clampf(_reveal / 3.0, 0.0, 1.0))        # statue revealed from the top, t = 1 .. 4 s

func _statue_pt() -> Vector2:   # the statue object's point (Init: x + facing x 6, y - 20)
	return _home + Vector2(6.0 * float(facing), -20.0)

# 0x82266de8 strip (Stage C4): from her wipe line into the statue in 1 s
func _strip() -> void:
	var tt := t / 3.0
	if _ia < STRIP_ROW_A.size() - 1 and STRIP_ROW_A[_ia][2] < tt:
		_ia += 1
	if _ib < STRIP_ROW_B.size() - 1 and STRIP_ROW_B[_ib][2] < tt:
		_ib += 1
	var k := clampf(1.0 - tt, 0.0, 1.0)
	var wa := rng.randf_range(STRIP_ROW_A[_ia][0], STRIP_ROW_A[_ia][1])
	var wb := rng.randf_range(STRIP_ROW_B[_ib][0], STRIP_ROW_B[_ib][1])
	var a := Vector2(position.x + float(facing) * wa, position.y - 56.0 * k)
	var sp := _statue_pt()
	var sg := 1.0 if wall1.flip_h else -1.0
	var b := Vector2(sp.x + sg * wb, sp.y - 80.0 * k)
	var v0 := Vector2(rng.randf_range(-400.0, 400.0), rng.randf_range(-400.0, 0.0))
	var n := FxSprite.spawn_from(self, AsyuFx.frames(), AsyuFx.material(), 4 if (rng.randi() & 0xff) <= 127 else 5, _local(a), true)
	if n == null:
		return
	n.vel = v0
	n.accel = 2.0 * (b - a - v0)   # 0x821f8940 = 2: pos += v dt, v += a dt lands on B at 1 s
	n.z_as_relative = false
	n.z_index = DrawOrder.layer_depth(5, 15001.001)
	n.set_meta("a", a)
	n.set_meta("b", b)
	n.set_meta("v0", v0)
	_strips.append({"n": n, "t": 0.0, "first": true})

func _strip_update(dt: float) -> void:
	var i := _strips.size() - 1
	while i >= 0:
		var s = _strips[i]
		if not is_instance_valid(s.n):
			_strips.remove_at(i)
			i -= 1
			continue
		if s.first:
			s.first = false
			AsyuFx.ComSpark.spawn(self, s.n.position, DrawOrder.layer_depth(5, 15000.001) - 1)
		s.t += dt
		if s.t >= 1.0:   # life +0x94
			AsyuFx.ComSpark.spawn(self, s.n.position, DrawOrder.layer_depth(5, 15000.001) - 1)
			s.n.queue_free()
			_strips.remove_at(i)
		i -= 1

# 5.5 s (Stage C5): her point moves to the wall point; the cracked wall (frame 2) replaces wall + statue; every cell is registered (0x82247d00) and gets
# a falling chip 0x822673d0 with one smoke puff.
func _break_wall() -> void:
	for g in [_gb, _gc]:
		if g != null:
			g.visible = false
	spr.visible = false
	spr2.visible = false
	wall0.visible = false
	wall1.visible = false
	_wall_pt = _home + Vector2(0.0, 2.0)
	position = _wall_pt
	_hold_walls()
	can_hit = false
	var fr = sf.get_meta("frames")[BREAK_FRAME]
	var parts: Array = fr.get("parts", [])
	for i in parts.size():
		var pt = parts[i]
		var c := _wall_pt + Vector2(float(fr.ox) + float(pt[0]) + float(pt[2]) * 0.5, float(fr.oy) + float(pt[1]) + float(pt[3]) * 0.5)
		var path := "%s/frames/%03d_p%d.png" % [asset_dir, BREAK_FRAME, i]
		var n := Sprite2D.new()
		if ResourceLoader.exists(path):
			n.texture = load(path)
		n.material = spr.material
		n.centered = true
		n.position = _local(c)
		n.z_as_relative = false
		n.z_index = WALL_Z
		add_child(n)
		_shards.append({"n": n, "c": c, "v": Vector2.ZERO, "spin": 0.0, "go": false, "stop": false})
		_chip_at(c)

# 0x822673d0: p_asyu FRAME 3 + rand(0, 3), scale frand(0.3, 0.7), velocity (frand(-20, 20), 0), gravity 350, angle / spin frand(-3, 3); layer 3, depth 15000.035;
# first update one p_com00 smoke {scale frand(0.6, 1) -> frand(0.8, 1.2), life frand(1.8, 2.2), colour 0xdd990090, rise frand(20, 40)}; removed on a solid tile
func _chip_at(c: Vector2) -> void:
	var fid := 3 + rng.randi_range(0, 3)
	var f = sf.get_meta("frames")[fid]
	var s := Sprite2D.new()
	s.texture = load("%s/%s" % [asset_dir, f.png])
	s.material = spr.material
	s.centered = false
	s.offset = Vector2(f.ox, f.oy)
	s.position = _local(c)
	s.scale = Vector2.ONE * rng.randf_range(0.3, 0.7)
	s.rotation = rng.randf_range(-3.0, 3.0)
	s.z_as_relative = false
	s.z_index = DrawOrder.layer_depth(3, 15000.035)
	add_child(s)
	_chips.append({"n": s, "p": c, "v": Vector2(rng.randf_range(-20.0, 20.0), 0.0), "spin": rng.randf_range(-3.0, 3.0), "smoke": true})

func _chip_update(dt: float) -> void:
	var i := _chips.size() - 1
	while i >= 0:
		var c = _chips[i]
		if c.smoke:
			c.smoke = false
			var sm := FxSprite.smoke(self, c.n.position, rng.randf_range(1.8, 2.2), rng.randf_range(0.6, 1.0), rng.randf_range(0.8, 1.2), rng.randf_range(20.0, 40.0), 0x90)
			if sm != null:
				sm.modulate = Color8(0xdd, 0x99, 0x00, 0x90)
				sm.z_as_relative = false
		c.p += c.v * dt
		c.v.y += 350.0 * dt   # 0x821dc8dc
		c.n.rotation += c.spin * dt
		c.n.position = _local(c.p)
		if _solid(c.p):
			c.n.queue_free()
			_chips.remove_at(i)
		i -= 1

func _release_cell(k: int) -> void:
	if k >= _shards.size():
		return
	var s = _shards[k]
	s.go = true
	s.v = Vector2(rng.randf_range(-25.0, 25.0), 0.0)
	s.spin = rng.randf_range(-TAU, TAU)

# generic cell mover 0x82259fe8: pos += v dt, angle += spin dt, a cell stops on a solid tile (bounce 0); released cells fall (vy += 400 dt)
func _shard_update(dt: float) -> void:
	for s in _shards:
		if not s.go or s.stop:
			continue
		s.v.y += 400.0 * dt
		var nc: Vector2 = s.c + s.v * dt
		if _solid(nc):
			s.stop = true
			continue
		s.c = nc
		s.n.rotation = wrapf(s.n.rotation + s.spin * dt, -PI, PI)
		s.n.position = _local(s.c)

func _reset() -> void:
	release_all()
	state = S_WAIT
	ent = true
	can_hit = true
	_sweep = false
	spr.visible = true
	spr2.visible = true
	for arr in [_shards, _chips, _strips]:
		for s in arr:
			if is_instance_valid(s.n):
				s.n.queue_free()
		arr.clear()
	for g in [_gb, _gc]:
		if g != null and is_instance_valid(g):
			g.queue_free()
	_gb = null
	_gc = null
	wall0.visible = true
	wall1.visible = false
	wall1.region_enabled = false
	pair(6, true)

# EnemyAimPoint (AIM-2, aux 0x82260368 via 0x821f8d20): own aim point P + (0, -32) every update.
func aim_point() -> Vector2:
	return position + Vector2(0.0, -32.0)
