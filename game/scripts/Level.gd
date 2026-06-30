## Level.gd
## Manages the active mountain level.
##
## Altitude mapping (game scale — compressed for playability):
##   PX_PER_METRE = 2.0  →  6970 px covers the full 5364–8849 m range.
##   Formula: altitude_m = (BASE_CAMP_Y - player.y) / PX_PER_METRE + 5364
##
## Zone Y boundaries (top edge of zone entrance platform):
##   Base Camp  5364 m  y ≈  1820
##   Camp 1     6065 m  y ≈   418
##   Camp 2     6400 m  y ≈  -252   (ice begins here)
##   Camp 3     7162 m  y ≈ -1776
##   Camp 4     7906 m  y ≈ -3264
##   Death Zone 8000 m  y ≈ -3452
##   Summit     8849 m  y ≈ -5150
extends Node2D

# ─── Altitude constants ──────────────────────────────────────────────
const PX_PER_METRE := 2.0
const BASE_CAMP_Y  := 1820.0
const SUMMIT_Y     := -5150.0   # approx; exact depends on platform cy

# ─── Node refs ───────────────────────────────────────────────────────
@onready var _camera:      Camera2D        = $Camera2D
@onready var _mountain:    Node2D          = $Mountain
@onready var _checkpoints: Node2D          = $Checkpoints
@onready var _player:      CharacterBody2D = $Player

var _checkpoint_scene := preload("res://scenes/Checkpoint.tscn")
var _anchor_scene     := preload("res://scenes/IceScrewAnchor.tscn")
var _shake_script     := preload("res://scripts/ScreenShake.gd")

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	_attach_camera_to_player()
	_spawn_screen_shake()
	_create_terrain()
	_create_kill_zone()
	_place_checkpoints()
	EventBus.player_respawned.connect(_on_player_respawned)
	EventBus.rope_anchor_deployed.connect(_on_rope_anchor_deployed)

func _process(_delta: float) -> void:
	_update_altitude()

# ─── Altitude tracking ───────────────────────────────────────────────
func _update_altitude() -> void:
	var metres := (BASE_CAMP_Y - _player.global_position.y) / PX_PER_METRE + 5364.0
	GameManager.set_altitude(clampf(metres, 5364.0, 8849.0))

# ─── Camera ──────────────────────────────────────────────────────────
func _attach_camera_to_player() -> void:
	_camera.global_position = _player.global_position
	var rt := RemoteTransform2D.new()
	rt.name            = "CameraTarget"
	rt.remote_path     = _camera.get_path()
	rt.update_rotation = false
	rt.update_scale    = false
	_player.add_child(rt)

# ─── Terrain platform data ───────────────────────────────────────────
## Each entry: [center_x, top_y, width, height, label]
## Platforms are spaced 200 px apart vertically — within normal jump range.
## Alternating left (x≈280) / right (x≈700) zigzag forces horizontal movement.
const _PLATFORMS: Array = [
	# ── Ground pad & boundaries ───────────────────────────────────────
	[540,  1820, 1200,  60, "Ground"],

	# Boundary walls span the entire level height (top_y + height = bottom)
	[  20, -6000,  40, 9980, "BoundaryLeft"],
	[1060, -6000,  40, 9980, "BoundaryRight"],

	# ── BASE CAMP  (≈5364–6065 m) ─────────────────────────────────────
	[280,  1620, 360, 28, "BC_Ledge1"],
	[740,  1420, 320, 28, "BC_Ledge2"],
	[280,  1220, 300, 28, "BC_Ledge3"],
	[740,  1020, 280, 28, "BC_Ledge4"],
	[280,   820, 260, 28, "BC_Ledge5"],
	[700,   618, 300, 40, "Camp1_Pad"],   # wide rest platform

	# ── CAMP 1  (≈6065–6400 m) ────────────────────────────────────────
	[280,   418, 240, 28, "C1_Step1"],
	[720,   218, 220, 28, "C1_Step2"],
	[280,    18, 200, 28, "C1_Step3"],
	[700,  -182, 280, 40, "Camp2_Pad"],   # wide rest platform

	# ── CAMP 2  (≈6400–7162 m) — ice begins ───────────────────────────
	[280,  -382, 200, 28, "C2_Ice1"],
	[720,  -582, 200, 28, "C2_Ice2"],
	[280,  -782, 200, 28, "C2_Ice3"],
	[720,  -982, 200, 28, "C2_Ice4"],
	[280, -1182, 200, 28, "C2_Ice5"],
	[700, -1382, 260, 40, "Camp3_Pad"],   # wide rest platform

	# ── CAMP 3  (≈7162–7906 m) ────────────────────────────────────────
	[280, -1582, 180, 28, "C3_Deep1"],
	[720, -1782, 180, 28, "C3_Deep2"],
	[280, -1982, 180, 28, "C3_Deep3"],
	[720, -2182, 180, 28, "C3_Deep4"],
	[280, -2382, 180, 28, "C3_Deep5"],
	[700, -2582, 240, 40, "Camp4_Pad"],   # wide rest platform

	# ── DEATH ZONE  (≈8000 m +) ───────────────────────────────────────
	[280, -2782, 160, 28, "DZ_1"],
	[720, -2982, 160, 28, "DZ_2"],
	[280, -3182, 160, 28, "DZ_3"],
	[720, -3382, 160, 28, "DZ_4"],
	[280, -3582, 160, 28, "DZ_5"],
	[720, -3782, 160, 28, "DZ_6"],
	[280, -3982, 160, 28, "DZ_7"],
	[720, -4182, 150, 28, "DZ_8"],
	[360, -4382, 140, 28, "DZ_9"],
	[680, -4582, 140, 28, "DZ_10"],
	[380, -4782, 130, 28, "DZ_11"],   # narrowing toward summit

	# ── SUMMIT  (≈8849 m) ─────────────────────────────────────────────
	[540, -4982, 260, 55, "Summit"],   # wide and monumental
]

