extends Control

## Black Market Store: Spend Rope Coins to unlock Throwables and Ability Items
## into the dungeon's Shared Table Pool (available to both You and AI rivals!).

var _coins_label: Label
var _grid: GridContainer


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_ui()
	_refresh()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.06, 0.05, 0.06, 1.0)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var top := HBoxContainer.new()
	vbox.add_child(top)
	var title := Label.new()
	title.text = "BLACK MARKET STORE (Shared Table Pool)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.92, 0.78, 0.45))
	top.add_child(title)

	_coins_label = Label.new()
	_coins_label.add_theme_font_size_override("font_size", 24)
	_coins_label.add_theme_color_override("font_color", Color(0.95, 0.82, 0.25))
	top.add_child(_coins_label)

	var note := Label.new()
	note.text = "Unlocking items adds them to the dungeon's shared loot pool—both YOU and AI rivals can draw them!"
	note.add_theme_color_override("font_color", Color(0.75, 0.7, 0.65))
	vbox.add_child(note)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(_grid)

	var back := Button.new()
	back.text = "BACK TO MAIN MENU"
	back.custom_minimum_size = Vector2(220, 44)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	vbox.add_child(back)


func _refresh() -> void:
	var sm := GameSession.save_manager
	_coins_label.text = "Rope Coins: %d" % sm.rope_coins

	for child in _grid.get_children():
		child.queue_free()

	for item_id in ItemCatalog.get_store_ids():
		var info := ItemCatalog.get_item(item_id)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.12, 0.11, 0.13, 0.96)
		sb.border_color = info.get("color", Color.GRAY)
		sb.set_border_width_all(2)
		sb.set_content_margin_all(14)
		card.add_theme_stylebox_override("panel", sb)
		_grid.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 8)
		card.add_child(cv)

		var kind_tag := "THROWABLE" if info["kind"] == ItemCatalog.Kind.THROWABLE else "ABILITY"
		var hdr := Label.new()
		hdr.text = "[%s] %s" % [kind_tag, info["name"]]
		hdr.add_theme_font_size_override("font_size", 18)
		cv.add_child(hdr)

		var desc := Label.new()
		desc.text = info["desc"]
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(0, 56)
		desc.add_theme_color_override("font_color", Color(0.78, 0.76, 0.72))
		cv.add_child(desc)

		var btn := Button.new()
		if sm.is_unlocked(item_id):
			btn.text = "UNLOCKED"
			btn.disabled = true
		else:
			var cost := int(info["cost"])
			btn.text = "BUY (%d Coins)" % cost
			btn.disabled = not sm.can_purchase(item_id)
			btn.pressed.connect(func():
				if sm.purchase_item(item_id):
					GameSession.sfx.play_sfx("win_fanfare")
					_refresh()
			)
		cv.add_child(btn)
