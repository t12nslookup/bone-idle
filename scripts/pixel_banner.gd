extends Control

func _init() -> void:
	custom_minimum_size = Vector2(0, 100)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var w = size.x
	draw_rect(Rect2(0, 0, w, 100), Color("#293d42"))
	draw_rect(Rect2(0, 72, w, 28), Color("#796247"))
	draw_rect(Rect2(0, 72, w, 5), Color("#b3915b"))
	# A deliberately blocky excavator and a bone, drawn without external assets.
	draw_rect(Rect2(28, 54, 100, 19), Color("#d9a64e"))
	draw_rect(Rect2(48, 29, 48, 30), Color("#e8bf68"))
	draw_rect(Rect2(55, 35, 18, 15), Color("#314c51"))
	draw_rect(Rect2(22, 72, 113, 9), Color("#263038"))
	for x in [32, 54, 76, 98, 120]:
		draw_rect(Rect2(x, 73, 8, 6), Color("#9b9b84"))
	draw_rect(Rect2(95, 31, 45, 7), Color("#e8bf68"))
	draw_rect(Rect2(132, 31, 8, 34), Color("#d9a64e"))
	draw_rect(Rect2(130, 59, 24, 8), Color("#d9a64e"))
	var bx = w - 93
	draw_rect(Rect2(bx, 47, 53, 10), Color("#f2e4bb"))
	draw_rect(Rect2(bx - 5, 42, 12, 20), Color("#f2e4bb"))
	draw_rect(Rect2(bx + 46, 42, 12, 20), Color("#f2e4bb"))
