# Debug render (not headless): godot --path godot --script res://tests/tools/soma_souls_b2_render.gd -- <out_prefix>
# Soma souls batch 2 (SO-B2-1..11): every soul on two hosts at once (Soma right at x 150 facing right, Soma left at x 490 facing left), hit boxes as green outlines,
# PNGs at fixed ticks per soul (<prefix>_<soul>_<tick>.png), then 5 s of an empty world: the leftover node count is printed (must be 0; the Gunman trail and the Beelzebub
# fly legitimately finish inside that time). Final Guard and the Puppet Master swap use a stand-in drawn by their own classes (no player sprite).
extends SceneTree
var out := "user://b2"
var world: Node2D
var overlay: Node2D
var hosts: Array = []
var stubs: Array = []
var extra: Array = []
var scene := 0
var ticks := 0
var final_wait := -1
const FLOOR_Y := 300.0
const SCENES := [
	["gurkha", 0x11, false, [14, 30, 45, 62, 90]],
	["gunman", 0x18, false, [5, 10, 14, 20, 30]],
	["brauner", 5, true, [40, 90, 130, 170, 260]],
	["buer", 0x25, true, [10, 35, 60, 90, 125]],
	["white_dragon", 0x2b, true, [30, 70, 110, 140, 200]],
	["final_guard", -1, false, [10, 30, 60, 100]],
	["legion", 6, false, [10, 25, 45, 70]],
	["beelzebub", 0x3b, false, [14, 24, 40, 70, 130]],
	["death", 2, true, [70, 140, 230, 330]],
]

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
	func _draw() -> void:
		draw_rect(Rect2(-8, -40, 16, 40), Color(0.4, 0.5, 1.0, 0.5))

class Foe extends Node2D:
	var hp := 1.0e9
	var removed := false
	var got := 0
	func hurt_boxes() -> Array:
		return [Rect2(position + Vector2(-8, -40), Vector2(16, 40))]
	func receive_hit(power: float, _flags := 0) -> float:
		got += 1
		return power
	func _draw() -> void:
		draw_rect(Rect2(-8, -40, 16, 40), Color(0.9, 0.3, 0.3, 0.6))

class Overlay extends Node2D:
	var main: SceneTree
	var hosts: Array = []
	var line := FLOOR_Y
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		draw_rect(Rect2(0, line, 640, 30), Color(0.3, 0.3, 0.35))
		for h in hosts:
			if not is_instance_valid(h):
				continue
			var lists: Array = []
			if h is SomaSoulAttack:
				lists.append(h.shots)
			if h is SomaGuardian:
				lists.append(h.bats)
			for l in lists:
				for s in l:
					if is_instance_valid(s) and s.has_method("hit_rects"):
						for r in s.hit_rects():
							if r is Rect2:
								draw_rect(r, Color(0.2, 1.0, 0.3), false, 1.0)
		for c in get_parent().get_children():
			if c is SomaSoulBeelFly and is_instance_valid(c):
				draw_rect(c.box_rect(), Color(1.0, 0.8, 0.2), false, 1.0)
			if c is SomaSoulFinalGuard and is_instance_valid(c):
				draw_rect(c.guard_rect(), Color(0.2, 0.8, 1.0), false, 1.0)
			if c is SomaSoulBrauner and is_instance_valid(c):
				for r in c.blob_rects():
					draw_rect(r, Color(0.2, 1.0, 0.3), false, 1.0)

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
	world.z_index = 60
	root.add_child(world)
	overlay = Overlay.new()
	world.add_child(overlay)
	_start(0)

func _clear() -> void:
	for c in world.get_children():
		if c != overlay:
			c.queue_free()
	hosts = []
	stubs = []
	extra = []
	overlay.hosts = hosts

func _key(li: int) -> int:
	return int(SomaSouls.table()[li].id) if li < ItemCatalog.base_count(ItemDef.KIND_SOUL) else SomaSouls.DLC_KEY + li

