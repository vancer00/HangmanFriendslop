extends Node3D

## Main seated first-person 3D Dungeon Game Room.
## Orchestrates circular 4-table layout, StickRagdoll, AI opponents,
## dual mouse+keyboard controls, throwable physics, HUD, and Pause/End modals.

const SEAT_POSITIONS := [
	Vector3(0.0, 0.0, 3.1),   # Seat 0: South (Human)
	Vector3(-3.1, 0.0, 0.0),  # Seat 1: West
	Vector3(0.0, 0.0, -3.1),  # Seat 2: North
	Vector3(3.1, 0.0, 0.0),   # Seat 3: East
]
const SEAT_ROT_Y := [0.0, -90.0, 180.0, 90.0]
const HAND_REST_POS := Vector3(0.28, -0.22, -0.45)

var driver: LocalMatchDriver
var controller: MatchController
var local_seat_index: int = 0
var is_sandbox_match: bool = false
var _active_save_manager: SaveManager
var camera: SeatedCamera
var local_hitbox: StaticBody3D
var hand_mount: Node3D
var _hand_pickup_anim: float = 0.0
var _hand_throw_anim: float = 0.0
var ragdoll: StickRagdoll
var tables: Array[PlayerTable3D] = []
var ai_views: Dictionary = {} # seat_idx -> AIOpponentView
var marquee_label: Label3D
var torch_lights: Array[OmniLight3D] = []
var cage_light: SpotLight3D

# Interaction state
var _held_throwable: String = ""
var _pending_ability_target: String = ""
var _pending_superglue: bool = false
var _cold_gamble_typing: bool = false
var _typed_phrase: String = ""
var _paused: bool = false
var _rmb_zoom_held: bool = false
var _shift_zoom_held: bool = false
var _round_beat_timer: float = 0.0
var _pending_modal_text: String = ""
var _pending_modal_is_match_over: bool = false
var _sandbox_freeze_timers: bool = false
var _sandbox_pause_ai: bool = false
var _sandbox_drawer_open: bool = false

# AI Turn Sequencer
var _ai_busy: bool = false
var _ai_throw_cooldown: float = 4.5
var _rng := RandomNumberGenerator.new()

# UI References
var _retro_rect: ColorRect
var _splat_layer: Control
var _active_splats: Array[Dictionary] = []
var _crosshair: ColorRect
var _hover_label: Label
var _status_label: Label
var _log_label: Label
var _solve_panel: PanelContainer
var _solve_panel_style: StyleBoxFlat
var _solve_word_label: Label
var _solve_input_label: Label
var _solve_timer_label: Label
var _solve_progress_bar: ProgressBar
var _solve_hint_label: Label
var _round_modal: PanelContainer
var _round_modal_label: Label
var _round_next_btn: Button
var _round_menu_btn: Button
var _pause_modal: PanelContainer
var _pause_settings_panel: SettingsPanel
var _legend_modal: PanelContainer
var _legend_content: VBoxContainer
var _sandbox_drawer: SandboxDrawer
var _sandbox_hint_label: Label
var _hud_canvas: CanvasLayer


func _ready() -> void:
	_rng.randomize()
	_build_dungeon_environment()
	_build_ragdoll_and_marquee()
	_build_human_camera_and_hitbox()

	is_sandbox_match = GameSession.launch_sandbox
	_active_save_manager = SaveManager.create_sandbox(GameSession.save_manager.settings) if is_sandbox_match else GameSession.save_manager
	_build_hud()

	driver = LocalMatchDriver.new(_active_save_manager)
	controller = driver.controller
	controller.sandbox_enabled = is_sandbox_match
	_connect_controller_signals()

	driver.start_match(GameSession.launch_mode, GameSession.launch_ai_count, GameSession.launch_starting_lives)
	local_seat_index = driver.get_local_seat_index()
	_align_camera_and_hitbox_to_local_seat()
	if is_sandbox_match:
		_sandbox_drawer = SandboxDrawer.new()
		_sandbox_drawer.visible = false
		_sandbox_drawer.setup(self, controller)
		_sandbox_drawer.close_requested.connect(func(): _set_sandbox_drawer_open(false))
		_sandbox_drawer.action_recorded.connect(func(lbl: String, _cb: Callable):
			_update_sandbox_hint(lbl)
		)
		_hud_canvas.add_child(_sandbox_drawer)
		_update_sandbox_hint("")
	GameSession.sfx.start_music(float(GameSession.save_manager.settings.get("music_volume", 0.6)))
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_dungeon_environment() -> void:
	# WorldEnvironment with eerie dark dungeon ambient & subtle fog
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.03, 0.04)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.22, 0.25, 0.34)
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = Color(0.06, 0.06, 0.08)
	env.fog_density = 0.025
	we.environment = env
	add_child(we)

	# Dirty Cobblestone Floor
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_texture = DungeonTextures.get_cobblestone_texture()
	floor_mat.uv1_scale = Vector3(6, 6, 1)
	floor_mat.roughness = 0.92

	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	add_child(floor_body)
	var fcol := CollisionShape3D.new()
	var fshape := BoxShape3D.new()
	fshape.size = Vector3(16.0, 0.2, 16.0)
	fcol.shape = fshape
	fcol.position = Vector3(0, -0.1, 0)
	floor_body.add_child(fcol)

	var floor_mesh := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(16.0, 0.2, 16.0)
	floor_mesh.mesh = fm
	floor_mesh.position = Vector3(0, -0.1, 0)
	floor_mesh.material_override = floor_mat
	add_child(floor_mesh)

	# Central recessed Iron Pit Grate directly under StickRagdoll
	var grate := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 1.15
	gm.bottom_radius = 1.15
	gm.height = 0.04
	grate.mesh = gm
	grate.position = Vector3(0, 0.01, 0)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.08, 0.07, 0.08)
	gmat.metallic = 0.7
	gmat.roughness = 0.65
	grate.material_override = gmat
	add_child(grate)

	# Octagonal Stone Walls + 8 Flickering Torches
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_texture = DungeonTextures.get_stone_wall_texture()
	wall_mat.uv1_scale = Vector3(3, 2, 1)
	wall_mat.roughness = 0.95

	var radius := 7.4
	for i in 8:
		var ang := i * TAU / 8.0
		var dir := Vector3(sin(ang), 0.0, cos(ang))
		var wall := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(6.4, 5.6, 0.4)
		wall.mesh = wm
		wall.position = dir * radius + Vector3(0, 2.8, 0)
		wall.rotation.y = ang
		wall.material_override = wall_mat
		add_child(wall)

		# Wall Torch
		var torch_pos := dir * (radius - 0.35) + Vector3(0, 2.45, 0)
		var tl := OmniLight3D.new()
		tl.position = torch_pos
		tl.light_color = Color(1.0, 0.58, 0.24)
		tl.light_energy = 2.6
		tl.omni_range = 9.5
		add_child(tl)
		torch_lights.append(tl)

		var flame := MeshInstance3D.new()
		var flm := SphereMesh.new()
		flm.radius = 0.08
		flm.height = 0.18
		flame.mesh = flm
		flame.position = torch_pos
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = Color(1.0, 0.7, 0.2)
		fmat.emission_enabled = true
		fmat.emission = Color(1.0, 0.5, 0.1)
		fmat.emission_energy_multiplier = 3.0
		flame.material_override = fmat
		add_child(flame)

	# Ceiling Iron Rafters + Overhead Cage Lantern
	var ceiling := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(16.0, 0.3, 16.0)
	ceiling.mesh = cm
	ceiling.position = Vector3(0, 5.5, 0)
	ceiling.material_override = wall_mat
	add_child(ceiling)

	cage_light = SpotLight3D.new()
	cage_light.position = Vector3(0.0, 4.9, 0.0)
	cage_light.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	cage_light.light_color = Color(1.0, 0.88, 0.7)
	cage_light.light_energy = 6.5
	cage_light.spot_range = 10.0
	cage_light.spot_angle = 58.0
	cage_light.shadow_enabled = true
	add_child(cage_light)


func _build_ragdoll_and_marquee() -> void:
	ragdoll = StickRagdoll.new()
	ragdoll.set_blood_enabled(bool(GameSession.save_manager.settings.get("blood_enabled", true)))
	add_child(ragdoll)

	# Overhead Iron Marquee above the ragdoll (Y = 3.65m)
	marquee_label = Label3D.new()
	marquee_label.position = Vector3(0.0, 3.65, 0.0)
	marquee_label.font_size = 42
	marquee_label.pixel_size = 0.004
	marquee_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marquee_label.modulate = Color(0.95, 0.88, 0.72)
	add_child(marquee_label)


