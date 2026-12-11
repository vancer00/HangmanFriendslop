class_name SandboxDrawer
extends PanelContainer

## Right-docked F1 QA Testing Drawer for Testing Sandbox mode.
## Data-driven from ItemCatalog so new abilities/throwables appear automatically.
## Keeps 65%+ of the 3D dungeon room visible while triggering real MatchController/GameRoom actions.

signal close_requested
signal action_recorded(label: String, callback: Callable)

var _room: Node
var _controller: MatchController
var tabs: TabContainer

var _auto_close_chk: CheckButton
var _feedback_label: Label
var last_action_label: String = ""
var _last_action_cb: Callable = Callable()

# Tab 1: Items & AI Attacks
var _target_seat_opt: OptionButton
var _actor_seat_opt: OptionButton
var _throw_ragdoll_chk: CheckButton

# Tab 2: Match & State
var _freeze_timers_chk: CheckButton
var _pause_ai_chk: CheckButton
var _word_info_label: Label
var _word_input: LineEdit
var _seat_rows_box: VBoxContainer


func setup(p_room: Node, p_controller: MatchController) -> void:
	_room = p_room
	_controller = p_controller
	_build_ui()
	refresh_state()


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	offset_left = -445
	offset_right = -8
	offset_top = 8
	offset_bottom = -8

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.10, 0.12, 0.93)
	sb.border_color = Color(0.28, 0.78, 0.85)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(12)
	add_theme_stylebox_override("panel", sb)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	# Header Row
	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 8)
	root.add_child(hdr_row)

	var title := Label.new()
	title.text = "TESTING SANDBOX [F1]"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.42, 0.92, 0.98))
	hdr_row.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "Close [F1]"
	close_btn.pressed.connect(func(): close_requested.emit())
	hdr_row.add_child(close_btn)

	_auto_close_chk = CheckButton.new()
	_auto_close_chk.text = "Auto-Close Drawer on AI Attack / Scenario"
	_auto_close_chk.button_pressed = true
	root.add_child(_auto_close_chk)

	_feedback_label = Label.new()
	_feedback_label.text = "Ready — pick any trigger below."
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.add_theme_font_size_override("font_size", 12)
	_feedback_label.add_theme_color_override("font_color", Color(0.75, 0.88, 0.78))
	root.add_child(_feedback_label)

	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(tabs)

	_build_items_ai_tab()
	_build_match_state_tab()
	_build_scenarios_tab()


