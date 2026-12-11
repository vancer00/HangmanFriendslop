class_name LocalMatchDriver
extends RefCounted

## Solo match driver wrapping MatchController.
## Phase 2 will add NetworkMatchDriver with the exact same public interface over ENet RPCs.

var controller: MatchController


func _init(save_manager: SaveManager = null) -> void:
	controller = MatchController.new(save_manager)


func start_match(mode: int, ai_count: int = 1, starting_lives: int = 3, local_seat_index: int = 0) -> void:
	controller.start_match(mode, ai_count, starting_lives, local_seat_index)


func get_local_seat_index() -> int:
	return controller.local_seat_index


func start_next_round() -> void:
	controller.start_next_round()


func tick(delta: float) -> void:
	controller.tick(delta)


func submit_command(cmd: Dictionary) -> Dictionary:
	return controller.dispatch(cmd)


func get_state() -> GameState:
	return controller.state
