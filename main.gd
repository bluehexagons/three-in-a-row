extends Control

const Backdrop := preload("res://backdrop.gd")
const MarkCell := preload("res://mark_cell.gd")
const WinLine := preload("res://win_line.gd")
const Typeface := preload("res://fonts/BricolageGrotesque.ttf")

var PAPER: Color
var PANEL: Color
var CELL: Color
var CELL_HOVER: Color
var X_COLOR: Color
var O_COLOR: Color
var WIN_COLOR: Color
var TEXT: Color
var MUTED: Color
var ACCENT: Color
var ACCENT_TEXT: Color
var SHADOW: Color
var CONTROL_HOVER: Color
var CONTROL_PRESSED: Color
var ACCENT_HOVER: Color
var FRAME_EDGE: Color
var FRAME_TEXT: Color
var FRAME_MUTED: Color
var FRAME_X: Color
var FRAME_O: Color
var BORDER: Color
var FOCUS: Color
const CPU_REPLY_SECONDS := 0.24
const CPU_LEVELS := ["CASUAL", "TACTICAL", "PERFECT"]
const WIN_LINES := [
	[0, 1, 2], [3, 4, 5], [6, 7, 8],
	[0, 3, 6], [1, 4, 7], [2, 5, 8],
	[0, 4, 8], [2, 4, 6]
]

var board: Array[String] = ["", "", "", "", "", "", "", "", ""]
var turn := "X"
var game_over := false
var vs_cpu := true
var cpu_level := 1
var reset_armed := false
var dark_mode := false
var theme_preference := "system"
var reduced_motion := false
var pointer_input := false
var compact_header := false
var motion_preference := "system"
var last_move := -1
var handwriting_seed := randi()
var winning_cells: Array[int] = []
var score_save_path := "user://match_scores.cfg"
var scores := {
	"cpu": {"x": 0, "o": 0, "draws": 0},
	"local": {"x": 0, "o": 0, "draws": 0}
}

var cells: Array = []
var status_label: Label
var status_badge: PanelContainer
var status_symbol: Label
var move_label: Label
var shell: Control
var masthead: HBoxContainer
var title_label: Label
var header_rule: ColorRect
var sidebar: VBoxContainer
var setup_heading: Label
var action_row: BoxContainer
var shortcuts: VBoxContainer
var about_card: PanelContainer
var motion_button: Button
var reset_overlay: Control
var reset_card: PanelContainer
var reset_description: Label
var reset_cancel_button: Button
var reset_confirm_button: Button
var body_font := _new_font(550, 14)
var button_font := _new_font(750, 14)
var score_x_value: Label
var score_draw_value: Label
var score_o_value: Label
var x_name_label: Label
var o_name_label: Label
var score_x_card: PanelContainer
var score_o_card: PanelContainer
var score_draw_card: PanelContainer
var cpu_button: Button
var local_button: Button
var difficulty_button: OptionButton
var theme_button: Button
var round_button: Button
var clear_button: Button
var about_button: Button
var about_overlay: Control
var about_close_button: Button
var about_body_label: Label
var backdrop: Control
var board_card: PanelContainer
var win_line: Control
var cpu_timer := Timer.new()
var round_transition_tween: Tween
var score_tween: Tween
var animated_score: Label
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()
	_load_scores()
	dark_mode = _resolved_dark_mode(theme_preference, _browser_prefers_dark())
	reduced_motion = motion_preference == "reduced" or (
		motion_preference == "system" and _browser_preference("(prefers-reduced-motion: reduce)")
	)
	_apply_palette_values()
	cpu_timer.one_shot = true
	cpu_timer.timeout.connect(_finish_cpu_turn)
	add_child(cpu_timer)
	_build_ui()
	_update_ui()
	resized.connect(_layout_ui)


func _input(event: InputEvent) -> void:
	var pointer_event := event is InputEventMouse or event is InputEventScreenTouch
	if pointer_input == pointer_event or not (pointer_event or event is InputEventKey):
		return
	pointer_input = pointer_event
	for cell in cells:
		cell.set_pointer_preview(pointer_input)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo or event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	if reset_armed:
		if event.keycode == KEY_ESCAPE:
			_disarm_reset()
			get_viewport().set_input_as_handled()
		return
	if about_overlay.visible:
		if event.keycode == KEY_ESCAPE:
			_hide_about()
			get_viewport().set_input_as_handled()
		return
	if event.keycode >= KEY_1 and event.keycode <= KEY_9:
		_cell_pressed(event.keycode - KEY_1)
	elif event.keycode >= KEY_KP_1 and event.keycode <= KEY_KP_9:
		_cell_pressed(event.keycode - KEY_KP_1)
	elif event.keycode == KEY_R:
		_start_new_round()
	elif event.keycode == KEY_D and vs_cpu:
		_cycle_difficulty()
	elif event.keycode == KEY_T:
		_toggle_theme()
	else:
		return
	get_viewport().set_input_as_handled()


