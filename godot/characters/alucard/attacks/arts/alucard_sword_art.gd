## Weapon art row 6, Alucard Sword phantom dash slash (docs/attacks/art/weapon-art-alucard.md "Row 6", ctor 0x82555d10, start 0x82556258, update 0x82556758, boxes 0x825571f8; WA-AL06a / b):
## part 0 = p_aru_00 (the double, OPD anim 0x12, then 0x36, then 0x13), part 1 = P_ARSW00 anim 3 (the sword), both drawn with their frame pivot. Phase 0 (0.3 s): the double dashes forward
## (offset 853.333 f px/s braked to 0 at 0.3 s = 128 f); phase 1 (0.29 s): body anim 0x36, sword shown, both anims at SPEED 2.0 (part vt+0xec `0x8225d170` = the sprite anim rate
## +0x20 that the anim clock 0x823d3330 multiplies dt by; corrected 2026-11-19, it was read as a scale): the sword slashes twice (SE 0x1d at 0.07 s and 0.215 s), drawn and boxed at 1x;
## the BOXES are the OPD frame boxes of both parts, offset by the sword part's position; phase 2 (0.3 s): back to the owner (anim 0x13, sword hidden); phase 3: removed. Trail (0.2, 1.0, 0.05), SE 3.
## WA-AL06d (pass 3, CONFIRMED): at the start of phase 1 and again at the start of phase 2 the DOUBLE's (part 0) mirror is toggled (vt+0x74 / vt+0x70): it faces back toward
## Alucard while it slashes and flies home facing the cast way; the sword part keeps the cast facing. Frees itself when its owner is gone.
class_name AlucardSwordArt extends AlucardCastObject

const SPEED := 853.333
const PHASE0 := 0.3
const PHASE1 := 0.29
const PHASE2 := 0.3
const REACH := 128.0
const DECEL := SPEED / PHASE0
const SPEED1 := 2.0   # phase 1 anim speed of both parts (vt+0xec(2.0))

var phase := 0
var phase_t := 0.0
var offset := 0.0
var _se_hits := 0
var body := WeaponArtPart.new()
var sword := WeaponArtPart.new()
var base_point := Vector2.ZERO

func setup_art(facing: int, point: Callable, cast_point: Vector2) -> void:
	setup_cast(facing, point, cast_point)
	base_point = cast_point
	free_with_owner = true

func _ready() -> void:
	Player.attack_se(self, 3, position)
	body.use_pivot = true
	sword.use_pivot = true
	if body.play(self, WeaponArtPart.PL, "aru_00", 0x12, dir, true):
		body.trail_on(self, 0.2, 1.0, 0.05)
	sword.play(self, WeaponArtPart.AR, "arsw00", 3, dir, true)
	sword.set_visible(false)

func _place() -> void:
	var base := (owner_point.call() as Vector2) + anchor if owner_point.is_valid() else base_point
	position = base + Vector2(offset * dir, 0.0)

func _update(dt: float) -> void:
	phase_t += dt
	match phase:
		0:
			var t := minf(phase_t, PHASE0)
			offset = SPEED * t - 0.5 * DECEL * t * t
			if phase_t >= PHASE0:
				offset = REACH
				phase = 1
				phase_t = 0.0
				_se_hits = 0
				body.play(self, WeaponArtPart.PL, "aru_00", 0x36, -dir, true)   # WA-AL06d: the double turns round
				sword.play(self, WeaponArtPart.AR, "arsw00", 3, dir, true)
				for pt in [body, sword]:
					pt.speed = SPEED1
				sword.set_visible(true)
		1:
			if _se_hits < 2 and phase_t >= (0.07 if _se_hits == 0 else 0.215):
				_se_hits += 1
				Player.attack_se(self, 0x1d, position)
			sword.advance(dt)
			if phase_t >= PHASE1:
				phase = 2
				phase_t = 0.0
				body.play(self, WeaponArtPart.PL, "aru_00", 0x13, dir, true)    # WA-AL06d: turned back (mirror toggled again)
				sword.set_visible(false)
		2:
			var t := minf(phase_t, PHASE2)
			offset = REACH - (SPEED * t - 0.5 * DECEL * t * t)
			if phase_t >= PHASE2:
				offset = 0.0
				phase = 3
				body.trail_stop()
	body.advance(dt)
	_place()
	body.trail_record()
	if phase == 3:
		finish()

## Phase 1 only: every box of the current frame of both shown parts (mirrored, minus the frame pivot), at the sword part's position (= the object position).
func hit_rects() -> Array:
	if dead or phase != 1:
		return []
	var out := body.world_boxes(position)
	if sword.pivot != null and sword.pivot.visible:
		out.append_array(sword.world_boxes(position))
	return out

func finish() -> void:
	body.trail_stop()
	body.free_part()
	sword.free_part()
	super.finish()

## Host slot-1 removal (vt+0x5c, `0x82556758` tests +0x16d at its end): freed at once; the afterimage copies fade on their own (AL-P2-1).
func host_remove() -> void:
	finish()