func _build_items_ai_tab() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "Items & AI"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_child(scroll)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	scroll.add_child(v)

	# Target & AI Actor selectors
	var sel_grid := GridContainer.new()
	sel_grid.columns = 2
	sel_grid.add_theme_constant_override("h_separation", 8)
	sel_grid.add_theme_constant_override("v_separation", 6)
	v.add_child(sel_grid)

	var t_lbl := Label.new()
	t_lbl.text = "Target Seat:"
	sel_grid.add_child(t_lbl)
	_target_seat_opt = OptionButton.new()
	_target_seat_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sel_grid.add_child(_target_seat_opt)

	var a_lbl := Label.new()
	a_lbl.text = "AI Actor Seat:"
	sel_grid.add_child(a_lbl)
	_actor_seat_opt = OptionButton.new()
	_actor_seat_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sel_grid.add_child(_actor_seat_opt)

	# Section 1: Give Ability Item
	_add_section_header(v, "GIVE ABILITY TO TARGET SEAT")
	var ab_grid := _make_two_col_grid(v)
	for item_id in ItemCatalog.get_all_ids(ItemCatalog.Kind.ABILITY):
		var info := ItemCatalog.get_item(item_id)
		var btn := Button.new()
		btn.text = "+ " + String(info.get("name", item_id))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func():
			var t := _get_selected_target_seat()
			if _controller.sandbox_grant_ability(t, item_id):
				_room.sandbox_sync_ui()
				_set_feedback("Granted %s to Seat %d." % [info.get("name", item_id), t])
				refresh_state()
		)
		ab_grid.add_child(btn)

	var clr_ab := Button.new()
	clr_ab.text = "Clear Target's Ability Tray"
	clr_ab.pressed.connect(func():
		var t := _get_selected_target_seat()
		_controller.sandbox_clear_abilities(t)
		_room.sandbox_sync_ui()
		_set_feedback("Cleared ability tray for Seat %d." % t)
		refresh_state()
	)
	v.add_child(clr_ab)

	# Section 2: Give Throwable
	_add_section_header(v, "GIVE THROWABLE TO TARGET SEAT")
	var th_grid := _make_two_col_grid(v)
	for item_id in ItemCatalog.get_all_ids(ItemCatalog.Kind.THROWABLE):
		var info := ItemCatalog.get_item(item_id)
		if bool(info.get("unlimited", false)):
			continue
		var btn := Button.new()
		btn.text = "+ " + String(info.get("name", item_id))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func():
			var t := _get_selected_target_seat()
			if _controller.sandbox_grant_throwable(t, item_id):
				_room.sandbox_sync_ui()
				_set_feedback("Granted %s to Seat %d." % [info.get("name", item_id), t])
				refresh_state()
		)
		th_grid.add_child(btn)

	var clr_th := Button.new()
	clr_th.text = "Clear Target's Throwable Rack"
	clr_th.pressed.connect(func():
		var t := _get_selected_target_seat()
		_controller.sandbox_clear_throwables(t)
		_room.sandbox_sync_ui()
		_set_feedback("Cleared throwable rack for Seat %d." % t)
		refresh_state()
	)
	v.add_child(clr_th)

	# Section 3: Force AI Throw (Real Projectile!)
	_add_section_header(v, "FORCE AI THROW → TARGET (Real Projectile)")
	_throw_ragdoll_chk = CheckButton.new()
	_throw_ragdoll_chk.text = "Aim Throw at Hanging Ragdoll Instead"
	v.add_child(_throw_ragdoll_chk)

	var fai_th_grid := _make_two_col_grid(v)
	for item_id in ItemCatalog.get_all_ids(ItemCatalog.Kind.THROWABLE):
		var info := ItemCatalog.get_item(item_id)
		var btn := Button.new()
		btn.text = "Throw " + String(info.get("name", item_id))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func():
			var actor := _get_selected_actor_seat()
			var target := _get_selected_target_seat()
			var aim_rag := _throw_ragdoll_chk.button_pressed
			var label := "AI Seat %d Throw %s" % [actor, info.get("name", item_id)]
			var cb := func():
				var ttype := "ragdoll" if aim_rag else "opponent"
				if _room.sandbox_force_ai_throw(actor, item_id, ttype, target):
					_set_feedback("Fired %s from Seat %d." % [info.get("name", item_id), actor])
			cb.call()
			_record_action(label, cb)
			_maybe_auto_close()
		)
		fai_th_grid.add_child(btn)

	# Section 4: Force AI Ability (Real ItemEffects, Keeps Your Turn!)
	_add_section_header(v, "FORCE AI ABILITY → TARGET (Keeps Active Turn)")
	var fai_ab_grid := _make_two_col_grid(v)
	for item_id in ItemCatalog.get_all_ids(ItemCatalog.Kind.ABILITY):
		var info := ItemCatalog.get_item(item_id)
		var btn := Button.new()
		btn.text = "Cast " + String(info.get("name", item_id))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func():
			var actor := _get_selected_actor_seat()
			var target := _get_selected_target_seat()
			var label := "AI Seat %d Cast %s" % [actor, info.get("name", item_id)]
			var cb := func():
				var res: Dictionary = _controller.sandbox_force_ability(actor, item_id, target)
				_room.sandbox_sync_ui()
				if res.get("ok", false):
					_set_feedback(String(res.get("message", "Forced %s." % info.get("name", item_id))))
				else:
					_set_feedback("Blocked: " + String(res.get("reason", "Failed")))
				refresh_state()
			cb.call()
			_record_action(label, cb)
			_maybe_auto_close()
		)
		fai_ab_grid.add_child(btn)


