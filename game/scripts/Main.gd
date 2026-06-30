## Main.gd
## Root scene controller. Handles scene transitions, pause, boot flow,
## and the summit stats screen.
extends Node2D

@onready var _level:            Node2D    = $Level
@onready var _hud_layer:        CanvasLayer = $HUD
@onready var _pause_layer:      CanvasLayer = $PauseMenu
@onready var _transition_rect:  ColorRect   = $TransitionLayer/ColorRect

var _hud_scene      := preload("res://ui/HUD.tscn")
var _pause_scene    := preload("res://ui/PauseMenu.tscn")
var _menu_scene     := preload("res://scenes/Menu.tscn")
var _summit_scene   := preload("res://ui/SummitScreen.tscn")
var _inv_ui_scene   := preload("res://ui/InventoryUI.tscn")

var _hud:   Node = null
var _pause: Node = null

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	_spawn_hud()
	_spawn_pause_menu()
	_connect_signals()
	_fade_in(0.8)
	# Notify player of last checkpoint if continuing a run
	var cp := SaveSystem.get_checkpoint()
	if cp > 0:
		EventBus.show_notification.emit("Resuming from checkpoint %d" % cp, 3.0)
	GameManager.start_game()

func _input(event: InputEvent) -> void:
	if event.is_action_just_pressed("pause"):
		_toggle_pause()

# ─── Internals ───────────────────────────────────────────────────────
func _spawn_hud() -> void:
	_hud = _hud_scene.instantiate()
	_hud_layer.add_child(_hud)

func _spawn_pause_menu() -> void:
	_pause = _pause_scene.instantiate()
	_pause_layer.add_child(_pause)
	_pause.resume_pressed.connect(_toggle_pause)
	_pause.quit_pressed.connect(_quit_to_menu)

func _connect_signals() -> void:
	EventBus.player_died.connect(_on_player_died)
	EventBus.player_reached_summit.connect(_on_summit_reached)
	EventBus.inventory_opened.connect(_on_inventory_opened)

func _toggle_pause() -> void:
	if GameManager.current_state == GameManager.GameState.PLAYING:
		GameManager.pause_game()
		_pause_layer.visible = true
	elif GameManager.current_state == GameManager.GameState.PAUSED:
		GameManager.resume_game()
		_pause_layer.visible = false

func _on_player_died() -> void:
	# Summit sequence owns the screen at this point — ignore stray death signals.
	if GameManager.current_state == GameManager.GameState.SUMMIT:
		return
	await _fade_out(0.6)
	await get_tree().create_timer(1.2).timeout
	_reload_from_checkpoint()

func _reload_from_checkpoint() -> void:
	var cp := SaveSystem.get_checkpoint()
	EventBus.player_respawned.emit(cp)
	GameManager.current_state = GameManager.GameState.PLAYING
	_fade_in(0.8)

func _on_inventory_opened() -> void:
	if get_node_or_null("HUD/InventoryUI") != null:
		return
	var inv_ui: Control = _inv_ui_scene.instantiate()
	_hud_layer.add_child(inv_ui)
	var player: CharacterBody2D = _level.get_node_or_null("Player")
	if player and inv_ui.has_method("setup"):
		inv_ui.setup(player)
	inv_ui.closed.connect(func(): inv_ui.queue_free())

func _on_summit_reached() -> void:
	if get_node_or_null("HUD/SummitScreen") != null:
		return   # guard against double-fire
	EventBus.show_notification.emit("🏔 SUMMIT REACHED — 8849 m!", 5.0)
	SaveSystem.save_game()
	AudioManager.play_event("summit")
	EventBus.screen_shake.emit(0.6, 0.8)
	await get_tree().create_timer(3.0).timeout
	# Guard: if state changed during the delay (shouldn't happen, but be safe)
	if GameManager.current_state != GameManager.GameState.SUMMIT:
		return
	var summit_ui := _summit_scene.instantiate() as Control
	summit_ui.name = "SummitScreen"
	_hud_layer.add_child(summit_ui)
	summit_ui.setup(
		GameManager.play_time_secs,
		GameManager.deaths_this_run,
		GameManager.gear_score)
	summit_ui.quit_pressed.connect(func():
		summit_ui.queue_free()
		_quit_to_menu())

func _quit_to_menu() -> void:
	GameManager.resume_game()
	_pause_layer.visible = false
	await _fade_out(0.5)
	get_tree().change_scene_to_file("res://scenes/Menu.tscn")

func _fade_out(duration: float) -> void:
	var tween := create_tween()
	tween.tween_property(_transition_rect, "color:a", 1.0, duration)
	await tween.finished

func _fade_in(duration: float) -> void:
	_transition_rect.color.a = 1.0
	var tween := create_tween()
	tween.tween_property(_transition_rect, "color:a", 0.0, duration)
	await tween.finished
