# Debug render (not headless): godot --path godot --script res://tests/tools/lvl2_enemies_render.gd -- <out_prefix> [stage id] [names,...]
# Cross-check harness (docs/roadmap/M4/CROSSCHECK_LVL2.md): loads a stage's set.dat content on a gray background (no map art),
# then for each enemy class in turn shows only its first instance, puts a stand-in target 110 px in front of it, and saves
# <prefix>_<name>_<moment>.png at: idle, awake (target close), attack, then killed + 0.3 / 1.5 / 5 s (death look, nothing left over).
extends SceneTree
const DEFAULT := ["sf_une", "syoku", "ent", "maze", "wdrag", "oferia", "matan0", "pros", "fu_he", "succ", "sakyu", "imp", "grasha"]
# frame -> moment name; the kill happens at frame KILL_AT
const MOMENTS := {20: "0idle", 110: "1awake", 260: "2attack", 420: "3attack"}
const KILL_AT := 430
const AFTER := {448: "4dead03", 520: "5dead15", 730: "6dead50"}
var END := 735
var extra := {}   # env RENDER_EXTRA="frame:name,frame:name" adds moments (kill at 430; 60 frames = 1 s); END grows to the last one
var so: StageObjects
var cam := Camera2D.new()
var tgt := Node2D.new()
var names: Array = []
var pre := "user://lvl2"
var idx := -1
var f := 0
var cur: EnemyBase = null

func _init() -> void:
	SePlayer.enabled = false
	for e in OS.get_environment("RENDER_EXTRA").split(",", false):
		var kv := e.split(":")
		if kv.size() == 2:
			extra[int(kv[0])] = kv[1]
			END = maxi(END, int(kv[0]) + 5)
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: pre = a[0]
	var sid: String = a[1] if a.size() > 1 else "00_01"
	names = a[2].split(",") if a.size() > 2 else DEFAULT
	StageObjects.EMPTY_STAGES = []
	var bg := ColorRect.new()
	bg.color = Color(0.5, 0.5, 0.5)
	bg.size = Vector2(40000, 40000)
	bg.position = Vector2(-20000, -20000)
	bg.z_index = -4000
	root.add_child(bg)
	var hit := StageHit.load_bin("res://assets/stage%s/stage%s_hit.bin" % [sid, sid])
	root.add_child(tgt)
	var mark := ColorRect.new()   # the stand-in target: a 16 x 40 box with its feet on tgt
	mark.color = Color(0.2, 0.4, 1.0, 0.6)
	mark.size = Vector2(16, 40)
	mark.position = Vector2(-8, -40)
	tgt.add_child(mark)
	so = StageObjects.new()
	root.add_child(so)
	so.setup(hit, sid, [tgt])
	root.add_child(cam)

	_next()

func _next() -> void:
	idx += 1
	f = 0
	cur = null
	while idx < names.size():
		var scr = StageObjects.STATIC_CLASSES.get(names[idx])
		for e in so.static_enemies:
			if cur == null and e.get_script() == scr and is_instance_valid(e):
				cur = e
		if cur != null: break
		print("no instance: ", names[idx])
		idx += 1
	for e in so.static_enemies:
		if not is_instance_valid(e): continue
		var on: bool = e == cur
		e.visible = on
		e.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if cur != null:
		tgt.position = cur.position + Vector2(400 * cur.facing, -2000)   # far away first
		cam.position = cur.position + Vector2(0, -60)

func _physics_process(_d: float) -> bool:
	if idx >= names.size():
		return true
	f += 1
	if not cam.is_current(): cam.make_current()
	if is_instance_valid(cur) and not cur.removed and f < KILL_AT:
		cam.position = cur.position + Vector2(0, -60)
		if f >= 60:   # target in front of it, on its feet line
			tgt.position = cur.position + Vector2(110 * cur.facing, 0)
	if f == KILL_AT and is_instance_valid(cur) and cur.hp > 0.0:
		cur.kill()
	var m = MOMENTS.get(f, AFTER.get(f, extra.get(f, "")))
	if m != "":
		var st = cur.state if is_instance_valid(cur) else -1
		print(names[idx], " ", m, " state=", st, " pos=", cur.position if is_instance_valid(cur) else Vector2.ZERO, " shots=", so.bones.size())
		root.get_texture().get_image().save_png("%s_%s_%s.png" % [pre, names[idx], m])
	if f >= END:
		_next()
	return false
