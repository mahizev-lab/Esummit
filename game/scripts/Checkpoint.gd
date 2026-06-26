## Checkpoint.gd
## A flag/tent on the mountain that saves progress when the player touches it.
## Emits EventBus.checkpoint_reached(index) which triggers SaveSystem.save_game().
extends Node2D

signal activated(index: int)

@export var checkpoint_index: int = 0
@export var activate_radius:  float = 80.0

var _is_activated := false

@onready var _area:       Area2D   = $ActivationArea
@onready var _sprite:     Sprite2D = $Sprite2D
@onready var _anim:       AnimationPlayer = $AnimationPlayer

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	_area.body_entered.connect(_on_body_entered)
	_update_visuals()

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
	EventBus.show_notification.emit(
		"⛺ Checkpoint %d reached — progress saved!" % checkpoint_index, 3.0)

func _update_visuals() -> void:
	if _anim == null:
		return
	if _is_activated:
		_anim.play("activated") if _anim.has_animation("activated") else null
	else:
		_anim.play("idle") if _anim.has_animation("idle") else null
