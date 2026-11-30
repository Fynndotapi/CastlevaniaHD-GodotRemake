# Frame-time readout (docs/DEBUG_MODE.md, roadmap M6/01 "web rendering"): fps, wall frame time, game logic time, draw time, GPU time and
# draw calls. Works on web. Shift+F3 toggles it on its own (no box overlay cost; F4 is the debug inventory); the F3 debug panel shows the same line. `--perf` starts it on.
# logic = first physics_frame / process_frame signal of the iteration -> RenderingServer.frame_pre_draw (all physics steps + _process);
# draw = frame_pre_draw -> frame_post_draw (canvas submit; on desktop with vsync this also holds the swap wait, use --disable-vsync);
# gpu = the viewport's measured render time, only with `--perf-gpu`: reading the GPU timer stalls the CPU until the GPU is done
# (measured: +3.3 ms of fake "process" time per frame on desktop), so it is off by default. The Performance TIME_* monitors are a max
# over the last second, so they are not used. While on it prints one summary line every 2 s (browser console on web).
class_name PerfReadout extends CanvasLayer

static var enabled_default := "--perf" in OS.get_cmdline_user_args() or "--perf" in OS.get_cmdline_args()
static var _persist := enabled_default   # survives stage reloads
static var measure_gpu := "--perf-gpu" in OS.get_cmdline_user_args()
const WINDOW_MS := 2000

var label: Label
var on := false
var _last_us := 0
var _acc := {}   # sums over the window
var _n := 0
var _max_frame := 0.0
var _max_logic := 0.0
var _win_start := 0
var text := ""   # last summary (also used by the F3 panel)

static func create() -> PerfReadout:
	var p := PerfReadout.new()
	p.name = "PerfReadout"
	p.layer = 101
	p.label = Label.new()
	p.label.add_theme_font_size_override("font_size", 12)
	p.label.add_theme_color_override("font_color", Color(1, 1, 0.6))
	p.label.add_theme_color_override("font_outline_color", Color.BLACK)
	p.label.add_theme_constant_override("outline_size", 4)
	p.label.anchor_left = 1.0
	p.label.anchor_right = 1.0
	p.label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.label.offset_left = -8.0
	p.label.offset_right = -8.0
	p.label.offset_top = 8.0
	p.label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	p.add_child(p.label)
	p.set_on(_persist)
	return p

var _t_start := 0   # usec, start of this iteration's logic (0 = not yet)
var _t_pre := 0
var _t_proc := 0   # usec, process_frame signal (end of this iteration's physics steps)
var _steps := 0   # physics steps this iteration
var _logic := 0.0
var _phys := 0.0
var _nsteps := 0
var _draw := 0.0

func _ready() -> void:
	if measure_gpu:
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	get_tree().physics_frame.connect(_on_physics_frame)
	get_tree().process_frame.connect(_on_process_frame)
	RenderingServer.frame_pre_draw.connect(_on_pre_draw)
	RenderingServer.frame_post_draw.connect(_on_post_draw)

func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_on_pre_draw):
		RenderingServer.frame_pre_draw.disconnect(_on_pre_draw)
		RenderingServer.frame_post_draw.disconnect(_on_post_draw)

func _on_physics_frame() -> void:
	if _t_start == 0:
		_t_start = Time.get_ticks_usec()
	_steps += 1

func _on_process_frame() -> void:
	_t_proc = Time.get_ticks_usec()
	if _t_start == 0:
		_t_start = _t_proc

func _on_pre_draw() -> void:
	_t_pre = Time.get_ticks_usec()
	_logic = (_t_pre - _t_start) / 1000.0 if _t_start > 0 else 0.0
	_phys = (_t_proc - _t_start) / 1000.0 if _t_start > 0 and _t_proc >= _t_start else 0.0
	_nsteps = _steps
	_steps = 0

func _on_post_draw() -> void:
	_draw = (Time.get_ticks_usec() - _t_pre) / 1000.0 if _t_pre > 0 else 0.0
	_t_start = 0

func set_on(v: bool) -> void:
	on = v
	_persist = v
	visible = v
	_reset()

func _reset() -> void:
	_acc = {"frame": 0.0, "logic": 0.0, "phys": 0.0, "steps": 0.0, "draw": 0.0, "rcpu": 0.0, "rgpu": 0.0, "draws": 0.0, "objs": 0.0}
	_max_logic = 0.0
	_n = 0
	_max_frame = 0.0
	_win_start = Time.get_ticks_msec()

func _unhandled_key_input(e: InputEvent) -> void:
	if DebugTools.enabled() and e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_F3 and e.shift_pressed:
		set_on(not on)

# One sample: the logic / draw time and monitors of the frame that just ended, and the wall time since the last _process.
func sample() -> Dictionary:
	var now := Time.get_ticks_usec()
	var frame_ms := (now - _last_us) / 1000.0 if _last_us > 0 else 0.0
	_last_us = now
	var vp := get_viewport().get_viewport_rid()
	return {
		"frame": frame_ms,
		"logic": _logic,
		"phys": _phys,
		"steps": float(_nsteps),
		"draw": _draw,
		"rcpu": RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu() if measure_gpu else 0.0,
		"rgpu": RenderingServer.viewport_get_measured_render_time_gpu(vp) if measure_gpu else 0.0,
		"draws": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"objs": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
	}

func _process(_dt: float) -> void:
	if not on and not DebugOverlay._persist:
		_last_us = 0
		return
	var s := sample()
	for k in _acc:
		_acc[k] += s[k]
	_n += 1
	_max_frame = maxf(_max_frame, s.frame)
	_max_logic = maxf(_max_logic, s.logic)
	if Time.get_ticks_msec() - _win_start >= WINDOW_MS and _n > 0:
		var a := {}
		for k in _acc:
			a[k] = _acc[k] / _n
		text = "fps %d  frame %.1f ms (max %.1f)\nlogic %.2f ms (max %.1f) = physics %.2f (%.2f steps) + process %.2f\ndraw %.2f ms  render cpu %.2f  gpu %.2f ms (--perf-gpu)\ndraw calls %d  items %d" % [
			Engine.get_frames_per_second(), a.frame, _max_frame, a.logic, _max_logic, a.phys, a.steps, a.logic - a.phys, a.draw, a.rcpu, a.rgpu, int(a.draws), int(a.objs)]
		label.text = text
		if on:
			print("[perf] %s  %s" % [OS.get_name(), text.replace("\n", "  ")])
		_reset()
