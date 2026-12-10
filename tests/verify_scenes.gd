extends SceneTree

## Headless scene smoke test: loads MainMenu, StoreScreen, and GameRoom to verify zero parse/runtime errors.

func _init() -> void:
	for path in ["res://scenes/main_menu.tscn", "res://scenes/store_screen.tscn", "res://scenes/game_room.tscn"]:
		var packed := load(path) as PackedScene
		if packed == null:
			printerr("FAILED TO LOAD SCENE: ", path)
			quit(1)
			return
		var inst := packed.instantiate()
		if inst == null:
			printerr("FAILED TO INSTANTIATE SCENE: ", path)
			quit(1)
			return
		inst.free()
		print("Verified scene: ", path)
	print("ALL SCENES VERIFIED!")
	quit(0)
