extends Node

## Autoload singleton holding persistent SaveManager, current match launch config, and SfxLibrary.

var save_manager: SaveManager
var sfx: SfxLibrary

var launch_mode: int = GameState.Mode.STANDARD
var launch_ai_count: int = 1
var launch_starting_lives: int = 3


func _ready() -> void:
	save_manager = SaveManager.new()
	sfx = SfxLibrary.new()
	add_child(sfx)
	apply_audio_settings()


func apply_audio_settings() -> void:
	var master_vol := float(save_manager.settings.get("master_volume", 0.85))
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, master_vol)))
