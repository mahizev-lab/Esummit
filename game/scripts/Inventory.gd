## Inventory.gd
## Child node of Player. Manages items as {item_id: quantity} dictionary.
## Items are persisted via SaveSystem on every checkpoint save.
extends Node

# ─── Item definitions ────────────────────────────────────────────────
const ITEM_DB := {
	"o2_tank": {
		"name":        "O₂ Tank",
		"description": "Restores 40% oxygen. Essential above 7000 m.",
		"max_stack":   5,
		"weight":      2.5,
		"icon":        "res://assets/sprites/items/o2_tank.png",
	},
	"energy_bar": {
		"name":        "Energy Bar",
		"description": "Restores 30 stamina instantly.",
		"max_stack":   10,
		"weight":      0.2,
		"icon":        "res://assets/sprites/items/energy_bar.png",
	},
	"rope": {
		"name":        "Fixed Rope",
		"description": "Deploy on steep walls to create a ladder section.",
		"max_stack":   3,
		"weight":      1.5,
		"icon":        "res://assets/sprites/items/rope.png",
	},
	"ice_screw": {
		"name":        "Ice Screw",
		"description": "Creates a temporary anchor for the ice axe.",
		"max_stack":   4,
		"weight":      0.4,
		"icon":        "res://assets/sprites/items/ice_screw.png",
	},
	"crampon": {
		"name":        "Crampons",
		"description": "Prevents slipping on ice. Passive when carried.",
		"max_stack":   1,
		"weight":      1.0,
		"icon":        "res://assets/sprites/items/crampon.png",
	},
	"hot_drink": {
		"name":        "Hot Drink",
		"description": "Restores 20 stamina and removes cold debuff.",
		"max_stack":   5,
		"weight":      0.3,
		"icon":        "res://assets/sprites/items/hot_drink.png",
	},
	"tent": {
		"name":        "Emergency Tent",
		"description": "Deploy to rest and fully regen stamina/O₂ (slow).",
		"max_stack":   1,
		"weight":      3.0,
		"icon":        "res://assets/sprites/items/tent.png",
	},
}

# ─── State ───────────────────────────────────────────────────────────
var _items: Dictionary = {}   # {item_id: quantity}

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	_items = SaveSystem.get_inventory().duplicate(true)
	EventBus.item_used.connect(_on_item_used)

# ─── Public API ──────────────────────────────────────────────────────
func add_item(item_id: String, qty: int = 1) -> bool:
	if not ITEM_DB.has(item_id):
		push_warning("Inventory: unknown item_id '%s'" % item_id)
		return false
	var max_s: int = ITEM_DB[item_id]["max_stack"]
	var current_qty: int = _items.get(item_id, 0)
	if current_qty >= max_s:
		EventBus.show_notification.emit("%s is full (max %d)." % [
			ITEM_DB[item_id]["name"], max_s], 2.0)
		return false
	_items[item_id] = mini(current_qty + qty, max_s)
	EventBus.item_added.emit(item_id, qty)
	_sync_save()
	return true

func remove_item(item_id: String, qty: int = 1) -> bool:
	var current_qty: int = _items.get(item_id, 0)
	if current_qty < qty:
		return false
	_items[item_id] = current_qty - qty
	if _items[item_id] <= 0:
		_items.erase(item_id)
	EventBus.item_removed.emit(item_id, qty)
	_sync_save()
	return true

func has_item(item_id: String, qty: int = 1) -> bool:
	return _items.get(item_id, 0) >= qty

func get_quantity(item_id: String) -> int:
	return _items.get(item_id, 0)

func get_all_items() -> Dictionary:
	return _items.duplicate()

func use_item(item_id: String) -> void:
	if not has_item(item_id):
		EventBus.show_notification.emit("No %s in inventory." % _display_name(item_id), 2.0)
		return
	EventBus.item_used.emit(item_id)

func get_total_weight() -> float:
	var total := 0.0
	for id in _items:
		if ITEM_DB.has(id):
			total += ITEM_DB[id]["weight"] * _items[id]
	return total

func get_item_info(item_id: String) -> Dictionary:
	return ITEM_DB.get(item_id, {})

# ─── Item use logic ──────────────────────────────────────────────────
func _on_item_used(item_id: String) -> void:
	match item_id:
		"o2_tank":
			var oxy := get_parent().get_node_or_null("OxygenSystem")
			if oxy:
				oxy.use_tank()
		"energy_bar":
			var sta := get_parent().get_node_or_null("StaminaSystem")
			if sta:
				sta.restore(30.0)
				remove_item("energy_bar", 1)
				EventBus.show_notification.emit("Energy restored!", 1.5)
		"hot_drink":
			var sta := get_parent().get_node_or_null("StaminaSystem")
			if sta:
				sta.restore(20.0)
				remove_item("hot_drink", 1)
				EventBus.show_notification.emit("Warmth restored!", 1.5)
		"rope":
			var player := get_parent()
			if player and remove_item("rope", 1):
				EventBus.rope_anchor_deployed.emit(player.global_position)
				EventBus.show_notification.emit("Rope fixed! Climb it while it holds.", 3.0)
		"ice_screw":
			var player := get_parent()
			if player and remove_item("ice_screw", 1):
				EventBus.rope_anchor_deployed.emit(player.global_position)
				EventBus.show_notification.emit("Ice screw anchored!", 2.0)
		"tent":
			_deploy_tent()
		_:
			pass

func _deploy_tent() -> void:
	## Signals the level to spawn a rest zone at player position.
	if not has_item("tent"):
		return
	remove_item("tent", 1)
	EventBus.show_notification.emit("Emergency tent deployed! Resting…", 4.0)
	## Full rest mechanic wired in Level.gd (Step 8)

# ─── Persistence ─────────────────────────────────────────────────────
func _sync_save() -> void:
	SaveSystem.set_inventory(_items)

# ─── Helpers ─────────────────────────────────────────────────────────
func _display_name(item_id: String) -> String:
	return ITEM_DB.get(item_id, {}).get("name", item_id)
