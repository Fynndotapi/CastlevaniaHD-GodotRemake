# Headless: godot --headless --path godot/godot --script res://tests/ui/web_pad_fallback_test.gd
# Web pads without a known mapping (M6/01 "Pad fallback", input/web_pad_fallback.gd): which pads get the fallback, the mapping string Godot accepts,
# the vendor from the web guid for ButtonPrompts, the POV hat decode and the d-pad presses it feeds.
extends SceneTree
var fails := 0
func check(c: bool, msg: String) -> void:
	print(("ok   " if c else "FAIL ") + msg)
	if not c:
		fails += 1

func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _run() -> void:
	# which pads
	check(WebPadFallback.needs_fallback(true, "Windows2f2400f6", false), "unknown web pad (DInput) gets the fallback")
	check(not WebPadFallback.needs_fallback(true, "standard", true), "standard-mapping web pad is left alone")
	check(not WebPadFallback.needs_fallback(true, "Windows045e028e", true), "a pad Godot's db knows is left alone")
	check(not WebPadFallback.needs_fallback(false, "03000000c82d00000660000000000000", false), "desktop pads are left alone")
	# the mapping string (Godot's SDL format; a raw pad cannot be faked headless, the browser check is V's)
	var guid := "Windows2f2400f6"
	var m := WebPadFallback.mapping_for(guid, "EasySMX D10, test")
	check(m.begins_with(guid + ",EasySMX D10  test,a:b0,b:b1,x:b2,y:b3") and m.ends_with("platform:Web") and m.contains("dpup:b12,dpdown:b13,dpleft:b14,dpright:b15") and m.contains("leftx:a0,lefty:a1"), "mapping: W3C order, comma-free name, Web platform")
	check(m.split(",").size() == 2 + WebPadFallback.MAP.split(",").size() + 1, "mapping: guid, name, 21 binds, platform")
	Input.add_joy_mapping(m, true)   # parses without a crash (Web platform entries are ignored on this host)
	# layout: vendor from the guid
	check(WebPadFallback.vendor_from_guid("Windows054c09cc") == 0x054c, "vendor from guid")
	check(WebPadFallback.vendor_from_guid("WindowsUnknown") == 0 and WebPadFallback.vendor_from_guid("standard") == 0, "no vendor in the guid -> 0")
	check(ButtonPrompts.layout_for_pad_info(WebPadFallback.vendor_from_guid("Windows054c09cc"), "Wireless Controller") == ButtonPrompts.Layout.PLAYSTATION, "Sony DInput pad -> PlayStation prompts")
	check(ButtonPrompts.layout_for_pad_info(WebPadFallback.vendor_from_guid(guid), "EasySMX D10 (Vendor: 2f24 Product: 00f6)") == ButtonPrompts.Layout.XBOX, "EasySMX D10 -> Xbox prompts")
	# POV hat
	var s := 2.0 / 7.0
	check(WebPadFallback.pov_dirs(-1.0) == [true, false, false, false], "POV up")
	check(WebPadFallback.pov_dirs(-1.0 + s) == [true, true, false, false], "POV up-right")
	check(WebPadFallback.pov_dirs(-1.0 + 2 * s) == [false, true, false, false], "POV right")
	check(WebPadFallback.pov_dirs(-1.0 + 4 * s) == [false, false, true, false], "POV down")
	check(WebPadFallback.pov_dirs(-1.0 + 6 * s) == [false, false, false, true], "POV left")
	check(WebPadFallback.pov_dirs(1.0) == [true, false, false, true], "POV up-left")
	check(WebPadFallback.pov_dirs(1.2857) == [false, false, false, false], "POV centred")
	# the poller's d-pad presses reach the game actions
	GameInput.setup()
	var p := WebPadFallback.Poller.new()
	root.add_child(p)
	p.feed(0, [true, false, false, false])
	Input.flush_buffered_events()
	check(Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_UP) and Input.is_action_pressed("up"), "hat up presses DPAD_UP / action up")
	p.feed(0, [false, true, false, false])
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("up") and Input.is_action_pressed("right"), "hat right: up released, right pressed")
	p.feed(0, [false, false, false, false])
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("right"), "hat centred releases")
	p.queue_free()
	await process_frame
	print("FAILS: %d" % fails)
	quit(1 if fails else 0)
