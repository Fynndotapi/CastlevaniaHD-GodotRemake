## Base of Maria's host objects (MARIA.md 2 / 3): the Doves, Qing Long, Zhu Que's birds, Bai Hu, Hymn and its notes. They are shot-base objects (0x82534a18 +
## 0x824823a0, as the Belmont subweapons), so BelmontShot provides the sprite/OPD handling, the per-frame move, the tile probe (slot +0x6c), the solid-object slot
## (+0x90) and the enemy slot (+0x94, empty = the shot pierces). Every Maria object here pierces enemies except the Hymn notes.
class_name MariaShot extends BelmontShot

const MWS := "res://assets/fx/skill/mws/"       # p_mws00.opd: Qing Long (anim 0 RYU), Bai Hu (anim 1 RUN), Zhu Que's bird (anim 3)
const ES := "res://assets/fx/skill/es/"          # p_es00.opd: the Hymn notes (frames 7 / 8 / 9)
const WP := "res://assets/fx/weapon/wp/"         # p_wpa5.opd: the Doves
const DOVES := -1
const HOST_UP := 22.0                            # her host position is 22 px above the feet (body rect y2 = 21, MARIA.md 2): the logged player y is the host position, Godot position = feet
const CAST_DY := 5.5                             # MEASURED (maria_zhu2 +0x190 = feet y + 5.5 in both casts; Hymn notes spawn 16 above it = feet - 10.5): the beast cast point is the HOST position + (0, 5.5) = feet + (0, 5.5 - HOST_UP) (INFERRED: the logs record the host y; before 2026-10-31 it was fed as the feet, so the beasts spawned inside the floor)
const FADE_TIME := 0.2                           # alpha ramp 1275 x t (0xff at 0.2 s), state 2 / 3 -> removed (0x821dfb2c, 0x82103d38)

var state := 0                                   # +0x17c / +0x18c / +0x19c, per class
var life := 0.0                                  # +0x170, the lifetime timer
var fade_t := 0.0                                # +0x174, the fade timer
var snd_t := 0.0                                 # +0x184 / +0x198, the repeating sound timer

## M-F1: the hit flags the exe builds for each Maria shot (0x82533088: owner 0x80000000 | 2, element bits of the record; Doves 0x20, Qing Long 0x200 + 0x20000, Zhu Que 0x20 + 0x20000, Bai Hu 0x400, Hymn notes 0x800 + 0x40).
var exe_flags := 0   # set by each class (_init)

func _ready() -> void:
	set_meta("hit_flags", exe_flags)
	super()

## Stop and fade (the slots +0x6c / +0x90 of Qing Long, Bai Hu and the Zhu Que birds): the hit flag goes off, the speed to 0, the state to the fade.
func stop_and_fade() -> void:
	if state >= 2:
		return
	vel = Vector2.ZERO
	harmful = false
	state = 2

## One frame of the 0.2 s fade (state 2 -> 3 -> 4): the colour alpha falls by 1275 per second, the object is removed at 0.2 s.
func fade_step(dt: float) -> void:
	fade_t += dt
	fade(fade_t, 1275.0)
	if fade_t >= FADE_TIME:
		remove()

## Turns the sprite to its heading and redraws the current frame (the OPD frame is mirrored with `dir`).
func face(d: int) -> void:
	if d == dir:
		return
	dir = d
	if part != "" and frame >= 0:
		set_frame(part, frame)

func _on_solid() -> void:
	stop_and_fade()
