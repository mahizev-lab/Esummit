## WeatherSystem.gd
## Dynamic weather controller for Everest: Summit 8849.
## Cycles through Clear → Cloudy → Snowfall → Blizzard states.
## Higher altitude = faster blizzard probability, stronger wind.
extends Node2D

# ─── Enums ───────────────────────────────────────────────────────────
enum WeatherState { CLEAR, CLOUDY, SNOWFALL, BLIZZARD }

# ─── Config ──────────────────────────────────────────────────────────
@export var min_cycle_secs: float = 20.0
@export var max_cycle_secs: float = 60.0
@export var transition_secs: float = 8.0
@export var base_wind_strength: float = 0.0   # -1..1, negative = left

# Probability weights by altitude zone [CLEAR, CLOUDY, SNOWFALL, BLIZZARD]
const ZONE_WEATHER_WEIGHTS := {
	GameManager.Zone.BASE_CAMP:  [0.60, 0.25, 0.10, 0.05],
	GameManager.Zone.CAMP_1:     [0.40, 0.30, 0.20, 0.10],
	GameManager.Zone.CAMP_2:     [0.25, 0.30, 0.30, 0.15],
	GameManager.Zone.CAMP_3:     [0.15, 0.25, 0.35, 0.25],
	GameManager.Zone.CAMP_4:     [0.10, 0.20, 0.30, 0.40],
	GameManager.Zone.DEATH_ZONE: [0.05, 0.10, 0.25, 0.60],
	GameManager.Zone.SUMMIT:     [0.02, 0.08, 0.20, 0.70],
}

# ─── State ───────────────────────────────────────────────────────────
var current_weather: WeatherState = WeatherState.CLEAR
var _wind_strength: float = 0.0   # -1..1
var _target_wind:   float = 0.0
var _transitioning  := false

# ─── Node refs ───────────────────────────────────────────────────────
@onready var _snow_particles:     GPUParticles2D = $SnowParticles
@onready var _blizzard_particles: GPUParticles2D = $BlizzardParticles
@onready var _cycle_timer:        Timer          = $WeatherTimer
@onready var _transition_timer:   Timer          = $TransitionTimer
@onready var _fog:                ColorRect      = $FogOverlay

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	_cycle_timer.timeout.connect(_start_weather_cycle)
	_transition_timer.timeout.connect(_finish_transition)
	_randomise_cycle_time()

func _process(delta: float) -> void:
	_smooth_wind(delta)
	_update_particle_positions()

# ─── Public API ──────────────────────────────────────────────────────
func get_wind_push_x() -> float:
	return _wind_strength

# ─── Weather cycle ───────────────────────────────────────────────────
func _start_weather_cycle() -> void:
	var new_weather := _pick_weather()
	if new_weather == current_weather:
		_randomise_cycle_time()
		return
	_transition_to(new_weather)

func _pick_weather() -> WeatherState:
	var zone    := GameManager.current_zone
	var weights: Array = ZONE_WEATHER_WEIGHTS.get(zone, [0.25, 0.25, 0.25, 0.25])
	var roll    := randf()
	var cumulative := 0.0
	for i in weights.size():
		cumulative += weights[i]
		if roll < cumulative:
			return i as WeatherState
	return WeatherState.BLIZZARD

func _transition_to(new_weather: WeatherState) -> void:
	_transitioning = true
	_transition_timer.start(transition_secs)
	var old_name := _weather_name(current_weather)
	var new_name := _weather_name(new_weather)
	current_weather = new_weather
	_apply_weather_effects()
	EventBus.weather_changed.emit(new_name)
	EventBus.show_notification.emit("Weather: %s → %s" % [old_name, new_name], 4.0)
	if new_weather == WeatherState.BLIZZARD:
		EventBus.blizzard_started.emit()
	elif new_weather != WeatherState.BLIZZARD:
		EventBus.blizzard_ended.emit()

func _finish_transition() -> void:
	_transitioning = false
	_randomise_cycle_time()

func _apply_weather_effects() -> void:
	match current_weather:
		WeatherState.CLEAR:
			_snow_particles.emitting     = false
			_blizzard_particles.emitting = false
			_target_wind = 0.0
			_fade_fog(0.0)
		WeatherState.CLOUDY:
			_snow_particles.emitting     = false
			_blizzard_particles.emitting = false
			_target_wind = randf_range(-0.1, 0.1)
			_fade_fog(0.08)
		WeatherState.SNOWFALL:
			_snow_particles.emitting     = true
			_blizzard_particles.emitting = false
			_target_wind = randf_range(-0.3, 0.3)
			_fade_fog(0.18)
			_set_snow_direction(_target_wind)
		WeatherState.BLIZZARD:
			_snow_particles.emitting     = false
			_blizzard_particles.emitting = true
			_target_wind = randf_range(-1.0, 1.0)
			if abs(_target_wind) < 0.5:
				_target_wind = sign(_target_wind) * 0.5
			_fade_fog(0.35)
			_set_blizzard_direction(_target_wind)

# ─── Particles ───────────────────────────────────────────────────────
func _set_snow_direction(wind: float) -> void:
	# Adjust velocity in ProcessMaterial — simplified version
	pass   # Fully wired when GPUParticles2D materials are authored in editor

func _set_blizzard_direction(wind: float) -> void:
	pass

func _update_particle_positions() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var pos := cam.get_screen_center_position()
	_snow_particles.global_position     = pos + Vector2(0, -600)
	_blizzard_particles.global_position = pos + Vector2(0, -600)
	_fog.set_anchors_preset(Control.PRESET_FULL_RECT) if _fog is Control else null

# ─── Wind ────────────────────────────────────────────────────────────
func _smooth_wind(delta: float) -> void:
	_wind_strength = move_toward(_wind_strength, _target_wind, 0.5 * delta)
	EventBus.wind_strength_changed.emit(_wind_strength)
	AudioManager.set_wind_intensity(abs(_wind_strength))

# ─── Fog ─────────────────────────────────────────────────────────────
func _fade_fog(target_alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(_fog, "color:a", target_alpha, transition_secs * 0.5)

# ─── Helpers ─────────────────────────────────────────────────────────
func _randomise_cycle_time() -> void:
	_cycle_timer.wait_time = randf_range(min_cycle_secs, max_cycle_secs)
	_cycle_timer.start()

func _weather_name(w: WeatherState) -> String:
	return ["Clear", "Cloudy", "Snowfall", "Blizzard"][w]
