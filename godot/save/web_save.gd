# Web build save safety (ours, no original equivalent; DECISIONS.md "Web save safety", roadmap M6/01).
# The browser keeps user:// in IndexedDB, which it may evict or the player may clear. Two guards:
#   WebSave.request_persistent_storage()  # boot, web only: navigator.storage.persist(), harmless where the API is missing
#   Settings page rows "Export Save" / "Import Save" (HelpOptions, web only): download the file / upload one back.
# Import goes through SaveData.import_bytes, the same loader (magic, version, size checks) as the boot load.
class_name WebSave extends RefCounted

const PERSIST_JS := "try { if (navigator.storage && navigator.storage.persist) { navigator.storage.persist().then(function (r) { console.log('[save] persistent storage granted: ' + r); }); } else { console.log('[save] persistent storage API missing'); } } catch (e) { console.log('[save] persistent storage request failed: ' + e); }"
const PICK_JS := "var inp = document.createElement('input'); inp.type = 'file'; inp.onchange = function () { var f = inp.files[0]; if (!f) { window.rchd_import_cb(''); return; } var r = new FileReader(); r.onload = function () { window.rchd_import_cb(String(r.result)); }; r.readAsDataURL(f); }; inp.click();"

signal imported(error: String)   # "" = accepted, else the refusal text

var _callback: JavaScriptObject = null   # kept alive while the file dialog is open
var _window: JavaScriptObject = null

static func available() -> bool:
	return OS.has_feature("web")

# Asks the browser not to evict the origin's storage. The result is logged to the browser console (asynchronous).
static func request_persistent_storage() -> void:
	if not available():
		return
	JavaScriptBridge.eval(PERSIST_JS, true)
	print("[save] persistent storage requested")

# The bytes Export hands to the browser: the saved file, else the in-memory save.
static func export_bytes() -> PackedByteArray:
	if FileAccess.file_exists(SaveData.path):
		return FileAccess.get_file_as_bytes(SaveData.path)
	return SaveData.current().to_bytes()

static func export_save() -> void:
	if available():
		JavaScriptBridge.download_buffer(export_bytes(), "savedata.rchd", "application/octet-stream")

# Opens the browser's file dialog; the chosen file arrives as a data URL and is imported. `imported` fires once.
func pick_and_import() -> void:
	if not available():
		return
	_window = JavaScriptBridge.get_interface("window")
	_callback = JavaScriptBridge.create_callback(_on_file)
	_window.rchd_import_cb = _callback
	JavaScriptBridge.eval(PICK_JS, true)

func _on_file(args: Array) -> void:
	var url := str(args[0]) if args.size() > 0 else ""
	var comma := url.find(",")
	if url == "" or comma < 0:
		imported.emit("No file chosen.")
		return
	imported.emit(import_text(Marshalls.base64_to_raw(url.substr(comma + 1))))

# "" when accepted, else why the file was refused. The current save is untouched on a refusal.
static func import_text(bytes: PackedByteArray) -> String:
	return "" if SaveData.import_bytes(bytes) else "Not a valid save file (format, version or size).\nYour save is unchanged."
