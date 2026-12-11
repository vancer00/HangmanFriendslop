class_name AIOpponentView
extends Node3D

## Stylized seated dungeon rival across the circular table.
## Features distinct procedural masks per personality, head-look tracking,
## item-lift telegraphs, physical hit flinching, and 3D floating quips.

const ELIMINATED_TORSO_ROT := Vector3(0.45, 0.0, 0.4)

var seat_index: int = 1
var personality: Dictionary = {}

var _torso_pivot: Node3D
var _head_pivot: Node3D
var _hand_item_mount: Node3D
var _quip_label: Label3D
var _name_label: Label3D
var _splat_overlay: MeshInstance3D
var _stuck_plane: Node3D

var _flinch_rot: Vector3 = Vector3.ZERO
var _flinch_hold_timer: float = 0.0
var _eliminated: bool = false
var _quip_timer: float = 0.0
var _look_target: Vector3 = Vector3(0.0, 2.2, 0.0)


func setup(p_seat_index: int, p_personality: Dictionary) -> void:
	seat_index = p_seat_index
	personality = p_personality
	_build_character()


func _build_character() -> void:
	var tint: Color = personality.get("color_tint", Color(0.6, 0.4, 0.3))

	_torso_pivot = Node3D.new()
	_torso_pivot.position = Vector3(0.0, 0.72, 0.0)
	add_child(_torso_pivot)

	# Hooded cloak torso
	var cloak_mat := StandardMaterial3D.new()
	cloak_mat.albedo_color = Color(0.12, 0.11, 0.13).lerp(tint, 0.22)
	cloak_mat.roughness = 0.9

	var torso := MeshInstance3D.new()
	var tm := CapsuleMesh.new()
	tm.radius = 0.22
	tm.height = 0.72
	torso.mesh = tm
	torso.position = Vector3(0, 0.32, 0)
	torso.material_override = cloak_mat
	_torso_pivot.add_child(torso)

	# Hitbox on Layer 8 for throwables & target-selection clicks
	var hitbox := StaticBody3D.new()
	hitbox.collision_layer = 8
	hitbox.collision_mask = 0
	hitbox.set_meta("target_type", "opponent")
	hitbox.set_meta("seat_index", seat_index)
	hitbox.set_meta("interact_type", "rival_target")
	_torso_pivot.add_child(hitbox)

	var hcol := CollisionShape3D.new()
	var hshape := CapsuleShape3D.new()
	hshape.radius = 0.32
	hshape.height = 1.05
	hcol.shape = hshape
	hcol.position = Vector3(0, 0.55, 0)
	hitbox.add_child(hcol)

	# Head pivot at Y = 1.48m total
	_head_pivot = Node3D.new()
	_head_pivot.position = Vector3(0.0, 0.76, 0.0)
	_torso_pivot.add_child(_head_pivot)

	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.16
	hm.height = 0.32
	head.mesh = hm
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.18, 0.16, 0.15)
	head.material_override = hmat
	_head_pivot.add_child(head)

	# Distinct Personality Mask on front (-Z in local space facing table center)
	_build_mask(String(personality.get("mask_style", "brass_visor")), tint)

	# Splat mesh (hidden unless hit by tomato)
	_splat_overlay = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.17
	sm.height = 0.34
	_splat_overlay.mesh = sm
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.8, 0.12, 0.08, 0.85)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_splat_overlay.material_override = smat
	_splat_overlay.visible = false
	_head_pivot.add_child(_splat_overlay)

	# Stuck Paper Airplane (hidden unless hit)
	_stuck_plane = PropMeshFactory.create_item_visual("paper_airplane")
	_stuck_plane.position = Vector3(0.05, 0.08, -0.18)
	_stuck_plane.rotation_degrees = Vector3(15, 0, 12)
	_stuck_plane.visible = false
	_head_pivot.add_child(_stuck_plane)

	# Hand mount for 1.2s item telegraph
	_hand_item_mount = Node3D.new()
	_hand_item_mount.position = Vector3(0.24, 0.45, -0.32)
	_torso_pivot.add_child(_hand_item_mount)

	_name_label = Label3D.new()
	_name_label.text = "%s\n%s" % [personality.get("name", "AI"), personality.get("title", "")]
	_name_label.position = Vector3(0.0, 1.15, 0.0)
	_name_label.font_size = 24
	_name_label.pixel_size = 0.0022
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.modulate = tint.lightened(0.3)
	_torso_pivot.add_child(_name_label)

	_quip_label = Label3D.new()
	_quip_label.position = Vector3(0.0, 1.42, 0.0)
	_quip_label.font_size = 28
	_quip_label.pixel_size = 0.0024
	_quip_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_quip_label.modulate = Color(1.0, 0.95, 0.8)
	_quip_label.visible = false
	_torso_pivot.add_child(_quip_label)