func _start(i: int) -> void:
	scene = i
	ticks = 0
	_clear()
	var s: Array = SCENES[i]
	var li: int = s[1]
	for k in 2:
		var st := Stub.new()
		st.position = Vector2(150 if k == 0 else 490, FLOOR_Y)
		st.facing = 1 if k == 0 else -1
		world.add_child(st)
		stubs.append(st)
		var level := 1 if k == 0 else 9
		if s[0] == "final_guard":
			var fg := SomaSoulFinalGuard.new()
			fg.body_centre = st.target_point
			fg.facing = func() -> int: return st.facing
			var foe := Foe.new()
			foe.position = st.position + Vector2(st.facing * 20, 0)
			world.add_child(foe)
			fg.targets = func() -> Array: return [foe]
			world.add_child(fg)
			hosts.append(fg)
			continue
		var id := _key(li)
		if s[2]:
			var so := SomaSouls.new()
			so.absorbed[id] = level
			so.guardian = id
			var g := SomaGuardian.new()
			world.add_child(g)
			g.setup(st, world, so)
			g.set_physics_process(false)
			g.stage = null
			if s[0] == "death":
				var foe2 := Foe.new()
				foe2.position = st.position + Vector2(st.facing * 150, 0)
				world.add_child(foe2)
				g.enemies = [foe2]
			g.frame(1.0 / 60.0, true)
			hosts.append(g)
		else:
			var atk := SomaSoulAttack.new()
			world.add_child(atk)
			atk.setup(st, world, [], null)
			atk.souls.absorbed[id] = level
			atk.souls.bullet = [id, 0, 0, 0]
			if s[0] == "gunman" or s[0] == "gurkha":
				var foe3 := Foe.new()
				foe3.position = st.position + Vector2(st.facing * (230 if s[0] == "gunman" else 100), 0)
				world.add_child(foe3)
				atk.enemies = [foe3]
			atk.request(0)
			hosts.append(atk)
	overlay.hosts = hosts
	world.move_child(overlay, world.get_child_count() - 1)

func _physics_process(_d: float) -> bool:
	var dt := 1.0 / 60.0
	if final_wait >= 0:
		final_wait += 1
		if final_wait == 300:
			root.get_texture().get_image().save_png("%s_after_5s.png" % out)
			for h in hosts:
				if is_instance_valid(h):
					h.queue_free()
			var left := world.get_children().filter(func(n): return n != overlay and n is not Stub and n is not Foe and is_instance_valid(n) and not n.is_queued_for_deletion())
			print("render: nodes left after 5 s with nobody casting: ", left.size())
			for n in left:
				print("  leftover ", n)
			return true
		return false
	ticks += 1
	var s: Array = SCENES[scene]
	var name: String = s[0]
	for h in hosts:
		if not is_instance_valid(h):
			continue
		if h is SomaSoulAttack:
			h._physics_process(dt)
			for sh in h.shots:
				if is_instance_valid(sh):
					if sh.has_method("step"):
						sh.step(dt)
		if h is SomaGuardian:
			_drive_guardian(name, h, stubs[hosts.find(h)])
		if h is SomaSoulFinalGuard:
			h.step(dt)
	# Beelzebub flies and the Gunman trail run themselves in the world
	if ticks in s[3]:
		root.get_texture().get_image().save_png("%s_%s_%d.png" % [out, name, ticks])
	if ticks >= s[3][-1] + 2:
		if scene + 1 < SCENES.size():
			_start(scene + 1)
		else:
			_clear_for_wait()
	return false

func _clear_for_wait() -> void:
	# keep the world, but stop every host so only the objects they made remain
	for h in hosts:
		if is_instance_valid(h):
			if h is SomaGuardian:
				h.free()
			else:
				h.queue_free()
	hosts = []
	for st in stubs:
		if is_instance_valid(st):
			st.queue_free()
	final_wait = 0

# Brauner: a figure-8 stroke, released mid-way; White Dragon: a bite at tick 85, release at 150; Buer: turn at 45, release at 95; Death: plain.
func _drive_guardian(name: String, g: SomaGuardian, st: Stub) -> void:
	var dt := 1.0 / 60.0
	var press := false
	match name:
		"brauner":
			var u := float(ticks) / 60.0 * 2.5
			var cx := 150.0 if st.facing > 0 else 490.0
			st.position = Vector2(cx + 60.0 * sin(u), FLOOR_Y - 60.0 - 30.0 * sin(2.0 * u))
			press = ticks == 110
		"buer":
			if ticks == 45:
				st.facing = -st.facing
			press = ticks == 95
		"white_dragon":
			if ticks == 85:
				st.set_meta("weapon_attack_started", true)
			press = ticks == 150
		"death":
			press = ticks == 300
	g.frame(dt, press)
