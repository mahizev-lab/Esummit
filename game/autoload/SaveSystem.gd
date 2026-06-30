## SaveSystem.gd
## Persists game progress using Godot's ConfigFile.
## Saves: checkpoint index, altitude, inventory, upgrades, stats.
extends Node

const SAVE_PATH := "user://save_data.cfg"

# ─── Save structure ──────────────────────────────────────────────────
var save_data := {
	"checkpoint_index": 0,
	"altitude_m":       5364.0,
	"gear_score":       0,
	"deaths":           0,
	"play_time_secs":   0.0,
	"inventory":        {},
	"upgrades":         [],
	"settings": {
		"sfx_volume":   1.0,
		"music_volume": 0.8,
		"touch_layout": "default",
	}
}

var _config := ConfigFile.new()

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	load_game()

# ─── Public API ──────────────────────────────────────────────────────
func save_game() -> void:
	# Pull live state from managers before writing
	save_data["altitude_m"]     = GameManager.player_altitude_m
	save_data["gear_score"]     = GameManager.gear_score
	save_data["deaths"]         = GameManager.deaths_this_run
	save_data["play_time_secs"] = GameManager.play_time_secs

	for section in save_data:
		if save_data[section] is Dictionary:
			for key in save_data[section]:
				_config.set_value(section, key, save_data[section][key])
		else:
			_config.set_value("game", section, save_data[section])

	var err := _config.save(SAVE_PATH)
	if err == OK:
		EventBus.game_saved.emit()
		EventBus.show_notification.emit("Progress saved.", 2.0)
	else:
		push_error("SaveSystem: failed to save – error %d" % err)

func load_game() -> bool:
	var err := _config.load(SAVE_PATH)
	if err != OK:
		return false  # No save file yet — first run

	save_data["checkpoint_index"] = _config.get_value("game", "checkpoint_index", 0)
	save_data["altitude_m"]       = _config.get_value("game", "altitude_m", 5364.0)
	save_data["gear_score"]       = _config.get_value("game", "gear_score", 0)
	save_data["deaths"]           = _config.get_value("game", "deaths", 0)
	save_data["play_time_secs"]   = _config.get_value("game", "play_time_secs", 0.0)

	# Inventory sub-section
	if _config.has_section("inventory"):
		for key in _config.get_section_keys("inventory"):
			save_data["inventory"][key] = _config.get_value("inventory", key)

	# Upgrades list stored as a serialised string
	save_data["upgrades"] = _config.get_value("game", "upgrades", [])

	# Settings
	if _config.has_section("settings"):
		for key in _config.get_section_keys("settings"):
			save_data["settings"][key] = _config.get_value("settings", key)

	EventBus.game_loaded.emit()
	return true

func delete_save() -> void:
	DirAccess.remove_absolute(SAVE_PATH)
	save_data = {
		"checkpoint_index": 0,
		"altitude_m": 5364.0,
		"gear_score": 0,
		"deaths": 0,
		"play_time_secs": 0.0,
		"inventory": {},
		"upgrades": [],
		"settings": {"sfx_volume": 1.0, "music_volume": 0.8, "touch_layout": "default"},
	}

func set_checkpoint(index: int) -> void:
	save_data["checkpoint_index"] = index

func get_checkpoint() -> int:
	return save_data.get("checkpoint_index", 0)

func set_inventory(inv: Dictionary) -> void:
	save_data["inventory"] = inv

func get_inventory() -> Dictionary:
	return save_data.get("inventory", {})

func set_upgrades(upgrades: Array) -> void:
	save_data["upgrades"] = upgrades

func get_upgrades() -> Array:
	return save_data.get("upgrades", [])

func get_setting(key: String, default: Variant = null) -> Variant:
	return save_data["settings"].get(key, default)

func set_setting(key: String, value: Variant) -> void:
	save_data["settings"][key] = value
