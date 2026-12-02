# Headless test: godot --headless --path godot --script res://tests/characters/jonathan_kit_test.gd
# Roadmap M2/07 J1: Jonathan is registered, selectable in the solo lobby, starts a chapter from it and his kit builds onto a Player.
extends SceneTree
var th := TestHarness.new(self)

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	if not FileAccess.file_exists(ProjectSettings.globalize_path("res://").path_join("../assets/json/soulset_named.json")):
		ItemCatalog.json_dir = "C:/Users/V/Source/ReCastlevaniaHD/assets/json"
	th.check_eq("registry has Jonathan", CharacterRegistry.has(3), true)
	var kit := CharacterRegistry.kit(3)
	th.check_eq("kit: JonathanKit, char 3", [kit is JonathanKit, kit.char_id], [true, 3])
	th.check_eq("kit def: Jonathan", kit.player_def().key, "Jonathan")
	var cur := SaveData.current()
	for c in range(1, 7):
		cur.set_cleared(c, false)
	var lob := SoloLobby.new()
	root.add_child(lob)
	await process_frame
	lob._enter(SoloLobby.Mode.CHARS)
	th.check_eq("lobby: Jonathan row enabled", lob.list.is_enabled(2), true)
	lob.list.index = 2
	lob._on_confirm(2)
	lob.color_input("menu_ok")
	lob._process(1.1)
	th.check_eq("lobby: Jonathan selected, popup closed", [SaveData.sel_char, lob.popup_open], [3, false])
	lob._enter(SoloLobby.Mode.LOBBY)
	var started := [0]
	lob.start_game.connect(func(): started[0] += 1)
	SaveData.sel_chapter = 1
	lob._start()
	th.check_eq("lobby: chapter 1 starts with Jonathan", [started[0], SaveData.sel_char], [1, 3])
	# the kit builds onto a Player
	var world := Node2D.new()
	root.add_child(world)
	var p := Player.new()
	p.def = kit.player_def()
	world.add_child(p)
	kit.build(p, null, SaveData.current())
	th.check_eq("kit builds a JonathanAttack and a soul part", [p.attack is JonathanAttack, p.soul != null], [true, true])
	th.check_eq("start weapon Vampire Killer", (p.attack as JonathanAttack).weapon_row, 123)
	th.finish()

