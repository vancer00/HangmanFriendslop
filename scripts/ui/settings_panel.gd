class_name SettingsPanel
extends PanelContainer

## Reusable live Settings panel shared by MainMenu and GameRoom Pause Menu.
## Exposes Master/SFX/Music volumes, FOV, Mouse Sensitivity, Retro Shader, and Blood Splatter.

signal settings_changed
signal closed

var _save_manager: SaveManager
var _retro_chk: CheckButton
var _blood_chk: CheckButton
var _dev_chk: CheckButton
var _fov_lbl: Label
var _fov_slider: HSlider
var _sens_lbl: Label
var _sens_slider: HSlider
var _master_lbl: Label
var _master_slider: HSlider
var _sfx_lbl: Label
var _sfx_slider: HSlider
var _music_lbl: Label
var _music_slider: HSlider


func setup(p_save_manager: SaveManager) -> void:
	_save_manager = p_save_manager
	_build_ui()
	refresh_from_save()


func _build_ui() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.10, 0.12, 0.97)
	sb.border_color = Color(0.65, 0.48, 0.24)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(18)
	add_theme_stylebox_override("panel", sb)
	custom_minimum_size = Vector2(460, 480)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	add_child(v)

	var hdr := Label.new()
	hdr.text = "SETTINGS"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_font_size_override("font_size", 22)
	hdr.add_theme_color_override("font_color", Color(0.95, 0.82, 0.48))
	v.add_child(hdr)

	_retro_chk = CheckButton.new()
	_retro_chk.text = "Retro PS1 / Vignette Shader"
	_retro_chk.toggled.connect(func(on: bool): _set_setting("retro_shader", on))
	v.add_child(_retro_chk)

	_blood_chk = CheckButton.new()
	_blood_chk.text = "Gritty Blood Splatter"
	_blood_chk.toggled.connect(func(on: bool): _set_setting("blood_enabled", on))
	v.add_child(_blood_chk)

	_dev_chk = CheckButton.new()
	_dev_chk.text = "Developer / Testing Sandbox Tools"
	_dev_chk.toggled.connect(func(on: bool): _set_setting("dev_tools_enabled", on))
	v.add_child(_dev_chk)

	_fov_lbl = Label.new()
	v.add_child(_fov_lbl)
	_fov_slider = _make_slider(58.0, 96.0, 2.0, func(val: float):
		_fov_lbl.text = "Field of View (FOV): %.0f°" % val
		_set_setting("fov", val)
	)
	v.add_child(_fov_slider)

	_sens_lbl = Label.new()
	v.add_child(_sens_lbl)
	_sens_slider = _make_slider(0.0008, 0.006, 0.0002, func(val: float):
		_sens_lbl.text = "Mouse Sensitivity: %.0f%%" % ((val / 0.0025) * 100.0)
		_set_setting("mouse_sensitivity", val)
	)
	v.add_child(_sens_slider)

	_master_lbl = Label.new()
	v.add_child(_master_lbl)
	_master_slider = _make_slider(0.0, 1.0, 0.05, func(val: float):
		_master_lbl.text = "Master Volume: %d%%" % int(round(val * 100.0))
		_set_setting("master_volume", val)
	)
	v.add_child(_master_slider)

	_sfx_lbl = Label.new()
	v.add_child(_sfx_lbl)
	_sfx_slider = _make_slider(0.0, 1.0, 0.05, func(val: float):
		_sfx_lbl.text = "SFX Volume: %d%%" % int(round(val * 100.0))
		_set_setting("sfx_volume", val)
	)
	v.add_child(_sfx_slider)

	_music_lbl = Label.new()
	v.add_child(_music_lbl)
	_music_slider = _make_slider(0.0, 1.0, 0.05, func(val: float):
		_music_lbl.text = "Music Volume: %d%%" % int(round(val * 100.0))
		_set_setting("music_volume", val)
	)
	v.add_child(_music_slider)

	var close_btn := Button.new()
	close_btn.text = "BACK / CLOSE"
	close_btn.custom_minimum_size = Vector2(0, 38)
	close_btn.pressed.connect(func():
		visible = false
		closed.emit()
	)
	v.add_child(close_btn)


func _make_slider(min_v: float, max_v: float, step_v: float, cb: Callable) -> HSlider:
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step_v
	s.value_changed.connect(cb)
	return s


func refresh_from_save() -> void:
	if _save_manager == null:
		return
	var st := _save_manager.settings
	_retro_chk.set_pressed_no_signal(bool(st.get("retro_shader", true)))
	_blood_chk.set_pressed_no_signal(bool(st.get("blood_enabled", true)))
	_dev_chk.set_pressed_no_signal(bool(st.get("dev_tools_enabled", false)))

	var fov_v := float(st.get("fov", 72.0))
	_fov_slider.set_value_no_signal(fov_v)
	_fov_lbl.text = "Field of View (FOV): %.0f°" % fov_v

	var sens_v := float(st.get("mouse_sensitivity", 0.0025))
	_sens_slider.set_value_no_signal(sens_v)
	_sens_lbl.text = "Mouse Sensitivity: %.0f%%" % ((sens_v / 0.0025) * 100.0)

	var m_v := float(st.get("master_volume", 0.85))
	_master_slider.set_value_no_signal(m_v)
	_master_lbl.text = "Master Volume: %d%%" % int(round(m_v * 100.0))

	var sfx_v := float(st.get("sfx_volume", 0.9))
	_sfx_slider.set_value_no_signal(sfx_v)
	_sfx_lbl.text = "SFX Volume: %d%%" % int(round(sfx_v * 100.0))

	var mus_v := float(st.get("music_volume", 0.6))
	_music_slider.set_value_no_signal(mus_v)
	_music_lbl.text = "Music Volume: %d%%" % int(round(mus_v * 100.0))


func _set_setting(key: String, value: Variant) -> void:
	if _save_manager == null:
		return
	_save_manager.settings[key] = value
	_save_manager.save_data()
	settings_changed.emit()
