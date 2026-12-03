# Debug render (not headless): godot --path godot/godot --script res://tests/tools/online_pages_render.gd -- <out_dir>
# Online Play, Match Setup, Create a Team (Co-op, Survival), Custom Match (MN-online-play-7, MN-custom-match-create-team-8); every page is stepped to rest before its capture.
extends SceneTree
var steps: Array = []
var frame := 0
var out := "user://"
var cur: OnlineMenu = null

func _init() -> void:
	GameInput.setup()
	MenuInput.setup()
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0] + "/"
	SaveData.set_current(SaveData.new_game())
	SaveData.debug_open_all = true
	steps = [_open.bind(OnlineMenu.Page.ONLINE, false), _rest, _shot.bind("01_online_play"),
		_open.bind(OnlineMenu.Page.MATCH, false), _rest, _shot.bind("02_match_setup"),
		_open.bind(OnlineMenu.Page.CREATE, false), _rest, _shot.bind("03_create_team"),
		_open.bind(OnlineMenu.Page.CREATE, true), _rest, _shot.bind("03b_create_team_survival"),
		_open.bind(OnlineMenu.Page.CUSTOM, false), _rest, _shot.bind("04_custom_match"),
		_results.bind(0), _rest, _shot.bind("05_select_team_0"),
		_results.bind(3), _rest, _shot.bind("05b_select_team_3"),
		_results.bind(8), _rest, _shot.bind("05c_select_team_8_yes_no"),
		_chapter, _rest_c, _shot_c.bind("06_chapter_page"),
		_done]

func _open(p: OnlineMenu.Page, survival: bool) -> void:
	if cur != null:
		cur.queue_free()
	OnlineMenu.survival = survival
	OnlineState.session_last = 3
	cur = OnlineMenu.new()
	cur.page = p
	root.add_child(cur)

# Select a Team with n teams (8 = the Yes / No mode on the second card)
func _results(n: int) -> void:
	_open(OnlineMenu.Page.CUSTOM, false)
	var rows := []
	for i in maxi(n, 1):
		rows.append({"id": "t%d" % i, "name": ["Alice", "Bob", "Carmilla", "Dmitri", "Eva", "Fritz", "Gus", "Hanna"][i % 8], "players": 1 + i % 5, "max": 6, "hard": i % 2 == 1, "chapter": 1 + i % 4})
	cur.results = rows if n > 0 else []
	cur._enter(OnlineMenu.Page.RESULTS)
	cur.team_select.cards.step(5.0)
	if n == 8:
		cur.team_select.handle("menu_down")
		cur.team_select.handle("menu_ok")
		cur.team_select.cards.step(5.0)

var chap: ChapterPage = null
func _chapter() -> void:
	if cur != null:
		cur.queue_free()
		cur = null
	chap = ChapterPage.new()
	chap.chapter = 3
	chap.hard = true
	chap.set_process(false)
	root.add_child(chap)
	chap.member_left("Alice")
	chap.advance(0.1)

func _rest_c() -> void:
	chap.book.step(2.0)

func _shot_c(n: String) -> void:
	root.get_texture().get_image().save_png(out + "online_" + n + ".png")
	print("saved ", out + "online_" + n + ".png")

func _rest() -> void:
	cur.book.step(2.0)

func _shot(n: String) -> void:
	root.get_texture().get_image().save_png(out + "online_" + n + ".png")
	print("saved ", out + "online_" + n + ".png")

func _done() -> void:
	quit()

func _process(_d: float) -> bool:
	frame += 1
	if frame % 8 == 0 and not steps.is_empty():
		steps.pop_front().call()
	return false
