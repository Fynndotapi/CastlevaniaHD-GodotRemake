class_name PlayerBodyAnim extends RefCounted
## The player's body animation, advanced on the physics step (the same fixed step that ticks the weapon / attack objects) instead of the
## engine's render-time AnimatedSprite2D advance. The exe advances every object, body anim included, once per game frame with one dt; the
## engine advance used the render delta, so a hitch (or a capped physics catch-up) left the body behind or ahead of the weapon swing.
## The AnimatedSprite2D stays the frame store (frames, offsets, frame_changed, speed_scale as the rate); it is kept paused and this class
## walks it. `speed_scale` keeps its meaning (0 holds, 1.5 = faster). A non-looping anim holds on its last frame at progress 1 (as the engine did).

const EPS := 1e-6   # a whole tick (dt 1/60 x 60 fps) must land on the frame edge, not 0.999999 of it

var spr: AnimatedSprite2D
var playing := false   # the walk is running (the engine's own play flag stays false: the sprite is paused)

func _init(s: AnimatedSprite2D) -> void:
	spr = s

## Starts anim `n`; the anim already running keeps its frame (AnimatedSprite2D.play semantics).
func play(n: StringName) -> void:
	if not (playing and spr.animation == n):
		spr.play(n)
	spr.pause()
	playing = true

## One game frame of `dt` seconds.
func step(dt: float) -> void:
	var sf := spr.sprite_frames
	if not playing or sf == null or not sf.has_animation(spr.animation) or spr.speed_scale <= 0.0:
		return
	var anim := spr.animation
	var last := sf.get_frame_count(anim) - 1
	if last < 0:
		return
	var left := dt * sf.get_animation_speed(anim) * spr.speed_scale   # in frame-duration units
	var frame := spr.frame
	var prog := spr.frame_progress
	var guard := 0
	while left > 0.0 and guard < 64:
		guard += 1
		var d := maxf(sf.get_frame_duration(anim, frame), 0.0001)
		var room := (1.0 - prog) * d
		if left < room - EPS:
			prog += left / d
			break
		left = maxf(left - room, 0.0)
		if frame < last:
			frame += 1
			prog = 0.0
		elif sf.get_animation_loop(anim):
			frame = 0
			prog = 0.0
		else:
			prog = 1.0
			playing = false
			break
	spr.set_frame_and_progress(frame, prog)