func _build_human_camera_and_hitbox() -> void:
	camera = SeatedCamera.new()
	camera.sensitivity = float(GameSession.save_manager.settings.get("mouse_sensitivity", 0.0025))
	camera.base_fov = float(GameSession.save_manager.settings.get("fov", 72.0))
	add_child(camera)

	hand_mount = Node3D.new()
	hand_mount.position = HAND_REST_POS
	camera.add_child(hand_mount)

	# Local player hitbox on Layer 8 so rivals can hit you with thrown props!
	local_hitbox = StaticBody3D.new()
	local_hitbox.collision_layer = 8
	local_hitbox.set_meta("target_type", "local_player")
	local_hitbox.set_meta("seat_index", local_seat_index)
	var col := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.38
	col.shape = sp
	local_hitbox.add_child(col)
	add_child(local_hitbox)
	_align_camera_and_hitbox_to_local_seat()


func _align_camera_and_hitbox_to_local_seat() -> void:
	var idx := clampi(local_seat_index, 0, SEAT_POSITIONS.size() - 1)
	var seat_pos: Vector3 = SEAT_POSITIONS[idx]
	var rot_rad := deg_to_rad(SEAT_ROT_Y[idx])
	if camera != null:
		camera.position = seat_pos + Vector3(0.0, 1.48, 0.74).rotated(Vector3.UP, rot_rad)
		camera.base_yaw_deg = SEAT_ROT_Y[idx]
	if local_hitbox != null:
		local_hitbox.position = seat_pos + Vector3(0.0, 1.40, 0.74).rotated(Vector3.UP, rot_rad)
		local_hitbox.set_meta("seat_index", local_seat_index)


func _get_local_table() -> PlayerTable3D:
	if local_seat_index >= 0 and local_seat_index < tables.size():
		return tables[local_seat_index]
	return null


func _build_hud() -> void:
	_hud_canvas = CanvasLayer.new()
	add_child(_hud_canvas)
	var canvas := _hud_canvas

	# Retro PS1/Vignette Shader Overlay
	_retro_rect = ColorRect.new()
	_retro_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_retro_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh_mat := ShaderMaterial.new()
	sh_mat.shader = load("res://shaders/dungeon_retro.gdshader")
	sh_mat.set_shader_parameter("enabled", bool(GameSession.save_manager.settings.get("retro_shader", true)))
	_retro_rect.material = sh_mat
	canvas.add_child(_retro_rect)

	# Diegetic Screen Splat & Confetti Overlay Layer
	_splat_layer = Control.new()
	_splat_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_splat_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_splat_layer)

	# Center Crosshair Dot (scales & tints dynamically over valid targets)
	_crosshair = ColorRect.new()
	_crosshair.size = Vector2(6, 6)
	_crosshair.pivot_offset = Vector2(3, 3)
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.offset_left = -3
	_crosshair.offset_top = -3
	_crosshair.offset_right = 3
	_crosshair.offset_bottom = 3
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.color = Color(1.0, 0.95, 0.8, 0.85)
	canvas.add_child(_crosshair)

	# Contextual Hover Prompt
	_hover_label = Label.new()
	_hover_label.set_anchors_preset(Control.PRESET_CENTER)
	_hover_label.offset_left = -260
	_hover_label.offset_right = 260
	_hover_label.offset_top = 24
	_hover_label.offset_bottom = 80
	_hover_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hover_label.add_theme_font_size_override("font_size", 18)
	_hover_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.65))
	canvas.add_child(_hover_label)

	# Top Status Banner
	_status_label = Label.new()
	_status_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_status_label.offset_top = 12
	_status_label.offset_bottom = 52
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 20)
	_status_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.8))
	canvas.add_child(_status_label)

	if is_sandbox_match:
		_sandbox_hint_label = Label.new()
		_sandbox_hint_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_sandbox_hint_label.offset_left = -460
		_sandbox_hint_label.offset_right = -14
		_sandbox_hint_label.offset_top = 42
		_sandbox_hint_label.offset_bottom = 68
		_sandbox_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_sandbox_hint_label.add_theme_font_size_override("font_size", 13)
		_sandbox_hint_label.add_theme_color_override("font_color", Color(0.42, 0.92, 0.98))
		canvas.add_child(_sandbox_hint_label)

	# Bottom-Left Event Log
	_log_label = Label.new()
	_log_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_log_label.offset_left = 20
	_log_label.offset_top = -95
	_log_label.offset_right = 560
	_log_label.offset_bottom = -16
	_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_label.add_theme_font_size_override("font_size", 15)
	_log_label.add_theme_color_override("font_color", Color(0.85, 0.82, 0.76))
	canvas.add_child(_log_label)

	# Instant Type-to-Solve Parchment Overlay (mouse stays captured for look/zoom)
	_solve_panel = PanelContainer.new()
	_solve_panel.visible = false
	_solve_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_solve_panel.offset_left = -310
	_solve_panel.offset_right = 310
	_solve_panel.offset_top = -205
	_solve_panel.offset_bottom = -42
	_solve_panel_style = StyleBoxFlat.new()
	_solve_panel_style.bg_color = Color(0.14, 0.11, 0.09, 0.95)
	_solve_panel_style.border_color = Color(0.85, 0.65, 0.25)
	_solve_panel_style.set_border_width_all(2)
	_solve_panel_style.set_content_margin_all(12)
	_solve_panel.add_theme_stylebox_override("panel", _solve_panel_style)
	canvas.add_child(_solve_panel)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	_solve_panel.add_child(sv)
	_solve_timer_label = Label.new()
	_solve_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_solve_timer_label.add_theme_font_size_override("font_size", 16)
	_solve_timer_label.add_theme_color_override("font_color", Color(0.95, 0.72, 0.35))
	sv.add_child(_solve_timer_label)

	_solve_progress_bar = ProgressBar.new()
	_solve_progress_bar.min_value = 0.0
	_solve_progress_bar.max_value = GameState.SOLVE_TURN_SECONDS
	_solve_progress_bar.value = GameState.SOLVE_TURN_SECONDS
	_solve_progress_bar.show_percentage = false
	_solve_progress_bar.custom_minimum_size = Vector2(0, 10)
	sv.add_child(_solve_progress_bar)

	_solve_word_label = Label.new()
	_solve_word_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_solve_word_label.add_theme_font_size_override("font_size", 20)
	_solve_word_label.add_theme_color_override("font_color", Color(0.82, 0.78, 0.68))
	sv.add_child(_solve_word_label)

	_solve_input_label = Label.new()
	_solve_input_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_solve_input_label.add_theme_font_size_override("font_size", 26)
	sv.add_child(_solve_input_label)

	_solve_hint_label = Label.new()
	_solve_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_solve_hint_label.add_theme_font_size_override("font_size", 14)
	_solve_hint_label.add_theme_color_override("font_color", Color(0.74, 0.7, 0.64))
	sv.add_child(_solve_hint_label)

	var modal_sb := StyleBoxFlat.new()
	modal_sb.bg_color = Color(0.14, 0.11, 0.09, 0.95)
	modal_sb.border_color = Color(0.85, 0.65, 0.25)
	modal_sb.set_border_width_all(2)
	modal_sb.set_content_margin_all(14)

	# Round / Match Over Modal
	_round_modal = PanelContainer.new()
	_round_modal.visible = false
	_round_modal.set_anchors_preset(Control.PRESET_CENTER)
	_round_modal.offset_left = -260
	_round_modal.offset_right = 260
	_round_modal.offset_top = -125
	_round_modal.offset_bottom = 125
	_round_modal.add_theme_stylebox_override("panel", modal_sb)
	canvas.add_child(_round_modal)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 14)
	_round_modal.add_child(rv)
	_round_modal_label = Label.new()
	_round_modal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_round_modal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round_modal_label.add_theme_font_size_override("font_size", 20)
	rv.add_child(_round_modal_label)

	_round_next_btn = Button.new()
	_round_next_btn.text = "NEXT ROUND [Space / Enter]"
	_round_next_btn.custom_minimum_size = Vector2(0, 42)
	_round_next_btn.pressed.connect(_on_next_round_pressed)
	rv.add_child(_round_next_btn)

	_round_menu_btn = Button.new()
	_round_menu_btn.text = "MAIN MENU"
	_round_menu_btn.custom_minimum_size = Vector2(0, 38)
	_round_menu_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	rv.add_child(_round_menu_btn)

	# Pause Modal
	_pause_modal = PanelContainer.new()
	_pause_modal.visible = false
	_pause_modal.set_anchors_preset(Control.PRESET_CENTER)
	_pause_modal.offset_left = -210
	_pause_modal.offset_right = 210
	_pause_modal.offset_top = -175
	_pause_modal.offset_bottom = 175
	_pause_modal.add_theme_stylebox_override("panel", modal_sb)
	canvas.add_child(_pause_modal)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 12)
	_pause_modal.add_child(pv)
	var p_hdr := Label.new()
	p_hdr.text = "PAUSED"
	p_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_hdr.add_theme_font_size_override("font_size", 24)
	pv.add_child(p_hdr)
	var res_btn := Button.new()
	res_btn.text = "RESUME"
	res_btn.custom_minimum_size = Vector2(0, 38)
	res_btn.pressed.connect(_toggle_pause)
	pv.add_child(res_btn)
	if is_sandbox_match:
		var sb_open_btn := Button.new()
		sb_open_btn.text = "TESTING DRAWER [F1]"
		sb_open_btn.custom_minimum_size = Vector2(0, 38)
		sb_open_btn.pressed.connect(func():
			_toggle_pause()
			_set_sandbox_drawer_open(true)
		)
		pv.add_child(sb_open_btn)
	var leg_btn := Button.new()
	leg_btn.text = "CONTROLS & ITEM LEGEND"
	leg_btn.custom_minimum_size = Vector2(0, 38)
	leg_btn.pressed.connect(_open_legend_modal)
	pv.add_child(leg_btn)
	var pset_btn := Button.new()
	pset_btn.text = "SETTINGS"
	pset_btn.custom_minimum_size = Vector2(0, 38)
	pset_btn.pressed.connect(func():
		_pause_modal.visible = false
		_pause_settings_panel.refresh_from_save()
		_pause_settings_panel.visible = true
	)
	pv.add_child(pset_btn)
	var ret_btn := Button.new()
	ret_btn.text = "LEAVE TO MAIN MENU"
	ret_btn.custom_minimum_size = Vector2(0, 38)
	ret_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	pv.add_child(ret_btn)

	# Shared Live Settings Panel inside Pause Menu
	_pause_settings_panel = SettingsPanel.new()
	_pause_settings_panel.setup(GameSession.save_manager)
	_pause_settings_panel.visible = false
	_pause_settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	_pause_settings_panel.offset_left = -230
	_pause_settings_panel.offset_right = 230
	_pause_settings_panel.offset_top = -225
	_pause_settings_panel.offset_bottom = 225
	_pause_settings_panel.settings_changed.connect(_apply_live_settings)
	_pause_settings_panel.closed.connect(func():
		if _paused:
			_pause_modal.visible = true
	)
	canvas.add_child(_pause_settings_panel)

	# Controls & Full Item Legend Modal inside Pause Menu
	_legend_modal = PanelContainer.new()
	_legend_modal.visible = false
	_legend_modal.set_anchors_preset(Control.PRESET_CENTER)
	_legend_modal.offset_left = -370
	_legend_modal.offset_right = 370
	_legend_modal.offset_top = -275
	_legend_modal.offset_bottom = 275
	_legend_modal.add_theme_stylebox_override("panel", modal_sb)
	canvas.add_child(_legend_modal)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	_legend_modal.add_child(lv)
	var l_hdr := Label.new()
	l_hdr.text = "CONTROLS & ITEM LEGEND"
	l_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l_hdr.add_theme_font_size_override("font_size", 22)
	l_hdr.add_theme_color_override("font_color", Color(0.95, 0.82, 0.48))
	lv.add_child(l_hdr)

	var l_scroll := ScrollContainer.new()
	l_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(l_scroll)

	_legend_content = VBoxContainer.new()
	_legend_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_legend_content.add_theme_constant_override("separation", 6)
	l_scroll.add_child(_legend_content)

	var l_close := Button.new()
	l_close.text = "BACK TO PAUSE MENU"
	l_close.custom_minimum_size = Vector2(0, 38)
	l_close.pressed.connect(func():
		_legend_modal.visible = false
		if _paused:
			_pause_modal.visible = true
	)
	lv.add_child(l_close)