## Wall segments — tall faces for wall-slide practice.
## Each entry: [center_x, top_y, width, height, label]
const _WALLS: Array = [
	[ 80,   820,  40, 400, "WallL_BC1"],
	[960,   618,  40, 400, "WallR_BC1"],
	[ 80,   218,  40, 400, "WallL_C1"],
	[960,  -182,  40, 400, "WallR_C1"],
	[ 80,  -582,  40, 400, "WallL_C2"],
	[960,  -982,  40, 400, "WallR_C2"],
	[ 80, -1782,  40, 400, "WallL_C3"],
	[960, -2382,  40, 400, "WallR_C3"],
	[ 80, -2982,  40, 400, "WallL_DZ"],
	[960, -3582,  40, 400, "WallR_DZ"],
]

# ─── Terrain creation ────────────────────────────────────────────────
func _create_terrain() -> void:
	for data in _PLATFORMS:
		var top_y := float(data[1])
		var col   := _zone_color_for_y(top_y)
		_spawn_rect(float(data[0]), top_y, float(data[2]), float(data[3]), data[4], col)

	for data in _WALLS:
		var top_y   := float(data[1])
		var base    := _zone_color_for_y(top_y)
		var wall_col := Color(base.r * 0.82, base.g * 0.82, base.b * 0.84)
		_spawn_rect(float(data[0]), top_y, float(data[2]), float(data[3]), data[4], wall_col)

	# Snow caps — appear from Camp 1 upward, thicken with altitude.
	for data in _PLATFORMS:
		if data[4] in ["Ground", "BoundaryLeft", "BoundaryRight"]:
			continue
		var top_y := float(data[1])
		var alt   := (BASE_CAMP_Y - top_y) / PX_PER_METRE + 5364.0
		if alt >= 6065.0:
			var thickness := clampf((alt - 6065.0) / 2000.0 * 8.0 + 3.0, 3.0, 12.0)
			_spawn_snow_cap(float(data[0]), top_y, float(data[2]), thickness)

## Returns the platform fill colour for the given world-space top-edge Y.
func _zone_color_for_y(top_y: float) -> Color:
	var alt := (BASE_CAMP_Y - top_y) / PX_PER_METRE + 5364.0
	if alt >= 8000.0:
		return Color(0.78, 0.86, 0.94)   # Death Zone — pale ice blue
	elif alt >= 7906.0:
		return Color(0.70, 0.80, 0.89)   # Camp 4 — blue ice
	elif alt >= 7162.0:
		return Color(0.58, 0.68, 0.80)   # Camp 3 — blue-grey ice
	elif alt >= 6400.0:
		return Color(0.52, 0.62, 0.72)   # Camp 2 — rocky ice
	elif alt >= 6065.0:
		return Color(0.60, 0.62, 0.66)   # Camp 1 — lighter rock
	else:
		return Color(0.52, 0.54, 0.58)   # Base Camp — grey rock

