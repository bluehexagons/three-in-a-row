extends Button

var mark := ""
var mark_color := Color.WHITE
var underprint := Color("18152c")
var number_font: Font
var number_color: Color
var square_number: int
var preview := ""
var preview_color: Color
var last_played := false
var reveal := 0.0:
	set(value):
		reveal = clampf(value, 0.0, 1.0)
		queue_redraw()


func _ready() -> void:
	for hover_signal in [mouse_entered, mouse_exited, focus_entered, focus_exited, resized]:
		hover_signal.connect(queue_redraw)


func set_mark(value: String, color: Color) -> void:
	mark_color = color
	if mark != value:
		mark = value
		reveal = 0.0
	queue_redraw()


func set_underprint(color: Color) -> void:
	underprint = color
	queue_redraw()


func set_preview(value: String, color: Color, latest: bool) -> void:
	preview = value
	preview_color = color
	last_played = latest
	queue_redraw()


func _draw() -> void:
	if mark.is_empty():
		draw_string(number_font, Vector2(10, 20), str(square_number), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, number_color)
		if not preview.is_empty() and (is_hovered() or has_focus()):
			_draw_mark(preview, Color(preview_color, 0.30), 1.0)
	else:
		_draw_mark(mark, mark_color, reveal, true)
		if last_played:
			draw_circle(Vector2(size.x - 13, 13), 3.5, mark_color, true, -1.0, true)


func _draw_mark(symbol: String, color: Color, progress: float, printed := false) -> void:
	if progress <= 0.0:
		return
	var center := size * 0.5
	var cell_extent := minf(size.x, size.y)
	var radius := cell_extent * (0.23 if symbol == "X" else 0.248)
	var width := cell_extent * 0.084
	if printed:
		var offset := Vector2(0.020, 0.024) * cell_extent
		_draw_glyph(symbol, center + offset, radius, width, Color(underprint, 0.58), progress)
	_draw_glyph(symbol, center, radius, width, color, progress)


func _draw_glyph(symbol: String, center: Vector2, radius: float, width: float, color: Color, progress: float) -> void:
	if symbol == "X":
		var first := minf(progress * 2.0, 1.0)
		var second := clampf((progress - 0.42) / 0.58, 0.0, 1.0)
		_draw_cross_stroke(center, radius, width, color, first, Vector2(1, 1))
		if second > 0.0:
			_draw_cross_stroke(center, radius, width, color, second, Vector2(-1, 1))
		return

	# A slightly uneven ring gives the two marks the same drawn-by-hand finish.
	var points := PackedVector2Array()
	var start := -PI / 2.0
	var steps := maxi(1, ceili(64 * progress))
	for index in steps + 1:
		var angle := start + TAU * progress * float(index) / steps
		var wobble := 1.0 + sin(angle * 3.0 + 0.46) * 0.045
		var point := Vector2.from_angle(angle) * radius * wobble * Vector2(1.04, 0.94)
		points.append(center + point.rotated(-0.21))
	draw_polyline(points, color, width, true)


func _draw_cross_stroke(
	center: Vector2, radius: float, width: float, color: Color, progress: float, direction: Vector2
) -> void:
	var points := PackedVector2Array()
	var start := Vector2(-0.98, -1.0)
	var finish := Vector2(0.96, 0.98)
	for index in 13:
		var amount := progress * float(index) / 12.0
		var point := start.bezier_interpolate(Vector2(-0.31, -0.42), Vector2(0.37, 0.45), finish, amount)
		points.append(center + point * direction * radius)
	draw_polyline(points, color, width, true)
