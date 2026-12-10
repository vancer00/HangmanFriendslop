class_name ThrowableProp
extends RigidBody3D

## Physical 3D projectile launched by the player or an AI opponent.
## Detects first impact against StickRagdoll (layer 4) or Opponent/Player (layer 8).

signal impacted(item_id: String, attacker_seat: int, target_type: String, target_seat: int, hit_pos: Vector3, hit_body: Node)

var item_id: String = "red_brick"
var attacker_seat: int = 0
var _resolved: bool = false
var _lifetime: float = 3.0


func setup(p_item_id: String, p_attacker_seat: int) -> void:
	item_id = p_item_id
	attacker_seat = p_attacker_seat
	mass = 1.8 if item_id in ["red_brick", "cinderblock", "frying_pan"] else 0.7
	contact_monitor = true
	max_contacts_reported = 4
	collision_layer = 16
	collision_mask = 1 | 4 | 8

	var col := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.09
	col.shape = sp
	add_child(col)

	var vis := PropMeshFactory.create_item_visual(item_id)
	add_child(vis)

	body_entered.connect(_on_body_entered)


func launch(velocity: Vector3) -> void:
	linear_velocity = velocity
	angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))


func _process(delta: float) -> void:
	_lifetime -= delta
	if _lifetime <= 0.0:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if _resolved:
		return
	var ttype := String(body.get_meta("target_type", ""))
	if ttype == "ragdoll":
		_resolved = true
		impacted.emit(item_id, attacker_seat, "ragdoll", -1, global_position, body)
		_lifetime = minf(_lifetime, 1.4)
	elif ttype == "opponent":
		var target_seat := int(body.get_meta("seat_index", -1))
		if target_seat != attacker_seat:
			_resolved = true
			impacted.emit(item_id, attacker_seat, "opponent", target_seat, global_position, body)
			_lifetime = minf(_lifetime, 1.0)
	elif ttype == "human_player" and attacker_seat != 0:
		_resolved = true
		impacted.emit(item_id, attacker_seat, "opponent", 0, global_position, body)
		_lifetime = minf(_lifetime, 0.4)
