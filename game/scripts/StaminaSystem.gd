## StaminaSystem.gd
## Child node of Player. Tracks stamina, handles drain/regen,
## and emits EventBus signals so the HUD can reflect the state.
## Stamina is reduced by jumping, climbing, using the ice axe, and wind.
## It regenerates when the player is resting on flat ground.
extends Node

# ─── Config ──────────────────────────────────────────────────────────
@export var max_stamina:        float = 100.0
@export var regen_rate:         float = 20.0   # per second at base camp
@export var regen_delay:        float = 1.5    # seconds of rest before regen starts
@export var exhausted_penalty:  float = 3.0    # seconds unable to climb when 0

# Drain rates (per second) for sustained actions
const DRAIN_CLIMBING := 15.0
const DRAIN_WIND_MILD:= 4.0
const DRAIN_WIND_HEAVY:=10.0

# ─── State ───────────────────────────────────────────────────────────
var current: float = 100.0
var is_exhausted := false

var _regen_cooldown := 0.0
var _exhausted_timer := 0.0

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	current = max_stamina
	EventBus.stamina_changed.emit(current, max_stamina)

func _process(delta: float) -> void:
	if is_exhausted:
		_exhausted_timer -= delta
		if _exhausted_timer <= 0.0:
			is_exhausted = false
			EventBus.stamina_recovered.emit()
		return

	# Regen cooldown
	if _regen_cooldown > 0.0:
		_regen_cooldown -= delta
		return

	# Regen — multiplied by GameManager's altitude factor
	var mult := GameManager.get_stamina_regen_multiplier()
	current   = minf(current + regen_rate * mult * delta, max_stamina)
	EventBus.stamina_changed.emit(current, max_stamina)

# ─── Public API ──────────────────────────────────────────────────────
func drain(amount: float) -> void:
	if is_exhausted:
		return
	current = maxf(current - amount, 0.0)
	_regen_cooldown = regen_delay
	EventBus.stamina_changed.emit(current, max_stamina)
	if current <= 0.0:
		_trigger_exhaustion()

func drain_per_second(amount_per_sec: float, delta: float) -> void:
	drain(amount_per_sec * delta)

func restore(amount: float) -> void:
	current = minf(current + amount, max_stamina)
	EventBus.stamina_changed.emit(current, max_stamina)

func restore_full() -> void:
	current = max_stamina
	is_exhausted = false
	EventBus.stamina_changed.emit(current, max_stamina)

func apply_upgrade(extra_max: float, regen_bonus: float) -> void:
	max_stamina += extra_max
	regen_rate  += regen_bonus
	current      = minf(current, max_stamina)
	EventBus.stamina_changed.emit(current, max_stamina)

# ─── Internal ────────────────────────────────────────────────────────
func _trigger_exhaustion() -> void:
	is_exhausted     = true
	_exhausted_timer = exhausted_penalty
	EventBus.stamina_depleted.emit()
	EventBus.show_notification.emit("Exhausted! Rest to recover.", 2.5)
