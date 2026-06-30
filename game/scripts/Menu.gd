## Menu.gd
## Main menu controller. Handles New Game / Continue / Settings flow.
extends Control

@onready var _new_game_btn:  Button = $VBox/NewGameBtn
@onready var _continue_btn:  Button = $VBox/ContinueBtn
@onready var _settings_btn:  Button = $VBox/SettingsBtn
@onready var _version_label: Label  = $VersionLabel

var _settings_scene := preload("res://ui/SettingsScreen.tscn")

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	_new_game_btn.pressed.connect(_on_new_game)
	_continue_btn.pressed.connect(_on_continue)
	_settings_btn.pressed.connect(_on_settings)

	# Enable Continue only if a save file exists
	var has_save := SaveSystem.load_game()
	_continue_btn.disabled = not has_save

	# Show saved stats on Continue button if save exists
	if has_save:
		var cp  := SaveSystem.get_checkpoint()
		var alt := SaveSystem.save_data.get("altitude_m", 5364.0)
		_continue_btn.text = "Continue Climb  (CP %d · %.0f m)" % [cp, alt]

	# Fade in
	modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, 0.8)

# ─── Button handlers ─────────────────────────────────────────────────
func _on_new_game() -> void:
	SaveSystem.delete_save()
	_transition_to_game()

func _on_continue() -> void:
	SaveSystem.load_game()
	_transition_to_game()

func _on_settings() -> void:
	if get_node_or_null("SettingsScreen") != null:
		return   # already open
	var settings := _settings_scene.instantiate()
	settings.name = "SettingsScreen"
	add_child(settings)
	settings.closed.connect(func(): settings.queue_free())

# ─── Scene transition ────────────────────────────────────────────────
func _transition_to_game() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	await tween.finished
	get_tree().change_scene_to_file("res://scenes/Main.tscn")
