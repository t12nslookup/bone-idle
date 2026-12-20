extends RefCounted

const WIDTH = 5
const HEIGHT = 6
const EMPTY = 0
const TOOLS = 1
const DYNAMITE = 2
const DUG = 3

var rng = RandomNumberGenerator.new()
var rows: Array = []
var top_depth = 0
var depth = 0
var tools = 0
var started = false
var last_message = ""

func _init() -> void:
	rng.randomize()

func start(power_tool_levels: int) -> void:
	rows.clear()
	top_depth = 0
	depth = 0
	tools = 20 + mini(20, maxi(0, power_tool_levels))
	started = true
	last_message = "Find tools and dynamite to keep digging!"
	for _i in HEIGHT:
		_append_row()

func _append_row() -> void:
	var row = []
	for _x in WIDTH:
		var roll = rng.randf()
		row.append(TOOLS if roll < 0.08 else (DYNAMITE if roll < 0.13 else EMPTY))
	rows.append(row)

func accessible(x: int, y: int) -> bool:
	if not started or tools <= 0 or x < 0 or x >= WIDTH or y < 0 or y >= HEIGHT or rows[y][x] == DUG:
		return false
	if y == 0:
		return true
	for offset in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		var nx = x + offset.x
		var ny = y + offset.y
		if nx >= 0 and nx < WIDTH and ny >= 0 and ny < HEIGHT and rows[ny][nx] == DUG:
			return true
	return false

func clue(x: int, y: int) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var nx = x + dx
			var ny = y + dy
			if nx >= 0 and nx < WIDTH and ny >= 0 and ny < HEIGHT and (dx != 0 or dy != 0):
				if rows[ny][nx] in [TOOLS, DYNAMITE]:
					return true
	return false

func dig(x: int, y: int) -> bool:
	if not accessible(x, y):
		return false
	tools -= 1
	var pending: Array[Vector2i] = [Vector2i(x, y)]
	var found_tools = 0
	var explosions = 0
	while not pending.is_empty():
		var cell: Vector2i = pending.pop_back()
		if cell.x < 0 or cell.x >= WIDTH or cell.y < 0 or cell.y >= HEIGHT or rows[cell.y][cell.x] == DUG:
			continue
		var item: int = rows[cell.y][cell.x]
		rows[cell.y][cell.x] = DUG
		depth = maxi(depth, top_depth + cell.y + 1)
		if item == TOOLS:
			tools += 3
			found_tools += 3
		elif item == DYNAMITE:
			explosions += 1
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					pending.append(cell + Vector2i(dx, dy))
	while depth > top_depth + HEIGHT - 1:
		rows.pop_front()
		top_depth += 1
		_append_row()
	if explosions > 0 or found_tools > 0:
		last_message = "%d explosion(s), +%d tools!" % [explosions, found_tools]
	else:
		last_message = "Keep digging!"
	if tools == 0:
		last_message = "Out of tools! Start another dig."
	return true
