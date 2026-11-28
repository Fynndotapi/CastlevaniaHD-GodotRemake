# Headless test: godot --headless --path godot --script res://tests/ui/hud_bust_test.gd
# Comrade panel portraits (HUD.md "Portrait"): every character's "bust up" frame is drawn at the OPD origin (29, 58) of its panel, scale 2,
# with the frame pivot subtracted (SPRITES.md "Frame pivot"). Alucard, Richter and Maria have a pivot; without it their bust was drawn
# below / right of the frame (V 2026-11-17). Checks that each bust's bottom sits on the origin line and is centred on the portrait.
extends SceneTree

class FakeP extends Node2D:
	var hp := 300.0
	var max_hp := 300.0
	var mp := 50.0
	var max_mp := 50.0
	var dead := false
	var variant := 0
	var bust_dir := ""
	var bust_frame := 0

var fails := 0

func _ok(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + (" " + info if info != "" else ""))
	if not ok:
		fails += 1

func _init() -> void:
	await process_frame
	var ids := ["soma", "alucard", "jonathan", "charlotte", "shanoa", "julius", "maria", "richter", "simon", "yoko"]
	var ps: Array = [FakeP.new()]   # slot 0 = the local player (no panel)
	for id in ids:
		var def: CharacterDef = load("res://characters/%s/%s.tres" % [id, id])
		var p := FakeP.new()
		p.bust_dir = def.sprite_dir
		p.bust_frame = def.bust_frame
		p.set_meta("id", id)
		ps.append(p)
	for p in ps:
		root.add_child(p)
	var h := Hud.create(ps)
	root.add_child(h)
	await process_frame
	h._update_busts()
	for i in range(1, ps.size()):
		var sp: Sprite2D = h._busts[i]
		var id: String = ps[i].get_meta("id")
		if sp.texture == null:
			_ok("%s: bust texture" % id, false)
			continue
		var x0 := Hud.PX + Hud.PS * (i - 1)
		var r := Rect2(sp.position, sp.texture.get_size() * sp.scale)
		var bottom := r.end.y - Hud.PY
		var cx := r.get_center().x - x0
		_ok("%s: bust bottom on the origin line (58 +- 4)" % id, absf(bottom - 58.0) <= 4.0, "bottom %.0f" % bottom)
		_ok("%s: bust centred on the portrait (29 +- 8)" % id, absf(cx - 29.0) <= 8.0, "centre x %.0f" % cx)
	print("hud_bust_test: ", "OK" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails else 0)