func _spawn_rect(cx: float, cy: float, w: float, h: float,
				 label: String, col: Color) -> void:
	## cy = TOP edge in world-space Y.
	## Body placed at center so RectangleShape2D aligns with Polygon2D.
	var body := StaticBody2D.new()
	body.name            = label
	body.collision_layer = 2
	body.collision_mask  = 0
	body.global_position = Vector2(cx, cy + h * 0.5)

	var shape      := CollisionShape2D.new()
	var rect_shape := RectangleShape2D.new()
	rect_shape.size = Vector2(w, h)
	shape.shape     = rect_shape
	body.add_child(shape)

	var half_w := w * 0.5
	var half_h := h * 0.5
	var poly   := Polygon2D.new()
	poly.polygon = PackedVector2Array([
		Vector2(-half_w, -half_h), Vector2(half_w, -half_h),
		Vector2( half_w,  half_h), Vector2(-half_w, half_h),
	])
	poly.color = col
	body.add_child(poly)

	# Horizontal strata lines — rock/ice texture
	var strata_count := int(h / 10)
	for i in range(1, strata_count):
		var line := Line2D.new()
		var yp   := -half_h + i * 10.0
		line.points        = PackedVector2Array([Vector2(-half_w, yp), Vector2(half_w, yp)])
		line.width         = 1.0
		line.default_color = Color(col.r * 0.78, col.g * 0.78, col.b * 0.80, 0.30)
		body.add_child(line)

	_mountain.add_child(body)

func _spawn_snow_cap(cx: float, cy: float, w: float, thickness: float) -> void:
	## Snow layer sitting on top of a platform whose top edge is at cy.
	var half_w := w * 0.5
	var snow   := Polygon2D.new()
	snow.polygon = PackedVector2Array([
		Vector2(cx - half_w, cy - thickness),
		Vector2(cx + half_w, cy - thickness),
		Vector2(cx + half_w, cy),
		Vector2(cx - half_w, cy),
	])
	snow.color = Color(0.93, 0.96, 1.0, 0.88)
	_mountain.add_child(snow)

# ─── Kill zone ───────────────────────────────────────────────────────
## Area2D at the bottom of the level. Falling below y = 2000 kills the player.
func _create_kill_zone() -> void:
	var kz    := Area2D.new()
	kz.name           = "KillZone"
	kz.collision_layer = 0
	kz.collision_mask  = 1   # listens for player (layer 1)
	kz.body_entered.connect(_on_kill_zone_body_entered)

	var shape := CollisionShape2D.new()
	var rect  := RectangleShape2D.new()
	rect.size = Vector2(6000, 200)
	shape.shape = rect
	kz.position = Vector2(540, 2100)
	kz.add_child(shape)
	add_child(kz)

func _on_kill_zone_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		var hp: Node = body.get_node_or_null("HealthSystem")
		if hp != null:
			hp.take_damage(9999.0, "fall")
		elif body.has_method("die"):
			body.die()

# ─── Checkpoints ─────────────────────────────────────────────────────
## Altitude of each checkpoint in metres.
const _CHECKPOINT_ALTITUDES: Array[float] = [
	5364.0,   # 0 — Base Camp  (start)
	6065.0,   # 1 — Camp 1
	6400.0,   # 2 — Camp 2
	7162.0,   # 3 — Camp 3
	7906.0,   # 4 — Camp 4
	8400.0,   # 5 — Upper Death Zone approach
]

func _place_checkpoints() -> void:
	var saved_index := SaveSystem.get_checkpoint()
	for i in _CHECKPOINT_ALTITUDES.size():
		var alt := _CHECKPOINT_ALTITUDES[i]
		var y   := BASE_CAMP_Y - (alt - 5364.0) * PX_PER_METRE
		var cp  := _checkpoint_scene.instantiate() as Node2D
		cp.checkpoint_index = i
		cp.global_position  = Vector2(540.0, y - 60.0)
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

# ─── Screen shake ────────────────────────────────────────────────────
func _spawn_screen_shake() -> void:
	var shake := _shake_script.new()
	shake.name = "ScreenShake"
	_camera.add_child(shake)
