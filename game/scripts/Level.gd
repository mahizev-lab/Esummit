## Level.gd
## Manages the active mountain level.
## On _ready: spawns prototype StaticBody2D terrain so the game is
## immediately playable without a TileMap (Step 7 replaces this with
## a full authored tilemap and parallax backgrounds).
##
## Altitude mapping:
##   World Y 1820  →  5364 m (Base Camp)
##   World Y -1665 →  8849 m (Summit)
##   Formula: altitude = (BASE_CAMP_Y - player.y) / PX_PER_METRE + 5364
extends Node2D

# ─── Altitude constants ──────────────────────────────────────────────
const PX_PER_METRE := 14.34
const BASE_CAMP_Y  := 1820.0

# ─── Node refs ───────────────────────────────────────────────────────
@onready var _camera:      Camera2D          = $Camera2D
@onready var _mountain:    Node2D            = $Mountain
@onready var _checkpoints: Node2D            = $Checkpoints
@onready var _player:      CharacterBody2D   = $Player

var _checkpoint_scene    := preload("res://scenes/Checkpoint.tscn")
var _anchor_scene        := preload("res://scenes/IceScrewAnchor.tscn")

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	_attach_camera_to_player()
	_create_prototype_terrain()
	_place_checkpoints()
	EventBus.player_respawned.connect(_on_player_respawned)
	EventBus.rope_anchor_deployed.connect(_on_rope_anchor_deployed)

func _process(_delta: float) -> void:
	_update_altitude()

# ─── Altitude tracking ───────────────────────────────────────────────
func _update_altitude() -> void:
	var metres := (BASE_CAMP_Y - _player.global_position.y) / PX_PER_METRE + 5364.0
	GameManager.set_altitude(metres)

# ─── Camera ──────────────────────────────────────────────────────────
func _attach_camera_to_player() -> void:
	_camera.global_position = _player.global_position
	var rt := RemoteTransform2D.new()
	rt.name             = "CameraTarget"
	rt.remote_path      = _camera.get_path()
	rt.update_rotation  = false
	rt.update_scale     = false
	_player.add_child(rt)

# ─── Prototype Terrain ───────────────────────────────────────────────
## Spawns StaticBody2D rectangles that form a climbable mountain path.
## Layout: 11 platforms zig-zagging upward, 2 cliff walls for wall-slide.
## Each platform gap is ≈ 200 px (within single-jump range of 209 px).
##
##  x=center, y=top-edge, w=width, h=thickness, label
const _PLATFORMS := [
	# Ground / Base Camp pad
	[540,   1820, 1200, 60,  "Ground"],

	# Boundary walls (keep player inside the prototype level)
	[20,     900, 40,  2800, "BoundaryLeft"],
	[1060,   900, 40,  2800, "BoundaryRight"],

	# ── Ledges ascending ────────────────────────────────────────
	# Each row shifts left/right ~300 px from the previous so the
	# path zigzags and forces horizontal movement.
	[260,   1620, 360, 28,  "Ledge1"],    # 200 px above ground
	[720,   1420, 320, 28,  "Ledge2"],    # 200 px above Ledge1
	[240,   1220, 300, 28,  "Ledge3"],    # 200 px above Ledge2
	[700,   1020, 280, 28,  "Camp1"],     # Camp 1 — 200 px above Ledge3
	[250,    820, 260, 28,  "Ledge5"],    # 200 px above Camp1
	[700,    620, 240, 28,  "Camp2"],     # Camp 2
	[300,    420, 220, 28,  "Camp3"],     # Camp 3
	[680,    220, 200, 28,  "Camp4"],     # Camp 4
	[380,     20, 180, 28,  "DeathZone"], # Death Zone approach
	[540,   -160, 160, 40,  "Summit"],    # 8849 m — wide so it feels monumental
]

## Cliff walls — tall vertical faces for wall-slide practice.
const _WALLS := [
	# [center_x, center_y, width, height, label]
	[80,   1220, 40, 420, "CliffLeft1"],   # between Ledge2 and Ledge3
	[960,  1020, 40, 420, "CliffRight1"],  # between Ledge3 and Camp1
	[80,    620, 40, 420, "CliffLeft2"],   # between Camp1 and Camp2
	[960,   420, 40, 420, "CliffRight2"],  # between Camp2 and Camp3
	[80,    220, 40, 420, "CliffLeft3"],   # between Camp3 and Camp4
]

