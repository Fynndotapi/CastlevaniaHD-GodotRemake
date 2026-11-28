# Headless test: godot --headless --path godot --script res://tests/characters/alucard_stage_test.gd
# Roadmap M2/06: chapter 1 (stage00, main.tscn) loads with Alucard picked (SaveData.sel_char 2): Alucard's def, sword, spells and Mist are wired,
# the B slot holds Summon Spirit from the start equipment, he walks, swings, casts and mists on the real stage without script errors.
extends SceneTree
var main: Node
var fails := 0
var frames := 0
var p: Player

func _init() -> void:
	GameInput.setup()
	SaveData.set_current(SaveData.new_game())
	SaveData._booted = true   # keep this fresh save: main.gd would boot user://save (the player's own equipment)
	SaveData.sel_char = 2
	SaveData.current().init_character(2, ItemCatalog.START_EQUIPMENT["Alucard"])
	main = load("res://main/main.tscn").instantiate()
	root.add_child(main)

var cast_at := -1

func _physics_process(_d: float) -> bool:   # physics ticks: the game runs on them (_process frames drift headless)
	frames += 1
	if frames == 2:
		p = main.player
		_check("Alucard def on the stage player", p.def != null and p.def.char_id == 2)
		_check("sword attack wired (%s)" % p.attack.weapon_dir, p.attack is AlucardAttack and p.attack.weapon_dir.ends_with("ar/arsw00"))
		_check("spells wired, B = Summon Spirit", p.soul is AlucardSpells and p.soul.spells[0] == AlucardSpells.SUMMON_SPIRIT)
		_check("Mist wired", p.skill is AlucardMist or (p.skill is WeaponArts and p.skill.inner is AlucardMist))
		p.use_script = true
		p.script_in = Vector3(1, 0, 0)
	if frames == 40:
		p.script_in = Vector3.ZERO
		_check("swing on the stage", p.attack.request(0))
	if frames >= 80 and cast_at < 0 and not p.attack.attacking:   # B is refused while the swing runs (busy rule); arsw00 swing = 48 frames
		cast_at = frames
		p.mp = 100.0
		_check("Summon Spirit on the stage", p.soul.request(SomaSouls.SLOT_B))
	if cast_at > 0 and frames == cast_at + 100:   # the cast pose (OPD 23, 80 ticks) has ended
		(p.skill.inner if p.skill is WeaponArts else p.skill).script_press = true
	if cast_at > 0 and frames == cast_at + 105:
		_check("Mist on the stage", p.skill.busy())
	if frames == 280:
		print("DONE fails=", fails)
		quit(1 if fails else 0)
	return false

func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		fails += 1
