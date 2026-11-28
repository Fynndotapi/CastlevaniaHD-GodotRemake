# Headless test: godot --headless --path godot --script res://tests/ui/boss_marker_test.gd
# stages/00_00.md fix 8: the lobby's boss-room marker comes from the stage record words 2 / 3 (stage_bgm.json `marker`), for the base chapters and the DLC ones.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _init() -> void:
	var want := {"00_00": Vector2(406, 97), "00_01": Vector2(274, 197), "00_02": Vector2(239, 251), "00_05": Vector2(416, 130), "00_07": Vector2(273, 127), "00_08": Vector2(57, 116), "00_03": Vector2(96, 352)}
	for id in want:
		_check("%s marker = record words 2 / 3" % id, StageBgm.marker(id) == want[id], str(StageBgm.marker(id)))
	_check("chapter 1 icon point = (406, 97)", SoloLobby.boss_marker(1) == Vector2(406, 97), str(SoloLobby.boss_marker(1)))
	_check("chapter 3 (00_02) has a marker now", SoloLobby.boss_marker(3) == Vector2(239, 251), str(SoloLobby.boss_marker(3)))
	_check("chapter 4 (00_05) = (416, 130)", SoloLobby.boss_marker(4) == Vector2(416, 130), str(SoloLobby.boss_marker(4)))
	_check("chapter 8 (00_03) = (96, 352)", SoloLobby.boss_marker(8) == Vector2(96, 352), str(SoloLobby.boss_marker(8)))
	var inside := true
	for id in ["00_00", "00_01", "00_02", "00_03", "00_04", "00_05", "00_07", "00_08", "00_09", "00_10", "00_11"]:
		var m := StageBgm.marker(id)
		inside = inside and m != Vector2.INF and m.x >= 0 and m.x <= 512 and m.y >= 0 and m.y <= 400
	_check("every stage has a marker inside the 512 x 400 map picture", inside)
	_check("unknown stage: no marker", StageBgm.marker("99_99") == Vector2.INF)
	print("DONE fails=", fails)
	quit(1 if fails else 0)
