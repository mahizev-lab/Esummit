## HUD.gd
## In-game overlay: altitude, stamina bar, oxygen bar, gear score,
## notification toasts, and the touch control layer.
## Listens to EventBus — no direct player reference needed.
extends Control

# ─── Node refs ───────────────────────────────────────────────────────
@onready var _altitude_label:  Label      = $TopBar/AltitudeLabel
@onready var _gear_label:      Label      = $TopBar/GearLabel
@onready var _stamina_bar:     ProgressBar = $StatusBars/StaminaBar
@onready var _oxygen_bar:      ProgressBar = $StatusBars/OxygenBar
@onready var _zone_label:      Label      = $TopBar/ZoneLabel
@onready var _notify_label:    Label      = $NotificationLabel
@onready var _notify_timer:    Timer      = $NotificationTimer
@onready var _touch_controls:  Control    = $TouchControls

# Tween for notification fade
var _notify_tween: Tween = null

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	_connect_signals()
	_notify_label.modulate.a = 0.0
	_notify_timer.timeout.connect(_hide_notification)

func _connect_signals() -> void:
	EventBus.stamina_changed.connect(_on_stamina_changed)
	EventBus.oxygen_changed.connect(_on_oxygen_changed)
	EventBus.altitude_changed.connect(_on_altitude_changed)
	EventBus.gear_score_changed.connect(_on_gear_changed)
	EventBus.show_notification.connect(_show_notification)
	EventBus.weather_changed.connect(_on_weather_changed)

# ─── Signal handlers ─────────────────────────────────────────────────
func _on_stamina_changed(current: float, maximum: float) -> void:
	_stamina_bar.max_value = maximum
	_stamina_bar.value     = current
	# Colour shift: green → yellow → red
	var pct := current / maximum
	var col := Color.GREEN.lerp(Color.RED, 1.0 - pct)
	var style := _stamina_bar.get_theme_stylebox("fill").duplicate()
	if style is StyleBoxFlat:
		style.bg_color = col
		_stamina_bar.add_theme_stylebox_override("fill", style)

func _on_oxygen_changed(current: float, maximum: float) -> void:
	_oxygen_bar.max_value = maximum
	_oxygen_bar.value     = current
	var pct := current / maximum
	if pct < 0.25:
		var style := _oxygen_bar.get_theme_stylebox("fill").duplicate()
		if style is StyleBoxFlat:
			style.bg_color = Color.ORANGE_RED
			_oxygen_bar.add_theme_stylebox_override("fill", style)

func _on_altitude_changed(metres: float) -> void:
	_altitude_label.text = "%.0f m" % metres
	_zone_label.text     = _zone_name(GameManager.current_zone)

func _on_gear_changed(score: int) -> void:
	_gear_label.text = "⚙ %d" % score

func _on_weather_changed(weather_name: String) -> void:
	_show_notification("Weather: %s" % weather_name, 3.0)

# ─── Notification toast ──────────────────────────────────────────────
func _show_notification(message: String, duration: float) -> void:
	_notify_label.text = message
	if _notify_tween:
		_notify_tween.kill()
	_notify_tween = create_tween()
	_notify_tween.tween_property(_notify_label, "modulate:a", 1.0, 0.25)
	_notify_timer.start(duration)

func _hide_notification() -> void:
	if _notify_tween:
		_notify_tween.kill()
	_notify_tween = create_tween()
	_notify_tween.tween_property(_notify_label, "modulate:a", 0.0, 0.5)

# ─── Touch controls visibility ───────────────────────────────────────
func show_touch_controls(visible: bool) -> void:
	_touch_controls.visible = visible

# ─── Helpers ─────────────────────────────────────────────────────────
func _zone_name(zone: int) -> String:
	var names := ["Base Camp", "Camp 1", "Camp 2", "Camp 3",
				  "Camp 4", "Death Zone ⚠", "SUMMIT 🏔"]
	return names[clampi(zone, 0, names.size() - 1)]
