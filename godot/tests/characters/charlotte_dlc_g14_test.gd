# Headless: tools_ext/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path godot --script res://tests/characters/charlotte_dlc_g14_test.gd
# SO-G14 (soma.md): Charlotte's DLC shots: the index-0 child keeps the cast's re-hit key, every other child shares one key per caster (the companion shot), and a guard / contact ends
# only the touching child.
extends SceneTree
var fails := 0
const DT := 1.0 / 60.0

func _check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + " " + info)
	if not ok:
		fails += 1

var handed: Array = []
func _hand(n: Node2D) -> void:
	handed.append(n)
	root.add_child(n)

func _init() -> void:
	await process_frame
	# R. Summon Skeleton level 9: the index-0 bone is the cast object's, the other bones belong to the companion with the shared key
	handed.clear()
	var w := Node2D.new()
	root.add_child(w)
	var sk := CharlotteDlcShot.make_skeleton(1, 10.0, Vector2(300, 300), 8, Callable(self, "_hand"))
	sk.set_meta("hit_flags", 0x80000042)
	sk.set_meta("knock_speed", 150.0)
	sk.set_meta("rehit_time", 18.0 / 59.94)
	sk.set_meta("rehit_key", 5)   # the cast's key (slot + 2)
	w.add_child(sk)
	for i in 70:
		sk.step(DT)
	_check("G14 the companion shot is handed to the host", handed.size() == 1 and handed[0] is CharlotteDlcShot.Kids)
	var kids: CharlotteDlcShot.Kids = handed[0]
	_check("G14 the companion has the shared key (slot kind 0) and keeps the row re-hit", kids.get_meta("rehit_key") == 2 and kids.has_meta("rehit_fixed") and absf(float(kids.get_meta("rehit_time")) - 18.0 / 59.94) < 1e-6)
	_check("G14 the cast object keeps the cast's key 5", sk.get_meta("rehit_key") == 5)
	_check("G14 5 bones: 1 region on the cast object, 4 on the companion", sk.bones.size() == 5 and sk.hit_rects().size() == 1 and kids.hit_rects().size() == 4, "%d / %d" % [sk.hit_rects().size(), kids.hit_rects().size()])
	# a second cast's children use the same key: the same entry as the first cast's children
	var sk2 := CharlotteDlcShot.make_skeleton(1, 10.0, Vector2(300, 300), 8, Callable(self, "_hand"))
	w.add_child(sk2)
	for i in 5:
		sk2.step(DT)
	_check("G14 a second cast's children use the same shared key", handed.size() == 2 and handed[1].get_meta("rehit_key") == kids.get_meta("rehit_key"))
	# a guard region touched by one fireball ends that fireball only
	handed.clear()
	var fb := CharlotteDlcShot.make_fireball(1, 10.0, Vector2(300, 300), 8, Callable(self, "_hand"))
	w.add_child(fb)
	for i in 45:
		await physics_frame
	var fk: CharlotteDlcShot.Kids = handed[0] if handed.size() > 0 else null
	var live0 := fb.fireballs.filter(func(f) -> bool: return is_instance_valid(f) and not f.dead and f.harmful).size()
	_check("G14 9 fireballs... level 9 = 5 live fireballs", fb.fireballs.size() == 5 and live0 == 5, "live %d" % live0)
	if fk != null and fb.fireballs.size() == 5:
		var target: DllShotFireball = fb.fireballs[3]
		var r: Rect2 = target.hit_rects()[0]
		fk.set_meta("guard_shape", Rect2(r.get_center(), Vector2(1, 1)))   # touches only this fireball
		fk._on_solid()
		var live1 := fb.fireballs.filter(func(f) -> bool: return is_instance_valid(f) and not f.dead and f.harmful)
		var ended: bool = not (is_instance_valid(target) and not target.dead and target.harmful)
		_check("G14 a guard touched by one fireball ends that fireball only", ended and live1.size() == 4, "live %d" % live1.size())
	print("charlotte_dlc_g14_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(fails)
