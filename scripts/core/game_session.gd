extends Node

## Autoload singleton holding persistent SaveManager, current match launch config,
## AudioServer bus routing (Master/SFX/Music/Voice), and SfxLibrary.

signal settings_changed

const AUDIO_BUSES := ["SFX", "Music", "Voice"]

var save_manager: SaveManager
var sfx: SfxLibrary

var launch_mode: int = GameState.Mode.STANDARD
var launch_ai_count: int = 1
var launch_starting_lives: int = 3
var launch_sandbox: bool = false


func _ready() -> void:
	save_manager = SaveManager.new()
	ensure_audio_buses()
	sfx = SfxLibrary.new()
	add_child(sfx)
	apply_audio_settings()


static func ensure_audio_buses() -> void:
	for bus_name in AUDIO_BUSES:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func apply_audio_settings() -> void:
	ensure_audio_buses()
	var master_vol := float(save_manager.settings.get("master_volume", 0.85))
	var sfx_vol := float(save_manager.settings.get("sfx_volume", 0.9))
	var music_vol := float(save_manager.settings.get("music_volume", 0.6))
	var voice_vol := float(save_manager.settings.get("voice_volume", sfx_vol))

	_apply_bus_volume("Master", master_vol)
	_apply_bus_volume("SFX", sfx_vol)
	_apply_bus_volume("Music", music_vol)
	_apply_bus_volume("Voice", voice_vol)
	settings_changed.emit()


static func _apply_bus_volume(bus_name: String, linear_vol: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, linear_vol <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(0.0001, linear_vol)))
