# A DLL / soul shot's afterimage trail (SO-G6, DLC_ENEMIES.md "Afterimage trails of a DLL shot"): the shared AfterimageTrail driven the way the shell drives it. The shell draw
# slot records one sample per update from the record's LAST state (point, frame / anim, flip, angle); the DLL's "move" request only edits that state, so between moves the
# trail keeps sampling the last point. `release()` = stop() (ghosts drawn until they expire, then the node frees itself); freeing the host frees the node at once (shell
# teardown 0x8248f758). Frame / anim records both come out as "the sprite's current frame at the move": ghosts show the older sample's frame. Colour default 0xffffff40.
# The host calls `tick(dt)` once per update (the trail does not run on its own clock, so headless tests stay deterministic).
class_name SoulTrail extends AfterimageTrail
var _have := false
var _at := Vector2.ZERO
var _rot := 0.0

## Makes the trail as a child of `host` (drawn just below it) from the host sprite's material.
static func make(host: Node2D, spr: Sprite2D, p_life: float, p_scale0: float, p_interval: float, col := Color8(255, 255, 255, 0x40)) -> SoulTrail:
	var t := SoulTrail.new()
	t.colour = col
	t.material = spr.material if spr != null else null
	t.z_index = -1
	t.free_when_done = true
	t.start(p_life, p_scale0, p_interval)
	t.set_process(false)
	host.add_child(t)
	return t

## The move request: the sprite's current point, frame, flip and angle become the record's state.
func move(spr: Sprite2D) -> void:
	if spr == null or spr.texture == null:
		return
	set_frame_source(spr.texture, spr.offset, spr.flip_h, spr.flip_v)
	_at = spr.global_position
	_rot = spr.global_rotation
	_have = true

func tick(dt: float) -> void:
	if shown and _have:
		record_frame(_at, _rot)
	_process(dt)
