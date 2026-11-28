# Headless test: godot --headless --path godot --script res://tests/enemies/chapter2_sprites_test.gd   (docs/CHAPTER2_ENEMIES.md, roadmap M4/08)
# Every sprite set used by a stage 00_01 enemy class (normal set plus the extra Hard classes sedm, disk00, troop) loads through OpdLoader (frames and anims > 0) and has no fully
# transparent frame (the "sheet not found" bake failure, see bone_pillar_test.gd). ent00 and troop are skeleton (jnt2) animated: no anims, skeleton.json instead.
extends SceneTree
var fails := 0
const SETS := ["boss_puppet", "sf_une", "ent00", "ya_skl", "maze", "wdrag", "honeb", "oferia", "matan0", "pros", "axe_am", "fu_he", "boosk", "succ", "sakyu", "imp", "grasha", "sf_bor", "sedm00", "disk00", "troop"]
const JNT2 := ["ent00", "troop"]

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	for id: String in SETS:
		var dir: String = "res://assets/enemies/" + id
		var data = JSON.parse_string(FileAccess.get_file_as_string(dir + "/object.json"))
		_check(id + " object.json", data != null)
		if data == null: continue
		var nf: int = data.frames.size()
		var na: int = data.anims.size()
		_check(id + " frames > 0", nf > 0, str(nf))
		if id in JNT2:
			_check(id + " skeleton.json (jnt2, no OPD anims)", FileAccess.file_exists(dir + "/skeleton.json"))
		else:
			_check(id + " anims > 0", na > 0, str(na))
			var sf := OpdLoader.load_object(dir)
			_check(id + " OpdLoader anims", sf.get_animation_names().size() == na, str(sf.get_animation_names().size()))
		_check(id + " palette", FileAccess.file_exists(dir + "/palette.png"))
		var blank := []
		var pngs := 0
		for i in nf:
			var f = data.frames[i]
			if f.png == null: continue
			pngs += 1
			var img: Image = Image.load_from_file(ProjectSettings.globalize_path(dir + "/" + f.png))
			var any := false
			if img != null:
				for y in img.get_height():
					for x in img.get_width():
						if img.get_pixel(x, y).a > 0.0:
							any = true
							break
					if any: break
			if not any: blank.append(i)
		_check(id + " no blank frames", blank.is_empty() and pngs > 0, "%d png, blank %s" % [pngs, str(blank.slice(0, 12))])
	print("FAILS ", fails)
	quit(1 if fails > 0 else 0)
