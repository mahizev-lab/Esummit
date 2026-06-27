## StaminaSystem.gd
## Child node of Player. Tracks stamina, handles drain/regen,
## and emits EventBus signals so the HUD can reflect the state.
## Stamina is reduced by running, jumping, climbing, wall-sliding,
## and using the ice axe. It regenerates during rest at altitude-
## reduced rates (GameManager supplies the multiplier per zone).
extends Node

# ─── Export tuning ───────────────────────────────────────────────────
@export var max_stamina:       float = 100.0
@export var regen_rate:        float = 20.0   # per second at Base Camp
@export var regen_delay:       float = 1.5    # rest seconds before regen starts
@export var exhausted_penalty: float = 3.0    # seconds unable to act when at 0

# ─── State ───────────────────────────────────────────────────────────
var current:      float = 100.0
var is_exhausted: bool  = false

var _regen_cooldown:   float = 0.0
var _exhausted_timer:  float = 0.0
var _low_warned:       bool  = false   # one-shot gate for 20% warning

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	current = max_stamina
	EventBus.stamina_changed.emit(current, max_stamina)

func _process(delta: float) -> void:
	if is_exhausted:
		_exhausted_timer -= delta
		if _exhausted_timer <= 0.0:
			is_exhausted = false
			_regen_cooldown = 0.0
			EventBus.stamina_recovered.emit()
		return

	if _regen_cooldown > 0.0:
		_regen_cooldown -= delta
		return

	# Regen — altitude factor from GameManager (lower at high altitude)
	var mult := GameManager.get_stamina_regen_multiplier()
	var new_val := minf(current + regen_rate * mult * delta, max_stamina)
	if new_val != current:
		current = new_val
		EventBus.stamina_changed.emit(current, max_stamina)
		# Clear low-stamina warning once recovered above 30%
		if current > max_stamina * 0.30:
			_low_warned = false

# ─── Public API ──────────────────────────────────────────────────────
func drain(amount: float) -> void:
	if is_exhausted:
		return
	current         = maxf(current - amount, 0.0)
	_regen_cooldown = regen_delay
	EventBus.stamina_changed.emit(current, max_stamina)
	_check_thresholds()

func drain_per_second(amount_per_sec: float, delta: float) -> void:
	drain(amount_per_sec * delta)

func restore(amount: float) -> void:
	current = minf(current + amount, max_stamina)
	EventBus.stamina_changed.emit(current, max_stamina)
	if current > max_stamina * 0.30:
		_low_warned = false

func restore_full() -> void:
	current      = max_stamina
	is_exhausted = false
	_low_warned  = false
	EventBus.stamina_changed.emit(current, max_stamina)

func apply_upgrade(extra_max: float, regen_bonus: float) -> void:
	max_stamina += extra_max
	regen_rate  += regen_bonus
	current      = minf(current, max_stamina)
	EventBus.stamina_changed.emit(current, max_stamina)

# ─── Internals ───────────────────────────────────────────────────────
func _check_thresholds() -> void:
	if current <= 0.0:
		_trigger_exhaustion()
	elif current <= max_stamina * 0.20 and not _low_warned:
		_low_warned = true
		EventBus.show_notification.emit("Stamina low — rest to recover!", 2.0)

func _trigger_exhaustion() -> void:
	is_exhausted     = true
	_exhausted_timer = exhausted_penalty
	# HUD._on_stamina_depleted shows the toast with proper red styling;
	# do NOT emit show_notification here — it would fire synchronously after
	# stamina_depleted and immediately overwrite the HUD's coloured toast.
	EventBus.stamina_depleted.emit()
