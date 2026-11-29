# Headless test: godot --headless --path godot --script res://tests/coop/skeleton_sprite_sync_test.gd
# V 2026-11-29 (co-op, Richter): the skeleton was drawn sunk into the floor on its own screen and stayed Richter on the other console.
# 1. skl_pl frames keep their offsets (pivot at SkeletonForm.SKL_ORIGIN): the visible bottom of the rest frame sits on the feet for every character.
# 2. The remap comes from the character's own animmap (Richter's walk anim -> skl_pl walk).
# 3. A remote copy follows the PLAYER packet's skeleton bit (NetSession.STATUS_SKELETON): skl_pl sprite on, character sprite back on revive;
#    the copy's bone throw does not read this console's pad.
extends SceneTree
var fails := 0

func _check(name: String, ok: bool, info := "") -> void:
	if not ok: fails += 1
	print("PASS " if ok else "FAIL ", name, " ", info)

func _mk(def_path: String) -> Player:
	var p := Player.new()
	p.def = load(def_path) as CharacterDef
	root.add_child(p)
	p.process_mode = Node.PROCESS_MODE_DISABLED   # no stage here
	return p

func _feet_gap(p: Player) -> float:   # visible bottom of the shown frame minus the feet (0 = on the floor)
	var tex := p.spr.sprite_frames.get_frame_texture(p.spr.animation, p.spr.frame)
	var used := tex.get_image().get_used_rect()
	return p.spr.position.y + used.end.y

func _initialize() -> void:
	var pre := [_mk("res://characters/soma/soma.tres"), _mk("res://characters/richter/richter.tres")]
	var ric := _mk("res://characters/richter/richter.tres")
	var me := _mk("res://characters/soma/soma.tres")
	var copy := _mk("res://characters/richter/richter.tres")
	await process_frame   # Player._ready loads the character sprite
	for path in ["res://characters/soma/soma.tres", "res://characters/richter/richter.tres"]:
		var p: Player = pre[0] if path.contains("soma") else pre[1]
		SkeletonForm.become(p)
		p.spr.animation = &"a%03d" % SkeletonForm.A_REST
		p.spr.frame = 0
		p._place_sprite()
		var g := _feet_gap(p)
		_check("%s skeleton rest frame bottom on the feet (|gap| <= 2)" % p.def.key, absf(g) <= 2.0, str(g))
	var m: Array = CharacterDef.animmap().get("Richter", {}).get("map", [])
	var walk_opd := "a%03d" % int(m[9][0]) if m.size() > 9 and m[9] != null else ""
	var remap := SkeletonForm.remap_for(ric.spr.sprite_frames, "Richter")
	_check("Richter DLL anim 9 (walk) -> skl_pl walk", walk_opd != "" and remap.get(walk_opd, "") == "a%03d" % SkeletonForm.A_WALK, "%s -> %s" % [walk_opd, remap.get(walk_opd, "")])
	# copy over the network
	copy.use_script = true
	var own_frames := copy.spr.sprite_frames
	var ns := NetSession.new()
	ns.players = [me, copy]
	ns.local_slot = 0
	var rest := "a%03d" % SkeletonForm.A_REST
	var msg := [NetSession.PLAYER, 1, 100.0, 200.0, rest, 0, 1, 80.0, 100.0, false, 10.0, 10.0, NetSession.STATUS_SKELETON | NetSession.STATUS_GROUND]
	ns._apply_player(msg)
	_check("skeleton bit: copy becomes a skeleton", SkeletonForm.is_skeleton(copy))
	_check("copy draws skl_pl", own_frames != null and copy.spr.sprite_frames != own_frames and String(copy.spr.animation) == rest)
	_check("copy keeps the sent HP (80), not the skeleton's 100", copy.hp == 80.0, str(copy.hp))
	var t = copy.get_meta("skel_throw", null)
	_check("copy's bone throw reads no pad", t != null and not t.is_physics_processing())
	msg[12] = NetSession.STATUS_GROUND
	msg[4] = "a000"
	msg[7] = 300.0; msg[8] = 300.0
	ns._apply_player(msg)
	_check("bit cleared: copy revived with its own sprite", not SkeletonForm.is_skeleton(copy) and copy.spr.sprite_frames == own_frames)
	_check("revived copy HP from the packet", copy.hp == 300.0, str(copy.hp))
	print("FAILS: ", fails)
	quit(1 if fails > 0 else 0)
