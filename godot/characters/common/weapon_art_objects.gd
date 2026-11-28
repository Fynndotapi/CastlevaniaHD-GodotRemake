## Factory of the weapon art objects (the art factory 0x824899f8 jump table, docs/attacks/art/README.md "Spawn"): row -> object, p4 / p5 of the push record
## (p4 = -1: the hand weapon's item id, -2: the host random number). Rows whose object is unread / not built return null ("SKIPPED", named in M2/22).
class_name WeaponArtObjects

static func make(arts: WeaponArts, row: int, p4: int, p5: int) -> Node2D:
	var p := arts.player
	var atk := p.attack
	var cast: Vector2 = atk._cast_point()
	var point := Callable(atk, "_cast_point")
	var f: int = p.facing
	match row:
		0:
			var o := ClaimhSolaisArt.new()
			o.setup_art(f, point, cast)
			return o
		1:
			var o := GungnerArt.new()
			o.setup_art(f, point, cast)
			if atk.stage != null:
				o.terrain = atk.stage.hit
			o.enemies_of = Callable(atk, "_targets")
			return o
		2:
			var o := DeathScytheArt.new()
			o.setup_art(f, point, cast)
			return o
		5:
			var o := IaiFlashArt.new()
			o.setup_art(f, point, cast)
			return o
		0x12:
			var o := MasamuneArt.new()
			o.setup_art(f, point, cast)
			return o
	return AlucardArtObjects.make(arts, row, p4, p5)
