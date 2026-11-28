# Headless test: godot --headless --path godot --script res://tests/characters/warp_pose_test.gd
# DLL vt+0x268 = the two warp-painting pose frames of each character (host 0x8244a1c0 -> warpFrame 0x823abb58; roadmap M2/23 step 11).
extends SceneTree
var fails := 0
const WANT := {1: Vector2i(0x17b, 0x168), 2: Vector2i(0xb7, 0xa5), 3: Vector2i(0x17e, 0xf6), 6: Vector2i(0x31, 0x109), 7: Vector2i(0x1c, 0x44),
	8: Vector2i(0x52, 0x62), 9: Vector2i(0x14, 0x25), 4: Vector2i(0x66, 0xad), 5: Vector2i(0x21, 0x22), 10: Vector2i(7, 0xf), 11: Vector2i(0x1a, 0x44)}

func _init() -> void:
	for cid in CharacterRegistry.KITS.keys():
		var def: CharacterDef = CharacterRegistry.kit(cid).player_def()
		var want: Vector2i = WANT.get(def.char_id, Vector2i(-1, -1))
		_eq("%s warp frames (vt+0x268 idx 0 / 1)" % def.key, Vector2i(def.warp_frame(false), def.warp_frame(true)), want)
		var f := FileAccess.open(def.sprite_dir + "/object.json", FileAccess.READ)
		var n: int = (JSON.parse_string(f.get_as_text()) as Dictionary).get("frames", []).size() if f != null else 0
		_eq("%s warp frames inside the sprite set (%d frames)" % [def.key, n], want.x < n and want.y < n, true)
	var soma: CharacterDef = CharacterRegistry.kit(CharacterRegistry.SOMA).player_def()
	_eq("skeleton form (vt+0xa8): 0x1e / 0x15", [soma.warp_frame(false, true), soma.warp_frame(true, true)], [0x1e, 0x15])
	print("DONE fails=", fails)
	quit(1 if fails > 0 else 0)

func _eq(name: String, got, want) -> void:
	if got != want:
		fails += 1
		print("FAIL ", name, ": got ", got, " want ", want)
	else:
		print("PASS ", name)
