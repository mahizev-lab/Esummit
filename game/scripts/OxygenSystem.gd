## OxygenSystem.gd
## Child node of Player. Tracks blood-oxygen saturation (0–100).
## Altitude and activity drain O₂; O₂ tanks in inventory restore it.
## When depleted, a 20-second countdown begins before the player dies
## — giving time to use a tank. Low O₂ also applies a speed penalty.
extends Node

# ─── Config ──────────────────────────────────────────────────────────
@export var max_oxygen:           float = 100.0
@export var base_drain_per_sec:   float = 2.0    # idle at Base Camp
@export var tank_restore_amount:  float = 40.0   # per O₂ canister

## Seconds at zero oxygen before the player dies.
const HYPOXIA_DEATH_DELAY := 20.0
## How often the "use a tank!" warning fires while at zero.
const HYPOXIA_NOTIFY_INTERVAL := 5.0
## Fraction below which the speed-penalty flag activates.
const LOW_OXYGEN_THRESHOLD := 0.20

# ─── State ───────────────────────────────────────────────────────────
var current:       float = 100.0
## True when oxygen < 20% — Player.gd uses this for speed penalty.
var is_low_oxygen: bool  = false

var _is_depleted:         bool  = false   # one-shot gate for oxygen_depleted signal
var _hypoxia_death_timer: float = 0.0    # accumulates while at zero
var _hypoxia_notify_timer:float = 0.0    # countdown to next warning message

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	current = max_oxygen
	EventBus.oxygen_changed.emit(current, max_oxygen)

func _process(delta: float) -> void:
	_drain_oxygen(delta)
	_check_hypoxia(delta)

# ─── Internal drain + depletion ──────────────────────────────────────
func _drain_oxygen(delta: float) -> void:
	var zone_mult := GameManager.get_o2_drain_multiplier()
	var new_val   := maxf(current - base_drain_per_sec * zone_mult * delta, 0.0)
	if new_val == current:
		return
	current        = new_val
	is_low_oxygen  = current < max_oxygen * LOW_OXYGEN_THRESHOLD
	EventBus.oxygen_changed.emit(current, max_oxygen)

	# One-shot depletion signal on the 100→0 crossing
	if current <= 0.0 and not _is_depleted:
		_is_depleted = true
		EventBus.oxygen_depleted.emit()
	elif current > 0.0:
		_is_depleted = false

func _check_hypoxia(delta: float) -> void:
	if current > 0.0:
		# Reset both timers the moment oxygen is restored
		_hypoxia_death_timer  = 0.0
		_hypoxia_notify_timer = 0.0
		return

	# Accumulate death countdown
	_hypoxia_death_timer  += delta
	_hypoxia_notify_timer += delta

	# Periodic warning
	if _hypoxia_notify_timer >= HYPOXIA_NOTIFY_INTERVAL:
		_hypoxia_notify_timer = 0.0
		var secs_left := int(HYPOXIA_DEATH_DELAY - _hypoxia_death_timer)
		EventBus.show_notification.emit(
			"⚠ Hypoxia! %d s before collapse!" % maxi(secs_left, 0), 4.0)

	# Kill after full delay — route through HealthSystem so death is authoritative.
	if _hypoxia_death_timer >= HYPOXIA_DEATH_DELAY:
		var parent := get_parent()
		var hp: Node = parent.get_node_or_null("HealthSystem")
		if hp != null:
			hp.take_damage(9999.0, "hypoxia")   # lethal dose; HealthSystem emits player_died
		else:
			# HealthSystem missing — emit parity signals before player_died so HUD
			# and any health listener see a consistent terminal state.
			push_error("OxygenSystem: HealthSystem child not found on Player — check Player.tscn!")
			EventBus.health_depleted.emit()
			EventBus.player_died.emit()

# ─── Public API ──────────────────────────────────────────────────────
func use_tank() -> bool:
	var inv: Node = get_parent().get_node_or_null("Inventory")
	if inv == null or not inv.has_item("o2_tank"):
		EventBus.show_notification.emit("No O₂ tanks left!", 2.0)
		return false
	inv.remove_item("o2_tank", 1)
	var tanks_left := inv.get_quantity("o2_tank")
	current        = minf(current + tank_restore_amount, max_oxygen)
	is_low_oxygen  = current < max_oxygen * LOW_OXYGEN_THRESHOLD
	EventBus.oxygen_changed.emit(current, max_oxygen)
	EventBus.oxygen_tank_used.emit(tanks_left)
	EventBus.show_notification.emit("O₂ restored. (%d tanks left)" % tanks_left, 2.0)
	return true

func restore(amount: float) -> void:
	current       = minf(current + amount, max_oxygen)
	is_low_oxygen = current < max_oxygen * LOW_OXYGEN_THRESHOLD
	EventBus.oxygen_changed.emit(current, max_oxygen)

func restore_full() -> void:
	current       = max_oxygen
	is_low_oxygen = false
	EventBus.oxygen_changed.emit(current, max_oxygen)

func apply_upgrade(extra_max: float, drain_reduction: float) -> void:
	max_oxygen        += extra_max
	base_drain_per_sec = maxf(base_drain_per_sec - drain_reduction, 0.5)
	EventBus.oxygen_changed.emit(current, max_oxygen)