func _connect_controller_signals() -> void:
	controller.round_started.connect(_on_round_started)
	controller.turn_changed.connect(_on_turn_changed)
	controller.letter_guessed.connect(_on_letter_guessed)
	controller.limb_changed.connect(_on_limb_changed)
	controller.ability_used.connect(_on_ability_used)
	controller.throwable_hit.connect(_on_throwable_hit)
	controller.round_ended.connect(_on_round_ended)
	controller.match_ended.connect(_on_match_ended)
	controller.log_message.connect(_on_log_message)


func _rebuild_tables_and_ais() -> void:
	for t in tables:
		t.queue_free()
	tables.clear()
	for k in ai_views.keys():
		ai_views[k].queue_free()
	ai_views.clear()

	for seat in controller.state.seats:
		var idx := seat.seat_index
		var tbl := PlayerTable3D.new()
		tbl.seat_index = idx
		tbl.is_local_seat = (idx == local_seat_index)
		tbl.position = SEAT_POSITIONS[idx]
		tbl.rotation_degrees.y = SEAT_ROT_Y[idx]
		add_child(tbl)
		tables.append(tbl)

		if not seat.is_human:
			var ai_v := AIOpponentView.new()
			ai_v.setup(idx, AIPersonalities.get_by_id(seat.personality_id))
			ai_v.position = SEAT_POSITIONS[idx] + Vector3(0, 0, 0.58).rotated(Vector3.UP, deg_to_rad(SEAT_ROT_Y[idx]))
			ai_v.rotation_degrees.y = SEAT_ROT_Y[idx]
			add_child(ai_v)
			if not seat.alive:
				ai_v.set_eliminated(true, true)
			ai_views[idx] = ai_v


func _sync_all_views() -> void:
	var st := controller.state
	for i in st.seats.size():
		if i < tables.size():
			tables[i].sync_seat(st.seats[i], st)
		if ai_views.has(i):
			ai_views[i].sync_status(st.seats[i])

	if marquee_label != null:
		var dt_banner := "\n[DOUBLE TROUBLE: +1 EXTRA LIMB]" if st.double_trouble_active else ""
		var dir_banner := " • ↺ REVERSED" if st.turn_direction < 0 else (" • ↻ CW" if st.get_alive_count() > 2 else "")
		marquee_label.text = "%s\n[%s] • Limbs: %d/6%s%s" % [
			st.get_masked_display(), st.category, st.limbs, dir_banner, dt_banner
		]
		marquee_label.modulate = Color(1.0, 0.36, 0.32) if st.double_trouble_active else Color(0.95, 0.88, 0.72)
	GameSession.sfx.set_tension_limbs(st.limbs)

	var local_seat := st.get_seat(local_seat_index)
	var streak := local_seat.correct_streak if local_seat else 0
	var sandbox_prefix := "[SANDBOX] " if is_sandbox_match else ""
	var mode_tag := "%sENDLESS R%d (Streak %d)" % [sandbox_prefix, st.round_number, streak] if st.mode == GameState.Mode.ENDLESS else "%sSTANDARD R%d" % [sandbox_prefix, st.round_number]
	var active := st.get_active_seat()
	var t_rem := st.solve_timer if st.phase == GameState.Phase.WORD_SOLVE_PHASE else st.letter_timer
	var coins_display := _active_save_manager.rope_coins if _active_save_manager != null else GameSession.save_manager.rope_coins
	_status_label.text = "%s | Lives: %d | Coins: %d | Turn: %s (%.0fs)" % [
		mode_tag, local_seat.lives if local_seat else 0, coins_display, active.display_name if active else "", ceilf(t_rem)
	]


func _on_round_started(_r: int) -> void:
	_round_beat_timer = 0.0
	_pending_modal_text = ""
	_pending_modal_is_match_over = false
	_round_modal.visible = false
	_cold_gamble_typing = false
	_typed_phrase = ""
	_pending_ability_target = ""
	_pending_superglue = false
	_rmb_zoom_held = false
	_shift_zoom_held = false
	if camera != null:
		camera.is_zooming = false
	_drop_held_throwable()
	_clear_screen_splats()
	_rebuild_tables_and_ais()
	ragdoll.set_limb_count(0)
	_sync_all_views()
	if _sandbox_drawer != null:
		_sandbox_drawer.refresh_state()
	if not _sandbox_drawer_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_turn_changed(seat_idx: int, phase: int) -> void:
	_sync_all_views()
	for k in ai_views.keys():
		ai_views[k].set_look_target(SEAT_POSITIONS[seat_idx] + Vector3(0, 1.4, 0))

	if phase == GameState.Phase.WORD_SOLVE_PHASE and seat_idx == local_seat_index:
		_typed_phrase = ""
		_solve_panel.visible = true
	elif not _cold_gamble_typing:
		_solve_panel.visible = false

	var active_seat := controller.state.get_seat(seat_idx)
	if active_seat != null and not active_seat.is_human and not _sandbox_pause_ai and (phase == GameState.Phase.LETTER_PHASE or phase == GameState.Phase.WORD_SOLVE_PHASE or phase == GameState.Phase.TARGET_SELECT):
		_run_ai_turn(seat_idx, phase)


