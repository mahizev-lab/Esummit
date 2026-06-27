## HUD.gd
## In-game overlay: altitude, health/stamina/oxygen bars, zone label,
## gear score, frostbite status, notification toasts, and the
## exhaustion/hypoxia/damage-flash overlays.
## Pure EventBus listener — holds no direct player reference.
extends Control

# ─── Node refs ───────────────────────────────────────────────────────
@onready var _altitude_label    : Label       = $TopBar/AltitudeLabel
@onready var _gear_label        : Label       = $TopBar/GearLabel
@onready var _health_bar        : ProgressBar = $StatusBars/HealthBarContainer/HealthBar
@onready var _stamina_bar       : ProgressBar = $StatusBars/StaminaBarContainer/StaminaBar
@onready var _oxygen_bar        : ProgressBar = $StatusBars/OxygenBarContainer/OxygenBar
@onready var _frostbite_label   : Label       = $StatusBars/FrostbiteLabel
@onready var _zone_label        : Label       = $TopBar/ZoneLabel
@onready var _notify_label      : Label       = $NotificationLabel
@onready var _notify_timer      : Timer       = $NotificationTimer
@onready var _touch_controls    : Control     = $TouchControls
@onready var _exhaust_overlay   : ColorRect   = $ExhaustionOverlay
@onready var _hypoxia_overlay   : ColorRect   = $HypoxiaOverlay
@onready var _damage_overlay    : ColorRect   = $DamageFlashOverlay

# ─── Cached style references (mutated instead of duplicated each frame)
var _hlt_fill : StyleBoxFlat = null
var _sta_fill : StyleBoxFlat = null
var _oxy_fill : StyleBoxFlat = null

# ─── Tweens ──────────────────────────────────────────────────────────
var _notify_tween   : Tween = null
var _exhaust_tween  : Tween = null
var _o2_pulse_tween : Tween = null
var _damage_tween   : Tween = null

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	_setup_bar_styles()
	_notify_label.modulate.a    = 0.0
	_exhaust_overlay.modulate.a = 0.0
	_hypoxia_overlay.modulate.a = 0.0
	_damage_overlay.modulate.a  = 0.0
	_frostbite_label.visible    = false
	_notify_timer.timeout.connect(_hide_notification)
	_connect_signals()

func _connect_signals() -> void:
	EventBus.health_changed.connect(_on_health_changed)
	EventBus.frostbite_changed.connect(_on_frostbite_changed)
	EventBus.damage_flash.connect(_on_damage_flash)
	EventBus.stamina_changed.connect(_on_stamina_changed)
	EventBus.stamina_depleted.connect(_on_stamina_depleted)
	EventBus.stamina_recovered.connect(_on_stamina_recovered)
	EventBus.oxygen_changed.connect(_on_oxygen_changed)
	EventBus.oxygen_depleted.connect(_on_oxygen_depleted)
	EventBus.altitude_changed.connect(_on_altitude_changed)
	EventBus.gear_score_changed.connect(_on_gear_changed)
	EventBus.show_notification.connect(_show_notification)
	EventBus.weather_changed.connect(_on_weather_changed)

# ─── Bar styles ──────────────────────────────────────────────────────
func _setup_bar_styles() -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.06, 0.10, 0.80)
	bg.set_corner_radius_all(4)

	# Health fill — green at full
	_hlt_fill = StyleBoxFlat.new()
	_hlt_fill.bg_color = Color(0.20, 0.85, 0.30)
	_hlt_fill.set_corner_radius_all(4)
	_health_bar.add_theme_stylebox_override("background", bg.duplicate())
	_health_bar.add_theme_stylebox_override("fill", _hlt_fill)

	# Stamina fill — green at full
	_sta_fill = StyleBoxFlat.new()
	_sta_fill.bg_color = Color(0.20, 0.85, 0.30)
	_sta_fill.set_corner_radius_all(4)
	_stamina_bar.add_theme_stylebox_override("background", bg.duplicate())
	_stamina_bar.add_theme_stylebox_override("fill", _sta_fill)

	# Oxygen fill — blue at full saturation
	_oxy_fill = StyleBoxFlat.new()
	_oxy_fill.bg_color = Color(0.20, 0.55, 0.95)
	_oxy_fill.set_corner_radius_all(4)
	_oxygen_bar.add_theme_stylebox_override("background", bg.duplicate())
	_oxygen_bar.add_theme_stylebox_override("fill", _oxy_fill)

