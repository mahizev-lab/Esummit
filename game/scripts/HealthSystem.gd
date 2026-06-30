## HealthSystem.gd
## Child node of Player. Authoritative health pool.
##
## Damage sources:
##   "fall"    — hard landing detected by Player.gd via take_fall_damage()
##   "cold"    — passive cold exposure in high-altitude zones (ticks per frame)
##   "hypoxia" — lethal dose from OxygenSystem when the 20 s countdown expires
##
## Frostbite: accumulated cold-exposure time advances through three stages
##   (none → mild → severe), adding speed penalties and stamina-drain multipliers
##   read by Player.gd each physics frame. Thaws slowly in safe zones and
##   partially resets on checkpoint respawn.
##
## Death: _die() is the single choke-point — it emits health_depleted then
##   player_died.  EventBus.player_died also stops further processing so that
##   any external die() call (e.g. falling off the map) halts this system too.
extends Node

# ─── Export tuning ───────────────────────────────────────────────────
@export var max_health:            float = 100.0
## Vertical impact speed (px/s) below which no fall damage is applied.
@export var fall_damage_threshold: float = 600.0
## HP lost at exactly 2× the threshold (1200 px/s); scales linearly above threshold.
@export var fall_damage_scale:     float = 80.0

# ─── Frostbite thresholds (cumulative cold-exposure seconds) ──────────
const FROSTBITE_MILD_TIME:   float = 60.0
const FROSTBITE_SEVERE_TIME: float = 180.0

## Cold damage rate (HP/s) indexed by GameManager.Zone enum value.
## [BASE_CAMP=0, CAMP_1=1, CAMP_2=2, CAMP_3=3, CAMP_4=4, DEATH_ZONE=5, SUMMIT=6]
const ZONE_COLD_RATE: Array[float] = [0.0, 0.0, 0.0, 0.3, 0.8, 2.0, 3.0]

# ─── State ───────────────────────────────────────────────────────────
var current:         float = 100.0
## Current frostbite stage: 0 = none, 1 = mild (−10% speed),
## 2 = severe (−25% speed, +20% stamina drain). Read by Player.gd.
var frostbite_stage: int   = 0

var _cold_exposure_time: float = 0.0
var _in_blizzard:        bool  = false
var _is_dead:            bool  = false

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	current = max_health
	EventBus.health_changed.emit(current, max_health)
	EventBus.blizzard_started.connect(func(): _in_blizzard = true)
	EventBus.blizzard_ended.connect(func():   _in_blizzard = false)
	EventBus.player_respawned.connect(_on_respawned)
	# Halt cold ticking regardless of which system triggers death.
	EventBus.player_died.connect(func(): _is_dead = true)

func _process(delta: float) -> void:
	if _is_dead:
		return
	# No damage ticking once the summit has been reached.
	if GameManager.current_state == GameManager.GameState.SUMMIT:
		return
	_apply_cold(delta)

# ─── Cold exposure & frostbite ───────────────────────────────────────
func _apply_cold(delta: float) -> void:
	var zone_idx := clampi(int(GameManager.current_zone), 0, ZONE_COLD_RATE.size() - 1)
	var rate     := ZONE_COLD_RATE[zone_idx]
	if _in_blizzard:
		rate *= 2.0

	if rate > 0.0:
		_cold_exposure_time += delta
		take_damage(rate * delta, "cold")   # no flash for continuous cold ticks
	else:
		# Thaw at half-speed in safe zones.
		_cold_exposure_time = maxf(_cold_exposure_time - delta * 0.5, 0.0)

	_update_frostbite()

func _update_frostbite() -> void:
	var new_stage: int
	if _cold_exposure_time >= FROSTBITE_SEVERE_TIME:
		new_stage = 2
	elif _cold_exposure_time >= FROSTBITE_MILD_TIME:
		new_stage = 1
	else:
		new_stage = 0

	if new_stage == frostbite_stage:
		return
	frostbite_stage = new_stage
	EventBus.frostbite_changed.emit(frostbite_stage)
	match frostbite_stage:
		1: EventBus.show_notification.emit("❄ Mild frostbite — warmth needed!", 3.5)
		2: EventBus.show_notification.emit("❄❄ Severe frostbite! Find shelter!", 4.5)
		0: EventBus.show_notification.emit("Frostbite receding.", 2.0)

# ─── Public API ──────────────────────────────────────────────────────
## Apply damage from any source.  "cold" skips the screen-flash to avoid
## spamming the overlay every frame; all other sources trigger a flash.
func take_damage(amount: float, source: String = "") -> void:
	if _is_dead or amount <= 0.0:
		return
	current = maxf(current - amount, 0.0)
	EventBus.health_changed.emit(current, max_health)
	if source != "cold":
		EventBus.damage_flash.emit(source)
	if current <= 0.0:
		_die()

## Call this from Player.gd each time the player lands.
## impact_speed is the downward velocity (px/s) recorded before move_and_slide().
func take_fall_damage(impact_speed: float) -> void:
	if impact_speed <= fall_damage_threshold:
		return
	var ratio := (impact_speed - fall_damage_threshold) / fall_damage_threshold
	var dmg   := clampf(ratio * fall_damage_scale, 0.0, max_health)
	EventBus.show_notification.emit("💥 Hard landing! −%.0f HP" % dmg, 2.5)
	take_damage(dmg, "fall")

func heal(amount: float) -> void:
	if _is_dead:
		return
	current = minf(current + amount, max_health)
	EventBus.health_changed.emit(current, max_health)

func heal_full() -> void:
	current  = max_health
	_is_dead = false
	EventBus.health_changed.emit(current, max_health)

func apply_upgrade(extra_max: float) -> void:
	max_health += extra_max
	current     = minf(current, max_health)
	EventBus.health_changed.emit(current, max_health)

# ─── Internals ───────────────────────────────────────────────────────
func _die() -> void:
	if _is_dead:
		return
	_is_dead = true
	EventBus.health_depleted.emit()
	EventBus.screen_shake.emit(1.0, 0.50)
	AudioManager.play_event("death")
	EventBus.player_died.emit()

func _on_respawned(_cp_index: int) -> void:
	_is_dead = false
	current  = max_health
	# Partial frostbite recovery at checkpoint — burn off half a mild stage.
	_cold_exposure_time = maxf(_cold_exposure_time - FROSTBITE_MILD_TIME * 0.5, 0.0)
	_update_frostbite()
	EventBus.health_changed.emit(current, max_health)
