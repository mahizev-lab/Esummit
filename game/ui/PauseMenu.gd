## PauseMenu.gd
## Pause overlay. Exposes resume / open-inventory / save / quit signals.
extends Control

signal resume_pressed
signal quit_pressed

@onready var _resume_btn:    Button = $Panel/VBox/ResumeButton
@onready var _inventory_btn: Button = $Panel/VBox/InventoryButton
@onready var _save_btn:      Button = $Panel/VBox/SaveButton
@onready var _quit_btn:      Button = $Panel/VBox/QuitButton
@onready var _gear_label:    Label  = $Panel/VBox/GearLabel
@onready var _alt_label:     Label  = $Panel/VBox/AltLabel

func _ready() -> void:
	_resume_btn.pressed.connect(func(): resume_pressed.emit())
	_inventory_btn.pressed.connect(_open_inventory)
	_save_btn.pressed.connect(_manual_save)
	_quit_btn.pressed.connect(func(): quit_pressed.emit())
	EventBus.gear_score_changed.connect(_refresh_stats)
	EventBus.altitude_changed.connect(_refresh_altitude)

func _refresh_stats(score: int) -> void:
	_gear_label.text = "Gear Score: %d" % score

func _refresh_altitude(metres: float) -> void:
	_alt_label.text = "Altitude: %.0f m" % metres

func _open_inventory() -> void:
	EventBus.inventory_opened.emit()

func _manual_save() -> void:
	SaveSystem.save_game()
