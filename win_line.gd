extends Control

const MarkCell := preload("res://mark_cell.gd")

var grid: GridContainer
var line_cells: Array[int] = []
var ink := Color("18152c")
var marker := Color("ffd36b")
var progress := 0.0:
	set(value):
		progress = value
		queue_redraw()
var burst := 0.0:
	set(value):
		burst = value
		queue_redraw()
var winner_ink := Color.WHITE
var winner_mark := ""

var active_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.sort_children.connect(queue_redraw)


func set_palette(foreground: Color, accent: Color) -> void:
	ink = foreground
	marker = accent
	queue_redraw()


func show_win(cells: Array[int], mark: String, color: Color, animate := true) -> void:
	if active_tween:
		active_tween.kill()
		active_tween = null
	line_cells = cells.duplicate()
	winner_mark = mark
	winner_ink = color
	burst = 0.0
	if not animate:
		progress = 1.0
		return
	progress = 0.0
	active_tween = create_tween()
	active_tween.tween_interval(0.10)
	active_tween.tween_property(self, "progress", 1.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	active_tween.tween_callback(func(): burst = 1.0)
	active_tween.tween_property(self, "burst", 0.0, 0.48)


func clear_win() -> void:
	if active_tween:
		active_tween.kill()
		active_tween = null
	line_cells.clear()
	progress = 0.0
	burst = 0.0
	queue_redraw()


func _draw() -> void:
	if line_cells.size() != 3 or progress <= 0.0:
		return
	var start := _cell_center(line_cells[0])
	var finish := _cell_center(line_cells[2])
	var direction := start.direction_to(finish)
	var extension := minf(size.x, size.y) * 0.09
	start -= direction * extension
	finish += direction * extension
	var animated_finish := start.lerp(finish, progress)
	var normal := Vector2(-direction.y, direction.x)
	var width := minf(size.x, size.y) * 0.019
	var offset := normal * width * 0.27
	draw_line(start + offset, animated_finish + offset, Color(ink, 0.72), width, true)
	draw_line(start, animated_finish, marker, width, true)
	draw_circle(start, width * 0.5, marker, true, -1.0, true)
	draw_circle(animated_finish, width * 0.5, marker, true, -1.0, true)
	if is_equal_approx(progress, 1.0):
		var tick := (normal + direction * 0.18) * width * 0.92
		draw_line(start - tick, start + tick, ink, 2.0, true)
		draw_line(finish - tick, finish + tick, ink, 2.0, true)
		if burst > 0.0:
			_draw_burst(start, -direction, width, line_cells[0])
			_draw_burst(finish, direction, width, line_cells[2])


func _draw_burst(origin: Vector2, direction: Vector2, width: float, cell_index: int) -> void:
	var cell := grid.get_child(cell_index) as MarkCell
	for i in range(-2, 3):
		var ray := cell.win_burst_vector(direction.rotated(i * 0.42))
		var distance := width * (1.0 + (1.0 - burst) * 2.4)
		var start := origin + ray * distance
		var color := marker if i % 2 == 0 else winner_ink
		if winner_mark == "O":
			draw_circle(start, width * (0.18 + burst * 0.22), Color(color, burst), false, 1.6, true)
		else:
			draw_line(start, start + ray * width * 0.85 * burst, Color(color, burst), 2.5, true)


func _cell_center(index: int) -> Vector2:
	var cell := grid.get_child(index) as Control
	return cell.position + cell.size * 0.5
