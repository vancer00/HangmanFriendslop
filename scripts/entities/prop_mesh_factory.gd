class_name PropMeshFactory
extends RefCounted

## Builds recognizable procedural 3D meshes for all 11 ability items and 8 throwables.


static func create_item_visual(item_id: String) -> Node3D:
	var root := Node3D.new()
	var info := ItemCatalog.get_item(item_id)
	var col: Color = info.get("color", Color.WHITE)

	match item_id:
		"squeaky_hammer":
			_add_box(root, Vector3(0.025, 0.14, 0.025), Vector3(0, 0.06, 0), Color(0.85, 0.18, 0.18))
			_add_cyl(root, 0.042, 0.13, Vector3(0, 0.14, 0), col, Vector3(0, 0, 90))
		"rotten_tomato":
			_add_sphere(root, 0.052, Vector3(0, 0.05, 0), col)
			_add_box(root, Vector3(0.03, 0.015, 0.03), Vector3(0, 0.098, 0), Color(0.2, 0.45, 0.15))
		"red_brick":
			_add_box(root, Vector3(0.14, 0.06, 0.075), Vector3(0, 0.03, 0), col)
		"frying_pan":
			_add_cyl(root, 0.10, 0.025, Vector3(0, 0.015, 0), col)
			_add_box(root, Vector3(0.026, 0.018, 0.14), Vector3(0, 0.02, 0.14), Color(0.16, 0.16, 0.18))
		"cinderblock":
			_add_box(root, Vector3(0.16, 0.085, 0.09), Vector3(0, 0.043, 0), col)
			_add_box(root, Vector3(0.045, 0.09, 0.05), Vector3(-0.038, 0.043, 0), Color(0.12, 0.12, 0.13))
			_add_box(root, Vector3(0.045, 0.09, 0.05), Vector3(0.038, 0.043, 0), Color(0.12, 0.12, 0.13))
		"rubber_chicken":
			_add_cyl(root, 0.035, 0.14, Vector3(0, 0.07, 0), col)
			_add_sphere(root, 0.038, Vector3(0, 0.15, 0), col)
			_add_box(root, Vector3(0.02, 0.015, 0.035), Vector3(0, 0.15, -0.04), Color(0.95, 0.4, 0.1))
		"confetti_bomb":
			_add_cyl(root, 0.045, 0.11, Vector3(0, 0.055, 0), col)
			_add_cyl(root, 0.048, 0.02, Vector3(0, 0.09, 0), Color(0.95, 0.85, 0.2))
		"paper_airplane":
			_add_box(root, Vector3(0.11, 0.01, 0.16), Vector3(0, 0.03, 0), col, Vector3(0, 0, 12))
			_add_box(root, Vector3(0.015, 0.035, 0.15), Vector3(0, 0.015, 0), Color(0.75, 0.72, 0.62))
		"magnifying_glass":
			_add_cyl(root, 0.045, 0.015, Vector3(0, 0.02, -0.02), Color(0.55, 0.85, 0.95))
			_add_box(root, Vector3(0.02, 0.015, 0.08), Vector3(0, 0.015, 0.05), Color(0.4, 0.25, 0.14))
		"double_trouble":
			_add_sphere(root, 0.04, Vector3(0, 0.05, 0), col)
			_add_box(root, Vector3(0.06, 0.015, 0.015), Vector3(0, 0.02, 0), Color(0.9, 0.85, 0.75))
		"duct_tape":
			_add_cyl(root, 0.052, 0.042, Vector3(0, 0.022, 0), col)
			_add_cyl(root, 0.026, 0.046, Vector3(0, 0.022, 0), Color(0.25, 0.2, 0.18))
		"brass_bell":
			_add_cyl(root, 0.045, 0.065, Vector3(0, 0.035, 0), col)
			_add_box(root, Vector3(0.02, 0.045, 0.02), Vector3(0, 0.085, 0), Color(0.35, 0.2, 0.12))
		"ink_bomb":
			_add_sphere(root, 0.042, Vector3(0, 0.042, 0), col)
			_add_cyl(root, 0.016, 0.03, Vector3(0, 0.085, 0), Color(0.3, 0.25, 0.2))
		"superglue":
			_add_cyl(root, 0.024, 0.09, Vector3(0, 0.045, 0), col)
			_add_cyl(root, 0.01, 0.03, Vector3(0, 0.10, 0), Color(0.9, 0.9, 0.9))
		"pickpocket_hook":
			_add_box(root, Vector3(0.015, 0.11, 0.015), Vector3(0, 0.055, 0), Color(0.45, 0.28, 0.15))
			_add_box(root, Vector3(0.045, 0.015, 0.015), Vector3(0.02, 0.11, 0), col)
		"vowel_scanner":
			_add_box(root, Vector3(0.075, 0.04, 0.055), Vector3(0, 0.02, 0), Color(0.18, 0.2, 0.24))
			_add_box(root, Vector3(0.055, 0.01, 0.035), Vector3(0, 0.042, 0), col)
		"loaded_dice":
			_add_box(root, Vector3(0.042, 0.042, 0.042), Vector3(-0.025, 0.022, 0), col)
			_add_box(root, Vector3(0.042, 0.042, 0.042), Vector3(0.025, 0.022, 0.015), Color(0.92, 0.9, 0.85), Vector3(0, 28, 0))
		"reverse_gear":
			_add_cyl(root, 0.05, 0.02, Vector3(0, 0.015, 0), col)
			_add_box(root, Vector3(0.11, 0.018, 0.02), Vector3(0, 0.015, 0), col)
			_add_box(root, Vector3(0.02, 0.018, 0.11), Vector3(0, 0.015, 0), col)
		"voodoo_pin":
			_add_sphere(root, 0.035, Vector3(0, 0.04, 0), Color(0.55, 0.45, 0.35))
			_add_cyl(root, 0.006, 0.09, Vector3(0.02, 0.07, 0), col, Vector3(0, 0, -25))
		_:
			_add_box(root, Vector3(0.06, 0.06, 0.06), Vector3(0, 0.03, 0), col)

	return root


static func _add_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.position = pos
	mi.rotation_degrees = rot_deg
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.6
	mi.material_override = mat
	parent.add_child(mi)


static func _add_cyl(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	mi.mesh = m
	mi.position = pos
	mi.rotation_degrees = rot_deg
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.55
	mi.material_override = mat
	parent.add_child(mi)


static func _add_sphere(parent: Node3D, radius: float, pos: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	mi.mesh = m
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.55
	mi.material_override = mat
	parent.add_child(mi)