func _build_ui() -> void:
	backdrop = Backdrop.new()
	backdrop.set_palette(PAPER, TEXT, X_COLOR, O_COLOR, ACCENT)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	shell = Control.new()
	add_child(shell)

	masthead = HBoxContainer.new()
	masthead.alignment = BoxContainer.ALIGNMENT_CENTER
	masthead.add_theme_constant_override("separation", 8)
	shell.add_child(masthead)
	var title := _label("Three in a Row", 66, X_COLOR, 800)
	title.add_theme_color_override("font_shadow_color", Color(O_COLOR, 0.35))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 2)
	title.clip_text = true
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	masthead.add_child(title)
	title_label = title

	theme_button = _button("DARK MODE", 13)
	theme_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	theme_button.add_theme_stylebox_override("pressed", _surface(ACCENT, FRAME_EDGE, 5, 10, 3))
	theme_button.add_theme_color_override("font_pressed_color", ACCENT_TEXT)
	theme_button.draw.connect(_draw_theme_icon)
	theme_button.pressed.connect(_toggle_theme)
	masthead.add_child(theme_button)
	about_button = _button("?", 21)
	about_button.custom_minimum_size = Vector2(44, 44)
	about_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	about_button.tooltip_text = "How to play, settings, and credits"
	about_button.accessibility_name = "Help and settings"
	about_button.pressed.connect(_show_about)
	masthead.add_child(about_button)

	header_rule = ColorRect.new()
	header_rule.color = Color(X_COLOR, 0.25)
	header_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell.add_child(header_rule)
	var stripe_offset := 0
	for stripe in [[65, X_COLOR], [23, O_COLOR], [10, ACCENT]]:
		var swatch := ColorRect.new()
		swatch.color = stripe[1]
		swatch.position.x = stripe_offset
		swatch.size = Vector2(stripe[0], 4)
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		header_rule.add_child(swatch)
		stripe_offset += stripe[0] + 5

	_build_board()
	_build_match_controls()
	_build_about_overlay()
	_layout_ui()


func _build_board() -> void:
	board_card = PanelContainer.new()
	var frame := _surface(PANEL, FRAME_EDGE, 8)
	frame.set_border_width_all(2)
	frame.set_content_margin_all(11)
	frame.shadow_color = Color(SHADOW, 0.65)
	frame.shadow_offset = Vector2(5, 6)
	frame.shadow_size = 2
	board_card.add_theme_stylebox_override("panel", frame)
	shell.add_child(board_card)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	board_card.add_child(stack)

	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 10)
	status_row.custom_minimum_size.y = 36
	stack.add_child(status_row)
	status_badge = PanelContainer.new()
	status_badge.custom_minimum_size.x = 32
	status_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status_row.add_child(status_badge)
	status_symbol = _label("X", 19, PANEL, 800)
	status_symbol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_badge.add_child(status_symbol)
	status_label = _label("", 17, FRAME_TEXT, 750)
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.add_child(status_label)
	move_label = _label("", 13, FRAME_MUTED, 650)
	move_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_row.add_child(move_label)

	var play_area := Control.new()
	play_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(play_area)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	play_area.add_child(grid)
	for i in 9:
		var button := MarkCell.new()
		button.square_number = i + 1
		button.set_handwriting(handwriting_seed + i)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.size_flags_vertical = Control.SIZE_EXPAND_FILL
		button.set_underprint(SHADOW)
		button.paper_color = CELL
		button.set_pointer_preview(pointer_input)
		button.number_color = MUTED
		button.number_font = body_font
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_stylebox_override("focus", _focus_style(FOCUS, 5, -4))
		button.pressed.connect(_cell_pressed.bind(i))
		grid.add_child(button)
		cells.append(button)
	for i in 9:
		var button: Button = cells[i]
		button.focus_neighbor_left = button.get_path_to(cells[i - 1] if i % 3 > 0 else button)
		button.focus_neighbor_right = button.get_path_to(cells[i + 1] if i % 3 < 2 else button)
		button.focus_neighbor_top = button.get_path_to(cells[i - 3] if i >= 3 else button)
		button.focus_neighbor_bottom = button.get_path_to(cells[i + 3] if i < 6 else button)

	win_line = WinLine.new()
	win_line.grid = grid
	win_line.set_palette(SHADOW, ACCENT)
	win_line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	play_area.add_child(win_line)


