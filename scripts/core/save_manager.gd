class_name SaveManager
extends RefCounted

## Persistent save data for Rope Coins, Black Market unlocks, Endless records, and user settings.
## Stored as JSON at user://save_data.json (or a custom path for headless testing).

const DEFAULT_SAVE_PATH := "user://save_data.json"

var save_path: String = DEFAULT_SAVE_PATH
var in_memory_only: bool = false
var unlock_all_override: bool = false
var rope_coins: int = 0
var unlocked_items: Array[String] = []
var endless_best_round: int = 0
var endless_best_streak: int = 0
var settings: Dictionary = {
	"mouse_sensitivity": 0.0025,
	"fov": 72.0,
	"master_volume": 0.85,
	"sfx_volume": 0.9,
	"music_volume": 0.6,
	"retro_shader": true,
	"blood_enabled": true,
	"dev_tools_enabled": false,
}


func _init(p_path: String = DEFAULT_SAVE_PATH, p_in_memory_only: bool = false) -> void:
	save_path = p_path
	in_memory_only = p_in_memory_only
	if not in_memory_only:
		load_data()


static func create_sandbox(base_settings: Dictionary = {}) -> SaveManager:
	var sm := SaveManager.new("", true)
	sm.unlock_all_override = true
	for k in base_settings.keys():
		sm.settings[k] = base_settings[k]
	return sm


func load_data() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	rope_coins = int(data.get("rope_coins", 0))
	endless_best_round = int(data.get("endless_best_round", 0))
	endless_best_streak = int(data.get("endless_best_streak", 0))
	unlocked_items.clear()
	for id in data.get("unlocked_items", []):
		unlocked_items.append(String(id))
	var saved_settings: Dictionary = data.get("settings", {})
	for k in saved_settings.keys():
		settings[k] = saved_settings[k]


func save_data() -> void:
	if in_memory_only or save_path.is_empty():
		return
	var payload := {
		"rope_coins": rope_coins,
		"unlocked_items": unlocked_items,
		"endless_best_round": endless_best_round,
		"endless_best_streak": endless_best_streak,
		"settings": settings,
	}
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()


func add_coins(amount: int) -> void:
	rope_coins = maxi(0, rope_coins + amount)
	save_data()


func is_unlocked(item_id: String) -> bool:
	var item := ItemCatalog.get_item(item_id)
	if item.is_empty():
		return false
	if unlock_all_override or item.get("starter", false):
		return true
	return unlocked_items.has(item_id)


func can_purchase(item_id: String) -> bool:
	var item := ItemCatalog.get_item(item_id)
	if item.is_empty() or is_unlocked(item_id):
		return false
	return rope_coins >= int(item.get("cost", 999999))


func purchase_item(item_id: String) -> bool:
	if not can_purchase(item_id):
		return false
	var cost := int(ItemCatalog.get_item(item_id).get("cost", 0))
	rope_coins -= cost
	unlocked_items.append(item_id)
	save_data()
	return true


func get_unlocked_abilities() -> Array[String]:
	var out: Array[String] = []
	for id in ItemCatalog.get_all_ids(ItemCatalog.Kind.ABILITY):
		if is_unlocked(id):
			out.append(id)
	return out


func get_unlocked_tactical_throwables() -> Array[String]:
	var out: Array[String] = []
	for id in ItemCatalog.get_all_ids(ItemCatalog.Kind.THROWABLE):
		var item := ItemCatalog.get_item(id)
		if not item.get("unlimited", false) and is_unlocked(id):
			out.append(id)
	return out


func record_endless_run(round_reached: int, best_streak: int) -> void:
	var changed := false
	if round_reached > endless_best_round:
		endless_best_round = round_reached
		changed = true
	if best_streak > endless_best_streak:
		endless_best_streak = best_streak
		changed = true
	if changed:
		save_data()
