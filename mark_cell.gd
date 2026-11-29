extends Button

const RING_START_ANGLE := -PI / 2.0
const CROSS_RADIUS := 0.23
const RING_RADIUS := 0.248

var mark := ""
var mark_color := Color.WHITE
var underprint := Color("18152c")
var number_font: Font
var number_color: Color
var square_number: int
var preview := ""
var preview_color: Color
var last_played := false
var pointer_preview := false
var paper_color: Color
var stroke_transform := Transform2D.IDENTITY
var stroke_weight := 1.0
var cross_reach := Vector2.ONE
var cross_bow := Vector2.ZERO
var ring_phase := 0.0
var ring_wobble := 0.045
var impression := 0.0:
	set(value):
		impression = value
		queue_redraw()
var reveal := 0.0:
	set(value):
		reveal = clampf(value, 0.0, 1.0)
		queue_redraw()
var stamp_tween: Tween


func _ready() -> void:
	for hover_signal in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up, resized]:
		hover_signal.connect(queue_redraw)


func set_mark(value: String, color: Color) -> void:
	mark_color = color
	if mark != value:
		if stamp_tween:
			stamp_tween.kill()
		mark = value
		reveal = 0.0
		impression = 0.0
	queue_redraw()


func set_underprint(color: Color) -> void:
	underprint = color
	queue_redraw()


func set_preview(value: String, color: Color, latest: bool) -> void:
	preview = value
	preview_color = color
	last_played = latest
	queue_redraw()


func set_pointer_preview(enabled: bool) -> void:
	pointer_preview = enabled
	queue_redraw()


func set_handwriting(seed_value: int) -> void:
	# Derive the entire shape together so every layer and animation frame agrees.
	var variation := RandomNumberGenerator.new()
	variation.seed = seed_value
	var tilt := variation.randf_range(-0.19, 0.19)
	var proportions := Vector2(variation.randf_range(0.88, 1.12), variation.randf_range(0.88, 1.12))
	var slant := variation.randf_range(-0.12, 0.12)
	stroke_transform = Transform2D(tilt, proportions, slant, Vector2.ZERO)
	stroke_weight = variation.randf_range(0.86, 1.14)
	cross_reach = Vector2(variation.randf_range(0.90, 1.10), variation.randf_range(0.90, 1.10))
	cross_bow = Vector2(variation.randf_range(-0.24, 0.24), variation.randf_range(-0.24, 0.24))
	ring_phase = variation.randf_range(0.0, TAU)
	ring_wobble = variation.randf_range(0.026, 0.088)
	queue_redraw()


func stamp(animate: bool) -> void:
	if stamp_tween:
		stamp_tween.kill()
		stamp_tween = null
	reveal = 1.0
	impression = 0.0
	if not animate:
		return
	# Start with visible ink on the same frame as input.
	reveal = 0.22
	impression = 1.0
	var cross := mark == "X"
	stamp_tween = create_tween().set_parallel()
	stamp_tween.tween_property(self, "reveal", 1.0, 0.14 if cross else 0.19).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	stamp_tween.tween_property(self, "impression", 0.0, 0.30 if cross else 0.38)


func _draw() -> void:
	if mark.is_empty():
		draw_string(number_font, Vector2(10, 20), str(square_number), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, number_color)
		if not preview.is_empty() and (is_hovered() if pointer_preview else has_focus()):
			_draw_preview()
	else:
		var bounce := sin(impression * TAU) * impression * (0.20 if mark == "X" else 0.11)
		var zoom := 1.0 + bounce
		if impression > 0.0 and mark == "O":
			_draw_ring_ripple(zoom)
		_draw_mark(mark, mark_color, reveal, true, zoom)
		if impression > 0.0 and mark == "X":
			_draw_cross_flicks(zoom)
		if last_played:
			var dot := Vector2(size.x - 13, 13)
			draw_circle(dot, 5.0, Color(mark_color, 0.24), false, 1.2, true)
			draw_circle(dot, 2.4, mark_color, true, -1.0, true)


func _draw_preview() -> void:
	var draw_mode := get_draw_mode()
	var held := draw_mode == DRAW_PRESSED
	var face_style := &"normal"
	if held:
		face_style = &"pressed"
	elif draw_mode == DRAW_HOVER:
		face_style = &"hover"
	var face := get_theme_stylebox(face_style) as StyleBoxFlat
	# Blend into the flat tile once so overlapping strokes and caps keep a uniform tint.
	var ink := face.bg_color.lerp(preview_color, 0.48 if held else 0.27)
	_draw_mark(preview, ink, 1.0, false, 0.86 if held else 0.94)


func _draw_cross_flicks(zoom: float) -> void:
	var extent := minf(size.x, size.y)
	var center := size * 0.5
	for i in 4:
		var stroke := i % 2
		var end := 0.0 if i < 2 else 1.0
		# Stagger the flicks so the tip of each stroke releases its ink last.
		var delay := 0.02 + stroke * 0.23 + end * (0.14 + stroke * 0.06)
		var travel := clampf((1.0 - impression - delay) / (1.0 - delay), 0.0, 1.0)
		var strength := smoothstep(0.0, 0.16, travel) * (1.0 - travel)
		if strength <= 0.0:
			continue
		var endpoint := _cross_point(stroke, end)
		var inside := _cross_point(stroke, lerpf(0.06, 0.94, end))
		var direction := inside.direction_to(endpoint)
		var normal := direction.orthogonal()
		var cap := center + endpoint * extent * CROSS_RADIUS * zoom
		var start := cap + (direction * (0.040 + travel * 0.064) + normal * 0.016) * extent
		var tip := start + direction * extent * 0.069 * (1.0 - travel)
		var flick_width := extent * (0.008 + 0.016 * strength)
		draw_line(start, tip, Color(mark_color, strength), flick_width, true)
		var fleck := start - normal * extent * 0.043 + direction * extent * 0.020
		draw_line(fleck, fleck + direction * extent * 0.030, Color(mark_color, strength * 0.68), flick_width * 0.52, true)


