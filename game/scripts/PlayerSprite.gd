## PlayerSprite.gd
## Procedural mountaineer silhouette drawn with draw_* calls.
## No texture files needed for prototype. Attach to a Node2D child of Player.
## Call set_state() each frame so the shape reflects the player state.
class_name PlayerSprite
extends Node2D

enum DrawState { IDLE, WALK, JUMP, FALL, WALL_SLIDE, CLIMB, AXE_HANG, DEAD }

var draw_state: DrawState = DrawState.IDLE

# Bobbing / lean offsets animated in _process
var _bob_offset: float = 0.0
var _lean_x:     float = 0.0
var _step_timer: float = 0.0

# Palette
const C_JACKET  := Color(0.15, 0.30, 0.70)      # royal blue jacket
const C_PANTS   := Color(0.10, 0.18, 0.42)       # dark navy trousers
const C_BOOT    := Color(0.18, 0.15, 0.12)       # dark brown boots
const C_HELMET  := Color(0.88, 0.34, 0.04)       # orange helmet
const C_GOGGLE  := Color(0.20, 0.52, 0.92, 0.85) # blue mirrored goggles
const C_PACK    := Color(0.14, 0.52, 0.18)        # green backpack
const C_AXE     := Color(0.72, 0.74, 0.80)        # ice-axe silver
const C_AXE_HND := Color(0.28, 0.18, 0.10)        # axe handle brown
const C_ROPE    := Color(0.90, 0.70, 0.10)        # yellow safety rope
const C_SKIN    := Color(0.92, 0.75, 0.60)        # face skin

func _process(delta: float) -> void:
	_animate(delta)
	queue_redraw()

func _animate(delta: float) -> void:
	match draw_state:
		DrawState.WALK:
			_step_timer += delta * 6.0
			_bob_offset = sin(_step_timer) * 3.0
		DrawState.WALL_SLIDE:
			_lean_x = move_toward(_lean_x, 8.0, delta * 60.0)
			_bob_offset = 0.0
		DrawState.CLIMB:
			_step_timer += delta * 4.0
			_bob_offset = sin(_step_timer) * 4.0
		DrawState.JUMP:
			_bob_offset = move_toward(_bob_offset, -6.0, delta * 80.0)
		DrawState.FALL:
			_bob_offset = move_toward(_bob_offset, 4.0, delta * 60.0)
		_:
			_bob_offset = move_toward(_bob_offset, 0.0, delta * 40.0)
			_lean_x    = move_toward(_lean_x,    0.0, delta * 80.0)

func _draw() -> void:
	var b := _bob_offset    # vertical bob
	var l := _lean_x        # horizontal lean

	# ── Backpack ───────────────────────────────────────────────────
	draw_rect(Rect2(10 + l, -42 + b, 10, 28), C_PACK)

	# ── Torso (jacket) ─────────────────────────────────────────────
	draw_rect(Rect2(-13 + l, -46 + b, 25, 34), C_JACKET)

	# ── Arms ───────────────────────────────────────────────────────
	match draw_state:
		DrawState.CLIMB, DrawState.AXE_HANG:
			# Arms up
			draw_rect(Rect2(-20 + l, -60 + b, 8, 20), C_JACKET)
			draw_rect(Rect2(12 + l,  -60 + b, 8, 20), C_JACKET)
		_:
			# Arms at sides
			draw_rect(Rect2(-20 + l, -44 + b, 8, 18), C_JACKET)
			draw_rect(Rect2(12 + l,  -44 + b, 8, 18), C_JACKET)

	# ── Rope coil on chest ─────────────────────────────────────────
	draw_arc(Vector2(-2 + l, -32 + b), 6, 0, TAU * 0.7, 12, C_ROPE, 2.0)

	# ── Legs ───────────────────────────────────────────────────────
	if draw_state == DrawState.WALK:
		var kick := sin(_step_timer) * 5.0
		draw_rect(Rect2(-13 + l, -12 + b, 10, 20 + kick), C_PANTS)
		draw_rect(Rect2( 3 + l,  -12 + b, 10, 20 - kick), C_PANTS)
	else:
		draw_rect(Rect2(-13 + l, -12 + b, 10, 20), C_PANTS)
		draw_rect(Rect2(  3 + l, -12 + b, 10, 20), C_PANTS)

	# ── Boots ──────────────────────────────────────────────────────
	draw_rect(Rect2(-14 + l, 7 + b, 12, 7), C_BOOT)
	draw_rect(Rect2(  2 + l, 7 + b, 12, 7), C_BOOT)
	# Crampon spikes (4 each)
	for i in 4:
		draw_line(Vector2(-14 + l + i * 3, 14 + b),
				  Vector2(-14 + l + i * 3, 18 + b), C_AXE, 1.5)
		draw_line(Vector2(  2 + l + i * 3, 14 + b),
				  Vector2(  2 + l + i * 3, 18 + b), C_AXE, 1.5)

	# ── Head / Helmet ─────────────────────────────────────────────
	draw_circle(Vector2(0 + l, -54 + b), 12, C_HELMET)
	# Visor brim
	draw_rect(Rect2(-13 + l, -47 + b, 26, 4), C_HELMET)
	# Face
	draw_rect(Rect2(-7 + l, -56 + b, 14, 9), C_SKIN)
	# Goggles
	draw_rect(Rect2(-8 + l, -58 + b, 16, 7), C_GOGGLE)
	# Mouth / breath
	draw_rect(Rect2(-4 + l, -49 + b, 8, 3), Color(0.9, 0.9, 0.95, 0.5))

	# ── Ice axe ────────────────────────────────────────────────────
	if draw_state in [DrawState.AXE_HANG, DrawState.CLIMB]:
		# Axe raised overhead
		draw_line(Vector2(-16 + l, -42 + b), Vector2(-24 + l, -72 + b),
				  C_AXE_HND, 3.5)
		draw_line(Vector2(-24 + l, -72 + b), Vector2(-10 + l, -78 + b),
				  C_AXE, 4.0)
		draw_circle(Vector2(-10 + l, -78 + b), 4, C_AXE)
	else:
		# Axe slung at side
		draw_line(Vector2(-14 + l, -38 + b), Vector2(-22 + l, -54 + b),
				  C_AXE_HND, 3.5)
		draw_line(Vector2(-22 + l, -54 + b), Vector2(-12 + l, -59 + b),
				  C_AXE, 4.0)
		draw_circle(Vector2(-12 + l, -59 + b), 4, C_AXE)

	# Dead state — red tint overlay
	if draw_state == DrawState.DEAD:
		draw_rect(Rect2(-14, -66, 30, 86), Color(1, 0, 0, 0.25))

# ─── Public ──────────────────────────────────────────────────────────
func set_state(s: DrawState) -> void:
	draw_state = s

func set_facing(right: bool) -> void:
	scale.x = 1.0 if right else -1.0
