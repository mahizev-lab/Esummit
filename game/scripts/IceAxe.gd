## IceAxe.gd
## Projectile ice axe that embeds in terrain and lets the player haul up.
## Operates with top_level = true so it moves independently of the Player node.
##
## States:  IDLE → SWINGING → EMBEDDED → RETURNING → IDLE
## Signals: embedded(world_pos)  — terrain hit, player should switch to AXE_HANG
##          released              — axe leaving wall (user or max-range)
class_name IceAxe
extends Node2D

signal embedded(world_pos: Vector2)
signal released

enum _State { IDLE, SWINGING, EMBEDDED, RETURNING }

# ─── Tuning ──────────────────────────────────────────────────────────
const SWING_SPEED    := 920.0     # px/s launch speed
const GRAVITY_ACCEL  := 640.0     # extra downward accel during flight
const RETURN_SPEED   := 1400.0    # px/s return flight speed
const MAX_RANGE      := 310.0     # px — auto-returns if no terrain hit
const ARRIVE_DIST    := 22.0      # px — snaps back to idle when this close
const SHAFT_LEN      := 26.0      # px — visual axe stick length
const HEAD_LEN       := 10.0      # px — pick head span

# ─── State ───────────────────────────────────────────────────────────
var _state    : _State  = _State.IDLE
var _velocity : Vector2 = Vector2.ZERO
var _embed_pos: Vector2 = Vector2.ZERO

# ─── Node refs ───────────────────────────────────────────────────────
@onready var _hitbox: Area2D = $AxeHitbox

func _ready() -> void:
	top_level            = true        # world-space movement, decoupled from parent
	_hitbox.monitoring   = false
	_hitbox.body_entered.connect(_on_hit_terrain)

# ─── Frame update ────────────────────────────────────────────────────
func _physics_process(delta: float) -> void:
	match _state:
		_State.IDLE:
			# Sit at player's shoulder — parent is Player, so global_pos of parent is player pos
			global_position = get_parent().global_position + Vector2(14.0, -40.0)

		_State.SWINGING:
			_velocity.y     += GRAVITY_ACCEL * delta
			global_position += _velocity * delta
			# Track hitbox with visual tip so embed registers at the pick head
			if _velocity.length_squared() > 0.0:
				_hitbox.position = _velocity.normalized() * SHAFT_LEN
			var dist := global_position.distance_to(get_parent().global_position)
			if dist >= MAX_RANGE:
				_start_return()

		_State.EMBEDDED:
			global_position  = _embed_pos   # pin to world
			_hitbox.position = Vector2.ZERO # reset for next swing

		_State.RETURNING:
			var to_player := get_parent().global_position - global_position
			if to_player.length() <= ARRIVE_DIST:
				_state          = _State.IDLE
			else:
				var dir         := to_player.normalized()
				global_position += dir * RETURN_SPEED * delta
	queue_redraw()

func _draw() -> void:
	match _state:
		_State.IDLE:
			_draw_axe(Vector2.ZERO, deg_to_rad(-60.0), false)
		_State.SWINGING:
			_draw_axe(Vector2.ZERO, _velocity.angle(), false)
		_State.EMBEDDED:
			_draw_axe(Vector2.ZERO, deg_to_rad(-72.0), true)
			# Rope to player
			var rope_end := get_parent().global_position - global_position
			_draw_rope(Vector2.ZERO, rope_end)
		_State.RETURNING:
			_draw_axe(Vector2.ZERO, _velocity.angle(), false)

# ─── Public API ──────────────────────────────────────────────────────
func swing(facing_right: bool) -> void:
	if _state != _State.IDLE:
		return
	var angle          := deg_to_rad(-55.0) if facing_right else deg_to_rad(-125.0)
	_velocity          = Vector2(cos(angle), sin(angle)) * SWING_SPEED
	_hitbox.monitoring = true
	_state             = _State.SWINGING

func release() -> void:
	if _state != _State.EMBEDDED:
		return
	_hitbox.monitoring = false
	released.emit()
	_start_return()

func get_embed_pos() -> Vector2:
	return _embed_pos

func is_in_flight() -> bool:
	return _state == _State.SWINGING or _state == _State.RETURNING

# ─── Internal ────────────────────────────────────────────────────────
func _on_hit_terrain(_body: Node2D) -> void:
	_hitbox.monitoring = false
	_embed_pos         = global_position
	_state             = _State.EMBEDDED
	embedded.emit(_embed_pos)

func _start_return() -> void:
	_hitbox.monitoring = false
	_state             = _State.RETURNING
	released.emit()

# ─── Drawing ─────────────────────────────────────────────────────────
func _draw_axe(origin: Vector2, angle: float, stuck: bool) -> void:
	var fwd  := Vector2(cos(angle), sin(angle))
	var perp := Vector2(-sin(angle), cos(angle))
	var tip  := origin + fwd * SHAFT_LEN
	var tail := origin - fwd * (SHAFT_LEN * 0.38)

	# Shaft — walnut-brown
	draw_line(tail, tip, Color(0.48, 0.30, 0.14), 3.0)
	# Grip wrap — orange accent at lower third
	draw_line(tail, tail.lerp(origin, 0.55), Color(0.95, 0.52, 0.08), 3.5)

	# Adze side (flat back) — short
	var adze_end := tip - perp * 3.5
	draw_line(tip, adze_end, Color(0.74, 0.79, 0.86), 3.0)
	# Pick side (pointed) — longer
	var pick_end := tip + perp * HEAD_LEN
	draw_line(tip, pick_end, Color(0.74, 0.79, 0.86), 3.0)
	# Pick tip — slight curve downward
	draw_line(pick_end, pick_end + fwd * 5.5, Color(0.74, 0.79, 0.86), 2.5)

	# Embed indicator — orange circle at tip when stuck in wall
	if stuck:
		draw_circle(tip, 3.0, Color(0.95, 0.52, 0.08))
		draw_arc(tip, 5.0, 0.0, TAU, 12, Color(0.95, 0.52, 0.08, 0.50), 1.5)

func _draw_rope(axe_head: Vector2, player_pos: Vector2) -> void:
	# Catenary sagging rope — 7 segments
	const SEGS := 7
	var dist   := player_pos.length()
	var slack  := clampf(dist * 0.12, 8.0, 26.0)
	var pts    := PackedVector2Array()
	for i in range(SEGS + 1):
		var t      := float(i) / float(SEGS)
		var linear := axe_head.lerp(player_pos, t)
		var sag    := sin(t * PI) * slack
		pts.append(linear + Vector2(0.0, sag))
	for i in range(SEGS):
		var alpha := 0.85 - float(i) * 0.04   # fade slightly toward player
		draw_line(pts[i], pts[i + 1], Color(0.58, 0.38, 0.18, alpha), 2.0)