# ─── Health ──────────────────────────────────────────────────────────
func _on_health_changed(current: float, maximum: float) -> void:
	_health_bar.max_value = maximum
	_health_bar.value     = current
	var pct := current / maximum
	# Green (1.0) → Yellow (0.5) → Red (0.0) — same language as stamina bar
	var col: Color
	if pct >= 0.50:
		col = Color(0.20, 0.85, 0.30).lerp(Color(0.95, 0.80, 0.10), (1.0 - pct) * 2.0)
	else:
		col = Color(0.95, 0.80, 0.10).lerp(Color(0.92, 0.10, 0.08), (0.5 - pct) * 2.0)
	_hlt_fill.bg_color = col

# ─── Frostbite ───────────────────────────────────────────────────────
func _on_frostbite_changed(stage: int) -> void:
	match stage:
		0:
			_frostbite_label.visible = false
		1:
			_frostbite_label.visible   = true
			_frostbite_label.text      = "❄ Mild Frostbite"
			_frostbite_label.modulate  = Color(0.55, 0.80, 1.0)
		2:
			_frostbite_label.visible   = true
			_frostbite_label.text      = "❄❄ Severe Frostbite!"
			_frostbite_label.modulate  = Color(0.30, 0.55, 1.0)

# ─── Damage flash ────────────────────────────────────────────────────
func _on_damage_flash(source: String) -> void:
	if _damage_tween:
		_damage_tween.kill()
	# Color: orange-red for fall, red for everything else
	_damage_overlay.color = Color(0.95, 0.45, 0.05) if source == "fall" else Color(0.90, 0.08, 0.08)
	_damage_overlay.modulate.a = 0.40
	_damage_tween = create_tween()
	_damage_tween.tween_property(_damage_overlay, "modulate:a", 0.0, 0.45)

# ─── Stamina ─────────────────────────────────────────────────────────
func _on_stamina_changed(current: float, maximum: float) -> void:
	_stamina_bar.max_value = maximum
	_stamina_bar.value     = current
	var pct := current / maximum
	var col: Color
	if pct >= 0.50:
		col = Color(0.20, 0.85, 0.30).lerp(Color(0.95, 0.80, 0.10), (1.0 - pct) * 2.0)
	else:
		col = Color(0.95, 0.80, 0.10).lerp(Color(0.92, 0.15, 0.10), (0.5 - pct) * 2.0)
	_sta_fill.bg_color = col

func _on_stamina_depleted() -> void:
	_show_notification("⚠  EXHAUSTED — Rest to recover  ⚠", 3.5)
	_notify_label.modulate = Color(1.0, 0.15, 0.10, 1.0)

	if _exhaust_tween:
		_exhaust_tween.kill()
	_exhaust_overlay.modulate.a = 0.30
	_exhaust_tween = create_tween().set_loops()
	_exhaust_tween.tween_property(_exhaust_overlay, "modulate:a", 0.04, 0.75)
	_exhaust_tween.tween_property(_exhaust_overlay, "modulate:a", 0.28, 0.75)

func _on_stamina_recovered() -> void:
	if _exhaust_tween:
		_exhaust_tween.kill()
		_exhaust_tween = null
	var tw := create_tween()
	tw.tween_property(_exhaust_overlay, "modulate:a", 0.0, 0.5)
	_show_notification("Stamina recovered.", 1.5)
	_notify_label.modulate = Color(0.7, 1.0, 0.7, 1.0)

