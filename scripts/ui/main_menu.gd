extends Control

## Gritty dungeon Main Menu: Standard Elimination (1-3 AIs, 1-5 Lives),
## Endless Mode, Black Market Store, and Settings.

var _ai_count: int = 1
var _lives_count: int = 3
var _sandbox_ai_count: int = 3
var _sandbox_mode: int = GameState.Mode.STANDARD
var _ai_label: Label
var _lives_label: Label
var _coins_label: Label
var _endless_label: Label
var _sandbox_panel: PanelContainer
var _sandbox_cfg_label: Label
var _settings_panel: SettingsPanel


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameSession.sfx.stop_music()
	_build_ui()
	_refresh_labels()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.06, 0.05, 0.06, 1.0)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var main_vbox := VBoxContainer.new()
	main_vbox.custom_minimum_size = Vector2(680, 560)
	main_vbox.add_theme_constant_override("separation", 14)
	center.add_child(main_vbox)

	var title := Label.new()
	title.text = "HANGMAN: FRIENDSLOP DUNGEON"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color(0.92, 0.78, 0.45))
	main_vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Shared Gallows • Real-Time Throwables • 600+ Words & Phrases"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 16)
	subtitle.add_theme_color_override("font_color", Color(0.68, 0.64, 0.6))
	main_vbox.add_child(subtitle)

	_coins_label = Label.new()
	_coins_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_coins_label.add_theme_font_size_override("font_size", 20)
	_coins_label.add_theme_color_override("font_color", Color(0.95, 0.82, 0.25))
	main_vbox.add_child(_coins_label)

	# Standard Mode Panel
	var std_panel := _make_panel()
	main_vbox.add_child(std_panel)
	var std_v := VBoxContainer.new()
	std_v.add_theme_constant_override("separation", 10)
	std_panel.add_child(std_v)

	var std_title := Label.new()
	std_title.text = "STANDARD ELIMINATION"
	std_title.add_theme_font_size_override("font_size", 22)
	std_title.add_theme_color_override("font_color", Color(0.92, 0.86, 0.76))
	std_v.add_child(std_title)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 12)
	std_v.add_child(row1)
	_ai_label = Label.new()
	_ai_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(_ai_label)
	var ai_minus := Button.new()
	ai_minus.text = " - "
	ai_minus.pressed.connect(func(): _ai_count = maxi(1, _ai_count - 1); _refresh_labels())
	row1.add_child(ai_minus)
	var ai_plus := Button.new()
	ai_plus.text = " + "
	ai_plus.pressed.connect(func(): _ai_count = mini(3, _ai_count + 1); _refresh_labels())
	row1.add_child(ai_plus)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 12)
	std_v.add_child(row2)
	_lives_label = Label.new()
	_lives_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(_lives_label)
	var l_minus := Button.new()
	l_minus.text = " - "
	l_minus.pressed.connect(func(): _lives_count = maxi(1, _lives_count - 1); _refresh_labels())
	row2.add_child(l_minus)
	var l_plus := Button.new()
	l_plus.text = " + "
	l_plus.pressed.connect(func(): _lives_count = mini(5, _lives_count + 1); _refresh_labels())
	row2.add_child(l_plus)

	var play_std := Button.new()
	play_std.text = "ENTER THE DUNGEON (STANDARD)"
	play_std.custom_minimum_size = Vector2(0, 44)
	play_std.pressed.connect(_start_standard)
	std_v.add_child(play_std)

	# Endless Mode Panel
	var end_panel := _make_panel()
	main_vbox.add_child(end_panel)
	var end_v := VBoxContainer.new()
	end_v.add_theme_constant_override("separation", 8)
	end_panel.add_child(end_v)

	_endless_label = Label.new()
	_endless_label.add_theme_font_size_override("font_size", 18)
	end_v.add_child(_endless_label)

	var play_endless := Button.new()
	play_endless.text = "START ENDLESS WAVE GAUNTLET"
	play_endless.custom_minimum_size = Vector2(0, 44)
	play_endless.pressed.connect(_start_endless)
	end_v.add_child(play_endless)

	# Testing Sandbox Panel (opt-in via Settings -> Developer / Testing Sandbox Tools)
	_sandbox_panel = _make_panel()
	var sb_style := StyleBoxFlat.new()
	sb_style.bg_color = Color(0.09, 0.13, 0.15, 0.96)
	sb_style.border_color = Color(0.28, 0.78, 0.85)
	sb_style.set_border_width_all(2)
	sb_style.set_content_margin_all(14)
	_sandbox_panel.add_theme_stylebox_override("panel", sb_style)
	main_vbox.add_child(_sandbox_panel)

	var sb_v := VBoxContainer.new()
	sb_v.add_theme_constant_override("separation", 8)
	_sandbox_panel.add_child(sb_v)

	var sb_hdr := Label.new()
	sb_hdr.text = "TESTING SANDBOX (Isolated Save • All Items Unlocked • F1 Drawer)"
	sb_hdr.add_theme_font_size_override("font_size", 16)
	sb_hdr.add_theme_color_override("font_color", Color(0.42, 0.92, 0.98))
	sb_v.add_child(sb_hdr)

	var sb_row := HBoxContainer.new()
	sb_row.add_theme_constant_override("separation", 8)
	sb_v.add_child(sb_row)

	_sandbox_cfg_label = Label.new()
	_sandbox_cfg_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sb_row.add_child(_sandbox_cfg_label)

	var sb_mode_btn := Button.new()
	sb_mode_btn.text = "Toggle Mode"
	sb_mode_btn.pressed.connect(func():
		_sandbox_mode = GameState.Mode.ENDLESS if _sandbox_mode == GameState.Mode.STANDARD else GameState.Mode.STANDARD
		_refresh_labels()
	)
	sb_row.add_child(sb_mode_btn)

	var sb_ai_minus := Button.new()
	sb_ai_minus.text = " -AI "
	sb_ai_minus.pressed.connect(func(): _sandbox_ai_count = maxi(1, _sandbox_ai_count - 1); _refresh_labels())
	sb_row.add_child(sb_ai_minus)

	var sb_ai_plus := Button.new()
	sb_ai_plus.text = " +AI "
	sb_ai_plus.pressed.connect(func(): _sandbox_ai_count = mini(3, _sandbox_ai_count + 1); _refresh_labels())
	sb_row.add_child(sb_ai_plus)

	var play_sandbox := Button.new()
	play_sandbox.text = "LAUNCH TESTING SANDBOX"
	play_sandbox.custom_minimum_size = Vector2(0, 40)
	play_sandbox.pressed.connect(_start_sandbox)
	sb_v.add_child(play_sandbox)

	# Bottom Row: Store, Settings, Quit
	var bot := HBoxContainer.new()
	bot.add_theme_constant_override("separation", 12)
	main_vbox.add_child(bot)

	var store_btn := Button.new()
	store_btn.text = "BLACK MARKET STORE"
	store_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	store_btn.custom_minimum_size = Vector2(0, 42)
	store_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/store_screen.tscn"))
	bot.add_child(store_btn)

	var set_btn := Button.new()
	set_btn.text = "SETTINGS"
	set_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_btn.custom_minimum_size = Vector2(0, 42)
	set_btn.pressed.connect(func():
		_settings_panel.refresh_from_save()
		_settings_panel.visible = true
	)
	bot.add_child(set_btn)

	var quit_btn := Button.new()
	quit_btn.text = "QUIT"
	quit_btn.custom_minimum_size = Vector2(120, 42)
	quit_btn.pressed.connect(func(): get_tree().quit())
	bot.add_child(quit_btn)

	_build_settings_modal()