func _build_match_controls() -> void:
	sidebar = VBoxContainer.new()
	shell.add_child(sidebar)

	var scores_panel := VBoxContainer.new()
	scores_panel.add_theme_constant_override("separation", 7)
	sidebar.add_child(scores_panel)

	var heading := HBoxContainer.new()
	scores_panel.add_child(heading)
	var scoreboard_label := _label("Scoreboard", 23, TEXT, 800)
	scoreboard_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(scoreboard_label)
	clear_button = _button("RESET SCORES", 12, false, true)
	clear_button.custom_minimum_size.y = 38
	clear_button.tooltip_text = "Clear scores for this game mode"
	clear_button.pressed.connect(_request_score_reset)
	heading.add_child(clear_button)

	var scoreboard := HBoxContainer.new()
	scoreboard.add_theme_constant_override("separation", 7)
	scores_panel.add_child(scoreboard)
	var x_card := _score_card("YOU · X", X_COLOR)
	score_x_card = x_card[0]
	x_name_label = x_card[1]
	score_x_value = x_card[2]
	scoreboard.add_child(score_x_card)
	var draw_card := _score_card("DRAWS", MUTED)
	score_draw_card = draw_card[0]
	score_draw_value = draw_card[2]
	scoreboard.add_child(score_draw_card)
	var o_card := _score_card("CPU · O", O_COLOR)
	score_o_card = o_card[0]
	o_name_label = o_card[1]
	score_o_value = o_card[2]
	scoreboard.add_child(score_o_card)

	var setup := PanelContainer.new()
	var setup_style := _surface(CELL.lerp(X_COLOR, 0.04), BORDER, 6)
	setup_style.set_content_margin_all(10)
	setup.add_theme_stylebox_override("panel", setup_style)
	sidebar.add_child(setup)

	var controls := VBoxContainer.new()
	controls.add_theme_constant_override("separation", 8)
	setup.add_child(controls)
	setup_heading = _label("Game setup", 22, TEXT, 800)
	controls.add_child(setup_heading)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 6)
	controls.add_child(mode_row)
	cpu_button = _mode_button("VS CPU", true)
	mode_row.add_child(cpu_button)
	local_button = _mode_button("TWO PLAYERS", false)
	mode_row.add_child(local_button)

	action_row = BoxContainer.new()
	action_row.add_theme_constant_override("separation", 8)
	controls.add_child(action_row)
	difficulty_button = OptionButton.new()
	_style_button(difficulty_button, 13)
	difficulty_button.custom_minimum_size.y = 44
	difficulty_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	difficulty_button.add_theme_constant_override("modulate_arrow", 1)
	difficulty_button.add_theme_constant_override("arrow_margin", 12)
	difficulty_button.tooltip_text = "Select CPU difficulty (D)"
	difficulty_button.accessibility_name = "CPU difficulty"
	for level in CPU_LEVELS:
		difficulty_button.add_item(level.capitalize())
	var popup := difficulty_button.get_popup()
	popup.add_theme_font_override("font", body_font)
	popup.add_theme_font_size_override("font_size", 17)
	popup.add_theme_color_override("font_color", TEXT)
	popup.add_theme_color_override("font_hover_color", ACCENT_TEXT)
	var popup_style := _surface(CELL, BORDER, 5)
	popup_style.set_content_margin_all(8)
	popup.add_theme_stylebox_override("panel", popup_style)
	popup.add_theme_stylebox_override("hover", _surface(ACCENT, ACCENT, 5))
	popup.add_theme_constant_override("v_separation", 12)
	difficulty_button.item_selected.connect(_set_difficulty)
	action_row.add_child(difficulty_button)

	round_button = _button("NEW ROUND", 15, true)
	round_button.custom_minimum_size = Vector2(120, 44)
	round_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	round_button.tooltip_text = "Start a new round (R)"
	round_button.pressed.connect(_start_new_round)
	action_row.add_child(round_button)

	shortcuts = VBoxContainer.new()
	shortcuts.add_theme_constant_override("separation", 7)
	sidebar.add_child(shortcuts)
	shortcuts.add_child(_label("Keyboard shortcuts", 19, TEXT, 750))
	_add_shortcut("1–9", "Place a mark")
	_add_shortcut("R", "Start a new round")
	_add_shortcut("T", "Switch theme")


