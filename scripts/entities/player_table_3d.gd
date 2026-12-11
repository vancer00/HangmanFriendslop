class_name PlayerTable3D
extends Node3D

## Builds a single player's scarred oak dungeon table, chair, life candles,
## 4-slot ability tray, throwable rack, and (for Seat 0) the QWERTY LetterBoard3D & Slate.

@export var seat_index: int = 0
@export var is_local_seat: bool = false

var letter_board: LetterBoard3D
var slate_word_label: Label3D
var slate_info_label: Label3D
var slate_timer_label: Label3D
var slate_vowel_label: Label3D
var gamble_lever_mesh: MeshInstance3D
var gamble_lever_mat: StandardMaterial3D

var _candle_flames: Array[Node3D] = []
var _ability_slots: Array[Node3D] = []
var _throwable_slots: Array[Node3D] = []
var _squeaky_slot: Node3D
var _exposed_label: Label3D
var _slate_ink_overlay: Node3D
var _tray_lock_overlay: Node3D
var _tray_lock_mat: StandardMaterial3D
var _tray_lock_label: Label3D


func _ready() -> void:
	_build_table_and_chair()
	_build_trays()
	if is_local_seat:
		_build_human_controls()


func _build_table_and_chair() -> void:
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_texture = DungeonTextures.get_wood_texture()
	wood_mat.roughness = 0.85

	# Tabletop at Y = 0.82m
	var top := MeshInstance3D.new()
	var tbox := BoxMesh.new()
	tbox.size = Vector3(1.32, 0.06, 0.78)
	top.mesh = tbox
	top.position = Vector3(0.0, 0.79, 0.0)
	top.material_override = wood_mat
	add_child(top)

	# Static collider for tabletop so thrown props bounce off tables
	var tcol_body := StaticBody3D.new()
	tcol_body.collision_layer = 1
	var tcol := CollisionShape3D.new()
	var cbox := BoxShape3D.new()
	cbox.size = Vector3(1.32, 0.06, 0.78)
	tcol.shape = cbox
	tcol_body.position = Vector3(0.0, 0.79, 0.0)
	tcol_body.add_child(tcol)
	add_child(tcol_body)

	# 4 Legs
	for lx in [-0.58, 0.58]:
		for lz in [-0.32, 0.32]:
			var leg := MeshInstance3D.new()
			var lbox := BoxMesh.new()
			lbox.size = Vector3(0.08, 0.76, 0.08)
			leg.mesh = lbox
			leg.position = Vector3(lx, 0.38, lz)
			leg.material_override = wood_mat
			add_child(leg)

	# Chair behind table (+Z in local table space)
	var chair := MeshInstance3D.new()
	var chbox := BoxMesh.new()
	chbox.size = Vector3(0.52, 0.06, 0.50)
	chair.mesh = chbox
	chair.position = Vector3(0.0, 0.48, 0.62)
	chair.material_override = wood_mat
	add_child(chair)


func _build_trays() -> void:
	# 4 Ability slots on left side of table
	for i in 4:
		var slot := Node3D.new()
		slot.position = Vector3(-0.48 + (i % 2) * 0.14, 0.82, -0.08 + int(i / 2) * 0.16)
		add_child(slot)
		_ability_slots.append(slot)

	# 3 Tactical Throwable slots + Squeaky Hammer holster on right side
	for i in 3:
		var tslot := Node3D.new()
		tslot.position = Vector3(0.38 + (i % 2) * 0.14, 0.82, -0.10 + int(i / 2) * 0.16)
		add_child(tslot)
		_throwable_slots.append(tslot)

	_squeaky_slot = Node3D.new()
	_squeaky_slot.position = Vector3(0.52, 0.82, 0.14)
	add_child(_squeaky_slot)

	_exposed_label = Label3D.new()
	_exposed_label.position = Vector3(-0.42, 1.05, 0.0)
	_exposed_label.font_size = 24
	_exposed_label.pixel_size = 0.0022
	_exposed_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_exposed_label.modulate = Color(1.0, 0.9, 0.4)
	_exposed_label.visible = false
	add_child(_exposed_label)

	# Visual lock/haze over ability tray when silenced (Voodoo Pin) or stunned (Cinderblock)
	_tray_lock_overlay = Node3D.new()
	_tray_lock_overlay.position = Vector3(-0.41, 0.89, 0.0)
	_tray_lock_overlay.visible = false
	add_child(_tray_lock_overlay)

	var cage := MeshInstance3D.new()
	var cbox := BoxMesh.new()
	cbox.size = Vector3(0.32, 0.14, 0.34)
	cage.mesh = cbox
	_tray_lock_mat = StandardMaterial3D.new()
	_tray_lock_mat.albedo_color = Color(0.36, 0.12, 0.48, 0.42)
	_tray_lock_mat.emission_enabled = true
	_tray_lock_mat.emission = Color(0.55, 0.2, 0.72)
	_tray_lock_mat.emission_energy_multiplier = 0.75
	_tray_lock_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cage.material_override = _tray_lock_mat
	_tray_lock_overlay.add_child(cage)

	# Crossed seal bars across tray top
	var bar_mat := StandardMaterial3D.new()
	bar_mat.albedo_color = Color(0.18, 0.14, 0.2)
	bar_mat.metallic = 0.6
	bar_mat.roughness = 0.45
	for ang in [-45.0, 45.0]:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.36, 0.014, 0.022)
		bar.mesh = bm
		bar.position = Vector3(0.0, 0.075, 0.0)
		bar.rotation_degrees = Vector3(0.0, ang, 0.0)
		bar.material_override = bar_mat
		_tray_lock_overlay.add_child(bar)

	_tray_lock_label = Label3D.new()
	_tray_lock_label.position = Vector3(0.0, 0.17, 0.0)
	_tray_lock_label.font_size = 22
	_tray_lock_label.pixel_size = 0.0020
	_tray_lock_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tray_lock_label.modulate = Color(0.92, 0.55, 1.0)
	_tray_lock_overlay.add_child(_tray_lock_label)