func _build_match_state_tab() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "Match & State"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_child(scroll)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	scroll.add_child(v)

	# Timers & AI Auto-Turns
	_add_section_header(v, "TIMERS & AI FLOW")
	_freeze_timers_chk = CheckButton.new()
	_freeze_timers_chk.text = "Freeze Turn Timers (30s / 10s)"
	_freeze_timers_chk.toggled.connect(func(on: bool):
		_room.set_sandbox_freeze_timers(on)
		_set_feedback("Turn timers %s." % ("FROZEN" if on else "LIVE"))
	)
	v.add_child(_freeze_timers_chk)

	var ai_row := HBoxContainer.new()
	ai_row.add_theme_constant_override("separation", 6)
	v.add_child(ai_row)

	_pause_ai_chk = CheckButton.new()
	_pause_ai_chk.text = "Pause AI Auto-Turns"
	_pause_ai_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_ai_chk.toggled.connect(func(on: bool):
		_room.set_sandbox_pause_ai(on)
		_set_feedback("AI auto-turns %s." % ("PAUSED" if on else "LIVE"))
	)
	ai_row.add_child(_pause_ai_chk)

	var step_ai := Button.new()
	step_ai.text = "Step AI"
	step_ai.pressed.connect(func():
		_room.sandbox_step_ai_turn()
		_set_feedback("Stepped active AI turn.")
	)
	ai_row.add_child(step_ai)

	# Secret Word Inspector & Setter
	_add_section_header(v, "SECRET WORD INSPECTOR & SETTER")
	_word_info_label = Label.new()
	_word_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_word_info_label.add_theme_font_size_override("font_size", 13)
	_word_info_label.add_theme_color_override("font_color", Color(0.95, 0.88, 0.62))
	v.add_child(_word_info_label)

	var word_row := HBoxContainer.new()
	word_row.add_theme_constant_override("separation", 6)
	v.add_child(word_row)

	_word_input = LineEdit.new()
	_word_input.placeholder_text = "Type custom word/phrase..."
	_word_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_word_input.text_submitted.connect(func(_t: String): _apply_custom_word())
	word_row.add_child(_word_input)

	var set_w_btn := Button.new()
	set_w_btn.text = "Set Word"
	set_w_btn.pressed.connect(_apply_custom_word)
	word_row.add_child(set_w_btn)

	var one_left_btn := Button.new()
	one_left_btn.text = "Reveal All Except 1 Letter (Test Solve / Mag Glass Block)"
	one_left_btn.pressed.connect(func():
		var rem := _controller.sandbox_leave_one_letter()
		_room.sandbox_sync_ui()
		_set_feedback("Left only '%s' hidden." % rem)
		refresh_state()
	)
	v.add_child(one_left_btn)

	# Gallows Limbs & Modifiers
	_add_section_header(v, "GALLOWS LIMBS & TABLE FLAGS")
	var limb_row := HBoxContainer.new()
	limb_row.add_theme_constant_override("separation", 4)
	v.add_child(limb_row)
	for n in 7:
		var lb := Button.new()
		lb.text = "%d" % n if n < 6 else "6!"
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.pressed.connect(func():
			_controller.sandbox_set_limbs(n)
			_room.sandbox_sync_ui()
			_set_feedback("Set limbs to %d/6." % n)
			refresh_state()
			if n >= 6:
				_maybe_auto_close()
		)
		limb_row.add_child(lb)

	var flag_row := HBoxContainer.new()
	flag_row.add_theme_constant_override("separation", 6)
	v.add_child(flag_row)

	var dt_btn := Button.new()
	dt_btn.text = "Toggle Double Trouble"
	dt_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dt_btn.pressed.connect(func():
		_controller.sandbox_toggle_double_trouble()
		_room.sandbox_sync_ui()
		refresh_state()
	)
	flag_row.add_child(dt_btn)

	var glue_btn := Button.new()
	glue_btn.text = "Clear Glued Keys"
	glue_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	glue_btn.pressed.connect(func():
		_controller.sandbox_clear_glued_keys()
		_room.sandbox_sync_ui()
		refresh_state()
	)
	flag_row.add_child(glue_btn)

	# Per-Seat Controls
	_add_section_header(v, "SEAT CONTROLS (Lives / Kill / Revive / Turn / Debuffs)")
	_seat_rows_box = VBoxContainer.new()
	_seat_rows_box.add_theme_constant_override("separation", 4)
	v.add_child(_seat_rows_box)

	# Round & Mode Jumps
	_add_section_header(v, "ROUND & ENDLESS CONTROLS")
	var r_grid := _make_two_col_grid(v)
	var next_r := Button.new()
	next_r.text = "Start Next Round"
	next_r.pressed.connect(func():
		_controller.start_next_round()
		_room.sandbox_sync_ui()
		refresh_state()
	)
	r_grid.add_child(next_r)

	var tgt_btn := Button.new()
	tgt_btn.text = "Enter Target Select"
	tgt_btn.pressed.connect(func():
		_controller.sandbox_enter_target_select()
		_room.sandbox_sync_ui()
		refresh_state()
		_maybe_auto_close()
	)
	r_grid.add_child(tgt_btn)

	var win_btn := Button.new()
	win_btn.text = "Force Victory"
	win_btn.pressed.connect(func():
		_controller.sandbox_force_match_end(_controller.local_seat_index)
		_maybe_auto_close()
	)
	r_grid.add_child(win_btn)

	var lose_btn := Button.new()
	lose_btn.text = "Force Defeat"
	lose_btn.pressed.connect(func():
		_controller.sandbox_force_match_end(-1)
		_maybe_auto_close()
	)
	r_grid.add_child(lose_btn)

	var wave_row := HBoxContainer.new()
	wave_row.add_theme_constant_override("separation", 4)
	v.add_child(wave_row)
	for w in [1, 3, 6]:
		var wb := Button.new()
		wb.text = "Endless W%d" % w
		wb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wb.pressed.connect(func():
			_controller.sandbox_set_endless_wave(w)
			_room.sandbox_sync_ui()
			_set_feedback("Jumped to Endless Wave %d." % w)
			refresh_state()
		)
		wave_row.add_child(wb)

	var streak_btn := Button.new()
	streak_btn.text = "+10 Streak"
	streak_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	streak_btn.pressed.connect(func():
		_controller.sandbox_add_streak(_controller.local_seat_index, 10)
		_room.sandbox_sync_ui()
		_set_feedback("Added +10 streak to local seat.")
		refresh_state()
	)
	wave_row.add_child(streak_btn)


