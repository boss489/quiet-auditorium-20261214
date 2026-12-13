extends SceneTree

const Model = preload("res://Model.gd")
const GameScene = preload("res://Main.tscn")
var checks := 0
var failures: Array[String] = []

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition: failures.append(label); printerr("FAIL ", label)

func _initialize() -> void:
	call_deferred("run_tests")

func run_tests() -> void:
	var boards = JSON.parse_string(FileAccess.get_file_as_string("res://boards.json"))
	check(boards is Array and boards.size()==6,"six boards")
	var model = Model.new()
	for i in boards.size():
		var board: Dictionary = boards[i]
		model.load_board(board)
		var result: Dictionary = Model.solver(board)
		check(result.minimum == int(board.par), "board %d minimum" % i)
		check(result.minimum <= int(board.budget), "board %d budget" % i)
		check(not model.won(), "board %d starts unsolved" % i)
		check(not model.failed(), "board %d starts with panels left" % i)
		check(not model.can_place(Model.vectors(board.seats)[0]), "board %d fixed seat" % i)
		check(not model.can_place(Model.vectors(board.emitters)[0]), "board %d fixed emitter" % i)
		for cell in Model.vectors(board.witness): check(model.toggle(cell), "board %d witness placement" % i)
		check(model.won(), "board %d witness win" % i)
		check(not model.failed(), "board %d winning budget is not failure" % i)
		var stored = model.panels.duplicate()
		check(model.undo(), "board %d undo" % i)
		check(model.panels.size()==stored.size()-1,"board %d undo exact" % i)
		check(model.toggle(stored.back()),"board %d redo via toggle" % i)
		model.reset()
		check(model.panels.is_empty(),"board %d reset" % i)
		model.undo()
		check(model.panels == stored,"board %d reset undo" % i)
	check(Model.solver(boards[0]).solutions >= 2,"multiple solutions")
	# Hand-made weighted corridor: entry into absorber costs 3, not departure.
	var corridor: Array = []
	for y in 6:
		for x in 6:
			if y != 2: corridor.append([x,y])
	model.load_board({"walls": corridor,"emitters": [[0,2]],"seats": [[3,2]],"budget": 2})
	check(model.costs(Vector2i(0,2))[Vector2i(3,2)]==3,"ordinary path cost")
	check(model.exposures()==[3],"ordinary exposure")
	model.toggle(Vector2i(1,2))
	check(model.costs(Vector2i(0,2))[Vector2i(3,2)]==5,"weighted absorber cost")
	check(model.exposures()==[1],"absorber exposure")
	model.toggle(Vector2i(1,2))
	check(model.exposures()==[3],"removal recalculates")
	model.load_board({"walls":[],"emitters":[[0,0],[0,1]],"seats":[[1,0]],"budget":1})
	check(model.exposures()==[9],"display cap source sum is 10")
	model.load_board({"walls":[],"emitters":[[0,0]],"seats":[[4,0]],"budget":0})
	check(model.won(),"win includes exposure equal 2 and zero panel")
	var game = GameScene.instantiate()
	root.add_child(game)
	await process_frame
	game.begin(0)
	game.commit(Vector2i(4,2))
	check(game.screen=="failure" and game.model.failed(),"spent budget without solving fails")
	game.pointer(Vector2(-100,-100))
	check(game.screen=="failure","failure blocks unrelated placement")
	game.begin(1)
	game.commit(Model.vectors(boards[1].witness)[0])
	check(game.screen=="play" and not game.model.failed(),"wrong or incomplete intermediate placement stays playable")
	game.begin(0)
	game.commit(Vector2i(4,2))
	game.recover("undo")
	check(game.screen=="play" and game.model.panels.is_empty(),"undo recovers failed act")
	game.commit(Vector2i(4,2))
	game.recover("reset")
	check(game.screen=="play" and game.model.panels.is_empty(),"reset recovers failed act")
	game.commit(Vector2i(4,2))
	game.begin(game.level)
	check(game.screen=="play" and game.level==0 and game.model.panels.is_empty(),"retry restarts same act")
	for i in boards.size():
		game.begin(i)
		for cell in Model.vectors(boards[i].witness): game.commit(cell)
		check(game.screen=="success","board %d game success" % i)
	game.begin(5)
	for cell in Model.vectors(boards[5].witness): game.commit(cell)
	check(game.screen=="success","last board success")
	game.advance()
	check(game.screen=="complete","completion reachable")
	game.begin(5)
	check(game.screen=="play" and game.model.panels.is_empty(),"retry after finale")
	for viewport_size in [Vector2i(1280, 577), Vector2i(390, 844)]:
		root.size = viewport_size
		game.begin(0)
		await process_frame
		await process_frame
		var controls: Array = game.buttons.filter(func(item): return item.action in ["undo", "reset", "pause"])
		var select: Array = game.buttons.filter(func(item): return item.action == "levels")
		check(controls.size() == 3 and select.size() == 1, "layout %s controls present" % viewport_size)
		if controls.size() == 3 and select.size() == 1:
			var control_top: float = controls[0].rect.position.y
			var control_bottom: float = controls[0].rect.end.y
			check(game.board_rect.position.y >= 160 and game.board_rect.end.y + 63 <= control_top, "layout %s board and status clear controls" % viewport_size)
			check(control_bottom + 12 <= select[0].rect.position.y and select[0].rect.end.y <= game.size.y - 20, "layout %s controls clear act select" % viewport_size)
	check(game.save_progress(),"save write")
	game.unlocked=0; game.load_progress()
	check(game.unlocked==6,"save read")
	print("QUIET TESTS: ", checks," checks, ",failures.size()," failures")
	quit(0 if failures.is_empty() else 1)
