# Builds a centred Sprite2D for one frame of a baked OPD sheet (indexed bake + palette material), used by the enemy shot classes.
# Sprite centre = the frame's own centre; the OPD offset (ox, oy) is ignored because shots rotate about their centre (INFERRED).
class_name ShotSprite
static func make(dir: String, frame: int) -> Sprite2D:
	var data = JSON.parse_string(FileAccess.get_file_as_string(dir + "/object.json"))
	var f = data.frames[frame]
	var s := Sprite2D.new()
	s.texture = load(dir + "/" + f.png)
	s.material = OpdLoader.make_material(dir)
	return s
