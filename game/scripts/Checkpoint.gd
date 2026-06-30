## Checkpoint.gd
## A flag on the mountain that saves progress when the player touches it.
## Visual feedback: flag turns green, glow activates, label shows ✓.
extends Node2D

signal activated(index: int)

@export var checkpoint_index: int   = 0
@export var activate_radius:  float = 80.0

var _is_activated := false

@onready var _area:  Area2D       = $ActivationArea
@onready var _anim:  AnimationPlayer = $AnimationPlayer
@onready var _glow:  PointLight2D = $GlowEffect
@onready var _label: Label        = $CPLabel
@onready var _flag:  ColorRect    = $FlagRect

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	_area.body_entered.connect(_on_body_entered)
	_label.text = "CP %d" % checkpoint_index
	_update_visuals()
	EventBus.player_respawned.connect(_on_respawned)

# ─── Public ──────────────────────────────────────────────────────────
func set_activated(value: bool) -> void:
	_is_activated = value
	_update_visuals()

func get_index() -> int:
	return checkpoint_index

# ─── Internals ───────────────────────────────────────────────────────
func _on_body_entered(body: Node2D) -> void:
	if _is_activated:
		return
	if not body.is_in_group("player"):
		return
	_is_activated = true
	_update_visuals()
	SaveSystem.set_checkpoint(checkpoint_index)
	EventBus.checkpoint_reached.emit(checkpoint_index)
	activated.emit(checkpoint_index)
	AudioManager.play_event("checkpoint", 0.0, 0.03)
	EventBus.screen_shake.emit(0.25, 0.20)
	EventBus.show_notification.emit(
		"⛺ Checkpoint %d — progress saved!" % checkpoint_index, 3.0)

func _on_respawned(cp_index: int) -> void:
	# Briefly boost glow on the active checkpoint when returning to it
	if cp_index == checkpoint_index and _is_activated:
		var tw := create_tween()
		tw.tween_property(_glow, "energy", 3.0, 0.15)
		tw.tween_property(_glow, "energy", 1.5, 0.60)

func _update_visuals() -> void:
	if _is_activated:
		_flag.color    = Color(0.22, 1.0, 0.45)   # green flag
		_glow.energy   = 1.5
		_glow.color    = Color(0.4, 1.0, 0.6)
		_label.text    = "✓ CP %d" % checkpoint_index
		_label.modulate = Color(0.5, 1.0, 0.65)
		if _anim.has_animation("activated"):
			_anim.play("activated")
	else:
		_flag.color    = Color(0.2, 0.6, 1.0)   # blue flag
		_glow.energy   = 0.0
		_label.text    = "CP %d" % checkpoint_index
		_label.modulate = Color(0.7, 0.85, 1.0, 0.7)
		if _anim.has_animation("idle"):
			_anim.play("idle")
