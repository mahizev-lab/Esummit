## Menu.gd
## Main menu controller. Handles New Game / Continue / Settings flow.
extends Control

@onready var _new_game_btn:  Button = $VBox/NewGameBtn
@onready var _continue_btn:  Button = $VBox/ContinueBtn
@onready var _settings_btn:  Button = $VBox/SettingsBtn
@onready var _version_label: Label  = $VersionLabel

var _transition_rect: ColorRect = null

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	_new_game_btn.pressed.connect(_on_new_game)
	_continue_btn.pressed.connect(_on_continue)
	_settings_btn.pressed.connect(_on_settings)

	# Disable Continue if no save file exists
	var has_save := SaveSystem.load_game()
	_continue_btn.disabled = not has_save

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
	## Settings screen — wired in a later step.
	## For now, show a notification placeholder.
	EventBus.show_notification.emit("Settings coming soon!", 2.0)

# ─── Scene transition ────────────────────────────────────────────────
func _transition_to_game() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	await tween.finished
	get_tree().change_scene_to_file("res://scenes/Main.tscn")
