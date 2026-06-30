## PlayerSprite.gd
## Procedural mountaineer silhouette drawn with draw_* calls.
## No texture files needed — all shapes are generated at runtime.
## Call set_state() each frame from Player.gd so posture reflects game state.
##
## Animation overview per state:
##   IDLE      — slow breathing bob (0.3 Hz ±1.5 px), visible breath puff above Camp 2
##   WALK      — step bob (1.3 Hz ±3 px), arms counter-swing opposite to leg kick
##   JUMP      — body tucks up (±5 px), arms semi-raise
##   FALL      — body hangs down (+4 px), arms spread wider
##   WALL_SLIDE — leans hard into wall (8 px), arms brace
##   CLIMB     — alternating arm reach (left high → right high cycle)
##   AXE_HANG  — pendulum sway (0.5 Hz ±4 px horizontal)
##   DEAD      — whole sprite rotates to 90° (falls over) via self.rotation
class_name PlayerSprite
extends Node2D

enum DrawState { IDLE, WALK, JUMP, FALL, WALL_SLIDE, CLIMB, AXE_HANG, DEAD }

var draw_state: DrawState = DrawState.IDLE

# ─── Animation state ─────────────────────────────────────────────────
var _time:       float      = 0.0    # monotonic; drives periodic oscillations
var _cycle:      float      = 0.0    # per-state oscillation (no global drift)
var _bob:        float      = 0.0    # smoothed vertical body offset (px, +ve = down)
var _lean:       float      = 0.0    # smoothed horizontal lean (px, +ve = right)
var _arm_raise:  float      = 0.0    # 0=arms at sides, 1=overhead (smoothed)
var _dead_tilt:  float      = 0.0    # 0 → 90° as character collapses
var _prev_state: DrawState  = DrawState.IDLE

# ─── Palette ─────────────────────────────────────────────────────────
const C_JACKET  := Color(0.15, 0.30, 0.70)       # royal-blue jacket
const C_PANTS   := Color(0.10, 0.18, 0.42)        # dark-navy trousers
const C_BOOT    := Color(0.18, 0.15, 0.12)        # dark-brown boots
const C_HELMET  := Color(0.88, 0.34, 0.04)        # orange helmet
const C_GOGGLE  := Color(0.20, 0.52, 0.92, 0.85)  # mirror-blue goggles
const C_PACK    := Color(0.14, 0.52, 0.18)         # green backpack
const C_AXE     := Color(0.72, 0.74, 0.80)         # ice-axe silver
const C_AXE_HND := Color(0.28, 0.18, 0.10)         # axe handle brown
const C_ROPE    := Color(0.90, 0.70, 0.10)         # yellow safety rope
const C_SKIN    := Color(0.92, 0.75, 0.60)         # face skin
const C_LAMP    := Color(1.00, 0.97, 0.80, 0.90)   # headlamp glow

# ─── Lifecycle ───────────────────────────────────────────────────────
func _process(delta: float) -> void:
	_animate(delta)
	queue_redraw()

# ─── Animation driver ────────────────────────────────────────────────
func _animate(delta: float) -> void:
	_time += delta

	# State change — reset per-state oscillation and collapse tilt.
	if draw_state != _prev_state:
		_cycle = 0.0
		if draw_state != DrawState.DEAD:
			_dead_tilt = 0.0
			self.rotation = 0.0
		_prev_state = draw_state

	match draw_state:
		DrawState.IDLE:
			# Slow breathing: bob in/out at 0.3 Hz
			var breath := sin(_time * TAU * 0.30)
			_bob  = move_toward(_bob,  breath * 1.5, delta * 25.0)
			_lean = move_toward(_lean, 0.0,          delta * 80.0)
			_arm_raise = move_toward(_arm_raise, 0.0, delta * 4.0)

		DrawState.WALK:
			_cycle += delta * 8.2   # ~1.3 Hz step
			_bob  = move_toward(_bob,  sin(_cycle) * 3.0, delta * 80.0)
			_lean = move_toward(_lean, 0.0,                delta * 80.0)
			_arm_raise = move_toward(_arm_raise, 0.0, delta * 4.0)

		DrawState.JUMP:
			_bob  = move_toward(_bob,  -5.0, delta * 110.0)
			_lean = move_toward(_lean,  0.0, delta * 80.0)
			_arm_raise = move_toward(_arm_raise, 0.45, delta * 7.0)

		DrawState.FALL:
			_bob  = move_toward(_bob,  4.0, delta * 65.0)
			_lean = move_toward(_lean, 0.0, delta * 40.0)
			_arm_raise = move_toward(_arm_raise, 0.05, delta * 4.0)

		DrawState.WALL_SLIDE:
			_bob  = move_toward(_bob,  0.0, delta * 40.0)
			_lean = move_toward(_lean, 8.0, delta * 65.0)
			_arm_raise = move_toward(_arm_raise, 0.0, delta * 4.0)

		DrawState.CLIMB:
			_cycle += delta * 5.2   # ~0.83 Hz arm cycle
			_bob  = move_toward(_bob,  sin(_cycle) * 4.0, delta * 60.0)
			_lean = move_toward(_lean, 0.0,                delta * 80.0)
			_arm_raise = move_toward(_arm_raise, 1.0, delta * 8.0)

		DrawState.AXE_HANG:
			# Gentle pendulum: 0.5 Hz horizontal sway
			var sway := sin(_time * TAU * 0.50) * 4.0
			_bob  = move_toward(_bob,  0.0,  delta * 20.0)
			_lean = move_toward(_lean, sway, delta * 80.0)
			_arm_raise = move_toward(_arm_raise, 1.0, delta * 8.0)

		DrawState.DEAD:
			# Topple: rotate self to 90° over ~1.5 s — entire sprite falls over.
			_dead_tilt = move_toward(_dead_tilt, 90.0, delta * 68.0)
			self.rotation = deg_to_rad(_dead_tilt)
			_bob  = move_toward(_bob,  0.0, delta * 40.0)
			_lean = move_toward(_lean, 0.0, delta * 40.0)