func _make_panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.1, 0.12, 0.95)
	sb.border_color = Color(0.45, 0.34, 0.22)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(16)
	p.add_theme_stylebox_override("panel", sb)
	return p


func _refresh_labels() -> void:
	var sm := GameSession.save_manager
	_coins_label.text = "Rope Coins: %d" % sm.rope_coins
	_ai_label.text = "AI Opponents: %d  (Total Seated: %d)" % [_ai_count, _ai_count + 1]
	_lives_label.text = "Starting Lives: %d" % _lives_count
	_endless_label.text = "ENDLESS MODE — Best Round: %d | Best Streak: %d" % [
		sm.endless_best_round, sm.endless_best_streak
	]
	if _sandbox_panel != null:
		_sandbox_panel.visible = bool(sm.settings.get("dev_tools_enabled", false))
		var sb_m := "Endless" if _sandbox_mode == GameState.Mode.ENDLESS else "Standard"
		_sandbox_cfg_label.text = "Sandbox: %s | %d AI Rivals" % [sb_m, _sandbox_ai_count]


func _start_standard() -> void:
	GameSession.launch_sandbox = false
	GameSession.launch_mode = GameState.Mode.STANDARD
	GameSession.launch_ai_count = _ai_count
	GameSession.launch_starting_lives = _lives_count
	get_tree().change_scene_to_file("res://scenes/game_room.tscn")


func _start_endless() -> void:
	GameSession.launch_sandbox = false
	GameSession.launch_mode = GameState.Mode.ENDLESS
	get_tree().change_scene_to_file("res://scenes/game_room.tscn")


func _start_sandbox() -> void:
	GameSession.launch_sandbox = true
	GameSession.launch_mode = _sandbox_mode
	GameSession.launch_ai_count = _sandbox_ai_count
	GameSession.launch_starting_lives = 3
	get_tree().change_scene_to_file("res://scenes/game_room.tscn")


func _build_settings_modal() -> void:
	_settings_panel = SettingsPanel.new()
	_settings_panel.setup(GameSession.save_manager)
	_settings_panel.visible = false
	_settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	_settings_panel.offset_left = -230
	_settings_panel.offset_right = 230
	_settings_panel.offset_top = -245
	_settings_panel.offset_bottom = 245
	_settings_panel.settings_changed.connect(func():
		GameSession.apply_audio_settings()
		_refresh_labels()
	)
	_settings_panel.closed.connect(_refresh_labels)
	add_child(_settings_panel)
