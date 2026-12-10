class_name StickRagdoll
extends Node3D

## Articulated 6-part RigidBody3D Stickperson Ragdoll hanging from ceiling iron rafters.
## Positioned at Y = 1.88m - 2.65m so cross-table throws at Y = 1.42m pass cleanly underneath!
## Limb 6 releases the top joint so the entire ragdoll drops into the central dungeon pit.

signal ragdoll_hit(world_pos: Vector3, item_id: String)

var _anchor: StaticBody3D
var _rope_mesh: MeshInstance3D
var _rig_container: Node3D
var _top_joint: PinJoint3D
var _parts: Array[RigidBody3D] = []
var _joints: Array[PinJoint3D] = []
var _eye_left: MeshInstance3D
var _eye_right: MeshInstance3D
var _current_limbs: int = 0
var _blood_enabled: bool = true

const PART_POSITIONS := [
	Vector3(0.0, 2.65, 0.0),   # 0: Head
	Vector3(0.0, 2.34, 0.0),   # 1: Torso
	Vector3(-0.22, 2.36, 0.0), # 2: Left Arm
	Vector3(0.22, 2.36, 0.0),  # 3: Right Arm
	Vector3(-0.11, 2.00, 0.0), # 4: Left Leg
	Vector3(0.11, 2.00, 0.0),  # 5: Right Leg (feet ~1.88m)
]


func _ready() -> void:
	_build_anchor_and_rope()
	set_limb_count(0)


func set_blood_enabled(enabled: bool) -> void:
	_blood_enabled = enabled


func _build_anchor_and_rope() -> void:
	# Ceiling anchor above the central pit
	_anchor = StaticBody3D.new()
	_anchor.position = Vector3(0.0, 3.35, 0.0)
	add_child(_anchor)

	_rope_mesh = MeshInstance3D.new()
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = 0.022
	rcyl.bottom_radius = 0.022
	rcyl.height = 1.95
	_rope_mesh.mesh = rcyl
	_rope_mesh.position = Vector3(0.0, 3.85, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.45, 0.34, 0.2)
	rmat.roughness = 0.95
	_rope_mesh.material_override = rmat
	add_child(_rope_mesh)


func _rebuild_rig() -> void:
	if _rig_container != null:
		remove_child(_rig_container)
		_rig_container.queue_free()
	_parts.clear()
	_joints.clear()
	_top_joint = null

	_rig_container = Node3D.new()
	_rig_container.name = "RigContainer"
	add_child(_rig_container)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.76, 0.67, 0.52)
	body_mat.roughness = 0.85

	# 0: Head
	var head := _make_part("Head", PART_POSITIONS[0], SphereMesh.new(), 0.14, body_mat)
	(head.get_node("Mesh").mesh as SphereMesh).radius = 0.14
	(head.get_node("Mesh").mesh as SphereMesh).height = 0.28
	var hcol := SphereShape3D.new()
	hcol.radius = 0.15
	head.get_node("Col").shape = hcol
	_add_googly_eyes(head)
	_parts.append(head)

	# 1: Torso
	var torso := _make_capsule_part("Torso", PART_POSITIONS[1], 0.09, 0.42, body_mat)
	_parts.append(torso)

	# 2: Left Arm
	var l_arm := _make_capsule_part("LeftArm", PART_POSITIONS[2], 0.045, 0.34, body_mat, Vector3(0, 0, 28))
	_parts.append(l_arm)

	# 3: Right Arm
	var r_arm := _make_capsule_part("RightArm", PART_POSITIONS[3], 0.045, 0.34, body_mat, Vector3(0, 0, -28))
	_parts.append(r_arm)

	# 4: Left Leg
	var l_leg := _make_capsule_part("LeftLeg", PART_POSITIONS[4], 0.05, 0.36, body_mat)
	_parts.append(l_leg)

	# 5: Right Leg
	var r_leg := _make_capsule_part("RightLeg", PART_POSITIONS[5], 0.05, 0.36, body_mat)
	_parts.append(r_leg)

	# Top rope joint -> Head
	_top_joint = PinJoint3D.new()
	_top_joint.position = Vector3(0.0, 2.82, 0.0)
	_top_joint.node_a = _anchor.get_path()
	_top_joint.node_b = head.get_path()
	_rig_container.add_child(_top_joint)

	# Internal ragdoll joints
	_joints.append(_make_joint(Vector3(0.0, 2.52, 0.0), head, torso))
	_joints.append(_make_joint(Vector3(-0.12, 2.48, 0.0), torso, l_arm))
	_joints.append(_make_joint(Vector3(0.12, 2.48, 0.0), torso, r_arm))
	_joints.append(_make_joint(Vector3(-0.08, 2.15, 0.0), torso, l_leg))
	_joints.append(_make_joint(Vector3(0.08, 2.15, 0.0), torso, r_leg))