func _create_prototype_terrain() -> void:
	for data in _PLATFORMS:
		_spawn_rect(data[0], data[1], data[2], data[3], data[4], Color(0.58, 0.62, 0.70))

	for data in _WALLS:
		_spawn_rect(data[0], data[1], data[2], data[3], data[4], Color(0.50, 0.54, 0.62))

	# Decorative snow caps on each ledge (visual only, no collision)
	for data in _PLATFORMS:
		if data[4] != "Ground":
			_spawn_snow_cap(data[0], data[1], data[2])

func _spawn_rect(cx: float, cy: float, w: float, h: float,
				 label: String, col: Color) -> void:
	## cy is treated as the TOP edge of the platform in world-space Y.
	## Body is placed at the CENTER of the rectangle so that
	## RectangleShape2D (always centered at body origin) aligns exactly
	## with the visual Polygon2D.
	var body := StaticBody2D.new()
	body.name            = label
	body.collision_layer = 2   # Player masks layer 2
	body.collision_mask  = 0
	body.global_position = Vector2(cx, cy + h * 0.5)  # center of rect

	# Collision shape — centered at body origin automatically
	var shape := CollisionShape2D.new()
	var rect  := RectangleShape2D.new()
	rect.size   = Vector2(w, h)
	shape.shape = rect
	body.add_child(shape)

	# Visual: Polygon2D is a proper Node2D subclass — no Control layout issues
	var half_w := w * 0.5
	var half_h := h * 0.5
	var poly   := Polygon2D.new()
	poly.polygon = PackedVector2Array([
		Vector2(-half_w, -half_h),
		Vector2( half_w, -half_h),
		Vector2( half_w,  half_h),
		Vector2(-half_w,  half_h),
	])
	poly.color = col
	body.add_child(poly)

	# Horizontal strata lines for rock texture (Line2D — also Node2D-native)
	for i in range(1, int(h / 10)):
		var line := Line2D.new()
		var y_pos := -half_h + i * 10.0
		line.points        = PackedVector2Array([Vector2(-half_w, y_pos),
												 Vector2( half_w, y_pos)])
		line.width         = 1.0
		line.default_color = Color(col.r * 0.80, col.g * 0.80, col.b * 0.80, 0.35)
		body.add_child(line)

	_mountain.add_child(body)

func _spawn_snow_cap(cx: float, cy: float, w: float) -> void:
	## Thin snow layer sitting ON TOP of a platform whose top edge is at cy.
	## Uses Polygon2D added directly to _mountain (world coords = node coords
	## when _mountain is at the origin).
	var half_w := w * 0.5
	var snow   := Polygon2D.new()
	snow.polygon = PackedVector2Array([
		Vector2(cx - half_w, cy - 5),
		Vector2(cx + half_w, cy - 5),
		Vector2(cx + half_w, cy),
		Vector2(cx - half_w, cy),
	])
	snow.color = Color(0.93, 0.96, 1.0, 0.90)
	_mountain.add_child(snow)

# ─── Checkpoints ─────────────────────────────────────────────────────
## Placed at each camp on the climbing path.
const _CHECKPOINT_ALTITUDES := [5364.0, 6065.0, 6400.0, 7162.0, 7906.0, 8400.0]

func _place_checkpoints() -> void:
	var saved_index := SaveSystem.get_checkpoint()
	for i in _CHECKPOINT_ALTITUDES.size():
		var alt := _CHECKPOINT_ALTITUDES[i]
		var y   := BASE_CAMP_Y - (alt - 5364.0) * PX_PER_METRE
		var cp  := _checkpoint_scene.instantiate() as Node2D
		cp.checkpoint_index  = i
		cp.global_position   = Vector2(540.0, y - 60.0)
		if i <= saved_index:
			cp.set_activated(true)
		_checkpoints.add_child(cp)

# ─── Respawn ─────────────────────────────────────────────────────────
func _on_rope_anchor_deployed(world_pos: Vector2) -> void:
	var anchor := _anchor_scene.instantiate() as Node2D
	anchor.global_position = world_pos
	_mountain.add_child(anchor)

func _on_player_respawned(checkpoint_index: int) -> void:
	var cps := _checkpoints.get_children()
	if checkpoint_index < cps.size():
		var target_pos: Vector2 = cps[checkpoint_index].global_position + Vector2(0, -50)
		_player.global_position = target_pos
		_player.velocity        = Vector2.ZERO
