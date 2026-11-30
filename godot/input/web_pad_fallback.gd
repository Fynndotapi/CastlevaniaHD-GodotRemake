# Web pads without a known mapping (ours, docs/roadmap/M6/01-Web-Build-Feedback.md "Pad fallback"; not in the original, which only reads XInput pads).
# The browser reports a pad either with mapping "standard" (Godot's web db maps it) or as a raw device (e.g. an EasySMX D10 in DInput mode). Godot's web
# runtime gives such a pad the guid <OS><vendor><product> ("Windows2f2400f6", "WindowsUnknown") and, with no db entry, passes its raw button / axis indices
# straight through as JoyButton / JoyAxis numbers: raw button 4 (a shoulder) arrives as BACK, raw 12 (d-pad up) as DPAD_DOWN, and so on.
# Fallback: give every unknown web pad a generic SDL mapping in the W3C button order (buttons 0-3 face, 4/5 shoulders, 6/7 triggers, 8/9 back/start,
# 10/11 sticks, 12-15 d-pad, axes 0/1 left stick, 2/3 right stick). Pads Godot already knows (standard mapping, db entries) are left alone.
# A DInput hat often comes as one POV axis instead of buttons 12-15 (Chrome: value -1 + 2k/7 for direction k = 0 up .. 7 up-left, about 1.29 when centred);
# SDL mappings cannot express that, so Poller reads the pad's axes from the Gamepad API and presses / releases the d-pad buttons itself.
class_name WebPadFallback

const MAP := "a:b0,b:b1,x:b2,y:b3,leftshoulder:b4,rightshoulder:b5,lefttrigger:b6,righttrigger:b7,back:b8,start:b9,leftstick:b10,rightstick:b11,dpup:b12,dpdown:b13,dpleft:b14,dpright:b15,guide:b16,leftx:a0,lefty:a1,rightx:a2,righty:a3"
const POV_REST := 1.05   # a POV axis rests above 1 (centred); a stick axis never does
const DPAD := [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT]

static var mapped: Dictionary = {}   # device -> guid given the fallback

## true for a web pad Godot has no mapping for (the browser did not report the "standard" mapping)
static func needs_fallback(is_web: bool, guid: String, known: bool) -> bool:
	return is_web and not known and guid != "" and guid != "standard"

static func mapping_for(guid: String, pad_name: String) -> String:
	var n := pad_name.replace(",", " ").strip_edges()
	return "%s,%s,%s,platform:Web" % [guid, n if n != "" else "Web pad", MAP]

## USB vendor id from a web guid <OS><vvvv><pppp> (0 when absent): lets ButtonPrompts pick a layout for pads whose joy info has no vendor
static func vendor_from_guid(guid: String) -> int:
	for os in ["Windows", "Linux", "MacOSX", "Android", "iOS"]:
		if guid.begins_with(os):
			var rest := guid.substr(os.length())
			if rest.length() == 8 and rest.is_valid_hex_number():
				return rest.substr(0, 4).hex_to_int()
	return 0

## POV axis value -> held d-pad directions [up, right, down, left]
static func pov_dirs(v: float) -> Array:
	if v > POV_REST or v < -1.05:
		return [false, false, false, false]
	var k := posmod(roundi((v + 1.0) * 3.5), 8)   # 0 up, 1 up-right, 2 right, 3 down-right, 4 down, 5 down-left, 6 left, 7 up-left
	return [k == 7 or k <= 1, k >= 1 and k <= 3, k >= 3 and k <= 5, k >= 5 and k <= 7]

static func apply(device: int) -> void:
	var guid := Input.get_joy_guid(device)
	if not needs_fallback(OS.has_feature("web"), guid, Input.is_joy_known(device)):
		return
	Input.add_joy_mapping(mapping_for(guid, Input.get_joy_name(device)), true)
	mapped[device] = guid

## added once by SceneFlow: maps pads at start and on connection; on web polls the POV axis of the mapped pads
class Poller extends Node:
	var held := {}   # device -> [up, right, down, left] last sent
	var pov := {}    # device -> raw axis index seen resting above 1 (the POV axis)

	func _ready() -> void:
		Input.joy_connection_changed.connect(_changed)
		for d in Input.get_connected_joypads():
			WebPadFallback.apply(d)

	func _changed(device: int, connected: bool) -> void:
		if connected:
			WebPadFallback.apply(device)
		else:
			WebPadFallback.mapped.erase(device)
			held.erase(device); pov.erase(device)

	func _process(_dt: float) -> void:
		if WebPadFallback.mapped.is_empty() or not OS.has_feature("web"):
			return
		for d in WebPadFallback.mapped:
			var axes = JavaScriptBridge.eval("(function(){var p=navigator.getGamepads()[%d];return p?JSON.stringify(p.axes):'[]';})()" % d, true)
			var a = JSON.parse_string(String(axes)) if axes != null else []
			if not (a is Array):
				continue
			if not pov.has(d):
				for i in range(4, a.size()):
					if float(a[i]) > WebPadFallback.POV_REST:
						pov[d] = i
						break
			if pov.has(d) and int(pov[d]) < a.size():
				feed(d, WebPadFallback.pov_dirs(float(a[pov[d]])))

	## presses / releases the d-pad buttons that changed (also used by the test)
	func feed(device: int, dirs: Array) -> void:
		var old: Array = held.get(device, [false, false, false, false])
		for i in 4:
			if dirs[i] != old[i]:
				var e := InputEventJoypadButton.new()
				e.device = device
				e.button_index = WebPadFallback.DPAD[i]
				e.pressed = dirs[i]
				Input.parse_input_event(e)
		held[device] = dirs