func _apply_custom_word() -> void:
	if _word_input.text.strip_edges().is_empty():
		return
	if _controller.sandbox_set_word(_word_input.text):
		_word_input.text = ""
		_room.sandbox_sync_ui()
		_set_feedback("Word updated to '%s'." % _controller.state.secret_word)
		refresh_state()


func refresh_state() -> void:
	if _controller == null or _controller.state == null:
		return
	var st := _controller.state

	# Preserve selections when rebuilding seat OptionButtons
	var prev_target := _get_selected_target_seat()
	var prev_actor := _get_selected_actor_seat()
	_target_seat_opt.clear()
	_actor_seat_opt.clear()

	for s in st.seats:
		var lbl := "Seat %d: %s%s" % [s.seat_index, s.display_name, "" if s.alive else " (DEAD)"]
		_target_seat_opt.add_item(lbl, s.seat_index)
		if s.seat_index != _controller.local_seat_index:
			_actor_seat_opt.add_item(lbl, s.seat_index)

	_select_opt_id(_target_seat_opt, prev_target if prev_target != -1 else _controller.local_seat_index)
	if _actor_seat_opt.item_count > 0:
		_select_opt_id(_actor_seat_opt, prev_actor if prev_actor != -1 else _actor_seat_opt.get_item_id(0))

	if _word_info_label != null:
		_word_info_label.text = "Word: %s  |  Cat: %s\nClue: %s" % [st.secret_word, st.category, st.clue]

	# Rebuild per-seat quick controls
	if _seat_rows_box != null:
		for c in _seat_rows_box.get_children():
			c.queue_free()
		for s in st.seats:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 3)
			_seat_rows_box.add_child(row)

			var slbl := Label.new()
			var turn_mark := "▶ " if st.turn_index == s.seat_index else ""
			slbl.text = "%sS%d (%d♥)" % [turn_mark, s.seat_index, s.lives]
			slbl.custom_minimum_size = Vector2(92, 0)
			slbl.add_theme_font_size_override("font_size", 12)
			slbl.add_theme_color_override("font_color", Color(0.95, 0.85, 0.5) if s.alive else Color(0.5, 0.45, 0.45))
			row.add_child(slbl)

			var seat_i := s.seat_index
			_add_mini_btn(row, "+1", func(): _controller.sandbox_set_lives(seat_i, s.lives + 1); _room.sandbox_sync_ui(); refresh_state())
			_add_mini_btn(row, "-1", func(): _controller.sandbox_set_lives(seat_i, s.lives - 1); _room.sandbox_sync_ui(); refresh_state())
			_add_mini_btn(row, "Kill", func(): _controller.sandbox_kill_seat(seat_i); _room.sandbox_sync_ui(); refresh_state())
			_add_mini_btn(row, "Rev", func(): _controller.sandbox_revive_seat(seat_i, 3); _room.sandbox_sync_ui(); refresh_state())
			_add_mini_btn(row, "Turn", func(): _controller.sandbox_set_active_turn(seat_i); _room.sandbox_sync_ui(); refresh_state())
			_add_mini_btn(row, "Clr", func(): _controller.sandbox_clear_debuffs(seat_i); _room.sandbox_sync_ui(); refresh_state())