func _build_human_controls() -> void:
	# QWERTY Letter Board in center of human table
	letter_board = LetterBoard3D.new()
	letter_board.position = Vector3(-0.02, 0.825, 0.14)
	letter_board.rotation_degrees = Vector3(10.0, 0.0, 0.0)
	add_child(letter_board)

	# Angled Tabletop Slate at far edge of human table (-Z)
	var slate := MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = Vector3(0.86, 0.28, 0.03)
	slate.mesh = sbox
	slate.position = Vector3(0.0, 0.95, -0.26)
	slate.rotation_degrees = Vector3(-24.0, 0.0, 0.0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.08, 0.09, 0.1)
	smat.roughness = 0.9
	slate.material_override = smat
	add_child(slate)

	slate_word_label = Label3D.new()
	slate_word_label.position = Vector3(0.0, 0.01, 0.02)
	slate_word_label.font_size = 36
	slate_word_label.pixel_size = 0.0018
	slate_word_label.modulate = Color(0.95, 0.92, 0.82)
	slate.add_child(slate_word_label)

	slate_info_label = Label3D.new()
	slate_info_label.position = Vector3(0.0, -0.075, 0.02)
	slate_info_label.font_size = 20
	slate_info_label.pixel_size = 0.0014
	slate_info_label.modulate = Color(0.88, 0.72, 0.42)
	slate_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	slate_info_label.width = 480.0
	slate.add_child(slate_info_label)

	slate_timer_label = Label3D.new()
	slate_timer_label.position = Vector3(0.0, 0.095, 0.02)
	slate_timer_label.font_size = 24
	slate_timer_label.pixel_size = 0.0015
	slate_timer_label.modulate = Color(0.95, 0.45, 0.32)
	slate.add_child(slate_timer_label)

	# Persistent private Vowel Scanner badge on local tabletop slate
	slate_vowel_label = Label3D.new()
	slate_vowel_label.position = Vector3(0.0, 0.155, 0.022)
	slate_vowel_label.font_size = 24
	slate_vowel_label.pixel_size = 0.0016
	slate_vowel_label.modulate = Color(0.35, 0.92, 0.98)
	slate_vowel_label.visible = false
	slate.add_child(slate_vowel_label)

	# Ink Bomb splatter blotches partially obscuring tabletop slate while inked
	_slate_ink_overlay = Node3D.new()
	_slate_ink_overlay.visible = false
	slate.add_child(_slate_ink_overlay)

	var ink_mat := StandardMaterial3D.new()
	ink_mat.albedo_texture = DungeonTextures.get_splat_texture(Color(0.03, 0.03, 0.05, 1.0))
	ink_mat.albedo_color = Color(0.04, 0.04, 0.06, 0.96)
	ink_mat.roughness = 0.2
	ink_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var slate_blobs := [
		{"pos": Vector3(-0.16, 0.01, 0.026), "size": Vector2(0.32, 0.21), "rot": 14.0},
		{"pos": Vector3(0.14, -0.03, 0.027), "size": Vector2(0.30, 0.20), "rot": -22.0},
		{"pos": Vector3(0.0, 0.02, 0.028), "size": Vector2(0.24, 0.16), "rot": 35.0},
	]
	for sb in slate_blobs:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = sb["size"]
		q.mesh = qm
		q.position = sb["pos"]
		q.rotation_degrees = Vector3(0.0, 0.0, sb["rot"])
		q.material_override = ink_mat
		_slate_ink_overlay.add_child(q)

	# Cold Gamble Lever on front-left corner
	var lever_body := StaticBody3D.new()
	lever_body.position = Vector3(-0.56, 0.84, 0.24)
	lever_body.collision_layer = 2
	lever_body.set_meta("interact_type", "cold_gamble")
	add_child(lever_body)

	var lcol := CollisionShape3D.new()
	var lshape := BoxShape3D.new()
	lshape.size = Vector3(0.10, 0.14, 0.10)
	lcol.shape = lshape
	lever_body.add_child(lcol)

	gamble_lever_mesh = MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.025
	lm.bottom_radius = 0.035
	lm.height = 0.12
	gamble_lever_mesh.mesh = lm
	gamble_lever_mat = StandardMaterial3D.new()
	gamble_lever_mat.albedo_color = Color(0.88, 0.65, 0.18)
	gamble_lever_mat.emission_enabled = true
	gamble_lever_mat.emission = Color(0.85, 0.55, 0.1)
	gamble_lever_mesh.material_override = gamble_lever_mat
	lever_body.add_child(gamble_lever_mesh)


