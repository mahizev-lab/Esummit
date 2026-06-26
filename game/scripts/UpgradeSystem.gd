## UpgradeSystem.gd
## Manages gear upgrades purchased with Gear Score points.
## Each upgrade applies stat bonuses to StaminaSystem / OxygenSystem / Player.
## Upgrades are persisted via SaveSystem.
extends Node

# ─── Upgrade catalogue ───────────────────────────────────────────────
const UPGRADES := {
	# id: { name, description, cost, max_level, bonuses_per_level }
	"boots_grip": {
		"name":        "High-Traction Boots",
		"description": "Reduces slip on ice; increases walk speed.",
		"cost":         20,
		"max_level":   3,
		"bonus":       {"walk_speed": 20.0, "ice_grip": true},
	},
	"down_suit": {
		"name":        "Down Suit",
		"description": "Reduces stamina drain in cold/wind.",
		"cost":         30,
		"max_level":   3,
		"bonus":       {"stamina_drain_reduction": 0.1},
	},
	"o2_regulator": {
		"name":        "High-Flow O₂ Regulator",
		"description": "Increases oxygen tank capacity and reduces drain.",
		"cost":         40,
		"max_level":   3,
		"bonus":       {"o2_max": 20.0, "o2_drain_reduction": 0.5},
	},
	"ice_axe_mk2": {
		"name":        "Carbon Ice Axe",
		"description": "Faster embed, further reach, less stamina cost.",
		"cost":         50,
		"max_level":   2,
		"bonus":       {"axe_reach": 20.0, "axe_stamina_cost": -3.0},
	},
	"double_jump_pack": {
		"name":        "Jumaring Pack",
		"description": "Improves wall-jump height and re-enables double jump.",
		"cost":         35,
		"max_level":   2,
		"bonus":       {"wall_jump_y": -40.0, "double_jump_vel": -30.0},
	},
	"stamina_pack": {
		"name":        "Extended Stamina Training",
		"description": "Increases max stamina and regen rate.",
		"cost":         25,
		"max_level":   4,
		"bonus":       {"stamina_max": 15.0, "stamina_regen": 3.0},
	},
	"o2_tank_carrier": {
		"name":        "Large O₂ Carrier",
		"description": "Carry more O₂ tanks (max stack +2).",
		"cost":         30,
		"max_level":   2,
		"bonus":       {"o2_tank_stack": 2},
	},
}

# ─── State ───────────────────────────────────────────────────────────
var _levels: Dictionary = {}   # {upgrade_id: current_level}

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	var saved := SaveSystem.get_upgrades()
	for item in saved:
		_levels[item] = _levels.get(item, 0) + 1

# ─── Public API ──────────────────────────────────────────────────────
func can_afford(upgrade_id: String) -> bool:
	return GameManager.gear_score >= UPGRADES.get(upgrade_id, {}).get("cost", 9999)

func get_level(upgrade_id: String) -> int:
	return _levels.get(upgrade_id, 0)

func get_max_level(upgrade_id: String) -> int:
	return UPGRADES.get(upgrade_id, {}).get("max_level", 1)

func is_maxed(upgrade_id: String) -> bool:
	return get_level(upgrade_id) >= get_max_level(upgrade_id)

func purchase(upgrade_id: String, player: CharacterBody2D) -> bool:
	if not UPGRADES.has(upgrade_id):
		push_warning("UpgradeSystem: unknown upgrade_id '%s'" % upgrade_id)
		return false
	if is_maxed(upgrade_id):
		EventBus.show_notification.emit("Already at max level!", 2.0)
		return false
	if not can_afford(upgrade_id):
		EventBus.show_notification.emit("Not enough Gear Score!", 2.0)
		return false

	var cost: int = UPGRADES[upgrade_id]["cost"]
	GameManager.gear_score -= cost
	EventBus.gear_score_changed.emit(GameManager.gear_score)
	_levels[upgrade_id] = _levels.get(upgrade_id, 0) + 1
	_apply_upgrade(upgrade_id, player)
	_persist()
	EventBus.upgrade_purchased.emit(upgrade_id)
	EventBus.show_notification.emit(
		"%s upgraded to level %d!" % [
			UPGRADES[upgrade_id]["name"], _levels[upgrade_id]], 3.0)
	return true

func get_all_upgrades_info() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for id in UPGRADES:
		var entry := UPGRADES[id].duplicate()
		entry["id"]    = id
		entry["level"] = get_level(id)
		result.append(entry)
	return result

# ─── Apply bonuses to player sub-systems ────────────────────────────
func _apply_upgrade(upgrade_id: String, player: CharacterBody2D) -> void:
	var bonus: Dictionary = UPGRADES[upgrade_id]["bonus"]

	if bonus.has("stamina_max") or bonus.has("stamina_regen"):
		var sta: Node = player.get_node_or_null("StaminaSystem")
		if sta:
			sta.apply_upgrade(
				bonus.get("stamina_max", 0.0),
				bonus.get("stamina_regen", 0.0))

	if bonus.has("o2_max") or bonus.has("o2_drain_reduction"):
		var oxy: Node = player.get_node_or_null("OxygenSystem")
		if oxy:
			oxy.apply_upgrade(
				bonus.get("o2_max", 0.0),
				bonus.get("o2_drain_reduction", 0.0))

	if bonus.has("walk_speed"):
		player.walk_speed += bonus["walk_speed"]
	if bonus.has("axe_reach"):
		player.axe_embed_dist += bonus["axe_reach"]
	if bonus.has("axe_stamina_cost"):
		pass  # wired in Player._try_swing_axe (Step 3)
	if bonus.has("wall_jump_y"):
		player.wall_jump_y += bonus["wall_jump_y"]
	if bonus.has("double_jump_vel"):
		player.double_jump_vel += bonus["double_jump_vel"]

# ─── Persistence ─────────────────────────────────────────────────────
func _persist() -> void:
	var flat: Array = []
	for id in _levels:
		for _i in range(_levels[id]):
			flat.append(id)
	SaveSystem.set_upgrades(flat)
