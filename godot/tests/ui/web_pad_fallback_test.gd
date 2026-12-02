# Headless: godot --headless --path godot/godot --script res://tests/ui/web_pad_fallback_test.gd
# Web pads without a known mapping (M6/01 "Pad fallback", input/web_pad_fallback.gd): which pads get the fallback, the mapping string Godot accepts,
# the vendor from the web guid for ButtonPrompts, the POV hat decode and the d-pad presses it feeds.
extends SceneTree
var th := TestHarness.new(self)
func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _run() -> void:
	# which pads
	th.check("unknown web pad (DInput) gets the fallback", WebPadFallback.needs_fallback(true, "Windows2f2400f6", false))
	th.check("standard-mapping web pad is left alone", not WebPadFallback.needs_fallback(true, "standard", true))
	th.check("a pad Godot's db knows is left alone", not WebPadFallback.needs_fallback(true, "Windows045e028e", true))
	th.check("desktop pads are left alone", not WebPadFallback.needs_fallback(false, "03000000c82d00000660000000000000", false))
	# the mapping string (Godot's SDL format; a raw pad cannot be faked headless, the browser check is V's)
	var guid := "Windows2f2400f6"
	var m := WebPadFallback.mapping_for(guid, "EasySMX D10, test")
	th.check("mapping: W3C order, comma-free name, Web platform", m.begins_with(guid + ",EasySMX D10  test,a:b0,b:b1,x:b2,y:b3") and m.ends_with("platform:Web") and m.contains("dpup:b12,dpdown:b13,dpleft:b14,dpright:b15") and m.contains("leftx:a0,lefty:a1"))
	th.check("mapping: guid, name, 21 binds, platform", m.split(",").size() == 2 + WebPadFallback.MAP.split(",").size() + 1)
	Input.add_joy_mapping(m, true)   # parses without a crash (Web platform entries are ignored on this host)
	# layout: vendor from the guid
	th.check("vendor from guid", WebPadFallback.vendor_from_guid("Windows054c09cc") == 0x054c)
	th.check("no vendor in the guid -> 0", WebPadFallback.vendor_from_guid("WindowsUnknown") == 0 and WebPadFallback.vendor_from_guid("standard") == 0)
	th.check("Sony DInput pad -> PlayStation prompts", ButtonPrompts.layout_for_pad_info(WebPadFallback.vendor_from_guid("Windows054c09cc"), "Wireless Controller") == ButtonPrompts.Layout.PLAYSTATION)
	th.check("EasySMX D10 -> Xbox prompts", ButtonPrompts.layout_for_pad_info(WebPadFallback.vendor_from_guid(guid), "EasySMX D10 (Vendor: 2f24 Product: 00f6)") == ButtonPrompts.Layout.XBOX)
	# POV hat
	var s := 2.0 / 7.0
	th.check("POV up", WebPadFallback.pov_dirs(-1.0) == [true, false, false, false])
	th.check("POV up-right", WebPadFallback.pov_dirs(-1.0 + s) == [true, true, false, false])
	th.check("POV right", WebPadFallback.pov_dirs(-1.0 + 2 * s) == [false, true, false, false])
	th.check("POV down", WebPadFallback.pov_dirs(-1.0 + 4 * s) == [false, false, true, false])
	th.check("POV left", WebPadFallback.pov_dirs(-1.0 + 6 * s) == [false, false, false, true])
	th.check("POV up-left", WebPadFallback.pov_dirs(1.0) == [true, false, false, true])
	th.check("POV centred", WebPadFallback.pov_dirs(1.2857) == [false, false, false, false])
	# the poller's d-pad presses reach the game actions
	await th.setup()
	var p := WebPadFallback.Poller.new()
	root.add_child(p)
	p.feed(0, [true, false, false, false])
	Input.flush_buffered_events()
	th.check("hat up presses DPAD_UP / action up", Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_UP) and Input.is_action_pressed("up"))
	p.feed(0, [false, true, false, false])
	Input.flush_buffered_events()
	th.check("hat right: up released, right pressed", not Input.is_action_pressed("up") and Input.is_action_pressed("right"))
	p.feed(0, [false, false, false, false])
	Input.flush_buffered_events()
	th.check("hat centred releases", not Input.is_action_pressed("right"))
	p.queue_free()
	await process_frame
	th.finish()
