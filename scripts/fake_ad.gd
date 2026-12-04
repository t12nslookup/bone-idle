extends Control

const ADS = [
	{"text": "Have you thought of buying a hat?", "art": 0, "shop": "Hat shop (close)"},
	{"text": "Is it cold out? Maybe buy a hat!", "art": 4, "shop": "Hat shop (close)"},
	{"text": "Is it sunny out? Maybe buy a hat!", "art": 0, "shop": "Hat shop (close)"},
	{"text": "Rain again? Consider an umbrella.", "art": 3, "shop": "Umbrella shop (close)"},
	{"text": "Have you considered more cheese?", "art": 1, "shop": "Cheese shop (close)"},
	{"text": "Nine out of ten mice recommend cheese.", "art": 2, "shop": "Cheese shop (close)"},
	{"text": "Say cheese! It'll make you smile.", "art": 1, "shop": "Cheese shop (close)"},
	{"text": "Sagittarius: I see more onions in your diet.", "art": 5, "shop": "Onion shop (close)", "heading": "YOUR VERY FAKE HOROSCOPE"},
	{"text": "Taurus: A surprising amount of cheese is in your future.", "art": 1, "shop": "Cheese shop (close)", "heading": "YOUR VERY FAKE HOROSCOPE"},
	{"text": "Gemini: Your lucky fruit is a slightly confused apple.", "art": 6, "shop": "Fruit shop (close)", "heading": "YOUR VERY FAKE HOROSCOPE"},
	{"text": "Cancer: The stars suggest taking an umbrella. The clouds agree.", "art": 3, "shop": "Umbrella shop (close)", "heading": "YOUR VERY FAKE HOROSCOPE"},
	{"text": "Aries: Today is a good day for a new hat.", "art": 0, "shop": "Hat shop (close)", "heading": "YOUR VERY FAKE HOROSCOPE"},
	{"text": "Leo: Your confidence will grow in proportion to your hat.", "art": 0, "shop": "Hat shop (close)", "heading": "YOUR VERY FAKE HOROSCOPE"},
	{"text": "Virgo: Organise your hats. Then buy another hat.", "art": 4, "shop": "Hat shop (close)", "heading": "YOUR VERY FAKE HOROSCOPE"},
	{"text": "Libra: A difficult choice approaches: which hat?", "art": 0, "shop": "Hat shop (close)", "heading": "YOUR VERY FAKE HOROSCOPE"},
	{"text": "Scorpio: Someone admires your mysterious hat.", "art": 4, "shop": "Hat shop (close)", "heading": "YOUR VERY FAKE HOROSCOPE"},
	{"text": "Capricorn: A sensible hat will lead to an excellent afternoon.", "art": 0, "shop": "Hat shop (close)", "heading": "YOUR VERY FAKE HOROSCOPE"},
	{"text": "Aquarius: You will discover a hat you forgot you owned.", "art": 4, "shop": "Hat shop (close)", "heading": "YOUR VERY FAKE HOROSCOPE"},
	{"text": "Pisces: The stars insist you wear two hats. They will not explain.", "art": 0, "shop": "Hat shop (close)", "heading": "YOUR VERY FAKE HOROSCOPE"},
	{"text": "Cheese industry jobs! We're looking for a brie-lliant team player. Apply above.", "art": 1, "shop": "Apply now", "button_on_top": true},
	{"text": "Wanted: cheese taster. Experience preferred, crackers provided. Apply above.", "art": 1, "shop": "Apply now", "button_on_top": true},
	{"text": "Dino Daycare: A pretend nursery for little dinosaurs with big imaginations.", "art": 7, "shop": "Visit nursery (close)"},
	{"text": "Dino Daycare: Story time, play time and absolutely enormous crayons.", "art": 7, "shop": "Visit nursery (close)"},
	{"text": "Bone Appetit: Our soup is humerus-ly good.", "art": 8, "shop": "See menu (close)"},
	{"text": "The Skeleton Orchestra: We have a bone to pick with the drummer.", "art": 8, "shop": "Book tickets (close)"},
	{"text": "Tibia honest, you deserve a nice cup of tea.", "art": 8, "shop": "Tea shop (close)"},
]

