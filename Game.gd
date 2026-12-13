extends Control

const Model = preload("res://Model.gd")
const INK = Color("18282d")
const CREAM = Color("f4e8cb")
const GOLD = Color("dbac69")
const CORAL = Color("cb7468")
const JADE = Color("6cae99")
const SLATE = Color("607174")
const SAVE_PATH = "user://quiet_auditorium.json"
var font: Font = preload("res://assets/NanumMyeongjo-Regular.ttf")
var boards: Array = []
var model = Model.new()
var screen := "title"
var level := 0
var unlocked := 0
var paused := false
var hover := Vector2i(-1, -1)
var focus := Vector2i(1, 2)
var pulse := 0.0
var buttons: Array[Dictionary] = []
var board_rect := Rect2()
var message := ""

func _ready() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://boards.json"))
	if data is Array: boards = data
	load_progress()
	set_process(true)
	queue_redraw()

func load_progress() -> void:
	if not FileAccess.file_exists(SAVE_PATH): return
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if data is Dictionary:
		unlocked = clampi(int(data.get("unlocked", 0)), 0, 6)

func save_progress() -> bool:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		message = "Save unavailable · play continues"
		return false
	file.store_string(JSON.stringify({"unlocked": unlocked}))
	file.close()
	return true

func begin(index: int) -> void:
	level = clampi(index, 0, 5)
	model.load_board(boards[level])
	screen = "play"; paused = false; pulse = 0
	focus = Vector2i(1, 2)
	queue_redraw()

func commit(cell: Vector2i) -> void:
	if paused or screen != "play": return
	if model.toggle(cell):
		pulse = 0.44
		if model.won():
			screen = "success"
			unlocked = maxi(unlocked, level + 1)
			save_progress()
		elif model.failed():
			screen = "failure"
		queue_redraw()

func recover(action: String) -> void:
	if screen != "play" and screen != "failure": return
	if paused: return
	if action == "undo": model.undo()
	elif action == "reset": model.reset()
	if screen == "failure" and not model.failed(): screen = "play"
	queue_redraw()

func advance() -> void:
	if level < 5: begin(level + 1)
	else:
		screen = "complete"; save_progress(); queue_redraw()