func _add_shortcut(key: String, action: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	shortcuts.add_child(row)
	var keycap := PanelContainer.new()
	keycap.custom_minimum_size.x = 37
	keycap.add_theme_stylebox_override("panel", _surface(CELL, BORDER, 5, 5, 3))
	row.add_child(keycap)
	var key_label := _label(key, 13, TEXT, 750)
	key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keycap.add_child(key_label)
	row.add_child(_label(action, 15, MUTED))


func _layout_ui() -> void:
	var wide := size.x >= 790
	compact_header = not wide
	_update_theme_button()
	var width: float
	var board_width: float
	if wide:
		width = minf(928.0, size.x - 64.0)
		board_width = minf(504.0, width * 0.56)
	else:
		width = minf(456.0, minf(size.x - 28.0, size.y - 385.0))
		board_width = width
	var title_height := 82.0 if wide else 58.0
	var gap := 20.0 if wide else 10.0
	var board_height := board_width + 44.0
	var rail_width := width - board_width - 28.0 if wide else width
	var body_height := board_height if wide else board_height + gap + 235.0
	var shell_height := title_height + gap + body_height
	_place(shell, (size - Vector2(width, shell_height)) * 0.5, Vector2(width, shell_height))
	backdrop.set_sheet(shell.get_rect(), wide)
	var title_size := 66
	if compact_header:
		var title_width := width - theme_button.get_combined_minimum_size().x - about_button.get_combined_minimum_size().x - 20.0
		var font := title_label.get_theme_font("font")
		var measured_width := font.get_string_size(title_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		title_size = clampi(floori(40.0 * title_width / measured_width), 27, 40)
	title_label.add_theme_font_size_override("font_size", title_size)
	_place(masthead, Vector2.ZERO, Vector2(width, title_height))
	_place(header_rule, Vector2(0, title_height), Vector2(width, 1))
	_place(board_card, Vector2(0, title_height + gap), Vector2(board_width, board_height))
	setup_heading.visible = wide
	shortcuts.visible = wide
	action_row.vertical = wide
	sidebar.add_theme_constant_override("separation", 20 if wide else 10)
	var rail_origin := Vector2(board_width + 28, title_height + gap) if wide else Vector2(0, title_height + gap + board_height + gap)
	_place(sidebar, rail_origin, Vector2(rail_width, 0))
	sidebar.set_deferred("size", Vector2(rail_width, 0))
	var dialog_width := minf(466.0, size.x - 30.0)
	for card in [about_card, reset_card]:
		card.custom_minimum_size.x = dialog_width


func _place(control: Control, origin: Vector2, extent: Vector2) -> void:
	control.position = origin.round()
	control.size = extent.round()


func _update_theme_button() -> void:
	var next_theme := "Light" if dark_mode else "Dark"
	theme_button.text = "" if compact_header else "%s MODE" % next_theme.to_upper()
	theme_button.custom_minimum_size = Vector2(44 if compact_header else 94, 44)
	theme_button.accessibility_name = "Switch to %s mode" % next_theme.to_lower()
	theme_button.tooltip_text = "%s (T)" % theme_button.accessibility_name
	theme_button.queue_redraw()


func _draw_theme_icon() -> void:
	if not compact_header:
		return
	var color := ACCENT_TEXT if theme_button.is_pressed() else TEXT
	var center := theme_button.size * 0.5
	if dark_mode:
		theme_button.draw_arc(center, 4.4, 0.0, TAU, 32, color, 1.8, true)
		for i in 8:
			var direction := Vector2.from_angle(i * TAU / 8.0)
			theme_button.draw_line(center + direction * 7.5, center + direction * 10.0, color, 1.6, true)
		return
	var moon := PackedVector2Array()
	for i in 25:
		var angle := lerpf(1.23, TAU - 1.23, i / 24.0)
		moon.append(center + Vector2.from_angle(angle - 0.65) * 9.0)
	for i in range(1, 16):
		var progress := i / 16.0
		var point := Vector2(3.0 - sin(PI * progress) * 5.2, lerpf(-8.48, 8.48, progress))
		moon.append(center + point.rotated(-0.65))
	theme_button.draw_colored_polygon(moon, color)


func _build_about_overlay() -> void:
	about_overlay = _modal_overlay()
	about_card = _modal_card(about_overlay)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 15)
	about_card.add_child(stack)
	stack.add_child(_label("How to play", 34, TEXT, 800))
	stack.add_child(_wrapped_label("Take turns placing X or O. Complete any row, column, or diagonal to win. A full board with no winner is a draw.", 17, TEXT))
	stack.add_child(_wrapped_label("Click or tap a square, or press 1–9. Use Tab and the arrow keys to move focus, then Enter or Space to play. R starts a new round, D changes CPU difficulty, and T switches the theme.", 15, MUTED))

	motion_button = _button("", 14)
	motion_button.pressed.connect(_toggle_motion)
	stack.add_child(motion_button)
	_update_motion_button()

	var version := str(ProjectSettings.get_setting("application/config/version", "development"))
	about_body_label = _wrapped_label(
		"VERSION %s · GODOT ENGINE\n" % version
		+ "Built to test infra-tools agentic VMs and Godot web development.\n\n"
		+ "Copyright © 2026 Loren Crain\n"
		+ "Licensed under the Apache License, Version 2.0.",
		13, MUTED
	)
	stack.add_child(about_body_label)
	about_close_button = _button("BACK TO GAME", 15, true)
	about_close_button.pressed.connect(_hide_about)
	stack.add_child(about_close_button)

	reset_overlay = _modal_overlay()
	reset_card = _modal_card(reset_overlay)
	var reset_stack := VBoxContainer.new()
	reset_stack.add_theme_constant_override("separation", 14)
	reset_card.add_child(reset_stack)
	reset_stack.add_child(_label("Reset scores?", 31, TEXT, 800))
	reset_description = _wrapped_label("", 17, MUTED)
	reset_stack.add_child(reset_description)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	reset_stack.add_child(actions)
	reset_cancel_button = _button("CANCEL", 14)
	reset_cancel_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_cancel_button.pressed.connect(_disarm_reset)
	actions.add_child(reset_cancel_button)
	reset_confirm_button = _button("RESET SCORES", 14, true)
	reset_confirm_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_confirm_button.pressed.connect(_clear_score)
	actions.add_child(reset_confirm_button)


func _modal_overlay() -> Control:
	var overlay := ColorRect.new()
	overlay.color = Color("211d37")
	overlay.color.a = 0.76
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.hide()
	add_child(overlay)
	return overlay


func _modal_card(overlay: Control) -> PanelContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var card := PanelContainer.new()
	var style := _surface(CELL, FRAME_EDGE, 9)
	style.set_border_width_all(2)
	style.shadow_color = Color(SHADOW, 0.65)
	style.shadow_size = 2
	style.shadow_offset = Vector2(5, 6)
	style.set_content_margin_all(22)
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)
	return card


