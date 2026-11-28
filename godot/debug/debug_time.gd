# Debug time control + screenshot (docs/DEBUG_MODE.md). Debug tool, not part of the original game; available in every run, no flag.
# F7 = cycle the game speed (1x, 0.5x, 0.25x, 2x), F8 = pause / resume, F9 = advance one physics frame while paused (frame step),
# F12 = save a screenshot to user://shots/. A toast in the top left shows what happened.
class_name DebugTime extends CanvasLayer

const SPEEDS := [1.0, 0.5, 0.25, 2.0]
var speed_i := 0
static var instance: DebugTime = null   # for DebugInventory: closing F4 keeps the F8 pause
var paused := false
var toast: Label
var _toast_t := 0.0

static func create() -> DebugTime:
	var d := DebugTime.new()
	d.name = "DebugTime"
	instance = d
	d.layer = 102
	d.process_mode = Node.PROCESS_MODE_ALWAYS   # keeps running while the tree is paused (frame step)
	d.toast = Label.new()
	d.toast.position = Vector2(8, 150)
	d.toast.add_theme_font_size_override("font_size", 20)
	d.toast.add_theme_color_override("font_outline_color", Color.BLACK)
	d.toast.add_theme_constant_override("outline_size", 6)
	d.toast.visible = false
	d.add_child(d.toast)
	return d

func _exit_tree() -> void:   # a stage reload must not leave the game slowed or paused
	if instance == self:
		instance = null
	Engine.time_scale = 1.0
	if is_inside_tree():
		get_tree().paused = false

func _show(t: String) -> void:
	toast.text = t
	toast.visible = true
	_toast_t = 2.5

func _process(dt: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= dt / maxf(Engine.time_scale, 0.01)
		if _toast_t <= 0.0:
			toast.visible = false

func cycle_speed() -> void:
	speed_i = (speed_i + 1) % SPEEDS.size()
	Engine.time_scale = SPEEDS[speed_i]
	_show("Game speed %sx" % str(SPEEDS[speed_i]))

func toggle_pause() -> void:
	if is_instance_valid(DebugInventory.instance) and DebugInventory.instance.open:
		return   # the inventory menu owns the pause while it is open
	paused = not paused
	get_tree().paused = paused
	_show("Paused (F9 steps one frame)" if paused else "Resumed")

func step_frame() -> void:
	if not paused:
		return
	get_tree().paused = false
	await get_tree().physics_frame
	await get_tree().physics_frame
	get_tree().paused = paused
	_show("Step")

func screenshot() -> String:
	DirAccess.make_dir_recursive_absolute("user://shots")
	var t := Time.get_datetime_dict_from_system()
	var path := "user://shots/shot_%04d%02d%02d_%02d%02d%02d.png" % [t.year, t.month, t.day, t.hour, t.minute, t.second]
	get_viewport().get_texture().get_image().save_png(path)
	_show("Saved " + ProjectSettings.globalize_path(path))
	return path

func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_F7: cycle_speed()
			KEY_F8: toggle_pause()
			KEY_F9: step_frame()
			KEY_F12: screenshot()
