## OxygenSystem.gd
## Child node of Player. Tracks blood-oxygen saturation.
## Altitude and activity drain O2; O2 tanks in inventory restore it.
## When depleted the player takes progressive HP damage → death.
extends Node

# ─── Config ──────────────────────────────────────────────────────────
@export var max_oxygen:          float = 100.0
@export var base_drain_per_sec:  float = 2.0    # at base camp, idle
@export var tank_restore_amount: float = 40.0   # per O2 canister used

# Damage ticks when oxygen == 0
@export var hypoxia_damage_per_sec: float = 8.0
@export var hypoxia_notify_interval: float = 5.0

# ─── State ───────────────────────────────────────────────────────────
var current: float = 100.0
var _is_depleted := false          # one-shot gate for oxygen_depleted signal
var _hypoxia_notify_timer := 0.0

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	current = max_oxygen
	EventBus.oxygen_changed.emit(current, max_oxygen)

func _process(delta: float) -> void:
	_drain_oxygen(delta)
	_check_hypoxia(delta)

# ─── Internal ────────────────────────────────────────────────────────
func _drain_oxygen(delta: float) -> void:
	var zone_mult := GameManager.get_o2_drain_multiplier()
	var drain     := base_drain_per_sec * zone_mult * delta
	current        = maxf(current - drain, 0.0)
	EventBus.oxygen_changed.emit(current, max_oxygen)
	# Emit depletion signal only once on the transition to zero (one-shot gate).
	if current <= 0.0 and not _is_depleted:
		_is_depleted = true
		EventBus.oxygen_depleted.emit()
	elif current > 0.0:
		_is_depleted = false

func _check_hypoxia(delta: float) -> void:
	if current > 0.0:
		_hypoxia_notify_timer = 0.0
		return
	# Low-oxygen damage
	var parent := get_parent()
	if parent.has_method("die"):
		_hypoxia_notify_timer += delta
		if _hypoxia_notify_timer >= hypoxia_notify_interval:
			_hypoxia_notify_timer = 0.0
			EventBus.show_notification.emit("⚠ Hypoxia! Use an O₂ tank!", 3.0)
		# Progressive damage — at this stage just kills after prolonged exposure
		# Full health system added in Step 5
		if current <= 0.0 and _hypoxia_notify_timer <= 0.0:
			parent.die()

# ─── Public API ──────────────────────────────────────────────────────
func use_tank() -> bool:
	## Returns false if no tanks in inventory.
	var inv: Node = get_parent().get_node_or_null("Inventory")
	if inv == null or not inv.has_item("o2_tank"):
		EventBus.show_notification.emit("No O₂ tanks left!", 2.0)
		return false
	inv.remove_item("o2_tank", 1)
	var tanks_left := inv.get_quantity("o2_tank")
	current        = minf(current + tank_restore_amount, max_oxygen)
	EventBus.oxygen_changed.emit(current, max_oxygen)
	EventBus.oxygen_tank_used.emit(tanks_left)
	EventBus.show_notification.emit("O₂ restored. (%d tanks left)" % tanks_left, 2.0)
	return true

func restore(amount: float) -> void:
	current = minf(current + amount, max_oxygen)
	EventBus.oxygen_changed.emit(current, max_oxygen)

func restore_full() -> void:
	current = max_oxygen
	EventBus.oxygen_changed.emit(current, max_oxygen)

func apply_upgrade(extra_max: float, drain_reduction: float) -> void:
	max_oxygen       += extra_max
	base_drain_per_sec = maxf(base_drain_per_sec - drain_reduction, 0.5)
	EventBus.oxygen_changed.emit(current, max_oxygen)