# ─── Oxygen ──────────────────────────────────────────────────────────
func _on_oxygen_changed(current: float, maximum: float) -> void:
	_oxygen_bar.max_value = maximum
	_oxygen_bar.value     = current
	var pct := current / maximum

	# Blue (1.0) → Teal (0.5) → Orange (0.25) → Red (0.0)
	var col: Color
	if pct >= 0.50:
		col = Color(0.20, 0.55, 0.95).lerp(Color(0.20, 0.85, 0.80), (1.0 - pct) * 2.0)
	elif pct >= 0.25:
		col = Color(0.20, 0.85, 0.80).lerp(Color(0.95, 0.60, 0.10), (0.5 - pct) * 4.0)
	else:
		col = Color(0.95, 0.60, 0.10).lerp(Color(0.92, 0.10, 0.08), (0.25 - pct) * 4.0)
	_oxy_fill.bg_color = col

	# Hypoxia overlay — blue tint ramps from 0% at 20% O₂ to 30% at 0%
	var hypoxia_a := clampf((0.20 - pct) * 1.50, 0.0, 0.30)
	_hypoxia_overlay.modulate.a = hypoxia_a

	# Pulse bar below 10% O₂
	if pct < 0.10:
		if _o2_pulse_tween == null or not _o2_pulse_tween.is_running():
			_o2_pulse_tween = create_tween().set_loops()
			_o2_pulse_tween.tween_property(_oxygen_bar, "modulate:a", 0.25, 0.35)
			_o2_pulse_tween.tween_property(_oxygen_bar, "modulate:a", 1.0, 0.35)
	elif pct >= 0.10:
		if _o2_pulse_tween and _o2_pulse_tween.is_running():
			_o2_pulse_tween.kill()
			_o2_pulse_tween = null
			_oxygen_bar.modulate.a = 1.0

func _on_oxygen_depleted() -> void:
	_show_notification("⚠  NO OXYGEN — Use an O₂ tank!  ⚠", 5.0)
	_notify_label.modulate = Color(1.0, 0.45, 0.0, 1.0)

# ─── Altitude / Zone ─────────────────────────────────────────────────
func _on_altitude_changed(metres: float) -> void:
	_altitude_label.text = "%.0f m" % metres
	var zone := GameManager.current_zone
	_zone_label.text = _zone_name(zone)
	var zone_pct := float(zone) / 6.0
	_zone_label.modulate = Color(0.6, 0.85, 1.0).lerp(Color(1.0, 0.3, 0.2), zone_pct)

func _on_gear_changed(score: int) -> void:
	_gear_label.text = "⚙ %d" % score

func _on_weather_changed(weather_name: String) -> void:
	_show_notification("Weather: %s" % weather_name, 3.0)

# ─── Notification toast ──────────────────────────────────────────────
func _show_notification(message: String, duration: float) -> void:
	_notify_label.text     = message
	_notify_label.modulate = Color(1, 1, 1, 0)   # reset to white alpha-0
	if _notify_tween:
		_notify_tween.kill()
	_notify_tween = create_tween()
	_notify_tween.tween_property(_notify_label, "modulate:a", 1.0, 0.25)
	_notify_timer.start(duration)

func _hide_notification() -> void:
	if _notify_tween:
		_notify_tween.kill()
	_notify_tween = create_tween()
	_notify_tween.tween_property(_notify_label, "modulate:a", 0.0, 0.55)

# ─── Touch controls ──────────────────────────────────────────────────
func show_touch_controls(v: bool) -> void:
	_touch_controls.visible = v

# ─── Helpers ─────────────────────────────────────────────────────────
func _zone_name(zone: int) -> String:
	var names := ["Base Camp", "Camp 1", "Camp 2", "Camp 3",
				  "Camp 4", "Death Zone ⚠", "SUMMIT 🏔"]
	return names[clampi(zone, 0, names.size() - 1)]