func _on_letter_guessed(_seat_idx: int, letter: String, correct: bool) -> void:
	var local_tbl := _get_local_table()
	if local_tbl != null and local_tbl.letter_board != null:
		local_tbl.letter_board.press_key_visual(letter)
	GameSession.sfx.play_sfx("hit_ding" if correct else "miss_thud")
	_sync_all_views()


func _on_limb_changed(new_limbs: int, delta: int, _cause: int) -> void:
	ragdoll.set_limb_count(new_limbs)
	if delta > 0:
		camera.add_trauma(0.42)
		if new_limbs >= 6:
			GameSession.sfx.play_sfx("pit_drop")
	_sync_all_views()


func _on_ability_used(res: Dictionary) -> void:
	var item_id := String(res.get("item_id", ""))
	if item_id == "brass_bell":
		GameSession.sfx.play_sfx("bell_ding")
	elif item_id == "ink_bomb" and int(res.get("target_seat", -1)) == local_seat_index:
		GameSession.sfx.play_sfx("splat")
		camera.add_hit_flinch(6.0)
	else:
		GameSession.sfx.play_sfx("hit_ding", 0.85)
	_sync_all_views()


func _on_throwable_hit(res: Dictionary) -> void:
	var item_id := String(res.get("item_id", "red_brick"))
	var heavy := item_id in ["red_brick", "cinderblock", "frying_pan"]
	GameSession.sfx.play_throwable_sfx(item_id)
	var ttype := String(res.get("target_type", ""))
	var tseat := int(res.get("target_seat", -1))
	var aseat := int(res.get("attacker_seat", -1))

	if ttype == "opponent" and tseat == local_seat_index:
		camera.add_hit_flinch(14.0 if heavy else 9.0)
		if item_id == "rotten_tomato":
			_spawn_tomato_screen_splat()
		elif item_id == "confetti_bomb":
			_spawn_confetti_screen_burst()
	elif ttype == "opponent" and ai_views.has(tseat):
		ai_views[tseat].play_hit_flinch(item_id)
		if aseat == local_seat_index:
			camera.add_trauma(0.32 if heavy else 0.14)
		if res.has("knocked_item"):
			_spawn_knocked_item_arc(tseat, String(res["knocked_item"]))
	elif ttype == "ragdoll" and aseat == local_seat_index:
		camera.add_trauma(0.24 if heavy else 0.1)

	# Rubber Chicken AoE: flinch every alive rival & spawn shockwave ring
	if bool(res.get("aoe", false)):
		for seat_id in ai_views.keys():
			if seat_id != aseat and seat_id != tseat:
				var s := controller.state.get_seat(seat_id)
				if s != null and s.alive:
					ai_views[seat_id].play_hit_flinch("rubber_chicken", false)
		if aseat != local_seat_index and tseat != local_seat_index:
			camera.add_hit_flinch(6.0)
		_spawn_aoe_shockwave(Vector3(0.0, 1.35, 0.0))

	_sync_all_views()


func _on_round_ended(summary: String, loser_seat: int, solver_seat: int) -> void:
	_solve_panel.visible = false
	_cold_gamble_typing = false
	_pending_ability_target = ""
	_pending_superglue = false
	_rmb_zoom_held = false
	_shift_zoom_held = false
	if camera != null:
		camera.is_zooming = false
	_drop_held_throwable()
	_sync_all_views()

	# Dramatic beat VFX: snuff loser's candle + rival reaction quips while mouse look stays free
	var loser := controller.state.get_seat(loser_seat)
	if loser != null and loser_seat >= 0 and loser_seat < tables.size():
		tables[loser_seat].play_candle_snuff_vfx(loser.lives)
	if solver_seat != -1 and ai_views.has(solver_seat):
		var sp := AIPersonalities.get_by_id(controller.state.get_seat(solver_seat).personality_id)
		ai_views[solver_seat].show_quip(AIPersonalities.pick_taunt(sp, "solve", _rng), 2.4)
	if ai_views.has(loser_seat):
		var lp := AIPersonalities.get_by_id(controller.state.get_seat(loser_seat).personality_id)
		ai_views[loser_seat].show_quip(AIPersonalities.pick_taunt(lp, "panic", _rng), 2.4)

	_pending_modal_text = summary
	_pending_modal_is_match_over = false
	_round_beat_timer = 2.5


func _on_match_ended(winner_seat: int, endless_round: int) -> void:
	_solve_panel.visible = false
	_cold_gamble_typing = false
	var st := controller.state
	var local_seat := st.get_seat(local_seat_index)
	var earned := local_seat.match_coins_earned if local_seat else 0
	var best_streak := local_seat.best_streak_this_run if local_seat else 0
	if winner_seat == local_seat_index:
		GameSession.sfx.play_sfx("win_fanfare")
		_pending_modal_text = "DUNGEON CHAMPION!\nYou survived and earned %d Rope Coins!" % earned
	elif st.mode == GameState.Mode.ENDLESS:
		_pending_modal_text = "ENDLESS RUN OVER!\nReached Wave %d | Best Streak: %d | Coins: +%d" % [
			endless_round, best_streak, earned
		]
	else:
		_pending_modal_text = "ELIMINATED!\nYou dropped into the pit. Coins earned: +%d" % earned
	_pending_modal_is_match_over = true
	if _round_beat_timer <= 0.0:
		_round_beat_timer = 2.5


func _reveal_round_modal() -> void:
	_round_modal_label.text = _pending_modal_text
	_round_next_btn.visible = not _pending_modal_is_match_over
	_round_modal.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_log_message(text: String) -> void:
	_log_label.text = text


func _on_next_round_pressed() -> void:
	driver.start_next_round()


func _process(delta: float) -> void:
	if _paused:
		return

	if not _sandbox_freeze_timers and not _sandbox_drawer_open:
		driver.tick(delta)
	_sync_timer_labels()
	_flicker_torches(delta)
	_update_hand_animation(delta)
	_update_screen_splats(delta)
	_update_hover_raycast()

	# Dramatic round-end beat timer (freezes automatically while _paused)
	if _round_beat_timer > 0.0:
		_round_beat_timer -= delta
		if _round_beat_timer <= 0.0:
			_round_beat_timer = 0.0
			_reveal_round_modal()

	# Periodically let an alive AI chuck a real-time prop!
	if controller.state.phase == GameState.Phase.LETTER_PHASE and not _sandbox_pause_ai and not _sandbox_drawer_open:
		_ai_throw_cooldown -= delta
		if _ai_throw_cooldown <= 0.0:
			_ai_throw_cooldown = _rng.randf_range(3.5, 6.5)
			_maybe_ai_realtime_throw()


func _sync_timer_labels() -> void:
	var st := controller.state
	var local_seat := st.get_seat(local_seat_index)
	var streak := local_seat.correct_streak if local_seat else 0
	var sandbox_prefix := "[SANDBOX] " if is_sandbox_match else ""
	var mode_tag := "%sENDLESS R%d (Streak %d)" % [sandbox_prefix, st.round_number, streak] if st.mode == GameState.Mode.ENDLESS else "%sSTANDARD R%d" % [sandbox_prefix, st.round_number]
	var active := st.get_active_seat()
	var t_rem := st.solve_timer if st.phase == GameState.Phase.WORD_SOLVE_PHASE else st.letter_timer
	var coins_display := _active_save_manager.rope_coins if _active_save_manager != null else GameSession.save_manager.rope_coins
	_status_label.text = "%s | Lives: %d | Coins: %d | Turn: %s (%.0fs)" % [
		mode_tag, local_seat.lives if local_seat else 0, coins_display, active.display_name if active else "", ceilf(t_rem)
	]
	if _solve_panel.visible:
		_solve_word_label.text = st.get_masked_display()
		if _cold_gamble_typing:
			_solve_panel_style.bg_color = Color(0.20, 0.09, 0.07, 0.96)
			_solve_panel_style.border_color = Color(0.95, 0.34, 0.18)
			_solve_timer_label.text = "COLD GAMBLE — +2 LIMBS IF WRONG! (%.0fs)" % ceilf(st.letter_timer)
			_solve_timer_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.25))
			_solve_progress_bar.max_value = GameState.LETTER_TURN_SECONDS
			_solve_progress_bar.value = clampf(st.letter_timer, 0.0, GameState.LETTER_TURN_SECONDS)
			_solve_hint_label.text = "[Enter] Submit Cold Gamble  •  [Tab] or Empty [Enter] Cancel"
		else:
			_solve_panel_style.bg_color = Color(0.14, 0.11, 0.09, 0.95)
			_solve_panel_style.border_color = Color(0.85, 0.65, 0.25)
			_solve_timer_label.text = "WHOLE-WORD SOLVE — %.1fs" % st.solve_timer
			_solve_timer_label.add_theme_color_override("font_color", Color(0.95, 0.72, 0.35))
			_solve_progress_bar.max_value = GameState.SOLVE_TURN_SECONDS
			_solve_progress_bar.value = clampf(st.solve_timer, 0.0, GameState.SOLVE_TURN_SECONDS)
			_solve_hint_label.text = "[Enter] Submit  •  [Tab] or Empty [Enter] Pass Safely"
		_solve_input_label.text = _typed_phrase + "_"


