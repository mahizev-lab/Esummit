## InventoryUI.gd
## Inventory + Upgrade screen.
## Shows items in a grid, allows item use; shows upgrade list with costs.
## Opened from PauseMenu or HUD inventory button.
extends Control

signal closed

@onready var _item_grid:      GridContainer  = $Panel/HSplit/Left/ItemGrid
@onready var _upgrade_list:   VBoxContainer  = $Panel/HSplit/Right/UpgradeList
@onready var _item_desc:      Label          = $Panel/HSplit/Left/DescLabel
@onready var _close_btn:      Button         = $Panel/CloseButton
@onready var _weight_label:   Label          = $Panel/HSplit/Left/WeightLabel

var _player:   CharacterBody2D = null
var _inv:      Node            = null
var _upgrades: Node            = null

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	_close_btn.pressed.connect(_on_close)
	EventBus.item_added.connect(func(_a, _b): _refresh_items())
	EventBus.item_removed.connect(func(_a, _b): _refresh_items())
	EventBus.upgrade_purchased.connect(func(_id): _refresh_upgrades())

func setup(player: CharacterBody2D) -> void:
	_player   = player
	_inv      = player.get_node_or_null("Inventory")
	_upgrades = player.get_node_or_null("UpgradeSystem")
	_refresh_items()
	_refresh_upgrades()

# ─── Item display ────────────────────────────────────────────────────
func _refresh_items() -> void:
	for child in _item_grid.get_children():
		child.queue_free()

	if _inv == null:
		return

	var items := _inv.get_all_items()
	if items.is_empty():
		var empty := Label.new()
		empty.text = "Backpack is empty."
		empty.modulate = Color(0.6, 0.6, 0.6, 1)
		_item_grid.add_child(empty)
		return

	for item_id in items:
		var btn := Button.new()
		var info: Dictionary = _inv.get_item_info(item_id)
		var qty:  int        = items[item_id]
		btn.text     = "%s\n×%d" % [info.get("name", item_id), qty]
		btn.custom_minimum_size = Vector2(160, 80)
		btn.theme_override_font_sizes["font_size"] = 18
		btn.pressed.connect(_on_item_pressed.bind(item_id, info))
		_item_grid.add_child(btn)

	var w := _inv.get_total_weight()
	_weight_label.text = "Pack weight: %.1f kg" % w

func _on_item_pressed(item_id: String, info: Dictionary) -> void:
	_item_desc.text = "%s\n%s" % [info.get("name", item_id),
								  info.get("description", "")]
	_inv.use_item(item_id)

# ─── Upgrade display ─────────────────────────────────────────────────
func _refresh_upgrades() -> void:
	for child in _upgrade_list.get_children():
		child.queue_free()

	if _upgrades == null:
		return

	var gear := GameManager.gear_score
	var header := Label.new()
	header.text = "Gear Score: %d ⚙" % gear
	header.theme_override_font_sizes["font_size"] = 24
	header.modulate = Color(1, 0.9, 0.3, 1)
	_upgrade_list.add_child(header)

	for entry in _upgrades.get_all_upgrades_info():
		var row  := HBoxContainer.new()
		var info := Label.new()
		var lvl  := entry["level"] as int
		var max_l := entry["max_level"] as int
		info.text = "[%s]\n%s\nLevel %d / %d" % [
			entry["name"], entry["description"], lvl, max_l]
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.theme_override_font_sizes["font_size"] = 18
		row.add_child(info)

		if lvl < max_l:
			var btn := Button.new()
			btn.text = "Buy\n%d⚙" % entry["cost"]
			btn.custom_minimum_size = Vector2(90, 70)
			btn.disabled = gear < (entry["cost"] as int)
			btn.pressed.connect(_on_upgrade_pressed.bind(entry["id"]))
			row.add_child(btn)
		else:
			var maxed := Label.new()
			maxed.text = "MAX"
			maxed.modulate = Color(0.3, 1, 0.3, 1)
			row.add_child(maxed)

		_upgrade_list.add_child(row)
		var sep := HSeparator.new()
		_upgrade_list.add_child(sep)

func _on_upgrade_pressed(upgrade_id: String) -> void:
	if _upgrades and _player:
		_upgrades.purchase(upgrade_id, _player)
		_refresh_upgrades()

# ─── Close ───────────────────────────────────────────────────────────
func _on_close() -> void:
	EventBus.inventory_closed.emit()
	closed.emit()
	queue_free()
