extends RefCounted
class_name AuditoriumModel

const BOARD_SIZE := 6
const INTENSITY := 6
var board: Dictionary = {}
var panels: Array[Vector2i] = []
var history: Array[Array] = []

func load_board(data: Dictionary) -> void:
	board = data.duplicate(true)
	panels.clear()
	history.clear()

static func vectors(values: Array) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for value in values:
		result.append(Vector2i(int(value[0]), int(value[1])))
	return result

func fixed_cells() -> Array[Vector2i]:
	var cells := vectors(board.get("walls", []))
	cells.append_array(vectors(board.get("emitters", [])))
	cells.append_array(vectors(board.get("seats", [])))
	return cells

func can_place(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < 6 and cell.y < 6 and not fixed_cells().has(cell) and (panels.has(cell) or panels.size() < int(board.get("budget", 0)))

func toggle(cell: Vector2i) -> bool:
	if not can_place(cell): return false
	history.append(panels.duplicate())
	if panels.has(cell): panels.erase(cell)
	else: panels.append(cell)
	return true

func undo() -> bool:
	if history.is_empty(): return false
	panels = history.pop_back()
	return true

func reset() -> void:
	if panels.is_empty(): return
	history.append(panels.duplicate())
	panels.clear()

func costs(source: Vector2i) -> Dictionary:
	var distance := {source: 0}
	var visited := {}
	while true:
		var current := Vector2i(-1, -1)
		var best := 100000
		for cell in distance:
			if not visited.has(cell) and int(distance[cell]) < best:
				best = int(distance[cell]); current = cell
		if current.x < 0: break
		visited[current] = true
		for dir in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = current + dir
			if next.x < 0 or next.x >= 6 or next.y < 0 or next.y >= 6 or vectors(board.get("walls", [])).has(next): continue
			var new_cost := best + (3 if panels.has(next) else 1)
			if new_cost < int(distance.get(next, 100000)): distance[next] = new_cost
	return distance

func exposures() -> Array[int]:
	var maps: Array[Dictionary] = []
	for emitter in vectors(board.get("emitters", [])): maps.append(costs(emitter))
	var result: Array[int] = []
	for seat in vectors(board.get("seats", [])):
		var exposure := 0
		for map in maps: exposure += maxi(0, INTENSITY - int(map.get(seat, 100000)))
		result.append(exposure)
	return result

func won() -> bool:
	for value in exposures():
		if value > 2: return false
	return true

func failed() -> bool:
	return panels.size() >= int(board.get("budget", 0)) and not won()

static func solver(data: Dictionary) -> Dictionary:
	var model := AuditoriumModel.new()
	model.load_board(data)
	var available: Array[Vector2i] = []
	for y in range(6):
		for x in range(6):
			var cell := Vector2i(x, y)
			if not model.fixed_cells().has(cell): available.append(cell)
	if model.won(): return {"minimum": 0, "witness": [], "solutions": 1}
	for count in range(1, int(data["budget"]) + 1):
		var found := 0
		var witness: Array[Vector2i] = []
		# Iterate combinations with iterative index odometer.
		var indexes: Array[int] = []
		for i in count: indexes.append(i)
		while true:
			model.panels.clear()
			for index in indexes: model.panels.append(available[index])
			if model.won():
				found += 1
				if witness.is_empty(): witness = model.panels.duplicate()
			var cursor := count - 1
			while cursor >= 0 and indexes[cursor] == available.size() - count + cursor: cursor -= 1
			if cursor < 0: break
			indexes[cursor] += 1
			for j in range(cursor + 1, count): indexes[j] = indexes[j - 1] + 1
		if found > 0: return {"minimum": count, "witness": witness, "solutions": found}
	return {"minimum": -1, "witness": [], "solutions": 0}