# ─── Draw ────────────────────────────────────────────────────────────
func _draw() -> void:
	var b := _bob
	var l := _lean

	# Backpack (behind torso, drawn first)
	draw_rect(Rect2(10 + l, -42 + b, 10, 28), C_PACK)

	# Torso
	draw_rect(Rect2(-13 + l, -46 + b, 25, 34), C_JACKET)

	# Safety rope coil on chest
	draw_arc(Vector2(-2 + l, -32 + b), 6, 0.0, TAU * 0.70, 12, C_ROPE, 2.0)

	# Arms — state-specific positions
	_draw_arms(b, l)

	# Legs — state-specific positions
	_draw_legs(b, l)

	# Boots + crampon spikes
	draw_rect(Rect2(-14 + l, 7 + b, 12, 7), C_BOOT)
	draw_rect(Rect2(  2 + l, 7 + b, 12, 7), C_BOOT)
	for i in 4:
		draw_line(Vector2(-14 + l + i * 3, 14 + b),
				  Vector2(-14 + l + i * 3, 18 + b), C_AXE, 1.5)
		draw_line(Vector2(  2 + l + i * 3, 14 + b),
				  Vector2(  2 + l + i * 3, 18 + b), C_AXE, 1.5)

	# Helmet (circle) + brim + face
	draw_circle(Vector2(0 + l, -54 + b), 12, C_HELMET)
	draw_rect(Rect2(-13 + l, -47 + b, 26,  4), C_HELMET)
	draw_rect(Rect2( -7 + l, -56 + b, 14,  9), C_SKIN)
	draw_rect(Rect2( -8 + l, -58 + b, 16,  7), C_GOGGLE)
	draw_rect(Rect2( -4 + l, -49 + b,  8,  3), Color(0.9, 0.9, 0.95, 0.5))

	# Headlamp — small amber dot on visor brim
	draw_circle(Vector2(14 + l, -56 + b), 3.0, C_LAMP)

	# Breath puff (visible above Camp 2 ≈ 6400 m)
	_draw_breath(b, l)

	# Ice axe — position changes per state
	_draw_axe(b, l)

	# Dead: growing red overlay (drawn after transform reset)
	if draw_state == DrawState.DEAD:
		var dead_a := clampf(_dead_tilt / 90.0 * 0.55, 0.0, 0.55)
		draw_rect(Rect2(-16, -68, 34, 90), Color(1, 0, 0, dead_a))