func _add_mini_btn(parent: Node, label: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = label
	b.add_theme_font_size_override("font_size", 11)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	parent.add_child(b)


func _add_section_header(parent: Node, title: String) -> void:
	var h := Label.new()
	h.text = title
	h.add_theme_font_size_override("font_size", 13)
	h.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42))
	parent.add_child(h)


func _make_two_col_grid(parent: Node) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 5)
	parent.add_child(g)
	return g


func _get_selected_target_seat() -> int:
	if _target_seat_opt == null or _target_seat_opt.selected < 0:
		return _controller.local_seat_index if _controller != null else 0
	return _target_seat_opt.get_item_id(_target_seat_opt.selected)


func _get_selected_actor_seat() -> int:
	if _actor_seat_opt == null or _actor_seat_opt.selected < 0:
		return 1
	return _actor_seat_opt.get_item_id(_actor_seat_opt.selected)


func _select_opt_id(opt: OptionButton, target_id: int) -> void:
	for i in opt.item_count:
		if opt.get_item_id(i) == target_id:
			opt.select(i)
			return
	if opt.item_count > 0:
		opt.select(0)


func _set_feedback(text: String) -> void:
	if _feedback_label != null:
		_feedback_label.text = text


func _maybe_auto_close() -> void:
	if _auto_close_chk != null and _auto_close_chk.button_pressed:
		close_requested.emit()


func _record_action(label: String, cb: Callable) -> void:
	last_action_label = label
	_last_action_cb = cb
	action_recorded.emit(label, cb)


func repeat_last_action() -> String:
	if not _last_action_cb.is_valid():
		return ""
	_last_action_cb.call()
	_set_feedback("Repeated [F2]: %s" % last_action_label)
	return last_action_label


func _find_alive_ai_seat() -> int:
	if _controller == null or _controller.state == null:
		return 1
	var preferred := _get_selected_actor_seat()
	var ps := _controller.state.get_seat(preferred)
	if ps != null and not ps.is_human and ps.alive:
		return preferred
	for s in _controller.state.seats:
		if not s.is_human and s.alive:
			return s.seat_index
	# Revive Seat 1 if all AIs are dead so scenarios never fail
	for s in _controller.state.seats:
		if not s.is_human:
			_controller.sandbox_revive_seat(s.seat_index, 3)
			return s.seat_index
	return 1


