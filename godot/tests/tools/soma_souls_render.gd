# Debug render (not headless): godot --path godot --script res://tests/tools/soma_souls_render.gd -- <out_prefix>
# Soma soul objects with their hit boxes (green outlines), both facings (M2/22 step 12): Bat (p_gs16 anim 2) and Ghost (p_mg13 A_BOR1) every
# few ticks of their anims, the Gergoth beam at level 1 and 9 against a stepped wall (rows of 0x824b2b60). One PNG per soul.
# 2026-11-21 (SO-S0..S14, SO-E1..E6, SO-D1 / D2): phases 3.. cast each new soul from a real SomaSoulAttack host (right facing level 1, left facing level 9, floor at y 150),
# two PNGs per soul (tick 60 / 110), the Persephone vacuum through SomaGuardian, then 5 s of an empty world: the leftover node count is printed (must be 0).
extends SceneTree
var ticks := 0
var world: Node2D
var overlay: Node2D
var shots: Array = []
var out := "user://souls"
var phase := 0
var hosts: Array = []
var casts: Array = []
const CASTS := [["fire_demon", 0x27, false], ["frozen_shade", 0x28, false], ["sea_demon", 7, false], ["man_eating_plant", 0x16, false], ["moldy_corpse", 0x30, false],
	["thunder_demon", 0x15, false], ["glasya", 0x10, false], ["astarte", 0, false], ["harpy", 0x20, false], ["dracula", 3, false], ["malachi", 0xf, false],
	["dullahan", 0x33, false], ["witch", 0x32, false], ["nova", 0x19, false], ["lerajie", 0x31, false], ["yorick", 0x14, false], ["mummy", 0x2c, false],
	["cave_troll", 0x1c, false], ["axe_knight", 8, false], ["amalaric_sniper", 9, false], ["merman", 0x22, false], ["fleaman", 0x1f, false], ["une", 0xd, false], ["specter", 0x1a, false], ["r_axe_man", 0x3d, false], ["kung_fugu", 0x50, false], ["persephone", 0x29, true]]
const FLOOR_Y := 150.0
var final_wait := -1

class Stub extends Node2D:
	var mp := 1.0e9
	var facing := 1
	var dead := false
	var slide_t := -1.0
	func mp_available() -> float:
		return mp
	func spend_mp(c: float) -> void:
		mp -= c
	func target_point() -> Vector2:
		return position + Vector2(0, -20)

class Overlay extends Node2D:
	var shots: Array = []
	var wall: Array = []
	var floor_line := -1.0
	var hosts: Array = []
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		for w in wall:
			draw_rect(w, Color(0.35, 0.35, 0.4))
		if floor_line > 0.0:
			draw_rect(Rect2(0, floor_line, 320, 30), Color(0.3, 0.3, 0.35))
		for h in hosts:
			if is_instance_valid(h):
				for s in (h.shots if h is SomaSoulAttack else []):
					if is_instance_valid(s) and s.has_method("hit_rects"):
						for r in s.hit_rects():
							draw_rect(r, Color(0.2, 1.0, 0.3), false, 1.0)
				for b in h.get("bats") if h.get("bats") != null else []:
					if is_instance_valid(b):
						for r in b.hit_rects():
							draw_rect(r, Color(0.2, 1.0, 0.3), false, 1.0)
		for s in shots:
			if is_instance_valid(s):
				for r in s.hit_rects():
					draw_rect(r, Color(0.2, 1.0, 0.3), false, 1.0)
				draw_circle(s.position, 1.5, Color(1, 0.2, 0.2))

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	root.size = Vector2i(640, 360)
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.08, 0.12)
	bg.size = Vector2(640, 360)
	root.add_child(bg)
	world = Node2D.new()
	world.scale = Vector2(2, 2)
	world.z_index = 60   # the objects draw at negative DrawOrder layers (tongue -19): keep them above the background rect
	root.add_child(world)
	overlay = Overlay.new()
	world.add_child(overlay)
	_start(0)

func _clear_hosts() -> void:
	for h in hosts:
		if is_instance_valid(h):
			for s in h.get("shots") if h.get("shots") != null else []:
				if is_instance_valid(s):
					s.queue_free()
			for b in h.get("bats") if h.get("bats") != null else []:
				if is_instance_valid(b):
					b.queue_free()
			h.queue_free()
	for c in world.get_children():
		if c != overlay:
			c.queue_free()
	hosts = []
	overlay.hosts = hosts
	overlay.floor_line = -1.0

func _floor(p: Vector2) -> bool:
	return p.y >= FLOOR_Y