func _flicker_torches(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.006
	for i in torch_lights.size():
		torch_lights[i].light_energy = 2.4 + sin(t + i * 1.7) * 0.35 + cos(t * 2.3 + i) * 0.15
	if cage_light != null and controller != null:
		if controller.state.double_trouble_active:
			cage_light.light_color = cage_light.light_color.lerp(Color(1.0, 0.14, 0.12), clampf(_delta * 6.0, 0.0, 1.0))
			cage_light.light_energy = 7.8 + sin(t * 2.4) * 1.6
		else:
			cage_light.light_color = cage_light.light_color.lerp(Color(1.0, 0.88, 0.7), clampf(_delta * 5.0, 0.0, 1.0))
			cage_light.light_energy = lerpf(cage_light.light_energy, 6.5, clampf(_delta * 5.0, 0.0, 1.0))


func _update_hover_raycast() -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or _round_beat_timer > 0.0:
		_hover_label.text = ""
		_set_crosshair_state("idle")
		return
	var hit := _raycast_center(12.0, 2 | 4 | 8)
	var local_tbl := _get_local_table()
	if local_tbl != null and local_tbl.letter_board != null:
		local_tbl.letter_board.set_hovered_key("")

	if not _held_throwable.is_empty():
		var name := String(ItemCatalog.get_item(_held_throwable).get("name", _held_throwable))
		var aim_target := false
		if not hit.is_empty():
			var hcol: Object = hit["collider"]
			var htt := String(hcol.get_meta("target_type", ""))
			if htt == "ragdoll" or (htt == "opponent" and int(hcol.get_meta("seat_index", -1)) != local_seat_index):
				aim_target = true
		_set_crosshair_state("target" if aim_target else "holding")
		_hover_label.text = "[LMB] Throw %s  |  [RMB / Shift] Put Back" % name
		return

	if not _pending_ability_target.is_empty():
		_set_crosshair_state("interact")
		_hover_label.text = "Click a Rival across the table for %s" % ItemCatalog.get_item(_pending_ability_target).get("name", "")
		return

	if _pending_superglue:
		_set_crosshair_state("interact")
		_hover_label.text = "Click an unused key on your board to SUPERGLUE it"
		return

	if controller.state.phase == GameState.Phase.TARGET_SELECT and controller.state.pending_solver_seat == local_seat_index:
		_set_crosshair_state("target")
		_hover_label.text = "WORD SOLVED! Click a Rival across the table to take 1 Life!"
		return

	if hit.is_empty():
		_hover_label.text = ""
		_set_crosshair_state("idle")
		return

	var col: Object = hit["collider"]
	var itype := String(col.get_meta("interact_type", ""))
	_set_crosshair_state("interact" if not itype.is_empty() else "idle")
	match itype:
		"letter_key":
			var l := String(col.get_meta("letter", ""))
			if local_tbl != null and local_tbl.letter_board != null:
				local_tbl.letter_board.set_hovered_key(l)
			var local_s := controller.state.get_seat(local_seat_index)
			if local_s != null and local_s.inked_turns > 0:
				_hover_label.text = "[LMB] Press ??? (BOARD INKED!)"
			else:
				_hover_label.text = "[LMB] Press '%s'" % l
		"ability_item":
			var iid := String(col.get_meta("item_id", ""))
			var info := ItemCatalog.get_item(iid)
			var local_s_ab := controller.state.get_seat(local_seat_index)
			if iid != "brass_bell" and local_s_ab != null and local_s_ab.silenced_turns > 0:
				_hover_label.text = "[BLOCKED] %s — Silenced by Voodoo Pin!" % info.get("name", iid)
			elif iid != "brass_bell" and local_s_ab != null and local_s_ab.item_phase_cancelled:
				_hover_label.text = "[BLOCKED] %s — Stunned by Cinderblock!" % info.get("name", iid)
			else:
				_hover_label.text = "[LMB] Use %s — %s" % [info.get("name", iid), info.get("desc", "")]
		"throwable_pickup":
			var tid := String(col.get_meta("item_id", ""))
			var tinfo := ItemCatalog.get_item(tid)
			_hover_label.text = "[LMB] Grab %s" % tinfo.get("name", tid)
		"cold_gamble":
			_hover_label.text = "[LMB] Cold Gamble (Solve before first letter!)" if controller.state.can_cold_gamble() else "Cold Gamble (Locked after first letter)"
		"rival_target":
			var rseat := int(col.get_meta("seat_index", -1))
			var rs := controller.state.get_seat(rseat)
			_hover_label.text = rs.display_name if rs else ""
		_:
			_hover_label.text = ""


func _raycast_center(max_dist: float, mask: int) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var origin := camera.global_position
	var forward := -camera.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(origin, origin + forward * max_dist, mask)
	return space.intersect_ray(q)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if is_sandbox_match and event.keycode == KEY_F1 and not _paused:
			_set_sandbox_drawer_open(not _sandbox_drawer_open)
			return
		if is_sandbox_match and event.keycode == KEY_F2 and not _paused and not _sandbox_drawer_open and not _round_modal.visible:
			var repeated := _sandbox_drawer.repeat_last_action() if _sandbox_drawer != null else ""
			if repeated.is_empty():
				_on_log_message("[SANDBOX] No action recorded yet — trigger one in [F1] Drawer first.")
			else:
				_on_log_message("[SANDBOX F2] Repeated: %s" % repeated)
			return
		if _sandbox_drawer_open:
			if event.keycode == KEY_ESCAPE:
				_set_sandbox_drawer_open(false)
			return

	if _sandbox_drawer_open:
		return

	if event is InputEventKey and not event.echo:
		if event.keycode == KEY_SHIFT:
			if event.pressed:
				if not _paused and not _round_modal.visible and _round_beat_timer <= 0.0:
					if not _held_throwable.is_empty():
						_drop_held_throwable()
					elif not _is_typing_solve():
						_shift_zoom_held = true
						camera.is_zooming = _rmb_zoom_held or _shift_zoom_held
			else:
				_shift_zoom_held = false
				camera.is_zooming = _rmb_zoom_held or _shift_zoom_held
			return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_toggle_pause()
			return
		if _paused:
			return
		if _round_modal.visible:
			if _round_next_btn.visible and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER):
				_on_next_round_pressed()
			return
		if _round_beat_timer > 0.0:
			return
		_handle_key_press(event)

	if _paused or _round_modal.visible:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera.apply_mouse_motion(event.relative)

	if _round_beat_timer > 0.0:
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed and not _held_throwable.is_empty():
				_drop_held_throwable()
			else:
				_rmb_zoom_held = event.pressed
				camera.is_zooming = _rmb_zoom_held or _shift_zoom_held
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				return
			_handle_left_click()


func _is_typing_solve() -> bool:
	var st := controller.state
	return _cold_gamble_typing or (st.phase == GameState.Phase.WORD_SOLVE_PHASE and st.turn_index == local_seat_index)


func _handle_key_press(ev: InputEventKey) -> void:
	var st := controller.state
	var typing_solve := _is_typing_solve()

	if typing_solve:
		if ev.keycode == KEY_TAB:
			_on_pass_or_cancel_solve()
		elif ev.keycode == KEY_ENTER or ev.keycode == KEY_KP_ENTER:
			if _typed_phrase.strip_edges().is_empty():
				_on_pass_or_cancel_solve()
			else:
				var was_cg := _cold_gamble_typing
				_cold_gamble_typing = false
				_solve_panel.visible = false
				driver.submit_command(GameCommands.guess_word(local_seat_index, _typed_phrase, was_cg))
		elif ev.keycode == KEY_BACKSPACE:
			if _typed_phrase.length() > 0:
				_typed_phrase = _typed_phrase.substr(0, _typed_phrase.length() - 1)
		elif ev.keycode == KEY_SPACE:
			_typed_phrase += " "
		elif ev.keycode >= KEY_A and ev.keycode <= KEY_Z:
			_typed_phrase += char(ev.keycode)
		return

	if ev.keycode == KEY_G and st.can_cold_gamble() and st.turn_index == local_seat_index:
		_cold_gamble_typing = true
		_typed_phrase = ""
		_solve_panel.visible = true
		return

	if ev.keycode >= KEY_A and ev.keycode <= KEY_Z:
		var letter := char(ev.keycode)
		if st.phase == GameState.Phase.LETTER_PHASE and st.turn_index == local_seat_index:
			GameSession.sfx.play_sfx("clack")
			driver.submit_command(GameCommands.guess_letter(local_seat_index, letter))


