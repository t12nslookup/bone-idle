extends VBoxContainer

signal record_reached(depth: int)

var digger
var power_tool_levels = 0
var best_depth = 0
var status: Label
var message: Label
var grid: GridContainer
var start_button: Button

func setup(model, levels: int, best: int) -> void:
	digger = model
	power_tool_levels = levels
	best_depth = best

func _ready() -> void:
	add_theme_constant_override("separation", 6)
	var title = Label.new()
	title.text = "THE BIG DIG"
	title.add_theme_font_size_override("font_size", 19)
	add_child(title)
	var instructions = Label.new()
	instructions.text = "Tap an exposed block to spend a tool. Find +3 tools or dynamite that clears a 3x3 area. ? means something is hidden in a neighbouring block. Dig deep!"
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(instructions)
	status = Label.new()
	add_child(status)
	message = Label.new()
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(message)
	start_button = Button.new()
	start_button.custom_minimum_size.y = 44
	start_button.pressed.connect(_start)
	add_child(start_button)
	grid = GridContainer.new()
	grid.columns = digger.WIDTH
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	add_child(grid)
	_update()

func _start() -> void:
	digger.start(power_tool_levels)
	_update()

func _dig(x: int, y: int) -> void:
	if digger.dig(x, y):
		if digger.depth > best_depth:
			best_depth = digger.depth
			record_reached.emit(best_depth)
		_update()

func _update() -> void:
	status.text = "Depth: %d  |  Best: %d  |  Tools: %d" % [digger.depth, best_depth, digger.tools]
	message.text = digger.last_message if digger.started else "Start with %d tools (20 + up to 20 Power tools upgrade levels)." % (20 + mini(20, maxi(0, power_tool_levels)))
	start_button.text = "Start a new dig" if digger.started else "Start digging"
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	if not digger.started:
		return
	for y in digger.HEIGHT:
		for x in digger.WIDTH:
			var button = Button.new()
			button.custom_minimum_size = Vector2(44, 44)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if digger.rows[y][x] == digger.DUG:
				button.text = " "
				button.disabled = true
				_style_block(button, Color("#243331"), Color("#243331"))
			else:
				button.text = "?" if digger.clue(x, y) else "#"
				button.disabled = not digger.accessible(x, y)
				_style_block(button, Color("#95673e"), Color("#503e32"))
			button.pressed.connect(_dig.bind(x, y))
			grid.add_child(button)

func _style_block(button: Button, active: Color, inactive: Color) -> void:
	var style = StyleBoxFlat.new()
	style.bg_color = active
	style.border_color = active.lightened(0.25)
	style.set_border_width_all(2)
	style.set_corner_radius_all(3)
	button.add_theme_stylebox_override("normal", style)
	var hover = style.duplicate()
	hover.bg_color = active.lightened(0.15)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	var disabled = style.duplicate()
	disabled.bg_color = inactive
	disabled.border_color = inactive.lightened(0.12)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_color_override("font_disabled_color", Color("#c4ad90"))
