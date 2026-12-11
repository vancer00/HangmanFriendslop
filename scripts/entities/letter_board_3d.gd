class_name LetterBoard3D
extends Node3D

## Physical 3D QWERTY typewriter key board on the player's table.
## Supports both mouse raycast clicking and direct physical keyboard A-Z presses.

signal key_pressed(letter: String)

const ROWS := ["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"]

var _keys: Dictionary = {} # "A" -> { body, mesh, mat, base_y, label, state }
var _hovered_key: String = ""
var _ink_overlay: Node3D
var is_inked: bool = false


func _ready() -> void:
	_build_board()


func _build_board() -> void:
	# Base dark iron/wood chassis
	var chassis := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.72, 0.03, 0.24)
	chassis.mesh = box
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.11, 0.1, 0.1)
	cmat.metallic = 0.45
	cmat.roughness = 0.7
	chassis.material_override = cmat
	add_child(chassis)

	var key_spacing_x := 0.066
	var key_spacing_z := 0.068
	var start_z := -0.068

	for r_idx in ROWS.size():
		var row_str: String = ROWS[r_idx]
		var row_offset_x := -(row_str.length() - 1) * key_spacing_x * 0.5
		if r_idx == 1:
			row_offset_x += 0.014
		elif r_idx == 2:
			row_offset_x += 0.028

		for c_idx in row_str.length():
			var ch := row_str[c_idx]
			var pos := Vector3(row_offset_x + c_idx * key_spacing_x, 0.025, start_z + r_idx * key_spacing_z)
			_create_key(ch, pos)

	_build_ink_overlay()


func _build_ink_overlay() -> void:
	_ink_overlay = Node3D.new()
	_ink_overlay.visible = false
	add_child(_ink_overlay)

	var splat_tex := DungeonTextures.get_splat_texture(Color(0.03, 0.03, 0.05, 1.0))
	var splat_mat := StandardMaterial3D.new()
	splat_mat.albedo_texture = splat_tex
	splat_mat.albedo_color = Color(0.04, 0.04, 0.07, 0.98)
	splat_mat.roughness = 0.18
	splat_mat.metallic = 0.1
	splat_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# Thick glossy ink splatters draped across all 3 QWERTY rows (non-colliding so clicks pass through)
	var blobs := [
		{"pos": Vector3(-0.22, 0.042, -0.02), "size": Vector2(0.30, 0.23), "rot": 12.0},
		{"pos": Vector3(0.02, 0.044, 0.01), "size": Vector2(0.34, 0.25), "rot": -18.0},
		{"pos": Vector3(0.24, 0.043, -0.01), "size": Vector2(0.28, 0.22), "rot": 34.0},
		{"pos": Vector3(-0.08, 0.045, 0.05), "size": Vector2(0.24, 0.18), "rot": -42.0},
	]
	for b in blobs:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = b["size"]
		q.mesh = qm
		q.position = b["pos"]
		q.rotation_degrees = Vector3(-90.0, b["rot"], 0.0)
		q.material_override = splat_mat
		_ink_overlay.add_child(q)


func _create_key(letter: String, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = 2
	body.set_meta("interact_type", "letter_key")
	body.set_meta("letter", letter)
	add_child(body)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.056, 0.026, 0.056)
	col.shape = shape
	body.add_child(col)

	var mesh := MeshInstance3D.new()
	var kbox := BoxMesh.new()
	kbox.size = Vector3(0.054, 0.022, 0.054)
	mesh.mesh = kbox
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.76, 0.71, 0.6)
	mat.roughness = 0.55
	mat.metallic = 0.15
	mesh.material_override = mat
	body.add_child(mesh)

	var lbl := Label3D.new()
	lbl.text = letter
	lbl.font_size = 28
	lbl.pixel_size = 0.0012
	lbl.position = Vector3(0.0, 0.013, 0.0)
	lbl.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	lbl.modulate = Color(0.1, 0.08, 0.07)
	lbl.no_depth_test = false
	body.add_child(lbl)

	_keys[letter] = {
		"body": body,
		"mesh": mesh,
		"mat": mat,
		"label": lbl,
		"base_y": pos.y,
		"state": "unused",
		"press_anim": 0.0,
	}


func set_hovered_key(letter: String) -> void:
	_hovered_key = letter


func press_key_visual(letter: String) -> void:
	if _keys.has(letter):
		_keys[letter]["press_anim"] = 1.0


func sync_with_state(state: GameState, inked: bool = false) -> void:
	is_inked = inked
	if _ink_overlay != null:
		_ink_overlay.visible = inked

	for letter in _keys.keys():
		var k: Dictionary = _keys[letter]
		var mat: StandardMaterial3D = k["mat"]
		var lbl: Label3D = k["label"]
		if inked:
			k["state"] = "inked"
			mat.albedo_color = Color(0.05, 0.05, 0.07)
			lbl.visible = false
			continue

		lbl.visible = true
		if state.glued_letters.has(letter):
			k["state"] = "glued"
			mat.albedo_color = Color(0.92, 0.52, 0.12)
			lbl.modulate = Color(0.15, 0.05, 0.0)
		elif state.guessed_letters.has(letter):
			if state.secret_word.contains(letter):
				k["state"] = "hit"
				mat.albedo_color = Color(0.22, 0.65, 0.3)
				lbl.modulate = Color(0.95, 1.0, 0.95)
			else:
				k["state"] = "miss"
				mat.albedo_color = Color(0.25, 0.1, 0.1)
				lbl.modulate = Color(0.6, 0.35, 0.35)
		else:
			k["state"] = "unused"
			mat.albedo_color = Color(0.76, 0.71, 0.6)
			lbl.modulate = Color(0.1, 0.08, 0.07)


func _process(delta: float) -> void:
	for letter in _keys.keys():
		var k: Dictionary = _keys[letter]
		var body: StaticBody3D = k["body"]
		var base_y: float = k["base_y"]
		var anim: float = maxf(0.0, float(k["press_anim"]) - delta * 6.0)
		k["press_anim"] = anim

		var target_y := base_y
		if k["state"] == "miss" or k["state"] == "glued":
			target_y = base_y - 0.008
		elif letter == _hovered_key and (k["state"] == "unused" or k["state"] == "inked"):
			target_y = base_y + 0.006
		target_y -= anim * 0.012
		body.position.y = lerpf(body.position.y, target_y, clampf(delta * 18.0, 0.0, 1.0))