func _handle_left_click() -> void:
	if not _held_throwable.is_empty():
		_throw_held_prop()
		return

	var hit := _raycast_center(12.0, 2 | 4 | 8)
	if hit.is_empty():
		return
	var col: Object = hit["collider"]
	var itype := String(col.get_meta("interact_type", ""))

	if not _pending_ability_target.is_empty():
		if itype == "rival_target":
			var rseat := int(col.get_meta("seat_index", -1))
			var item_id := _pending_ability_target
			_pending_ability_target = ""
			driver.submit_command(GameCommands.use_ability(local_seat_index, item_id, rseat))
		return

	if _pending_superglue:
		if itype == "letter_key":
			var k := String(col.get_meta("letter", ""))
			_pending_superglue = false
			driver.submit_command(GameCommands.use_ability(local_seat_index, "superglue", -1, k))
		return

	if controller.state.phase == GameState.Phase.TARGET_SELECT and controller.state.pending_solver_seat == local_seat_index:
		if itype == "rival_target":
			var rseat := int(col.get_meta("seat_index", -1))
			driver.submit_command(GameCommands.pick_target(local_seat_index, rseat))
		return

	match itype:
		"letter_key":
			var letter := String(col.get_meta("letter", ""))
			GameSession.sfx.play_sfx("clack")
			driver.submit_command(GameCommands.guess_letter(local_seat_index, letter))
		"cold_gamble":
			if controller.state.can_cold_gamble() and controller.state.turn_index == local_seat_index:
				_cold_gamble_typing = true
				_typed_phrase = ""
				_solve_panel.visible = true
		"throwable_pickup":
			var tid := String(col.get_meta("item_id", ""))
			_pickup_throwable(tid)
		"ability_item":
			var iid := String(col.get_meta("item_id", ""))
			_activate_ability_click(iid)


func _activate_ability_click(item_id: String) -> void:
	var info := ItemCatalog.get_item(item_id)
	var ttype := int(info.get("target", ItemCatalog.TargetType.NONE))
	var res := {}
	if ttype == ItemCatalog.TargetType.OPPONENT:
		var rivals := controller.state.get_alive_rivals(local_seat_index)
		if rivals.size() == 1:
			res = driver.submit_command(GameCommands.use_ability(local_seat_index, item_id, rivals[0].seat_index))
		else:
			var valid_found := false
			var last_err := {"ok": false, "reason": "No valid rival target."}
			for r in rivals:
				var pre := ItemEffects.can_use_ability(controller.state, local_seat_index, item_id, r.seat_index)
				if pre.get("ok", false):
					valid_found = true
					break
				last_err = pre
			if valid_found:
				_pending_ability_target = item_id
			else:
				res = last_err
	elif ttype == ItemCatalog.TargetType.KEY:
		var avail_keys := controller.state.get_available_keyboard_letters()
		var sample_k := avail_keys[0] if not avail_keys.is_empty() else "A"
		var pre_k := ItemEffects.can_use_ability(controller.state, local_seat_index, item_id, -1, sample_k)
		if pre_k.get("ok", false):
			_pending_superglue = true
		else:
			res = pre_k
	else:
		res = driver.submit_command(GameCommands.use_ability(local_seat_index, item_id))

	if not res.is_empty() and not res.get("ok", false):
		GameSession.sfx.play_sfx("clack", 0.55, -8.0)
		_on_log_message(String(res.get("reason", "Cannot use that item right now.")))


func _pickup_throwable(item_id: String) -> void:
	_drop_held_throwable()
	_held_throwable = item_id
	_hand_pickup_anim = 1.0
	_hand_throw_anim = 0.0
	var vis := PropMeshFactory.create_item_visual(item_id)
	hand_mount.add_child(vis)


func _drop_held_throwable() -> void:
	_held_throwable = ""
	for c in hand_mount.get_children():
		c.queue_free()


func _throw_held_prop() -> void:
	var item_id := _held_throwable
	_drop_held_throwable()
	if not controller.consume_throwable(local_seat_index, item_id):
		return
	_hand_throw_anim = 1.0
	camera.add_trauma(0.12)
	_sync_all_views()

	var origin := camera.global_position + (-camera.global_transform.basis.z * 0.45)
	var dir := (-camera.global_transform.basis.z + Vector3(0, 0.08, 0)).normalized()
	_spawn_thrown_projectile(item_id, local_seat_index, origin, dir * 16.5)


func _spawn_thrown_projectile(item_id: String, attacker_seat: int, origin: Vector3, velocity: Vector3) -> void:
	var prop := ThrowableProp.new()
	prop.setup(item_id, attacker_seat)
	prop.global_position = origin
	add_child(prop)
	prop.launch(velocity)
	prop.impacted.connect(func(pid: String, aseat: int, ttype: String, tseat: int, hit_pos: Vector3, hit_body: Node):
		_spawn_impact_burst(hit_pos, pid)
		if ttype == "ragdoll":
			ragdoll.apply_hit_impulse(hit_pos, velocity.normalized() * 7.5, pid, hit_body)
		driver.submit_command(GameCommands.throw_prop_hit(aseat, pid, ttype, tseat))
	)


func _set_crosshair_state(mode: String) -> void:
	if _crosshair == null:
		return
	match mode:
		"target":
			_crosshair.color = Color(1.0, 0.38, 0.24, 0.96)
			_crosshair.scale = Vector2(1.55, 1.55)
		"holding":
			_crosshair.color = Color(1.0, 0.85, 0.45, 0.92)
			_crosshair.scale = Vector2(1.25, 1.25)
		"interact":
			_crosshair.color = Color(1.0, 0.94, 0.6, 0.95)
			_crosshair.scale = Vector2(1.2, 1.2)
		_:
			_crosshair.color = Color(1.0, 0.95, 0.8, 0.82)
			_crosshair.scale = Vector2(1.0, 1.0)


func _update_hand_animation(delta: float) -> void:
	if hand_mount == null:
		return
	_hand_pickup_anim = maxf(0.0, _hand_pickup_anim - delta * 5.2)
	_hand_throw_anim = maxf(0.0, _hand_throw_anim - delta * 6.5)
	var t := Time.get_ticks_msec() * 0.004
	var bob := Vector3(sin(t) * 0.008, cos(t * 2.0) * 0.008, 0.0) if not _held_throwable.is_empty() else Vector3.ZERO
	var pickup_off := Vector3(0.06, -0.18, 0.14) * (_hand_pickup_anim * _hand_pickup_anim)
	var throw_off := Vector3(-0.04, 0.05, -0.22) * sin(_hand_throw_anim * PI)
	hand_mount.position = HAND_REST_POS + bob + pickup_off + throw_off
	hand_mount.rotation_degrees = Vector3(
		-28.0 * _hand_pickup_anim + 24.0 * sin(_hand_throw_anim * PI),
		12.0 * _hand_pickup_anim,
		-15.0 * sin(_hand_throw_anim * PI)
	)


func _spawn_tomato_screen_splat() -> void:
	if _splat_layer == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var tex := DungeonTextures.get_splat_texture(Color(0.78, 0.08, 0.05, 1.0))
	# Place 5 textured dripping blobs around perimeter/mid-edges, preserving a readable center gap
	var anchors := [
		Vector2(0.18, 0.24),
		Vector2(0.78, 0.22),
		Vector2(0.24, 0.72),
		Vector2(0.74, 0.68),
		Vector2(0.50, 0.18),
	]
	for a in anchors:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sz := _rng.randf_range(170.0, 260.0)
		tr.size = Vector2(sz, sz)
		tr.pivot_offset = tr.size * 0.5
		tr.rotation = _rng.randf_range(-0.6, 0.6)
		tr.position = Vector2(a.x * vp.x, a.y * vp.y) - tr.size * 0.5 + Vector2(_rng.randf_range(-40, 40), _rng.randf_range(-30, 30))
		tr.modulate = Color(1.0, 1.0, 1.0, 0.88)
		_splat_layer.add_child(tr)
		_active_splats.append({
			"node": tr,
			"life": 3.5,
			"max_life": 3.5,
			"vel": Vector2(0.0, _rng.randf_range(18.0, 34.0)),
			"spin": 0.0,
			"kind": "tomato",
		})