class AdArt extends Control:
	const PICTURES = [
		["............", "....HHHH....", "...HHHHHH...", "...HHHHHH...", "...BBBBBB...", ".HHHHHHHHHH.", ".HHHHHHHHHH.", "............"],
		["............", ".......YY...", ".....YYYY...", "...YYYYYYYY.", ".YYYYYYYYYY.", ".YY.YYYY.YY.", ".YYYY.YYYYY.", ".YYYYYYYYYY."],
		["............", "..MM....MM..", ".MMMM..MMMM.", "..MMMMMMMM..", "..MMWMMWMM..", "..MMMMMMMM..", "...MMPPMM...", "....MMMM...."],
		[".....DDD....", "...DDDDDDD..", "..DDDDDDDDD.", ".DDDDDDDDDDD", ".D.DD.DD.D.D", "......B.....", "......B.....", "....BBB....."],
		["............", "...RRRRRR...", "..RRRRRRRR..", "..RR..RRRR..", "...RRRRRR...", ".....RRR....", ".....RRR....", ".....R.R...."],
		[".....GG.....", ".....GG.....", "...OOOOOO...", "..OOOOOOOO..", ".OOOOOOOOOO.", ".OOOOOOOOOO.", "..OOOOOOOO..", "...OOOOOO..."],
		[".....GG.....", "....GGG.....", "...RRRRRR...", "..RRRRRRRR..", "..RRRRRRRR..", "..RRRRRRRR..", "...RRRRRR...", "....RRRR...."],
		["............", ".....GGGG...", "...GGGWGGG..", "..GGGGGGGG..", ".GGGGGGGGG..", ".GGGGGGG....", "...GG.GG....", "...GG.GG...."],
		[".WW......WW.", "WWWW....WWWW", ".WWWWWWWWWW.", "..WWWWWWWW..", "..WWWWWWWW..", ".WWWWWWWWWW.", "WWWW....WWWW", ".WW......WW."],
	]
	const COLORS = {"H": "#aa6039", "B": "#594337", "Y": "#eac451", "M": "#b2a7a5", "W": "#f4e9d8", "P": "#de9199", "D": "#6eb6b1", "R": "#d77358", "G": "#82b96d", "O": "#d99b59"}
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
var ad_panel: PanelContainer
var ad_heading: Label
var ad_art: AdArt
var ad_text: Label

func _ready() -> void:
	rng.randomize()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade = ColorRect.new()
	shade.color = Color(0.1, 0.15, 0.17, 0.85)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	ad_panel = PanelContainer.new()
	ad_panel.anchor_left = 0.06
	ad_panel.anchor_top = 0.08
	ad_panel.anchor_right = 0.94
	ad_panel.anchor_bottom = 0.92
	add_child(ad_panel)
	var margin = MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	ad_panel.add_child(margin)
	var box = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	ad_heading = Label.new()
	ad_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(ad_heading)
	ad_art = AdArt.new()
	ad_art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(ad_art)
	ad_text = Label.new()
	ad_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ad_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(ad_text)
	countdown = Label.new()
	countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(countdown)
	close_button = Button.new()
	close_button.custom_minimum_size = Vector2(170, 44)
	close_button.size = close_button.custom_minimum_size
	close_button.visible = false
	close_button.pressed.connect(_close)
	add_child(close_button)
	close_button.resized.connect(_position_close)
	_set_ad(ADS[rng.randi_range(0, ADS.size() - 1)])
	resized.connect(_position_close)
	_position_close()
	seconds_left = rng.randf_range(3.0, 5.0)
	_update_countdown()

func _set_ad(ad: Dictionary) -> void:
	ad_heading.text = ad.get("heading", "A VERY FAKE ADVERTISEMENT")
	ad_art.picture = ad.art
	ad_art.queue_redraw()
	ad_text.text = ad.text
	var button_on_top: bool = ad.get("button_on_top", false)
	ad_panel.anchor_top = 0.0 if button_on_top else 0.08
	ad_panel.offset_top = 68.0 if button_on_top else 0.0
	close_button.text = ad.shop if button_on_top or rng.randi_range(0, 1) == 1 else "Close"
	close_position = Vector2(rng.randf(), 0.0 if button_on_top else rng.randf())
	_position_close()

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