func sync_seat(seat: GameState.PlayerSeat, state: GameState) -> void:
	_sync_candles(seat.lives if seat.alive else 0)
	_sync_ability_tray(seat, state)
	_sync_throwable_rack(seat)

	if seat.exposed_turns > 0 and not is_local_seat:
		var names: Array[String] = []
		for id in seat.ability_items:
			names.append(String(ItemCatalog.get_item(id).get("name", id)))
		_exposed_label.text = "EXPOSED:\n" + (", ".join(names) if not names.is_empty() else "(None)")
		_exposed_label.visible = true
	else:
		_exposed_label.visible = false

	if _tray_lock_overlay != null:
		var is_silenced := seat.alive and seat.silenced_turns > 0
		var is_stunned := seat.alive and seat.item_phase_cancelled
		_tray_lock_overlay.visible = is_silenced or is_stunned
		if is_silenced and is_stunned:
			_tray_lock_mat.albedo_color = Color(0.45, 0.14, 0.45, 0.48)
			_tray_lock_mat.emission = Color(0.75, 0.22, 0.72)
			_tray_lock_label.text = "SILENCED + STUNNED"
			_tray_lock_label.modulate = Color(1.0, 0.55, 0.92)
		elif is_silenced:
			_tray_lock_mat.albedo_color = Color(0.36, 0.12, 0.48, 0.44)
			_tray_lock_mat.emission = Color(0.58, 0.22, 0.78)
			_tray_lock_label.text = "SILENCED\n(Voodoo Pin)"
			_tray_lock_label.modulate = Color(0.92, 0.55, 1.0)
		elif is_stunned:
			_tray_lock_mat.albedo_color = Color(0.35, 0.32, 0.28, 0.46)
			_tray_lock_mat.emission = Color(0.82, 0.58, 0.25)
			_tray_lock_label.text = "STUNNED\n(Cinderblock)"
			_tray_lock_label.modulate = Color(1.0, 0.78, 0.42)

	if is_local_seat and letter_board != null:
		var is_inked := seat.inked_turns > 0
		letter_board.sync_with_state(state, is_inked)
		if _slate_ink_overlay != null:
			_slate_ink_overlay.visible = is_inked
		var can_cg := state.can_cold_gamble() and state.turn_index == seat_index
		gamble_lever_mat.emission_energy_multiplier = 1.6 if can_cg else 0.05
		gamble_lever_mat.albedo_color = Color(0.95, 0.72, 0.2) if can_cg else Color(0.3, 0.26, 0.2)

		slate_word_label.text = state.get_masked_display()
		var clue_part := ("\nCLUE: " + state.clue) if state.is_clue_visible() else ""
		var dt_part := "  [DOUBLE TROUBLE!]" if state.double_trouble_active else ""
		slate_info_label.text = "Category: %s%s%s" % [state.category, dt_part, clue_part]
		var active_s := state.get_active_seat()
		var t_val := state.solve_timer if state.phase == GameState.Phase.WORD_SOLVE_PHASE else state.letter_timer
		var dir_tag := "  [↺ REVERSED]" if state.turn_direction < 0 else ("  [↻ CW]" if state.get_alive_count() > 2 else "")
		slate_timer_label.text = "%s's Turn — %.0fs | Limbs: %d/6%s" % [
			active_s.display_name if active_s else "", ceilf(t_val), state.limbs, dir_tag
		]
		if slate_vowel_label != null:
			if seat.scanned_vowels >= 0:
				slate_vowel_label.text = "VOWEL SCAN: %d UNGUESSED VOWEL%s LEFT" % [
					seat.scanned_vowels, "" if seat.scanned_vowels == 1 else "S"
				]
				slate_vowel_label.visible = true
			else:
				slate_vowel_label.visible = false


