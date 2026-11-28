# Headless test: godot --headless --path godot --script res://tests/enemies/dll_part_draw_test.gd
# DLC part record draw fields (docs/DLC_ENEMIES.md "Part record draw fields"): layer +0x18 / depth +0x14 per class -> Godot z, palette row +0x5c ->
# sprite +0x54 shift (shift_all).
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _make(cls: GDScript, dir: String) -> EnemyDllBase:
	var e: EnemyDllBase = cls.new()
	root.add_child(e)
	var jp := dir + "/enemy.json"
	var js = JSON.parse_string(FileAccess.get_file_as_string(jp)) if FileAccess.file_exists(jp) else {}
	e.setup(dir, js if js is Dictionary else {}, null)
	return e

func _init() -> void:
	_check("layer 5 -> FRONT", DrawOrder.layer_depth(5, 25000.0) == DrawOrder.FRONT)
	_check("layer 3 depth 25000 -> in front of players and shots", DrawOrder.layer_depth(3, 25000.0) == DrawOrder.EFFECT_ORTHO and DrawOrder.EFFECT_ORTHO > DrawOrder.SHOT)
	_check("layer 3 depth 10000 -> ENEMY", DrawOrder.layer_depth(3, 10000.0) == DrawOrder.ENEMY)
	_check("layer 3 depth 5000 -> behind the enemies", DrawOrder.layer_depth(3, 5000.0) == DrawOrder.ENEMY_LOW and DrawOrder.ENEMY_LOW < DrawOrder.ENEMY)
	var bat := _make(load("res://enemies/dll_fcbat/enemy_dll_fcbat.gd"), "res://assets/enemies_dlc/02/dll_fcbat/fcbat")
	_check("FCbat: layer 5 (in front of the players)", bat.z_index == DrawOrder.FRONT, str(bat.z_index))
	var anf := _make(load("res://enemies/dll_psanfauglir/enemy_dll_psanfauglir.gd"), "res://assets/enemies_dlc/01/dll_psanfauglir/fenrai")
	var m := anf.spr.material as ShaderMaterial
	_check("PSanfauglir: ENEMY band, palette shift 5 on every pixel", anf.z_index == DrawOrder.ENEMY and m != null and m.get_shader_parameter("palette_offset") == 5 and m.get_shader_parameter("shift_all") == true, str(anf.z_index))
	var hb := _make(load("res://enemies/dll_fuhbsr/enemy_dll_fuhbsr.gd"), "res://assets/enemies_dlc/03/dll_hibashira/hibashira")
	_check("FuHbsr: depth 5000 behind the enemies", hb.z_index == DrawOrder.ENEMY_LOW, str(hb.z_index))
	var gb := _make(load("res://enemies/dll_psgaibon/enemy_dll_psgaibon.gd"), "res://assets/enemies_dlc/01/dll_psgaibon/gyaibo")
	_check("PSgaibon: layer 3 depth 25000", gb.z_index == DrawOrder.EFFECT_ORTHO, str(gb.z_index))
	print("DONE fails=", fails)
	quit(1 if fails else 0)