func _build_mask(style: String, tint: Color) -> void:
	var mask_mat := StandardMaterial3D.new()
	mask_mat.albedo_color = tint
	mask_mat.metallic = 0.55
	mask_mat.roughness = 0.4

	var plate := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.22, 0.24, 0.08)
	plate.mesh = pm
	plate.position = Vector3(0, 0, -0.13)
	plate.material_override = mask_mat
	_head_pivot.add_child(plate)

	# Glowing eyes
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(1.0, 0.85, 0.35)
	eye_mat.emission_enabled = true
	eye_mat.emission = tint.lightened(0.4)
	eye_mat.emission_energy_multiplier = 2.0

	for ex in [-0.055, 0.055]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.022 if style != "monocle_plate" or ex < 0 else 0.036
		em.height = em.radius * 2.0
		eye.mesh = em
		eye.position = Vector3(ex, 0.03, -0.17)
		eye.material_override = eye_mat
		_head_pivot.add_child(eye)

	if style == "plague_snout":
		var beak := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.012
		bm.bottom_radius = 0.045
		bm.height = 0.18
		beak.mesh = bm
		beak.position = Vector3(0, -0.02, -0.24)
		beak.rotation_degrees = Vector3(95, 0, 0)
		beak.material_override = mask_mat
		_head_pivot.add_child(beak)


func show_telegraph_item(item_id: String) -> void:
	clear_telegraph_item()
	var vis := PropMeshFactory.create_item_visual(item_id)
	vis.scale = Vector3.ONE * 1.25
	_hand_item_mount.add_child(vis)


func clear_telegraph_item() -> void:
	for c in _hand_item_mount.get_children():
		c.queue_free()


func show_quip(text: String, duration: float = 2.6) -> void:
	if text.is_empty():
		return
	_quip_label.text = "\"%s\"" % text
	_quip_label.visible = true
	_quip_timer = duration


func play_hit_flinch(item_id: String, show_taunt: bool = true) -> void:
	var heavy := item_id in ["red_brick", "cinderblock", "frying_pan"]
	var pitch_kick := 38.0 if heavy else 26.0
	var yaw_spread := 32.0 if heavy else 22.0
	_flinch_rot = Vector3(
		deg_to_rad(pitch_kick),
		deg_to_rad(randf_range(-yaw_spread, yaw_spread)),
		deg_to_rad(randf_range(-20.0, 20.0))
	)
	# Brief visual recoil freeze-frame on impact (multiplayer-safe hitstop)
	_flinch_hold_timer = 0.09 if heavy else 0.045
	if item_id == "rotten_tomato":
		_splat_overlay.visible = true
	elif item_id == "paper_airplane":
		_stuck_plane.visible = true
	if show_taunt:
		show_quip(AIPersonalities.pick_taunt(personality, "hit"))


func sync_status(seat: GameState.PlayerSeat, immediate: bool = false) -> void:
	_splat_overlay.visible = seat.tomato_turns > 0
	_stuck_plane.visible = seat.exposed_turns > 0
	set_eliminated(not seat.alive, immediate)


func set_eliminated(elim: bool, immediate: bool = false) -> void:
	_eliminated = elim
	if elim:
		_name_label.modulate = Color(0.4, 0.35, 0.35)
		if immediate and _torso_pivot != null:
			_torso_pivot.rotation = ELIMINATED_TORSO_ROT
			_flinch_rot = Vector3.ZERO
			_flinch_hold_timer = 0.0


func set_look_target(world_pos: Vector3) -> void:
	_look_target = world_pos


func _process(delta: float) -> void:
	if _quip_timer > 0.0:
		_quip_timer -= delta
		if _quip_timer <= 0.0:
			_quip_label.visible = false

	if _flinch_hold_timer > 0.0:
		_flinch_hold_timer -= delta
	else:
		_flinch_rot = _flinch_rot.lerp(Vector3.ZERO, clampf(delta * 7.0, 0.0, 1.0))

	if _eliminated:
		_torso_pivot.rotation = _torso_pivot.rotation.lerp(ELIMINATED_TORSO_ROT, clampf(delta * 4.0, 0.0, 1.0))
	else:
		_torso_pivot.rotation = _torso_pivot.rotation.lerp(Vector3.ZERO, clampf(delta * 5.0, 0.0, 1.0))
		_head_pivot.rotation = _flinch_rot
		# Subtle head tracking toward look target
		var local_target := _torso_pivot.to_local(_look_target)
		var yaw_t := clampf(atan2(-local_target.x, -local_target.z), -0.65, 0.65)
		_head_pivot.rotation.y += yaw_t * 0.55