func _sync_candles(lives: int) -> void:
	for c in _candle_flames:
		c.queue_free()
	_candle_flames.clear()

	var count := clampi(lives, 0, 7)
	for i in count:
		var candle := Node3D.new()
		candle.position = Vector3(-0.36 + i * 0.085, 0.82, -0.32)
		add_child(candle)
		_candle_flames.append(candle)

		var wax := MeshInstance3D.new()
		var wm := CylinderMesh.new()
		wm.top_radius = 0.02
		wm.bottom_radius = 0.022
		wm.height = 0.11
		wax.mesh = wm
		wax.position = Vector3(0, 0.055, 0)
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color(0.85, 0.8, 0.68)
		wax.material_override = wmat
		candle.add_child(wax)

		var flame := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.016
		fm.height = 0.036
		flame.mesh = fm
		flame.position = Vector3(0, 0.125, 0)
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = Color(1.0, 0.72, 0.2)
		fmat.emission_enabled = true
		fmat.emission = Color(1.0, 0.55, 0.1)
		fmat.emission_energy_multiplier = 2.5
		flame.material_override = fmat
		candle.add_child(flame)


func play_candle_snuff_vfx(lost_candle_index: int) -> void:
	var idx := clampi(lost_candle_index, 0, 6)
	var local_pos := Vector3(-0.36 + idx * 0.085, 0.96, -0.32)
	var world_pos := to_global(local_pos)

	var smoke := CPUParticles3D.new()
	smoke.global_position = world_pos
	smoke.emitting = true
	smoke.one_shot = true
	smoke.explosiveness = 0.65
	smoke.amount = 16
	smoke.lifetime = 1.4
	smoke.direction = Vector3(0.0, 1.0, 0.0)
	smoke.spread = 28.0
	smoke.initial_velocity_min = 0.25
	smoke.initial_velocity_max = 0.65
	smoke.gravity = Vector3(0.0, 0.18, 0.0)

	var sm := SphereMesh.new()
	sm.radius = 0.028
	sm.height = 0.056
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.72, 0.72, 0.75, 0.55)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = smat
	smoke.mesh = sm

	if get_tree() != null and get_tree().current_scene != null:
		get_tree().current_scene.add_child(smoke)
		get_tree().create_timer(1.8).timeout.connect(smoke.queue_free)


func _sync_ability_tray(seat: GameState.PlayerSeat, _state: GameState) -> void:
	for i in _ability_slots.size():
		for child in _ability_slots[i].get_children():
			child.queue_free()
		if i >= seat.ability_items.size():
			continue
		var item_id: String = seat.ability_items[i]
		var vis := PropMeshFactory.create_item_visual(item_id)
		_ability_slots[i].add_child(vis)

		if is_local_seat:
			var body := StaticBody3D.new()
			body.collision_layer = 2
			body.set_meta("interact_type", "ability_item")
			body.set_meta("item_id", item_id)
			var col := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.11, 0.12, 0.11)
			col.shape = box
			col.position = Vector3(0, 0.06, 0)
			body.add_child(col)
			_ability_slots[i].add_child(body)


func _sync_throwable_rack(seat: GameState.PlayerSeat) -> void:
	for i in _throwable_slots.size():
		for child in _throwable_slots[i].get_children():
			child.queue_free()
		if i >= seat.throwables.size():
			continue
		var item_id: String = seat.throwables[i]
		var vis := PropMeshFactory.create_item_visual(item_id)
		_throwable_slots[i].add_child(vis)

		if is_local_seat:
			var body := StaticBody3D.new()
			body.collision_layer = 2
			body.set_meta("interact_type", "throwable_pickup")
			body.set_meta("item_id", item_id)
			var col := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.14, 0.14, 0.14)
			col.shape = box
			col.position = Vector3(0, 0.06, 0)
			body.add_child(col)
			_throwable_slots[i].add_child(body)

	for child in _squeaky_slot.get_children():
		child.queue_free()
	if seat.alive:
		var sq_vis := PropMeshFactory.create_item_visual("squeaky_hammer")
		_squeaky_slot.add_child(sq_vis)
		if is_local_seat:
			var sq_body := StaticBody3D.new()
			sq_body.collision_layer = 2
			sq_body.set_meta("interact_type", "throwable_pickup")
			sq_body.set_meta("item_id", "squeaky_hammer")
			var col := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.14, 0.16, 0.14)
			col.shape = box
			col.position = Vector3(0, 0.07, 0)
			sq_body.add_child(col)
			_squeaky_slot.add_child(sq_body)
