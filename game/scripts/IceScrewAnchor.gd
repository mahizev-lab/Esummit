## IceScrewAnchor.gd
## Temporary rope anchor placed by consuming a "rope" or "ice_screw" item.
## Creates a short ladder zone the player can climb. Auto-expires after LIFETIME.
## Warns player with a visual shake in the final seconds before expiry.
class_name IceScrewAnchor
extends Node2D

const LIFETIME    := 45.0    # seconds before anchor pulls free
const WARN_AT     := 8.0     # seconds remaining when shake warning starts
const ROPE_HEIGHT := 180.0   # px — vertical extent of the climbable zone
const ROPE_SEGS   := 9       # visual rope segments

var _shake_x      := 0.0      # current horizontal shake offset (pixels)
var _warning      := false    # true once expiry warning has started

@onready var _zone      : Area2D = $LadderZone
@onready var _life_timer: Timer  = $LifeTimer

func _ready() -> void:
	_zone.body_entered.connect(_on_body_entered)
	_zone.body_exited.connect(_on_body_exited)
	_life_timer.wait_time = LIFETIME
	_life_timer.one_shot  = true
	_life_timer.timeout.connect(_on_expire)
	_life_timer.start()

func _process(delta: float) -> void:
	# Trigger warning shake once WARN_AT seconds remain
	if not _warning and _life_timer.time_left <= WARN_AT:
		_warning = true
		_start_shake()
	queue_redraw()

func _draw() -> void:
	var remaining := clampf(_life_timer.time_left / LIFETIME, 0.0, 1.0)
	# Rope fades from tan→red as it approaches expiry
	var rope_col  := Color(0.62, 0.42, 0.20).lerp(Color(0.90, 0.18, 0.12), 1.0 - remaining)

	# Ice screw head in wall (left side of anchor node)
	draw_circle(Vector2(-4, 0), 6.0, Color(0.76, 0.82, 0.88))
	draw_arc(Vector2(-4, 0), 6.0, 0.0, TAU, 14, Color(0.50, 0.55, 0.65), 1.5)
	# Screw helix lines
	for i in range(3):
		var hy := float(i + 1) * 3.5 - 3.5
		draw_line(Vector2(-9, hy), Vector2(1, hy), Color(0.55, 0.60, 0.68), 1.0)

	# Rope hanging downward from screw
	var pts := PackedVector2Array()
	for i in range(ROPE_SEGS + 1):
		var t  := float(i) / float(ROPE_SEGS)
		var y  := t * ROPE_HEIGHT
		var sx := sin(t * PI * 2.5) * (3.5 + _shake_x * t)
		pts.append(Vector2(sx, y))
	for i in range(ROPE_SEGS):
		draw_line(pts[i], pts[i + 1], rope_col, 2.5)

	# Knot at bottom
	draw_circle(Vector2(0.0, ROPE_HEIGHT), 5.0, rope_col)
	draw_circle(Vector2(0.0, ROPE_HEIGHT), 5.0, rope_col.darkened(0.3), false)

	# Time-remaining tick marks on the screw head
	var ticks := int(remaining * 6.0)
	for i in range(6):
		var a   := float(i) / 6.0 * TAU - PI * 0.5
		var col := Color(0.3, 0.85, 0.35) if i < ticks else Color(0.5, 0.18, 0.18)
		draw_line(
			Vector2(-4, 0) + Vector2(cos(a), sin(a)) * 6.5,
			Vector2(-4, 0) + Vector2(cos(a), sin(a)) * 9.5,
			col, 1.5)

func _on_body_entered(body: Node2D) -> void:
	if body.has_method("enter_ladder"):
		body.enter_ladder()

func _on_body_exited(body: Node2D) -> void:
	if body.has_method("exit_ladder"):
		body.exit_ladder()

func _start_shake() -> void:
	var tw := create_tween()
	tw.set_loops(int(WARN_AT / 0.5))
	tw.tween_property(self, "_shake_x", 7.0, 0.25)
	tw.tween_property(self, "_shake_x", -7.0, 0.25)

func _on_expire() -> void:
	# Ensure any player currently climbing exits the ladder state
	for body in _zone.get_overlapping_bodies():
		if body.has_method("exit_ladder"):
			body.exit_ladder()
	EventBus.show_notification.emit("Anchor pulled free!", 2.0)
	queue_free()