func _spawn_confetti_screen_burst() -> void:
	if _splat_layer == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var palette := [
		Color(0.98, 0.28, 0.62),
		Color(0.25, 0.88, 0.95),
		Color(0.98, 0.84, 0.22),
		Color(0.45, 0.92, 0.35),
		Color(0.75, 0.38, 0.98),
	]
	for _i in 36:
		var piece := ColorRect.new()
		piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		piece.size = Vector2(_rng.randf_range(12.0, 24.0), _rng.randf_range(8.0, 16.0))
		piece.pivot_offset = piece.size * 0.5
		piece.color = palette[_rng.randi_range(0, palette.size() - 1)]
		piece.position = Vector2(_rng.randf_range(0.0, vp.x), _rng.randf_range(-40.0, vp.y * 0.45))
		piece.rotation = _rng.randf_range(0.0, TAU)
		_splat_layer.add_child(piece)
		_active_splats.append({
			"node": piece,
			"life": 3.5,
			"max_life": 3.5,
			"vel": Vector2(_rng.randf_range(-65.0, 65.0), _rng.randf_range(110.0, 230.0)),
			"spin": _rng.randf_range(-6.0, 6.0),
			"kind": "confetti",
		})


func _clear_screen_splats() -> void:
	for s in _active_splats:
		var node: Control = s["node"]
		if is_instance_valid(node):
			node.queue_free()
	_active_splats.clear()


func _update_screen_splats(delta: float) -> void:
	for i in range(_active_splats.size() - 1, -1, -1):
		var s: Dictionary = _active_splats[i]
		var node: Control = s["node"]
		if not is_instance_valid(node):
			_active_splats.remove_at(i)
			continue
		s["life"] = float(s["life"]) - delta
		if s["life"] <= 0.0:
			node.queue_free()
			_active_splats.remove_at(i)
			continue
		var vel: Vector2 = s["vel"]
		if s["kind"] == "confetti":
			vel.x += sin(float(s["life"]) * 6.0 + float(i)) * 45.0 * delta
		node.position += vel * delta
		node.rotation += float(s["spin"]) * delta
		var fade := clampf(float(s["life"]) / 1.2, 0.0, 1.0)
		node.modulate.a = fade * (0.88 if s["kind"] == "tomato" else 0.95)


func _spawn_impact_burst(world_pos: Vector3, item_id: String) -> void:
	var particles := CPUParticles3D.new()
	particles.global_position = world_pos
	particles.emitting = true
	particles.one_shot = true
	particles.explosiveness = 0.94
	particles.amount = 18 if item_id in ["confetti_bomb", "rotten_tomato", "frying_pan", "cinderblock"] else 10
	particles.lifetime = 0.65
	particles.direction = Vector3(0, 1, 0)
	particles.spread = 140.0
	particles.initial_velocity_min = 1.6
	particles.initial_velocity_max = 4.8
	particles.gravity = Vector3(0, -9.8, 0)

	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.035, 0.035, 0.035)
	var mat := StandardMaterial3D.new()
	var col: Color = ItemCatalog.get_item(item_id).get("color", Color(0.9, 0.85, 0.7))
	if item_id == "frying_pan":
		col = Color(1.0, 0.85, 0.35)
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 2.0
	mat.albedo_color = col
	mesh.material = mat
	particles.mesh = mesh
	add_child(particles)
	get_tree().create_timer(1.0).timeout.connect(particles.queue_free)


func _spawn_knocked_item_arc(seat_idx: int, item_id: String) -> void:
	if seat_idx < 0 or seat_idx >= SEAT_POSITIONS.size():
		return
	var rb := RigidBody3D.new()
	rb.mass = 0.5
	rb.collision_layer = 0
	rb.collision_mask = 1
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.08, 0.08, 0.08)
	col.shape = sh
	rb.add_child(col)
	rb.add_child(PropMeshFactory.create_item_visual(item_id))
	var seat_v: Vector3 = SEAT_POSITIONS[seat_idx]
	var start_pos: Vector3 = seat_v + Vector3(-0.35, 0.95, 0.0).rotated(Vector3.UP, deg_to_rad(SEAT_ROT_Y[seat_idx]))
	rb.global_position = start_pos
	add_child(rb)
	var outward: Vector3 = (seat_v.normalized() + Vector3(_rng.randf_range(-0.5, 0.5), 1.35, _rng.randf_range(-0.5, 0.5))).normalized()
	rb.linear_velocity = outward * 4.8
	rb.angular_velocity = Vector3(_rng.randf_range(-10, 10), _rng.randf_range(-10, 10), _rng.randf_range(-10, 10))
	get_tree().create_timer(2.2).timeout.connect(rb.queue_free)


func _spawn_aoe_shockwave(center: Vector3) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	ring.mesh = tm
	ring.global_position = center
	ring.scale = Vector3(0.3, 0.3, 0.3)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.88, 0.25, 0.72)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.85, 0.2)
	mat.emission_energy_multiplier = 2.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring.material_override = mat
	add_child(ring)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(4.2, 0.6, 4.2), 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.38)
	tw.chain().tween_callback(ring.queue_free)


func _on_pass_or_cancel_solve() -> void:
	if _cold_gamble_typing:
		_cold_gamble_typing = false
		_solve_panel.visible = false
	elif controller.state.phase == GameState.Phase.WORD_SOLVE_PHASE and controller.state.turn_index == local_seat_index:
		driver.submit_command(GameCommands.pass_solve(local_seat_index))


func _apply_live_settings() -> void:
	var st := GameSession.save_manager.settings
	GameSession.apply_audio_settings()
	if camera != null:
		camera.base_fov = float(st.get("fov", 72.0))
		camera.sensitivity = float(st.get("mouse_sensitivity", 0.0025))
	if _retro_rect != null and _retro_rect.material is ShaderMaterial:
		(_retro_rect.material as ShaderMaterial).set_shader_parameter("enabled", bool(st.get("retro_shader", true)))
	if ragdoll != null:
		ragdoll.set_blood_enabled(bool(st.get("blood_enabled", true)))


func _open_legend_modal() -> void:
	_pause_modal.visible = false
	_rebuild_legend_content()
	_legend_modal.visible = true


func _rebuild_legend_content() -> void:
	for child in _legend_content.get_children():
		child.queue_free()

	_add_legend_section("CONTROLS")
	var controls := [
		"Mouse Look — Look around the dungeon table (±115° yaw)",
		"Right-Click or Shift — Hold to Zoom/Inspect, or tap to put back a held throwable",
		"Left-Click Key / A–Z — Guess a letter on your turn",
		"G or Brass Lever — Cold Gamble before first letter (+2 limbs if wrong)",
		"Enter / Tab — Submit Word Solve, or Tab / Empty Enter to pass or cancel safely",
		"Left-Click Left Tray — Activate an Ability Item (Brass Bell interrupts rival turns!)",
		"Left-Click Right Rack — Grab a Throwable, aim, and Left-Click to throw",
		"Space / Enter — Quick-advance Next Round after round summary",
		"Esc — Pause / Resume",
	]
	if is_sandbox_match:
		controls.append("F1 — Toggle Testing Sandbox Drawer (Items, AI Attacks, State & Scenarios)")
		controls.append("F2 — Repeat Last Sandbox Action / Scenario in First-Person")
	for line in controls:
		var lbl := Label.new()
		lbl.text = "• " + line
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", Color(0.88, 0.85, 0.78))
		_legend_content.add_child(lbl)

	var sm := _active_save_manager if _active_save_manager != null else GameSession.save_manager
	_add_legend_section("ABILITY ITEMS (Left Tray)")
	for id in ItemCatalog.get_all_ids(ItemCatalog.Kind.ABILITY):
		_add_legend_item_row(id, sm)

	_add_legend_section("PHYSICAL THROWABLES (Right Rack)")
	for id in ItemCatalog.get_all_ids(ItemCatalog.Kind.THROWABLE):
		_add_legend_item_row(id, sm)


func _add_legend_section(title: String) -> void:
	var h := Label.new()
	h.text = "\n" + title
	h.add_theme_font_size_override("font_size", 16)
	h.add_theme_color_override("font_color", Color(0.95, 0.78, 0.4))
	_legend_content.add_child(h)