func _draw_ring_ripple(zoom: float) -> void:
	var extent := minf(size.x, size.y)
	var center := size * 0.5
	var age := 1.0 - impression
	var radius := extent * RING_RADIUS * zoom
	var gap := extent * (0.052 + age * 0.059)
	var drift := smoothstep(0.50, 1.0, age) * 0.20
	var head := RING_START_ANGLE + TAU * (reveal + drift)
	var strength := smoothstep(0.0, 0.14, age) * impression
	for trail in 2:
		var arc := PackedVector2Array()
		var sweep := 1.10 if trail == 0 else 0.52
		var angle := head - trail * PI
		for i in 15:
			arc.append(center + _ring_ripple_point(angle - sweep * (1.0 - i / 14.0), radius, gap))
		draw_polyline(arc, Color(mark_color, strength * 0.68), extent * 0.018, true)
		var droplet := center + _ring_ripple_point(angle + 0.17, radius, gap)
		draw_circle(droplet, extent * 0.018 * strength, Color(mark_color, strength), true, -1.0, true)


func _ring_ripple_point(angle: float, radius: float, gap: float) -> Vector2:
	var tangent := _ring_point(angle - 0.02).direction_to(_ring_point(angle + 0.02))
	return _ring_point(angle) * radius + tangent.orthogonal() * gap


func win_burst_vector(direction: Vector2) -> Vector2:
	if mark == "O":
		return _ring_point(direction.angle())
	return stroke_transform * direction


func _draw_mark(symbol: String, color: Color, progress: float, printed: bool, zoom: float) -> void:
	if progress <= 0.0:
		return
	var center := size * 0.5
	var cell_extent := minf(size.x, size.y) * zoom
	var radius := cell_extent * (CROSS_RADIUS if symbol == "X" else RING_RADIUS)
	var width := cell_extent * 0.084 * stroke_weight
	if printed:
		var offset := Vector2(0.020, 0.024) * cell_extent
		_draw_glyph(symbol, center + offset, radius, width, Color(underprint, 0.42), progress)
	_draw_glyph(symbol, center, radius, width, color, progress)
	# A narrow registration highlight reads like a second ink pass.
	if printed:
		var highlight_offset := Vector2(-0.012, -0.016) * cell_extent
		_draw_glyph(symbol, center + highlight_offset, radius * 0.94, width * 0.15, Color(paper_color, 0.28), progress)


func _draw_glyph(symbol: String, center: Vector2, radius: float, width: float, color: Color, progress: float) -> void:
	if symbol == "X":
		var first := minf(progress * 2.0, 1.0)
		var second := clampf((progress - 0.42) / 0.58, 0.0, 1.0)
		_draw_cross_stroke(center, radius, width, color, first, 0)
		if second > 0.0:
			_draw_cross_stroke(center, radius, width, color, second, 1)
		return

	# A slightly uneven ring gives the two marks the same drawn-by-hand finish.
	var points := PackedVector2Array()
	var steps := maxi(1, ceili(64 * progress))
	for index in steps + 1:
		var angle := RING_START_ANGLE + TAU * progress * float(index) / steps
		points.append(center + _ring_point(angle) * radius)
	draw_polyline(points, color, width, true)
	if progress < 1.0:
		draw_circle(points[-1], width * 0.5, color, true, -1.0, true)


func _ring_point(angle: float) -> Vector2:
	var wobble := 1.0 + sin(angle * 3.0 + ring_phase) * ring_wobble
	var point := Vector2.from_angle(angle) * wobble * Vector2(1.04, 0.94)
	return stroke_transform * point.rotated(-0.21)


func _cross_point(stroke: int, progress: float) -> Vector2:
	var start := Vector2(-0.98, -1.0)
	var finish := Vector2(0.96, 0.98)
	var bow := cross_bow[stroke]
	var curve := Vector2(bow, -bow)
	var first_control := Vector2(-0.31, -0.42) + curve
	var second_control := Vector2(0.37, 0.45) + curve
	var point := start.bezier_interpolate(first_control, second_control, finish, progress)
	var direction := Vector2(1.0 if stroke == 0 else -1.0, 1.0)
	return stroke_transform * (point * direction * cross_reach[stroke])


func _draw_cross_stroke(center: Vector2, radius: float, width: float, color: Color, progress: float, stroke: int) -> void:
	var points := PackedVector2Array()
	for index in 13:
		var amount := progress * float(index) / 12.0
		points.append(center + _cross_point(stroke, amount) * radius)
	draw_polyline(points, color, width, true)
	draw_circle(points[0], width * 0.44, color, true, -1.0, true)
	draw_circle(points[-1], width * 0.44, color, true, -1.0, true)