func _mode_button(label_text: String, cpu_mode: bool) -> Button:
	var button := _button(label_text, 14)
	button.toggle_mode = true
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var selected_ink := X_COLOR if cpu_mode else O_COLOR
	var pressed := _surface(CELL.lerp(selected_ink, 0.18), selected_ink, 5, 10, 3)
	pressed.border_width_bottom = 3
	button.add_theme_stylebox_override("pressed", pressed)
	var hover_pressed := pressed.duplicate() as StyleBoxFlat
	hover_pressed.bg_color = CELL.lerp(selected_ink, 0.25)
	button.add_theme_stylebox_override("hover_pressed", hover_pressed)
	button.pressed.connect(_set_mode.bind(cpu_mode))
	return button


func _new_font(weight: int, optical_size: int) -> FontVariation:
	var variation := FontVariation.new()
	variation.base_font = Typeface
	variation.variation_opentype = {"wght": weight, "opsz": optical_size}
	return variation


func _label(value: String, points: int, color: Color, weight := 550) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_override("font", body_font if weight == 550 else _new_font(weight, points))
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", color)
	return label


func _wrapped_label(value: String, points: int, color: Color) -> Label:
	var label := _label(value, points, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _button(value: String, points: int, primary := false, quiet := false) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size.y = 44
	_style_button(button, points, primary, quiet)
	return button


func _style_button(button: Button, points: int, primary := false, quiet := false) -> void:
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", button_font)
	button.add_theme_font_size_override("font_size", points)
	var color := ACCENT_TEXT if primary else TEXT
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, color)
	button.add_theme_color_override("font_focus_color", color)
	button.add_theme_color_override("font_disabled_color", MUTED)
	var normal_fill := ACCENT if primary else CELL
	var normal_border := FRAME_EDGE if primary else BORDER
	if quiet:
		normal_fill = Color.TRANSPARENT
		normal_border = Color.TRANSPARENT
	button.add_theme_stylebox_override("normal", _surface(normal_fill, normal_border, 5, 10, 3))
	button.add_theme_stylebox_override("hover", _surface(ACCENT_HOVER if primary else CONTROL_HOVER, normal_border, 5, 10, 3))
	button.add_theme_stylebox_override("pressed", _surface(ACCENT_HOVER if primary else CONTROL_PRESSED, normal_border, 5, 10, 3))
	button.add_theme_stylebox_override("disabled", _surface(PAPER, BORDER, 5, 10, 3))
	button.add_theme_stylebox_override("focus", _focus_style(FOCUS, 5))


func _score_card(label_text: String, color: Color) -> Array:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.y = 64
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _score_card_style(color, false))
	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 0)
	panel.add_child(stack)
	var name := _label(label_text, 12, color, 750)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(name)
	var value := _label("0", 29, TEXT, 800)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.clip_text = true
	stack.add_child(value)
	return [panel, name, value]


func _score_card_style(color: Color, active: bool) -> StyleBoxFlat:
	var fill := CELL.lerp(color, 0.18) if active else CELL
	var style := _surface(fill, color if active else BORDER, 5, 3, 2)
	style.border_width_bottom = 4 if active else 2
	style.border_blend = false
	return style


