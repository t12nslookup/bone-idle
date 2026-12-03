extends Control

const ADS = [
	{"text": "Have you thought of buying a hat?", "art": 0, "shop": "Hat shop (close)"},
	{"text": "Is it cold out? Maybe buy a hat!", "art": 4, "shop": "Hat shop (close)"},
	{"text": "Is it sunny out? Maybe buy a hat!", "art": 0, "shop": "Hat shop (close)"},
	{"text": "Rain again? Consider an umbrella.", "art": 3, "shop": "Hat shop (close)"},
	{"text": "Have you considered more cheese?", "art": 1, "shop": "Cheese shop (close)"},
	{"text": "Nine out of ten mice recommend cheese.", "art": 2, "shop": "Cheese shop (close)"},
]

class AdArt extends Control:
	const PICTURES = [
		["............", "....HHHH....", "...HHHHHH...", "...HHHHHH...", "...BBBBBB...", ".HHHHHHHHHH.", ".HHHHHHHHHH.", "............"],
		["............", ".......YY...", ".....YYYY...", "...YYYYYYYY.", ".YYYYYYYYYY.", ".YY.YYYY.YY.", ".YYYY.YYYYY.", ".YYYYYYYYYY."],
		["............", "..MM....MM..", ".MMMM..MMMM.", "..MMMMMMMM..", "..MMWMMWMM..", "..MMMMMMMM..", "...MMPPMM...", "....MMMM...."],
		[".....DDD....", "...DDDDDDD..", "..DDDDDDDDD.", ".DDDDDDDDDDD", ".D.DD.DD.D.D", "......B.....", "......B.....", "....BBB....."],
		["............", "...RRRRRR...", "..RRRRRRRR..", "..RR..RRRR..", "...RRRRRR...", ".....RRR....", ".....RRR....", ".....R.R...."],
	]
	const COLORS = {"H": "#aa6039", "B": "#594337", "Y": "#eac451", "M": "#b2a7a5", "W": "#f4e9d8", "P": "#de9199", "D": "#6eb6b1", "R": "#d77358"}
	var picture = 0

	func _init() -> void:
		custom_minimum_size = Vector2(192, 128)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var pixel = minf(size.x / 12.0, size.y / 8.0)
		var origin = (size - Vector2(12, 8) * pixel) / 2.0
		for y in PICTURES[picture].size():
			for x in PICTURES[picture][y].length():
				var color = PICTURES[picture][y][x]
				if COLORS.has(color):
					draw_rect(Rect2(origin + Vector2(x, y) * pixel, Vector2(pixel, pixel)), Color(COLORS[color]))

var rng = RandomNumberGenerator.new()
var seconds_left = 0.0
var countdown: Label
var close_button: Button
var close_position = Vector2.ZERO

func _ready() -> void:
	rng.randomize()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade = ColorRect.new()
	shade.color = Color(0.1, 0.15, 0.17, 0.85)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel = PanelContainer.new()
	panel.custom_minimum_size.x = 300
	center.add_child(panel)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var ad: Dictionary = ADS[rng.randi_range(0, ADS.size() - 1)]
	var heading = Label.new()
	heading.text = "A VERY FAKE ADVERTISEMENT"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)
	var art = AdArt.new()
	art.picture = ad.art
	box.add_child(art)
	var text = Label.new()
	text.text = ad.text
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	countdown = Label.new()
	countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(countdown)
	close_button = Button.new()
	close_button.text = ad.shop if rng.randi_range(0, 1) == 1 else "Close"
	close_button.custom_minimum_size = Vector2(170, 44)
	close_button.size = close_button.custom_minimum_size
	close_button.visible = false
	close_button.pressed.connect(_close)
	add_child(close_button)
	close_position = Vector2(rng.randf(), rng.randf())
	resized.connect(_position_close)
	_position_close()
	seconds_left = rng.randf_range(3.0, 5.0)
	_update_countdown()

func _process(delta: float) -> void:
	if seconds_left <= 0.0:
		return
	seconds_left = maxf(0.0, seconds_left - delta)
	_update_countdown()
	if seconds_left == 0.0:
		close_button.visible = true
		close_button.grab_focus()

func _update_countdown() -> void:
	countdown.text = "Close available in %d..." % ceili(seconds_left) if seconds_left > 0.0 else "Find the button to close this fake ad!"

func _position_close() -> void:
	if not is_instance_valid(close_button):
		return
	var available = (size - close_button.size - Vector2(24, 24)).max(Vector2.ZERO)
	close_button.position = Vector2(12, 12) + available * close_position

func _close() -> void:
	queue_free()