func _process(delta: float) -> void:
	if pulse > 0:
		pulse = maxf(0, pulse - delta)
		queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hover = cell_at(event.position)
		queue_redraw()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		pointer(event.position)
	if event is InputEventScreenTouch and event.pressed:
		pointer(event.position)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT: focus.x = maxi(0, focus.x - 1)
			KEY_RIGHT: focus.x = mini(5, focus.x + 1)
			KEY_UP: focus.y = maxi(0, focus.y - 1)
			KEY_DOWN: focus.y = mini(5, focus.y + 1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if screen == "title": begin(unlocked if unlocked < 6 else 0)
				elif screen == "play": commit(focus)
				elif screen == "success": advance()
				elif screen == "failure": begin(level)
				elif screen == "complete": begin(0)
			KEY_Z:
				recover("undo")
			KEY_R:
				recover("reset")
			KEY_ESCAPE, KEY_P:
				if screen == "play": paused = not paused
		queue_redraw()

func pointer(pos: Vector2) -> void:
	for item in buttons:
		if item["rect"].has_point(pos):
			var action: String = item["action"]
			match action:
				"start": begin(unlocked if unlocked < 6 else 0)
				"levels": screen = "levels"
				"title": screen = "title"; paused = false
				"next": advance()
				"retry": begin(level if screen == "failure" else 0)
				"undo":
					recover("undo")
				"reset":
					recover("reset")
				"pause": paused = not paused
				_:
					if action.begins_with("level:"): begin(int(action.get_slice(":", 1)))
			queue_redraw()
			return
	var cell := cell_at(pos)
	if cell.x >= 0: commit(cell)

func cell_at(pos: Vector2) -> Vector2i:
	if screen != "play" or not board_rect.has_point(pos): return Vector2i(-1, -1)
	var step := board_rect.size.x / 6.0
	return Vector2i(clampi(int((pos.x - board_rect.position.x) / step), 0, 5), clampi(int((pos.y - board_rect.position.y) / step), 0, 5))

func text(value: String, at: Vector2, size: int, color: Color = CREAM, center: bool = false) -> void:
	var x := at.x
	if center: x -= font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x / 2.0
	draw_string(font, Vector2(x, at.y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func button(label: String, action: String, rect: Rect2, emphasized := false) -> void:
	buttons.append({"action": action, "rect": rect})
	draw_rect(rect, GOLD if emphasized else Color("31454a"), true)
	draw_rect(rect, Color("eed4a7") if emphasized else SLATE, false, 1.5)
	text(label, rect.position + Vector2(rect.size.x / 2, rect.size.y / 2 + 7), 18, INK if emphasized else CREAM, true)

func ornament(center: Vector2, radius: float, color: Color) -> void:
	draw_arc(center, radius, 0, TAU, 48, color, 2.0, true)
	draw_circle(center, 3, color)

func preview_routes(proposed: Vector2i, emitters: Array[Vector2i], seats: Array[Vector2i], step: float) -> void:
	# Dashed least-loss paths previewed only while considering a panel change.
	var installed: bool = model.panels.has(proposed)
	if installed: model.panels.erase(proposed)
	else: model.panels.append(proposed)
	for emitter in emitters:
		var distances: Dictionary = model.costs(emitter)
		for seat in seats:
			var current: Vector2i = seat
			for guard in 36:
				if current == emitter or not distances.has(current): break
				var previous := Vector2i(-1,-1)
				var entry_cost := 3 if model.panels.has(current) else 1
				for dir in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var neighbor: Vector2i = current + dir
					if distances.has(neighbor) and int(distances[neighbor]) + entry_cost == int(distances[current]):
						previous = neighbor
						break
				if previous.x < 0: break
				var a := board_rect.position + (Vector2(current)+Vector2(.5,.5))*step
				var b := board_rect.position + (Vector2(previous)+Vector2(.5,.5))*step
				for dash in 4:
					draw_line(a.lerp(b, float(dash)/4),a.lerp(b, float(dash+.55)/4),Color("b7bebb99"),2)
				current = previous
	if installed: model.panels.append(proposed)
	else: model.panels.erase(proposed)

func _draw() -> void:
	buttons.clear()
	var s := size
	draw_rect(Rect2(Vector2.ZERO, s), INK)
	# Art direction: a miniature art-deco theater program in deep ink, brass and velvet.
	for i in range(0, int(s.y), 34):
		draw_line(Vector2(0, i), Vector2(s.x, i), Color("24383b"), 1)
	draw_rect(Rect2(12, 12, s.x - 24, s.y - 24), GOLD.darkened(0.43), false, 2)
	draw_rect(Rect2(18, 18, s.x - 36, s.y - 36), GOLD.darkened(0.72), false, 1)
	ornament(Vector2(s.x / 2, 41), 13, GOLD)
	if screen == "title":
		text("QUIET", Vector2(s.x/2, s.y * 0.29), clampi(int(s.x/10), 42, 86), CREAM, true)
		text("AUDITORIUM", Vector2(s.x/2, s.y * 0.37), clampi(int(s.x/16), 27, 54), GOLD, true)
		text("고요한 객석  ·  A puzzle in six acts", Vector2(s.x/2, s.y * 0.44), 19, CREAM, true)
		for i in 5:
			ornament(Vector2(s.x/2 + (i-2)*48, s.y*0.54), 11, GOLD.darkened(float(abs(i-2))*0.12))
		button("ENTER THE HALL", "start", Rect2(s.x/2-140, s.y*0.65, 280, 58), true)
		button("ACT SELECT", "levels", Rect2(s.x/2-140, s.y*0.75, 280, 54))
		text("Every seat must hear 2 or less.", Vector2(s.x/2, s.y*0.92), 15, SLATE.lightened(0.4), true)
	elif screen == "levels":
		text("SELECT AN ACT", Vector2(s.x/2, s.y*.18), 36, GOLD, true)
		var bw := minf(270, (s.x-62)/2)
		for i in 6:
			var x := s.x/2 + ((i%2)-1)*bw + (0 if i%2 == 0 else 8)
			var y := s.y*.28 + int(i/2)*76
			if i <= unlocked: button("0%d  %s" % [i+1, str(boards[i]["name"])], "level:%d" % i, Rect2(x, y, bw-8, 60))
			else: text("0%d  — locked" % (i+1), Vector2(x+8, y+38), 19, SLATE)
		button("BACK", "title", Rect2(s.x/2-110, s.y*.79, 220, 54))
	elif screen == "complete":
		text("THE HALL IS QUIET", Vector2(s.x/2, s.y*.32), clampi(int(s.x/17), 28, 52), GOLD, true)
		text("모든 객석이 고요합니다", Vector2(s.x/2, s.y*.42), 25, CREAM, true)
		text("Six acts cleared. The encore is yours.", Vector2(s.x/2, s.y*.51), 19, CREAM, true)
		button("PLAY AGAIN", "retry", Rect2(s.x/2-135, s.y*.62, 270, 58), true)
		button("CHOOSE AN ACT", "levels", Rect2(s.x/2-135, s.y*.73, 270, 54))
	else:
		draw_game(s)

func draw_game(s: Vector2) -> void:
	var b: Dictionary = boards[level]
	text("ACT %02d / 06" % (level+1), Vector2(s.x/2, 82), 16, GOLD, true)
	text(str(b["name"]).to_upper(), Vector2(s.x/2, 119), clampi(int(s.x/20), 24, 37), CREAM, true)
	if level == 0:
		text("LESSON · Tap the glowing aisle to place a panel", Vector2(s.x/2, 150), clampi(int(s.x/32), 12, 17), GOLD, true)
	else: text("Place panels to soften every seat to 2 or less", Vector2(s.x/2, 150), clampi(int(s.x/33), 12, 17), GOLD, true)
	# Reserve the bottom stack first. Godot's expand stretch changes logical size
	# with aspect ratio, so derive the board from actual Control coordinates.
	var board_top := maxf(169, s.y * .22)
	var select_y := s.y - 73
	var board_side := minf(minf(s.x - 48, s.y * .52), select_y - 129 - board_top)
	board_rect = Rect2(Vector2((s.x-board_side)/2, board_top), Vector2(board_side, board_side))
	var step := board_side/6
	var walls = Model.vectors(b["walls"])
	var emitters = Model.vectors(b["emitters"])
	var seats = Model.vectors(b["seats"])
	var values = model.exposures()
	var preview = hover if screen == "play" and model.can_place(hover) and not paused else focus if screen == "play" and model.can_place(focus) and not paused else Vector2i(-1,-1)
	var preview_values: Array[int] = []
	if preview.x >= 0:
		var installed: bool = model.panels.has(preview)
		if installed: model.panels.erase(preview)
		else: model.panels.append(preview)
		preview_values = model.exposures()
		if installed: model.panels.append(preview)
		else: model.panels.erase(preview)
	for y in 6:
		for x in 6:
			var c := Vector2i(x,y)
			var r := Rect2(board_rect.position + Vector2(x,y)*step + Vector2.ONE*1.5, Vector2.ONE*(step-3))
			draw_rect(r, Color("33494a") if (x+y)%2 == 0 else Color("2b4144"))
			draw_rect(r.grow(-4), Color("60736a"), false, 1)
			var mid := r.get_center()
			if walls.has(c):
				draw_rect(r, Color("15282d"))
				for t in 3: draw_line(r.position+Vector2(6, 9+t*step/4), r.position+Vector2(step-6, 9+t*step/4), GOLD.darkened(.58), 2)
			elif emitters.has(c):
				draw_circle(mid, step*.35, GOLD.darkened(.55))
				ornament(mid, step*.27, GOLD)
				for ray in 8:
					var angle := TAU*ray/8
					draw_line(mid+Vector2.from_angle(angle)*step*.35, mid+Vector2.from_angle(angle)*step*.45, GOLD, 2)
				text("6", mid+Vector2(0,7), 19, CREAM, true)
			elif seats.has(c):
				var idx := seats.find(c)
				var safe: bool = int(values[idx]) <= 2
				var color := JADE if safe else CORAL
				draw_circle(mid, step*.35, Color("192b2e"))
				draw_arc(mid, step*.32, PI*.15, PI*.85, 20, color, 5)
				draw_rect(Rect2(mid+Vector2(-step*.24, -step*.19), Vector2(step*.48, step*.41)), color.darkened(.38))
				text(("✓ " if safe else "! ") + str(mini(9, values[idx])), mid+Vector2(0, 7), clampi(int(step*.25), 15, 21), CREAM, true)
				if preview_values.size()>idx and preview_values[idx]!=values[idx]:
					text("→%d" % mini(9, preview_values[idx]), mid+Vector2(0, -step*.28), 13, Color("cad1ca"), true)
			elif model.panels.has(c):
				draw_rect(r.grow(-step*.18), GOLD.darkened(.28))
				draw_line(mid+Vector2(-step*.19,-step*.19), mid+Vector2(step*.19,step*.19), CREAM, 3)
				draw_line(mid+Vector2(step*.19,-step*.19), mid+Vector2(-step*.19,step*.19), CREAM, 3)
			elif c == preview:
				for k in 4:
					var px := r.position.x+5+k*(step-10)/4
					draw_line(Vector2(px,r.position.y+5),Vector2(px+(step-10)/8,r.position.y+5),CREAM.darkened(.23),2)
					draw_line(Vector2(px,r.end.y-5),Vector2(px+(step-10)/8,r.end.y-5),CREAM.darkened(.23),2)
				ornament(mid, step*.27, GOLD)
			elif level==0 and c==Vector2i(2,2) and model.panels.is_empty():
				ornament(mid, step*.25, GOLD)
			if c==focus and not paused: draw_rect(r.grow(-2), CREAM, false, 2)
	if preview.x >= 0: preview_routes(preview, emitters, seats, step)
	if pulse>0:
		var progress := 1-pulse/.44
		for emitter in emitters:
			var mid := board_rect.position + (Vector2(emitter)+Vector2(.5,.5))*step
			draw_arc(mid, step*(.5+progress*2), 0, TAU, 50, Color(GOLD, pulse/.44*.52), 2)
	draw_rect(board_rect.grow(4), GOLD, false, 2)
	var below := board_rect.end.y+24
	text("PANELS  %d / %d     ·     PAR %d" % [model.panels.size(), int(b["budget"]), int(b["par"])], Vector2(s.x/2, below), 18, GOLD, true)
	text("! above limit     ✓ quiet     tap panel to remove", Vector2(s.x/2, below+26), clampi(int(s.x/37), 11, 15), CREAM, true)
	var y := board_rect.end.y + 63
	var gap := 5.0
	var bw := minf(158, (s.x-42)/3)
	var left := (s.x-(bw*3+gap*2))/2
	button("UNDO · Z", "undo", Rect2(left,y,bw,54))
	button("RESET · R", "reset", Rect2(left+bw+gap,y,bw,54))
	button("PAUSE · P" if not paused else "RESUME", "pause", Rect2(left+(bw+gap)*2,y,bw,54))
	if screen == "success":
		var overlay_top := board_rect.get_center().y - 83
		draw_rect(Rect2(20, overlay_top, s.x-40, 166), Color("14282beb"))
		text("ACT COMPLETE", Vector2(s.x/2, overlay_top+53), 32, GOLD, true)
		text("All seats at 2 or less", Vector2(s.x/2, overlay_top+84), 18, CREAM, true)
		button("NEXT ACT" if level<5 else "FINALE", "next", Rect2(s.x/2-110, overlay_top+99, 220, 56), true)
	if screen == "failure":
		var overlay_top := board_rect.get_center().y - 83
		draw_rect(Rect2(20, overlay_top, s.x-40, 166), Color("14282beb"))
		text("ACT FAILED", Vector2(s.x/2, overlay_top+48), 32, CORAL, true)
		text("Panels spent · seats still loud", Vector2(s.x/2, overlay_top+80), clampi(int(s.x/25), 14, 18), CREAM, true)
		button("RESTART ACT", "retry", Rect2(s.x/2-110, overlay_top+99, 220, 56), true)
	if paused and screen=="play":
		draw_rect(board_rect, Color("14282ddd"))
		text("INTERMISSION", board_rect.get_center()+Vector2(0,6), 32, GOLD, true)
	button("ACT SELECT", "levels", Rect2(s.x/2-105,select_y,210,49))
	if message!="": text(message, Vector2(s.x/2,s.y-78), 12, CORAL, true)
