extends Control

var paper := Color("f8edd9")
var ink := Color("252740")
var x_ink := Color("2048ad")
var o_ink := Color("bd3a24")
var accent := Color("ffd36b")

var sheet := Rect2()
var wide_layout := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func set_palette(background: Color, foreground: Color, x_color: Color, o_color: Color, highlight: Color) -> void:
	paper = background
	ink = foreground
	x_ink = x_color
	o_ink = o_color
	accent = highlight
	queue_redraw()


func set_sheet(bounds: Rect2, wide: bool) -> void:
	sheet = bounds
	wide_layout = wide
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), paper)
	_draw_graph_paper()
	if wide_layout:
		_draw_registration_corner(sheet.position - Vector2(24, 13), 1.0, x_ink)
		_draw_registration_corner(sheet.end + Vector2(24, 13), -1.0, o_ink)
		_draw_doodle(sheet.end - Vector2(64, 57))


func _draw_graph_paper() -> void:
	var rule := Color(x_ink, 0.10)
	for column in range(0, ceili(size.x), 32):
		draw_line(Vector2(column, 0), Vector2(column, size.y), rule, 1)
	for row in range(0, ceili(size.y), 32):
		draw_line(Vector2(0, row), Vector2(size.x, row), rule, 1)

	# A little ink flecking between the graph rules, fixed so it never flickers.
	var fiber := Color(ink, 0.12)
	for index in 160:
		var point := Vector2(
			fmod(index * 137.0 + 29.0, maxf(size.x, 1.0)),
			fmod(index * 83.0 + 47.0, maxf(size.y, 1.0))
		)
		draw_line(point, point + Vector2(2 + index % 4, 0), fiber, 1)


func _draw_registration_corner(origin: Vector2, direction: float, color: Color) -> void:
	draw_line(origin, origin + Vector2(direction * 90, 0), color, 6)
	draw_line(origin, origin + Vector2(0, direction * 56), color, 6)
	for step in range(1, 4):
		var offset := Vector2(0, direction * (55 + step * 7))
		draw_line(origin + offset, origin + offset + Vector2(direction * (6 + step * 4), 0), Color(color, 0.55), 2)


func _draw_doodle(origin: Vector2) -> void:
	draw_set_transform(origin, deg_to_rad(-12.0))
	draw_arc(Vector2(19, 8), 22, 0, TAU, 48, Color(o_ink, 0.62), 6, true)
	draw_line(Vector2(-50, -28), Vector2(-19, 7), Color(x_ink, 0.68), 7, true)
	draw_line(Vector2(-20, -30), Vector2(-52, 6), Color(x_ink, 0.68), 7, true)
	draw_line(Vector2(34, -27), Vector2(40, -40), accent, 3, true)
	draw_line(Vector2(44, -19), Vector2(56, -28), accent, 3, true)
	draw_line(Vector2(48, -8), Vector2(62, -11), accent, 3, true)
	draw_set_transform(Vector2.ZERO)