func _build_scenarios_tab() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "Scenarios"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_child(scroll)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	scroll.add_child(v)

	_add_section_header(v, "ONE-CLICK QA SCENARIOS (F2 Repeats Last)")

	_add_scenario_btn(v, "AI Ink Bombs Me + Give Brass Bell",
		"Inks your 3D board & slate, puts Brass Bell on your tray, and sets your turn.",
		func():
			var me := _controller.local_seat_index
			var ai := _find_alive_ai_seat()
			_controller.sandbox_set_active_turn(me)
			_controller.sandbox_grant_ability(me, "brass_bell")
			_controller.sandbox_force_ability(ai, "ink_bomb", me)
			_room.sandbox_sync_ui()
			refresh_state()
			_set_feedback("Scenario: AI Ink Bombed you + Brass Bell ready on tray!")
	)

	_add_scenario_btn(v, "5 Limbs + Double Trouble Panic",
		"Sets gallows to 5/6 limbs (unlocking clue & high-tension pulse) + crimson Double Trouble.",
		func():
			var me := _controller.local_seat_index
			_controller.sandbox_set_active_turn(me)
			_controller.sandbox_set_limbs(5)
			if not _controller.state.double_trouble_active:
				_controller.sandbox_toggle_double_trouble()
			_room.sandbox_sync_ui()
			refresh_state()
			_set_feedback("Scenario: 5/6 limbs + Double Trouble active!")
	)

	_add_scenario_btn(v, "Screen Splat Chaos (Tomato + Confetti)",
		"AI launches both a Rotten Tomato and a Confetti Bomb straight at you.",
		func():
			var me := _controller.local_seat_index
			var ai := _find_alive_ai_seat()
			_room.sandbox_force_ai_throw(ai, "rotten_tomato", "opponent", me)
			_room.sandbox_force_ai_throw(ai, "confetti_bomb", "opponent", me)
			_set_feedback("Scenario: Incoming Tomato + Confetti Bomb!")
	)

	_add_scenario_btn(v, "Frying Pan Disarm Setup (You Throw)",
		"Puts a Cast-Iron Frying Pan on your rack and stacks abilities on the AI to knock off.",
		func():
			var me := _controller.local_seat_index
			var ai := _find_alive_ai_seat()
			_controller.sandbox_grant_throwable(me, "frying_pan")
			_controller.sandbox_grant_ability(ai, "duct_tape")
			_controller.sandbox_grant_ability(ai, "brass_bell")
			_room.sandbox_sync_ui()
			refresh_state()
			_set_feedback("Scenario: Grab Frying Pan on right rack & clang Seat %d!" % ai)
	)

	_add_scenario_btn(v, "Voodoo Pin + Cinderblock Tray Lock",
		"Silences and stuns your ability tray so you can verify seal overlays & blocked tooltips.",
		func():
			var me := _controller.local_seat_index
			var ai := _find_alive_ai_seat()
			_controller.sandbox_set_active_turn(me)
			_controller.sandbox_grant_ability(me, "magnifying_glass")
			_controller.sandbox_grant_ability(me, "duct_tape")
			_controller.sandbox_force_ability(ai, "voodoo_pin", me)
			_room.sandbox_force_ai_throw(ai, "cinderblock", "opponent", me)
			_room.sandbox_sync_ui()
			refresh_state()
			_set_feedback("Scenario: Silenced + incoming Cinderblock stun!")
	)

	_add_scenario_btn(v, "Target Selection Betrayal (3 Rivals)",
		"Ensures 2+ living rivals and jumps straight into TARGET_SELECT betrayal mode.",
		func():
			var me := _controller.local_seat_index
			if _controller.sandbox_enter_target_select(me):
				_room.sandbox_sync_ui()
				refresh_state()
				_set_feedback("Scenario: Click any living rival to take 1 life!")
			else:
				_set_feedback("Need at least 2 rival seats (launch Sandbox with 2–3 AIs).")
	)

	_add_scenario_btn(v, "Dead Rival Next-Round Check",
		"Eliminates an AI seat and immediately starts the next round (verifies slumped pose).",
		func():
			var ai := _find_alive_ai_seat()
			_controller.sandbox_kill_seat(ai)
			_controller.start_next_round()
			_room.sandbox_sync_ui()
			refresh_state()
			_set_feedback("Scenario: Seat %d eliminated — new round started!" % ai)
	)


func _add_scenario_btn(parent: Node, title: String, desc: String, cb: Callable) -> void:
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.14, 0.17, 0.9)
	sb.border_color = Color(0.24, 0.45, 0.52)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(8)
	box.add_theme_stylebox_override("panel", sb)
	parent.add_child(box)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 4)
	box.add_child(cv)

	var btn := Button.new()
	btn.text = title
	btn.pressed.connect(func():
		cb.call()
		_record_action(title, cb)
		_maybe_auto_close()
	)
	cv.add_child(btn)

	var dlbl := Label.new()
	dlbl.text = desc
	dlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlbl.add_theme_font_size_override("font_size", 11)
	dlbl.add_theme_color_override("font_color", Color(0.72, 0.78, 0.82))
	cv.add_child(dlbl)