func _surface(fill: Color, border: Color, radius: int, h_padding := 0, v_padding := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_corner_radius_all(radius)
	style.set_border_width_all(1)
	style.content_margin_left = h_padding
	style.content_margin_right = h_padding
	style.content_margin_top = v_padding
	style.content_margin_bottom = v_padding
	return style


func _focus_style(color: Color, radius: int, spread := 2) -> StyleBoxFlat:
	var style := _surface(Color.TRANSPARENT, color, radius)
	style.set_border_width_all(2)
	style.set_expand_margin_all(spread)
	style.draw_center = false
	return style


func _cell_pressed(index: int) -> void:
	if index < 0 or index >= board.size():
		return
	if reset_armed or about_overlay.visible or game_over or board[index] != "":
		return
	if vs_cpu and turn == "O":
		return
	_place_mark(index)


func _place_mark(index: int) -> void:
	last_move = index
	board[index] = turn
	winning_cells = _winning_line(turn)
	if not winning_cells.is_empty():
		game_over = true
		_current_score()[turn.to_lower()] += 1
		_save_scores()
	elif not board.has(""):
		game_over = true
		_current_score()["draws"] += 1
		_save_scores()
	else:
		turn = "O" if turn == "X" else "X"
		if vs_cpu and turn == "O":
			cpu_timer.start(CPU_REPLY_SECONDS)
	_update_ui()
	cells[index].stamp(not reduced_motion)
	if not winning_cells.is_empty():
		win_line.show_win(winning_cells, turn, X_COLOR if turn == "X" else O_COLOR, not reduced_motion)
	if game_over and not reduced_motion:
		_animate_result()


func _finish_cpu_turn() -> void:
	var move := _choose_cpu_move()
	if move >= 0:
		_place_mark(move)


func _choose_cpu_move() -> int:
	match cpu_level:
		0:
			return _random_empty_cell()
		1:
			return _tactical_cpu_move()
		_:
			return _best_cpu_move()


func _tactical_cpu_move() -> int:
	var winning_move := _tactical_move("O")
	if winning_move >= 0:
		return winning_move
	var blocking_move := _tactical_move("X")
	if blocking_move >= 0:
		return blocking_move
	if board[4] == "":
		return 4
	var open_corners: Array[int] = []
	for index in [0, 2, 6, 8]:
		if board[index] == "":
			open_corners.append(index)
	if not open_corners.is_empty():
		return open_corners[rng.randi_range(0, open_corners.size() - 1)]
	return _random_empty_cell()


func _tactical_move(mark: String) -> int:
	for index in 9:
		if board[index] != "":
			continue
		board[index] = mark
		var wins := not _winning_line(mark).is_empty()
		board[index] = ""
		if wins:
			return index
	return -1


func _random_empty_cell() -> int:
	var open_cells: Array[int] = []
	for index in 9:
		if board[index] == "":
			open_cells.append(index)
	if open_cells.is_empty():
		return -1
	return open_cells[rng.randi_range(0, open_cells.size() - 1)]


func _best_cpu_move() -> int:
	var best_score := -100
	var best_move := -1
	for i in 9:
		if board[i] == "":
			board[i] = "O"
			var score := _minimax(false, 0, best_score, 100)
			board[i] = ""
			if score > best_score:
				best_score = score
				best_move = i
	return best_move


func _minimax(is_maximizing: bool, depth: int, alpha: int, beta: int) -> int:
	if not _winning_line("O").is_empty():
		return 10 - depth
	if not _winning_line("X").is_empty():
		return depth - 10
	if not board.has(""):
		return 0
	var best := -100 if is_maximizing else 100
	var mark := "O" if is_maximizing else "X"
	for i in 9:
		if not board[i].is_empty():
			continue
		board[i] = mark
		var score := _minimax(not is_maximizing, depth + 1, alpha, beta)
		board[i] = ""
		if is_maximizing:
			best = maxi(best, score)
			alpha = maxi(alpha, best)
		else:
			best = mini(best, score)
			beta = mini(beta, best)
		if alpha >= beta:
			break
	return best


func _winning_line(mark: String) -> Array[int]:
	for line in WIN_LINES:
		if board[line[0]] == mark and board[line[1]] == mark and board[line[2]] == mark:
			return [line[0], line[1], line[2]]
	return []


func _update_ui() -> void:
	var mark_color := X_COLOR if turn == "X" else O_COLOR
	var cpu_turn := vs_cpu and turn == "O" and not game_over
	var can_place := not (game_over or cpu_turn)
	var is_draw := game_over and winning_cells.is_empty()
	for i in 9:
		var cell = cells[i]
		var placed_color := X_COLOR if board[i] == "X" else O_COLOR
		cell.set_mark(board[i], placed_color)
		var highlighted := i in winning_cells
		var fill := WIN_COLOR if highlighted else CELL
		if is_draw or (game_over and not highlighted):
			fill = CELL.lerp(PAPER, 0.52)
		elif not board[i].is_empty() and not highlighted:
			fill = CELL.lerp(placed_color, 0.07)
		var edge := fill.lerp(placed_color if highlighted else PANEL, 0.22)
		var tile := _tile_style(fill, edge)
		cell.add_theme_stylebox_override("normal", tile)
		var playable: bool = can_place and board[i].is_empty()
		cell.add_theme_stylebox_override("hover", _tile_style(CELL_HOVER.lerp(mark_color, 0.10), mark_color) if playable else tile)
		cell.add_theme_stylebox_override("pressed", _tile_style(CONTROL_PRESSED, mark_color, 1) if playable else tile)
		cell.number_color = Color(MUTED, 0.56) if game_over else MUTED
		cell.set_preview(turn if playable else "", mark_color, i == last_move and not game_over)
		cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if playable else Control.CURSOR_ARROW
		cell.accessibility_name = "Square %d, %s" % [i + 1, "empty" if board[i].is_empty() else board[i]]

	if game_over:
		status_label.text = "DRAW — BOARD FULL" if winning_cells.is_empty() else _win_message(turn)
	elif cpu_turn:
		status_label.text = "CPU IS THINKING…"
	else:
		status_label.text = _turn_message()
	var badge_color := FRAME_MUTED if is_draw else (FRAME_X if turn == "X" else FRAME_O)
	if game_over and not is_draw:
		badge_color = ACCENT
	var badge_style := _surface(badge_color, badge_color, 4, 3, 2)
	status_badge.add_theme_stylebox_override("panel", badge_style)
	status_symbol.text = "=" if is_draw else turn
	move_label.text = "" if last_move < 0 or game_over else "Last move  %d" % (last_move + 1)
	round_button.text = "PLAY AGAIN" if game_over else "NEW ROUND"

	var score: Dictionary = _current_score()
	score_x_value.text = str(score["x"])
	score_o_value.text = str(score["o"])
	score_draw_value.text = str(score["draws"])
	x_name_label.text = "YOU · X" if vs_cpu else "PLAYER X"
	o_name_label.text = "CPU · O" if vs_cpu else "PLAYER O"
	cpu_button.set_pressed_no_signal(vs_cpu)
	local_button.set_pressed_no_signal(not vs_cpu)
	difficulty_button.visible = vs_cpu
	difficulty_button.select(cpu_level)
	difficulty_button.text = "CPU · %s" % CPU_LEVELS[cpu_level].capitalize()
	_update_theme_button()
	score_x_card.add_theme_stylebox_override("panel", _score_card_style(X_COLOR, not is_draw and turn == "X"))
	score_o_card.add_theme_stylebox_override("panel", _score_card_style(O_COLOR, not is_draw and turn == "O"))
	score_draw_card.add_theme_stylebox_override("panel", _score_card_style(MUTED, is_draw))


func _tile_style(fill: Color, edge: Color, depth := 3) -> StyleBoxFlat:
	var style := _surface(fill, edge, 5)
	style.border_width_bottom = depth
	style.border_blend = true
	return style


func _animate_result() -> void:
	animated_score = score_draw_value if winning_cells.is_empty() else (score_x_value if turn == "X" else score_o_value)
	animated_score.pivot_offset = animated_score.size * 0.5
	score_tween = animated_score.create_tween()
	score_tween.tween_interval(0.14 if winning_cells.is_empty() else 0.32)
	score_tween.tween_property(animated_score, "scale", Vector2(1.16, 1.16), 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	score_tween.tween_property(animated_score, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _win_message(mark: String) -> String:
	if vs_cpu:
		return "YOU WIN" if mark == "X" else "CPU WINS"
	return "PLAYER %s WINS" % mark


func _turn_message() -> String:
	if vs_cpu:
		return "YOUR TURN — PLACE X" if turn == "X" else "CPU TO MOVE"
	return "PLAYER %s TO MOVE" % turn


func _show_about() -> void:
	about_overlay.show()
	cpu_timer.paused = true
	shell.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	about_close_button.grab_focus()


func _hide_about() -> void:
	about_overlay.hide()
	cpu_timer.paused = false
	shell.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	about_button.grab_focus()


func _set_mode(cpu_mode: bool) -> void:
	if vs_cpu == cpu_mode:
		_update_ui()
		return
	vs_cpu = cpu_mode
	_start_new_round()


func _cycle_difficulty() -> void:
	if vs_cpu:
		_set_difficulty((cpu_level + 1) % CPU_LEVELS.size())


func _set_difficulty(index: int) -> void:
	cpu_level = index
	_save_scores()
	_update_ui()


func _toggle_motion() -> void:
	reduced_motion = not reduced_motion
	if reduced_motion:
		_settle_round_effects()
		for cell in cells:
			if not cell.mark.is_empty():
				cell.stamp(false)
		if not winning_cells.is_empty():
			win_line.show_win(winning_cells, turn, X_COLOR if turn == "X" else O_COLOR, false)
	motion_preference = "reduced" if reduced_motion else "full"
	_save_scores()
	_update_motion_button()


func _update_motion_button() -> void:
	motion_button.text = "REDUCED MOTION  ·  %s" % ("ON" if reduced_motion else "OFF")


func _toggle_theme() -> void:
	_set_dark_mode(not dark_mode, true)


func _set_dark_mode(enabled: bool, remember_choice: bool) -> void:
	dark_mode = enabled
	if remember_choice:
		theme_preference = "dark" if dark_mode else "light"
		_save_scores()
	_apply_palette_values()
	call_deferred("_rebuild_ui_for_theme")


func _rebuild_ui_for_theme() -> void:
	var focus_targets := cells + [cpu_button, local_button, difficulty_button, round_button, clear_button, about_button, theme_button]
	var focus_index := focus_targets.find(get_viewport().gui_get_focus_owner())
	_settle_round_effects()
	for child in [backdrop, shell, about_overlay, reset_overlay]:
		child.free()
	cells.clear()
	_build_ui()
	_update_ui()
	for cell in cells:
		if cell.mark != "":
			cell.reveal = 1.0
	if not winning_cells.is_empty():
		win_line.show_win(winning_cells, turn, X_COLOR if turn == "X" else O_COLOR, false)
	if focus_index >= 0:
		focus_targets = cells + [cpu_button, local_button, difficulty_button, round_button, clear_button, about_button, theme_button]
		focus_targets[focus_index].grab_focus()
	else:
		theme_button.grab_focus()


func _resolved_dark_mode(preference: String, system_prefers_dark: bool) -> bool:
	if preference == "dark":
		return true
	if preference == "light":
		return false
	return system_prefers_dark


func _browser_prefers_dark() -> bool:
	return _browser_preference("(prefers-color-scheme: dark)")


func _browser_preference(query: String) -> bool:
	if not OS.has_feature("web"):
		return false
	return bool(JavaScriptBridge.eval("window.matchMedia('%s').matches" % query, true))


func _apply_palette_values() -> void:
	ACCENT_TEXT = Color("252740")
	SHADOW = Color("18152c")
	FRAME_TEXT = Color("fff8e7")
	FRAME_MUTED = Color("e0e6ff")
	FRAME_X = Color("bdcdff")
	FRAME_O = Color("ffb29a")
	if dark_mode:
		PAPER = Color("252138")
		PANEL = Color("20254e")
		CELL = Color("352e4a")
		CELL_HOVER = Color("44395e")
		X_COLOR = Color("a4bbff")
		O_COLOR = Color("ffa388")
		WIN_COLOR = Color("544154")
		TEXT = Color("fff3df")
		MUTED = Color("cbc2d9")
		ACCENT = Color("ffd378")
		ACCENT_HOVER = Color("ffe395")
		CONTROL_HOVER = Color("463959")
		CONTROL_PRESSED = Color("51446b")
		BORDER = Color("82789e")
		FRAME_EDGE = Color("8a9cde")
		FOCUS = Color("ffd378")
	else:
		PAPER = Color("f8edd9")
		PANEL = Color("2449a5")
		CELL = Color("fff9ee")
		CELL_HOVER = Color("f1eaf8")
		X_COLOR = Color("2048ad")
		O_COLOR = Color("bd3a24")
		WIN_COLOR = Color("ffebaa")
		TEXT = Color("252740")
		MUTED = Color("5b5670")
		ACCENT = Color("ffd36b")
		ACCENT_HOVER = Color("ffe18b")
		CONTROL_HOVER = Color("efe7f8")
		CONTROL_PRESSED = Color("e8e5fa")
		BORDER = Color("9b91a9")
		FRAME_EDGE = Color("252740")
		FOCUS = Color("2449a5")
	RenderingServer.set_default_clear_color(PAPER)

func _start_new_round() -> void:
	_disarm_reset()
	cpu_timer.stop()
	_settle_round_effects()
	last_move = -1
	board.fill("")
	handwriting_seed = randi()
	for i in cells.size():
		cells[i].set_handwriting(handwriting_seed + i)
	turn = "X"
	game_over = false
	winning_cells.clear()
	win_line.clear_win()
	_update_ui()
	if reduced_motion:
		return
	board_card.pivot_offset = board_card.size * 0.5
	board_card.modulate.a = 0.62
	board_card.scale = Vector2(0.986, 0.986)
	round_transition_tween = board_card.create_tween().set_parallel()
	round_transition_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	round_transition_tween.tween_property(board_card, "modulate:a", 1.0, 0.16)
	round_transition_tween.tween_property(board_card, "scale", Vector2.ONE, 0.16)


func _settle_round_effects() -> void:
	if round_transition_tween:
		round_transition_tween.kill()
		round_transition_tween = null
	board_card.scale = Vector2.ONE
	board_card.modulate = Color.WHITE
	if score_tween:
		score_tween.kill()
		score_tween = null
		animated_score.scale = Vector2.ONE
		animated_score = null


func _clear_score() -> void:
	var score: Dictionary = _current_score()
	score["x"] = 0
	score["o"] = 0
	score["draws"] = 0
	_save_scores()
	_start_new_round()


func _request_score_reset() -> void:
	if reset_armed:
		return
	reset_armed = true
	var mode_name := "VS CPU" if vs_cpu else "Two Players"
	reset_description.text = "Clear your %s scoreboard and start a fresh round?" % mode_name
	reset_overlay.show()
	cpu_timer.paused = true
	shell.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	reset_cancel_button.grab_focus()


func _disarm_reset() -> void:
	if not reset_armed:
		return
	reset_armed = false
	reset_overlay.hide()
	cpu_timer.paused = false
	shell.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	clear_button.grab_focus()


func _current_score() -> Dictionary:
	return scores["cpu" if vs_cpu else "local"]


func _load_scores() -> void:
	var config := ConfigFile.new()
	if config.load(score_save_path) != OK:
		return
	for mode in ["cpu", "local"]:
		for key in ["x", "o", "draws"]:
			scores[mode][key] = maxi(0, int(config.get_value(mode, key, 0)))
	cpu_level = clampi(int(config.get_value("settings", "cpu_level", 1)), 0, CPU_LEVELS.size() - 1)
	var stored_theme := str(config.get_value("settings", "theme", "system"))
	theme_preference = stored_theme if stored_theme in ["system", "light", "dark"] else "system"


	var stored_motion := str(config.get_value("settings", "motion", "system"))
	motion_preference = stored_motion if stored_motion in ["system", "full", "reduced"] else "system"


func _save_scores() -> void:
	var config := ConfigFile.new()
	for mode in ["cpu", "local"]:
		for key in ["x", "o", "draws"]:
			config.set_value(mode, key, scores[mode][key])
	config.set_value("settings", "cpu_level", cpu_level)
	config.set_value("settings", "theme", theme_preference)
	config.set_value("settings", "motion", motion_preference)
	config.save(score_save_path)