func _add_legend_item_row(item_id: String, sm: SaveManager) -> void:
	var info := ItemCatalog.get_item(item_id)
	var unlocked := sm.is_unlocked(item_id)
	var status_tag := "[ACTIVE]" if unlocked else "[LOCKED — Black Market: %d Coins]" % int(info.get("cost", 0))
	var lbl := Label.new()
	lbl.text = "• %s %s — %s" % [info.get("name", item_id), status_tag, info.get("desc", "")]
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 0.84) if unlocked else Color(0.58, 0.56, 0.54))
	_legend_content.add_child(lbl)


func _toggle_pause() -> void:
	_paused = not _paused
	_pause_modal.visible = _paused
	if not _paused:
		_pause_settings_panel.visible = false
		_legend_modal.visible = false
	else:
		_rmb_zoom_held = false
		_shift_zoom_held = false
		if camera != null:
			camera.is_zooming = false
	if _paused or _round_modal.visible:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# === AI TURN SEQUENCER & REAL-TIME THROWS ===

func _run_ai_turn(seat_idx: int, phase: int) -> void:
	if _ai_busy:
		return
	_ai_busy = true
	var seat := controller.state.get_seat(seat_idx)
	if seat == null or not seat.alive:
		_ai_busy = false
		return
	var p := AIPersonalities.get_by_id(seat.personality_id)

	if phase == GameState.Phase.TARGET_SELECT:
		await get_tree().create_timer(1.1).timeout
		if controller.state.phase == GameState.Phase.TARGET_SELECT and controller.state.pending_solver_seat == seat_idx:
			var target := AIBrain.pick_rival_target(controller.state, seat_idx, p, _rng)
			if ai_views.has(seat_idx):
				ai_views[seat_idx].show_quip(AIPersonalities.pick_taunt(p, "solve", _rng))
			driver.submit_command(GameCommands.pick_target(seat_idx, target))
		_ai_busy = false
		return

	if phase == GameState.Phase.WORD_SOLVE_PHASE:
		await get_tree().create_timer(1.15).timeout
		if controller.state.phase == GameState.Phase.WORD_SOLVE_PHASE and controller.state.turn_index == seat_idx:
			var guess := AIBrain.should_attempt_solve(controller.state, seat_idx, p, _rng)
			if not guess.is_empty():
				driver.submit_command(GameCommands.guess_word(seat_idx, guess, false))
			else:
				driver.submit_command(GameCommands.pass_solve(seat_idx))
		_ai_busy = false
		return

	# LETTER_PHASE: 1) Optional item telegraph (~1.2s)
	var item_choice := AIBrain.choose_ability_to_use(controller.state, seat_idx, p, _rng)
	if not item_choice.is_empty():
		if ai_views.has(seat_idx):
			ai_views[seat_idx].show_telegraph_item(item_choice["item_id"])
		await get_tree().create_timer(1.2).timeout
		if ai_views.has(seat_idx):
			ai_views[seat_idx].clear_telegraph_item()
		if controller.state.phase == GameState.Phase.LETTER_PHASE and controller.state.turn_index == seat_idx:
			driver.submit_command(GameCommands.use_ability(seat_idx, item_choice["item_id"], item_choice["target_seat"], item_choice["target_key"]))

	# 2) Deliberation + letter guess
	await get_tree().create_timer(_rng.randf_range(1.1, 1.8)).timeout
	if controller.state.phase == GameState.Phase.LETTER_PHASE and controller.state.turn_index == seat_idx:
		GameSession.sfx.play_sfx("ai_grunt", float(p.get("voice_pitch", 1.0)), -8.0)
		var letter := AIBrain.choose_letter(controller.state, seat_idx, p, _rng)
		if not letter.is_empty():
			driver.submit_command(GameCommands.guess_letter(seat_idx, letter))
	_ai_busy = false


func _maybe_ai_realtime_throw() -> void:
	var alive_ais: Array[GameState.PlayerSeat] = []
	for s in controller.state.seats:
		if not s.is_human and s.alive:
			alive_ais.append(s)
	if alive_ais.is_empty():
		return
	var thrower := alive_ais[_rng.randi_range(0, alive_ais.size() - 1)]
	var p := AIPersonalities.get_by_id(thrower.personality_id)
	if _rng.randf() > float(p.get("throw_frequency", 0.35)) * 0.55:
		return

	var item_id := "squeaky_hammer"
	if not thrower.throwables.is_empty() and _rng.randf() < 0.65:
		item_id = thrower.throwables[_rng.randi_range(0, thrower.throwables.size() - 1)]
	if not controller.consume_throwable(thrower.seat_index, item_id):
		return

	var target_pos := Vector3(0, 2.3, 0) # Ragdoll or rival
	if _rng.randf() < 0.72:
		var t_seat := AIBrain.pick_rival_target(controller.state, thrower.seat_index, p, _rng)
		if t_seat == local_seat_index:
			target_pos = camera.global_position
		elif t_seat != -1:
			target_pos = SEAT_POSITIONS[t_seat] + Vector3(0, 1.42, 0)

	var origin: Vector3 = SEAT_POSITIONS[thrower.seat_index] + Vector3(0, 1.45, 0) + (target_pos - SEAT_POSITIONS[thrower.seat_index]).normalized() * 0.55
	var dir: Vector3 = (target_pos - origin).normalized() + Vector3(0, 0.14, 0)
	if ai_views.has(thrower.seat_index):
		ai_views[thrower.seat_index].show_quip(AIPersonalities.pick_taunt(p, "throw", _rng), 1.8)
	_spawn_thrown_projectile(item_id, thrower.seat_index, origin, dir.normalized() * 14.5)
	_sync_all_views()


# === SANDBOX ROOM HELPERS ===

func _update_sandbox_hint(last_label: String) -> void:
	if _sandbox_hint_label == null:
		return
	if last_label.is_empty():
		_sandbox_hint_label.text = "[F1] Testing Drawer  |  [F2] Repeat: (none)"
	else:
		_sandbox_hint_label.text = "[F1] Testing Drawer  |  [F2] Repeat: %s" % last_label


func _set_sandbox_drawer_open(open: bool) -> void:
	if not is_sandbox_match or _sandbox_drawer == null:
		return
	_sandbox_drawer_open = open
	_sandbox_drawer.visible = open
	if open:
		_rmb_zoom_held = false
		_shift_zoom_held = false
		if camera != null:
			camera.is_zooming = false
		_sandbox_drawer.refresh_state()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		if get_viewport() != null:
			get_viewport().gui_release_focus()
		if _paused or _round_modal.visible:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func set_sandbox_freeze_timers(frozen: bool) -> void:
	_sandbox_freeze_timers = frozen


func set_sandbox_pause_ai(paused_ai: bool) -> void:
	_sandbox_pause_ai = paused_ai


func sandbox_sync_ui() -> void:
	if ragdoll != null and controller != null:
		ragdoll.set_limb_count(controller.state.limbs)
	_sync_all_views()
	if _sandbox_drawer != null and _sandbox_drawer_open:
		_sandbox_drawer.refresh_state()


func sandbox_step_ai_turn() -> void:
	if not is_sandbox_match or _ai_busy:
		return
	var st := controller.state
	var active := st.get_active_seat()
	if active != null and not active.is_human and active.alive:
		_run_ai_turn(active.seat_index, st.phase)


func sandbox_force_ai_throw(ai_seat: int, item_id: String, target_type: String = "local", target_seat: int = -1) -> bool:
	if not is_sandbox_match:
		return false
	var thrower := controller.state.get_seat(ai_seat)
	if thrower == null or ai_seat < 0 or ai_seat >= SEAT_POSITIONS.size():
		return false
	var target_pos := camera.global_position
	if target_type == "ragdoll":
		target_pos = Vector3(0.0, 2.35, 0.0)
	elif target_type == "opponent" and target_seat >= 0 and target_seat < SEAT_POSITIONS.size():
		target_pos = camera.global_position if target_seat == local_seat_index else (SEAT_POSITIONS[target_seat] + Vector3(0.0, 1.42, 0.0))

	var thrower_pos: Vector3 = SEAT_POSITIONS[ai_seat]
	var origin: Vector3 = thrower_pos + Vector3(0.0, 1.45, 0.0) + (target_pos - thrower_pos).normalized() * 0.55
	var dir: Vector3 = (target_pos - origin).normalized() + Vector3(0.0, 0.14, 0.0)
	if ai_views.has(ai_seat):
		var p := AIPersonalities.get_by_id(thrower.personality_id)
		ai_views[ai_seat].show_quip(AIPersonalities.pick_taunt(p, "throw", _rng), 1.8)
	_spawn_thrown_projectile(item_id, ai_seat, origin, dir.normalized() * 14.5)
	_sync_all_views()
	return true
