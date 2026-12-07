extends SceneTree

var failures := 0


func _init() -> void:
	var scene: PackedScene = load("res://main.tscn")
	var game = scene.instantiate()
	var test_save_path := "user://match_scores_test_%d_%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	game.score_save_path = test_save_path
	root.add_child(game)
	await process_frame

	assert_equal(game._winning_line("X"), [], "empty board has no winner")
	game.board.assign(["X", "X", "X", "", "", "", "", "", ""])
	assert_equal(game._winning_line("X"), [0, 1, 2], "detects row win")
	game.board.assign(["O", "", "", "", "O", "", "", "", "O"])
	assert_equal(game._winning_line("O"), [0, 4, 8], "detects diagonal win")

	game.board.assign(["O", "O", "", "X", "X", "", "", "", ""])
	assert_equal(game._best_cpu_move(), 2, "CPU takes a winning move")
	game.board.assign(["X", "X", "", "O", "", "", "", "O", ""])
	assert_equal(game._best_cpu_move(), 2, "CPU blocks an immediate loss")
	game.board.assign(["X", "", "", "", "", "", "", "", ""])
	assert_equal(game._best_cpu_move(), 4, "CPU answers a corner with the center")
	game.board.assign(["O", "O", "", "X", "X", "", "", "", ""])
	assert_equal(game._tactical_move("O"), 2, "tactical CPU spots its winning move")
	game.board.assign(["X", "X", "", "O", "", "", "", "", ""])
	assert_equal(game._tactical_cpu_move(), 2, "tactical CPU blocks an immediate loss")
	assert_equal(game._resolved_dark_mode("system", true), true, "system theme follows dark preference")
	assert_equal(game._resolved_dark_mode("system", false), false, "system theme follows light preference")
	assert_equal(game._resolved_dark_mode("dark", false), true, "explicit dark theme overrides the system")
	assert_equal(game._resolved_dark_mode("light", true), false, "explicit light theme overrides the system")
	var original_dark_mode: bool = game.dark_mode
	game._set_dark_mode(not original_dark_mode, false)
	await process_frame
	assert_equal(game.dark_mode, not original_dark_mode, "theme can be changed on screen")
	assert_equal(
		game.theme_button.accessibility_name,
		"Switch to light mode" if game.dark_mode else "Switch to dark mode",
		"theme toggle names the available mode at every size"
	)
	assert_equal(game.backdrop.paper, game.PAPER, "backdrop receives the active theme palette")
	assert_equal(game.cells[0].underprint, game.SHADOW, "drawn marks receive the active shadow color")
	assert_equal(game.win_line.marker, game.ACCENT, "win line receives the active accent color")
	assert_equal(
		game.theme_button.get_theme_color("font_pressed_color"),
		game.ACCENT_TEXT,
		"accent controls retain contrasting text"
	)
	assert_equal(
		game.about_close_button.get_theme_color("font_focus_color"),
		game.ACCENT_TEXT,
		"focused accent buttons retain contrasting text"
	)
	game._set_dark_mode(original_dark_mode, false)
	await process_frame

	game.vs_cpu = false
	game.reduced_motion = false
	game.board.assign(["X", "", "", "", "", "", "", "", ""])
	game._update_ui()
	game._start_new_round()
	assert_equal(game.board.has("X"), false, "new round clears the board immediately")
	assert_equal(game.status_label.text, "PLAYER X TO MOVE", "local turn prompt reads naturally")
	game._cell_pressed(0)
	assert_equal(game.board[0], "X", "new round accepts a move during the animation")
	await game.round_transition_tween.finished
	assert_equal(game.board_card.scale, Vector2.ONE, "board finishes at its resting scale")
	game._cell_pressed(3)
	game._toggle_theme()
	await process_frame
	assert_equal(game.cells[0].mark, "X", "theme changes keep X on the board")
	assert_equal(game.cells[3].mark, "O", "theme changes keep O on the board")
	assert_equal(game.cells[0].reveal, 1.0, "theme changes keep X visible")
	assert_equal(game.cells[3].reveal, 1.0, "theme changes keep O visible")
	assert_equal(game.status_label.text, "PLAYER X TO MOVE", "theme changes preserve the active turn")
	game._cell_pressed(1)
	game._cell_pressed(4)
	game._cell_pressed(2)
	assert_equal(game.game_over, true, "local round ends after a win")
	assert_equal(game.winning_cells, [0, 1, 2], "winning cells are retained for highlighting")
	assert_equal(game.status_label.text, "PLAYER X WINS", "local win message agrees with its subject")
	assert_equal(game.round_button.text, "PLAY AGAIN", "finished round offers a replay")
	game._toggle_theme()
	await process_frame
	assert_equal(game.win_line.line_cells, [0, 1, 2], "theme changes keep the winning line")
	assert_equal(game.win_line.progress, 1.0, "theme changes restore the full winning line")
	game._request_score_reset()
	await process_frame
	assert_equal(game.reset_armed, true, "score reset asks for confirmation")
	assert_equal(game.reset_overlay.visible, true, "score reset opens a confirmation dialog")
	assert_equal(root.gui_get_focus_owner(), game.reset_cancel_button, "score reset focuses Cancel")
	game.reset_cancel_button.pressed.emit()
	assert_equal(game.reset_overlay.visible, false, "cancel closes the score reset dialog")
	assert_equal(game.scores["local"]["x"], 1, "cancel preserves this mode's score")
	assert_equal(game.game_over, true, "cancel preserves the finished round")
	game.scores["cpu"]["o"] = 2
	game._request_score_reset()
	game.reset_confirm_button.pressed.emit()
	assert_equal(game.scores["local"]["x"], 0, "confirmed score reset clears the current mode")
	assert_equal(game.scores["cpu"]["o"], 2, "confirmed score reset preserves the other mode")
	assert_equal(game.clear_button.text, "RESET SCORES", "score reset returns to its default label")
	assert_equal(game.win_line.line_cells, [], "the next round clears the restored winning line")

	game.vs_cpu = true
	assert_equal(game._win_message("X"), "YOU WIN", "one-player win addresses the player directly")
	assert_equal(game._win_message("O"), "CPU WINS", "CPU win uses grammatical agreement")
	game._start_new_round()
	game._cell_pressed(0)
	game._cell_pressed(1)
	assert_equal(game.board.count("X"), 1, "CPU turn accepts only one player mark")
	game._show_about()
	await create_timer(game.CPU_REPLY_SECONDS + 0.1).timeout
	assert_equal(game.board.count("O"), 0, "CPU waits while help is open")
	game._hide_about()
	await game.cpu_timer.timeout
	assert_equal(game.board.count("O"), 1, "CPU resumes after help closes")
	game._start_new_round()
	game._cell_pressed(0)
	game._toggle_theme()
	await process_frame
	assert_equal(game.cells[0].mark, "X", "theme changes keep the player's move during a CPU turn")
	if not game.cpu_timer.is_stopped():
		await game.cpu_timer.timeout
	assert_equal(game.board.count("O"), 1, "CPU still replies after a theme change")
	game._start_new_round()
	game._cell_pressed(0)
	game._start_new_round()
	await create_timer(game.CPU_REPLY_SECONDS + 0.1).timeout
	assert_equal(game.board.count(""), 9, "replay cancels the old CPU turn")
	game.vs_cpu = false
	for move in [0, 1, 2, 4, 3, 5, 7, 6, 8]:
		game._cell_pressed(move)
	assert_equal(game.status_label.text, "DRAW — BOARD FULL", "draw message explains the result")
	assert_equal(game.scores["local"]["draws"], 1, "full board increments the draw score")
	assert_equal(game.cells[8].last_played, false, "finished board clears the last-move indicator")
	assert_equal(game.about_overlay.visible, false, "about screen starts closed")
	game._show_about()
	assert_equal(game.about_overlay.visible, true, "about button opens the credits screen")
	assert_equal(
		"infra-tools agentic VMs" in game.about_body_label.text,
		true,
		"about screen explains the game's purpose"
	)
	assert_equal(
		"Apache License, Version 2.0" in game.about_body_label.text,
		true,
		"about screen identifies the project license"
	)
	var project_version := str(ProjectSettings.get_setting("application/config/version"))
	assert_equal(
		"VERSION %s" % project_version in game.about_body_label.text,
		true,
		"about screen reads its version from project settings"
	)
	game._hide_about()
	assert_equal(game.about_overlay.visible, false, "about screen returns to the game")

	game._set_difficulty(2)
	assert_equal(game.difficulty_button.selected, 2, "difficulty picker shows the selected CPU level")
	game._toggle_motion()
	assert_equal(game.reduced_motion, true, "reduced motion can be enabled")
	game._start_new_round()
	game._cell_pressed(4)
	assert_equal(game.cells[4].reveal, 1.0, "reduced motion places a full mark immediately")
	var config := ConfigFile.new()
	config.load(test_save_path)
	assert_equal(config.get_value("settings", "motion"), "reduced", "reduced motion persists")
	assert_equal(DirAccess.remove_absolute(test_save_path), OK, "test save file is cleaned up")

	if failures == 0:
		print("PASS: all gameplay checks")
	quit(failures)


func assert_equal(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		print("PASS: ", label)
		return
	failures += 1
	printerr("FAIL: %s — expected %s, got %s" % [label, expected, actual])