# Phase >= 3: one soul, two hosts (Soma right at x 100 level 1, Soma left at x 220 level 9).
func _start_cast(p: int) -> void:
	_clear_hosts()
	var c: Array = CASTS[p - 3]
	var li: int = c[1]
	var id := int(SomaSouls.table()[li].id) if li < ItemCatalog.base_count(ItemDef.KIND_SOUL) else SomaSouls.DLC_KEY + li
	overlay.floor_line = FLOOR_Y
	for k in 2:
		var st := Stub.new()
		st.position = Vector2(100 if k == 0 else 220, FLOOR_Y)
		st.facing = 1 if k == 0 else -1
		world.add_child(st)
		var level := 1 if k == 0 else 9
		if c[2]:
			var so := SomaSouls.new()
			so.absorbed[id] = level
			so.equip_guardian(id)
			var g := SomaGuardian.new()
			world.add_child(g)
			g.setup(st, world, so)
			g.set_physics_process(false)
			g.frame(1.0 / 60.0, true)
			hosts.append(g)
		else:
			var atk := SomaSoulAttack.new()
			world.add_child(atk)
			atk.setup(st, world, [], null)
			atk.souls.absorbed[id] = level
			atk.souls.bullet = [id, 0, 0, 0]
			atk.request(0)
			hosts.append(atk)
	overlay.hosts = hosts
	world.move_child(overlay, world.get_child_count() - 1)

func _clear() -> void:
	for s in shots:
		if is_instance_valid(s):
			s.queue_free()
	shots = []
	overlay.shots = shots
	overlay.wall = []

# 0: bats (right / left), 1: ghosts (right / left), 2: Gergoth beam L1 right + L9 left with a stepped wall
func _start(p: int) -> void:
	phase = p
	ticks = 0
	if p >= 3:
		_start_cast(p)
		return
	_clear()
	match p:
		0, 1:
			for i in 4:
				var s: Node2D = SomaSoulBat.new() if p == 0 else SomaSoulGhost.new()
				world.add_child(s)
				s.setup_bat(1, 1, 1, 10.0, Vector2.ZERO)
				s.position = Vector2(40 + i * 70, 50) if i < 2 else Vector2(40 + (i - 2) * 70, 120)
				if s.spr == null:
					s._ready()   # first phase starts inside _init, before _ready
				s.alpha = 255.0
				s.set_physics_process(false)
				s.mirror = i % 2 == 1
				s._place_spr()
				s.spr.speed_scale = 0.0
				shots.append(s)
		2:
			var wall := [Rect2(250, 0, 70, 180), Rect2(200, 70, 50, 110), Rect2(0, 0, 40, 180)]
			overlay.wall = wall
			var solid := func(q: Vector2) -> bool:
				for w in wall:
					if w.has_point(q):
						return true
				return false
			for k in 2:
				var g := SomaSoulGergoth.new()
				world.add_child(g)
				g.setup_soul(1 if k == 0 else 9, 1 if k == 0 else -1, 10.0)
				g.is_solid = solid
				g.position = Vector2(80, 70) if k == 0 else Vector2(180, 130)
				g.set_physics_process(false)
				g.state = 4
				g.width = g.width_max
				g.step(1.0 / 60.0)
				shots.append(g)
	overlay.shots = shots
	world.move_child(overlay, world.get_child_count() - 1)

func _physics_process(_d: float) -> bool:
	ticks += 1
	if phase >= 3:
		return _cast_tick()
	if phase < 2 and ticks % 8 == 0:
		for s in shots:
			var n: int = s.spr.sprite_frames.get_frame_count(s.spr.animation)
			s.spr.frame = (s.spr.frame + 1) % n
			s._place_spr()
	if ticks == 30 or (phase < 2 and ticks == 62):
		var name: String = ["bat", "ghost", "gergoth"][phase]
		root.get_texture().get_image().save_png("%s_%s_%d.png" % [out, name, ticks])
	if ticks >= 64:
		if phase == 2:
			_clear()
			_start(3)
			return false
		_start(phase + 1)
	return false

func _cast_tick() -> bool:
	if final_wait >= 0:
		final_wait += 1
		for h in hosts:
			if is_instance_valid(h) and h is SomaGuardian:
				h.frame(1.0 / 60.0, false)
		if final_wait == 300:
			root.get_texture().get_image().save_png("%s_after_5s.png" % out)
			for h in hosts:
				if is_instance_valid(h):
					h.queue_free()   # the hosts live with the player in the game; only the objects they made are counted
			var left := world.get_children().filter(func(n): return n != overlay and is_instance_valid(n) and not n.is_queued_for_deletion())
			print("render: nodes left after 5 s with nobody casting: ", left.size())
			for n in left:
				print("  leftover ", n)
			return true
		return false
	for h in hosts:
		if is_instance_valid(h) and h is SomaSoulAttack:
			for sh in h.shots:
				if is_instance_valid(sh) and "is_solid" in sh and not sh.is_solid.is_valid():
					sh.is_solid = _floor
		if is_instance_valid(h) and h is SomaGuardian:
			h.frame(1.0 / 60.0, false)
	var name: String = CASTS[phase - 3][0]
	if ticks == 22 or ticks == 60 or ticks == 110:
		root.get_texture().get_image().save_png("%s_%s_%d.png" % [out, name, ticks])
	if ticks >= 120:
		if phase - 3 == CASTS.size() - 1:
			# the casters leave: everything must free itself (the guardian toggles off first); then 5 s of nothing
			for h in hosts:
				if is_instance_valid(h):
					if h is SomaGuardian:
						h.frame(1.0 / 60.0, true)
					h.player.queue_free()
			final_wait = 0
			return false
		_start(phase + 1)
	return false
