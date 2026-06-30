## ScreenShake.gd
## Attach as a child of Camera2D.  Listens for EventBus.screen_shake and
## applies a randomised offset tween to the parent camera then eases back.
##
## intensity — 0..1 scale (1 = full ±12 px displacement)
## duration  — total shake time in seconds
extends Node

@export var max_offset_px: float = 12.0

var _camera: Camera2D = null
var _tween:  Tween    = null

func _ready() -> void:
	_camera = get_parent() as Camera2D
	if _camera == null:
		push_error("ScreenShake must be a child of Camera2D — got %s" % get_parent().get_class())
		return
	EventBus.screen_shake.connect(_on_shake)

func _on_shake(intensity: float, duration: float) -> void:
	if _camera == null:
		return

	# Kill any running shake so the new one always starts fresh.
	if _tween and _tween.is_running():
		_tween.kill()
		_camera.offset = Vector2.ZERO

	_tween = create_tween()
	var steps   := maxi(int(duration / 0.05), 4)   # one step every 50 ms
	var step_t  := duration / float(steps)
	var amp     := intensity * max_offset_px

	for i in steps:
		var decay := 1.0 - float(i) / float(steps)
		var off   := Vector2(
			randf_range(-amp, amp) * decay,
			randf_range(-amp, amp) * decay * 0.6)
		_tween.tween_property(_camera, "offset", off, step_t)

	# Settle back to zero
	_tween.tween_property(_camera, "offset", Vector2.ZERO, step_t * 0.5)