func _make_part(pname: String, pos: Vector3, mesh_res: Mesh, mass_val: float, mat: Material) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = pname
	rb.position = pos
	rb.mass = mass_val * 10.0
	rb.linear_damp = 1.6
	rb.angular_damp = 2.0
	rb.collision_layer = 4 # Ragdoll layer
	rb.collision_mask = 1 | 8 # Collide with room/tables & projectiles, NEVER self-collide with sibling limbs
	rb.set_meta("target_type", "ragdoll")
	_rig_container.add_child(rb)

	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh_res
	mi.material_override = mat
	rb.add_child(mi)

	var col := CollisionShape3D.new()
	col.name = "Col"
	rb.add_child(col)
	return rb


func _make_capsule_part(pname: String, pos: Vector3, radius: float, height: float, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> RigidBody3D:
	var cap := CapsuleMesh.new()
	cap.radius = radius
	cap.height = height
	var rb := _make_part(pname, pos, cap, 0.15, mat)
	rb.rotation_degrees = rot_deg
	var col_shape := CapsuleShape3D.new()
	col_shape.radius = radius
	col_shape.height = height
	rb.get_node("Col").shape = col_shape
	return rb


func _make_joint(pos: Vector3, a: RigidBody3D, b: RigidBody3D) -> PinJoint3D:
	var j := PinJoint3D.new()
	j.position = pos
	j.node_a = a.get_path()
	j.node_b = b.get_path()
	_rig_container.add_child(j)
	return j


func _add_googly_eyes(head: RigidBody3D) -> void:
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(1.0, 0.28, 0.22)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(1.0, 0.2, 0.15)
	eye_mat.emission_energy_multiplier = 1.6

	_eye_left = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.026
	sm.height = 0.052
	_eye_left.mesh = sm
	_eye_left.material_override = eye_mat
	_eye_left.position = Vector3(-0.05, 0.03, 0.12)
	head.add_child(_eye_left)

	_eye_right = MeshInstance3D.new()
	_eye_right.mesh = sm
	_eye_right.material_override = eye_mat
	_eye_right.position = Vector3(0.05, 0.03, 0.12)
	head.add_child(_eye_right)


func set_limb_count(limbs: int) -> void:
	var prev := _current_limbs
	_current_limbs = clampi(limbs, 0, 6)

	if _current_limbs == 0:
		_rebuild_rig()
		for i in _parts.size():
			_parts[i].freeze = true
			_parts[i].visible = false
			_parts[i].get_node("Col").disabled = true
		return

	for i in _parts.size():
		var active := i < _current_limbs
		_parts[i].visible = active
		_parts[i].get_node("Col").disabled = not active
		_parts[i].freeze = not active
		if active and i >= prev:
			# Snap onto rig & give subtle dangle impulse
			_parts[i].apply_impulse(Vector3(randf_range(-0.6, 0.6), -0.4, randf_range(-0.6, 0.6)))
			if _blood_enabled:
				spawn_blood_burst(_parts[i].global_position, 10)

	if _current_limbs >= 6:
		drop_into_pit()


func drop_into_pit() -> void:
	# Release top noose joint so the entire 6-limb stickperson plummets into the floor pit!
	_top_joint.node_b = NodePath("")
	for p in _parts:
		p.freeze = false
		p.apply_impulse(Vector3(randf_range(-0.5, 0.5), -3.5, randf_range(-0.5, 0.5)))
	if _blood_enabled:
		spawn_blood_burst(global_position + Vector3(0, 2.2, 0), 24)


func apply_hit_impulse(world_pos: Vector3, impulse: Vector3, item_id: String, hit_body: Node = null) -> void:
	var target_rb: RigidBody3D = hit_body as RigidBody3D
	if target_rb == null or not _parts.has(target_rb):
		for p in _parts:
			if p.visible:
				target_rb = p
				break
	if target_rb != null and target_rb.visible:
		target_rb.apply_impulse(impulse, world_pos - target_rb.global_position)
		if _blood_enabled and item_id in ["red_brick", "cinderblock", "frying_pan", "paper_airplane"]:
			spawn_blood_burst(world_pos, 14)
	ragdoll_hit.emit(world_pos, item_id)


func spawn_blood_burst(world_pos: Vector3, count: int = 12) -> void:
	var particles := CPUParticles3D.new()
	particles.global_position = world_pos
	particles.emitting = true
	particles.one_shot = true
	particles.explosiveness = 0.92
	particles.amount = count
	particles.lifetime = 0.75
	particles.direction = Vector3(0, 1, 0)
	particles.spread = 110.0
	particles.initial_velocity_min = 1.5
	particles.initial_velocity_max = 4.2
	particles.gravity = Vector3(0, -9.8, 0)

	var mesh := SphereMesh.new()
	mesh.radius = 0.025
	mesh.height = 0.05
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.68, 0.03, 0.03)
	mat.roughness = 0.3
	mesh.material = mat
	particles.mesh = mesh

	get_tree().current_scene.add_child(particles)
	get_tree().create_timer(1.2).timeout.connect(particles.queue_free)