# ─── Sub-draw helpers ────────────────────────────────────────────────
func _draw_arms(b: float, l: float) -> void:
	match draw_state:

		DrawState.CLIMB:
			# Alternating: when sin(_cycle)>0 left arm reaches higher, else right.
			var c := sin(_cycle)
			var left_reach  := maxf( c, 0.0) * 16.0
			var right_reach := maxf(-c, 0.0) * 16.0
			draw_rect(Rect2(-20 + l, -60 + b - left_reach,  8, 20 + left_reach),  C_JACKET)
			draw_rect(Rect2( 12 + l, -60 + b - right_reach, 8, 20 + right_reach), C_JACKET)

		DrawState.AXE_HANG:
			# Both arms overhead gripping axe
			draw_rect(Rect2(-20 + l, -66 + b, 8, 22), C_JACKET)
			draw_rect(Rect2( 12 + l, -66 + b, 8, 22), C_JACKET)

		DrawState.JUMP:
			# Arms semi-raised — height driven by _arm_raise
			var raise_off := _arm_raise * 14.0
			draw_rect(Rect2(-22 + l, -44 + b - raise_off, 8, 18), C_JACKET)
			draw_rect(Rect2( 14 + l, -44 + b - raise_off, 8, 18), C_JACKET)

		DrawState.FALL:
			# Arms spread wide (further out horizontally)
			draw_rect(Rect2(-24 + l, -42 + b, 8, 18), C_JACKET)
			draw_rect(Rect2( 16 + l, -42 + b, 8, 18), C_JACKET)

		DrawState.WALK:
			# Counter-swing to leg kick
			var kick := sin(_cycle) * 6.0
			draw_rect(Rect2(-20 + l, -44 + b - kick, 8, 18), C_JACKET)
			draw_rect(Rect2( 12 + l, -44 + b + kick, 8, 18), C_JACKET)

		DrawState.WALL_SLIDE:
			# One arm braced against wall (facing direction determined by scale.x)
			draw_rect(Rect2(-20 + l, -48 + b, 8, 20), C_JACKET)
			draw_rect(Rect2( 12 + l, -52 + b, 8, 24), C_JACKET)  # brace arm higher

		_:
			draw_rect(Rect2(-20 + l, -44 + b, 8, 18), C_JACKET)
			draw_rect(Rect2( 12 + l, -44 + b, 8, 18), C_JACKET)

func _draw_legs(b: float, l: float) -> void:
	match draw_state:

		DrawState.WALK:
			var kick := sin(_cycle) * 5.0
			draw_rect(Rect2(-13 + l, -12 + b, 10, 20 + kick), C_PANTS)
			draw_rect(Rect2(  3 + l, -12 + b, 10, 20 - kick), C_PANTS)

		DrawState.JUMP:
			# Legs tuck up slightly
			draw_rect(Rect2(-13 + l, -9 + b, 10, 17), C_PANTS)
			draw_rect(Rect2(  3 + l, -9 + b, 10, 17), C_PANTS)

		DrawState.FALL:
			# Legs dangle apart
			draw_rect(Rect2(-15 + l, -10 + b, 10, 22), C_PANTS)
			draw_rect(Rect2(  5 + l, -10 + b, 10, 22), C_PANTS)

		DrawState.WALL_SLIDE:
			# Bent knees pressing against wall
			draw_rect(Rect2(-13 + l, -12 + b, 10, 18), C_PANTS)
			draw_rect(Rect2(  3 + l, -10 + b, 10, 18), C_PANTS)

		DrawState.CLIMB:
			# Alternating leg push — opposite phase to arms
			var kick := -sin(_cycle) * 4.0
			draw_rect(Rect2(-13 + l, -12 + b, 10, 20 + kick), C_PANTS)
			draw_rect(Rect2(  3 + l, -12 + b, 10, 20 - kick), C_PANTS)

		_:
			draw_rect(Rect2(-13 + l, -12 + b, 10, 20), C_PANTS)
			draw_rect(Rect2(  3 + l, -12 + b, 10, 20), C_PANTS)

func _draw_breath(b: float, l: float) -> void:
	var alt := GameManager.player_altitude_m
	if alt < 6400.0:
		return
	# Opacity grows with altitude; size pulses with breathing rate
	var a    := clampf((alt - 6400.0) / 2449.0 * 0.45 + 0.12, 0.12, 0.55)
	var size := 4.0 + sin(_time * TAU * 1.2) * 1.5
	# Three overlapping circles for a diffuse puff effect
	draw_circle(Vector2(13 + l, -50 + b), size * 0.55, Color(1, 1, 1, a * 0.85))
	draw_circle(Vector2(17 + l, -54 + b), size * 0.85, Color(1, 1, 1, a * 0.55))
	draw_circle(Vector2(21 + l, -58 + b), size,        Color(1, 1, 1, a * 0.28))

func _draw_axe(b: float, l: float) -> void:
	if draw_state in [DrawState.AXE_HANG, DrawState.CLIMB]:
		# Raised overhead
		draw_line(Vector2(-16 + l, -42 + b), Vector2(-24 + l, -72 + b), C_AXE_HND, 3.5)
		draw_line(Vector2(-24 + l, -72 + b), Vector2(-10 + l, -78 + b), C_AXE,     4.0)
		draw_circle(Vector2(-10 + l, -78 + b), 4.0, C_AXE)
	else:
		# Slung at side
		draw_line(Vector2(-14 + l, -38 + b), Vector2(-22 + l, -54 + b), C_AXE_HND, 3.5)
		draw_line(Vector2(-22 + l, -54 + b), Vector2(-12 + l, -59 + b), C_AXE,     4.0)
		draw_circle(Vector2(-12 + l, -59 + b), 4.0, C_AXE)

# ─── Public API ──────────────────────────────────────────────────────
func set_state(s: DrawState) -> void:
	draw_state = s

func set_facing(right: bool) -> void:
	scale.x = 1.0 if right else -1.0
