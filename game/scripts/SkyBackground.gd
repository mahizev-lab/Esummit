## SkyBackground.gd
## Procedural sky rendered as a Node2D child of a ParallaxLayer (SkyLayer,
## motion_scale = 0.05). Draws a large enough region to cover any camera
## position across the full level range after parallax drift.
##
## Visual elements:
##   Gradient sky  — shifts from daylight blue at Base Camp to near-space
##                   deep navy at the Summit (48 horizontal strips).
##   Stars         — fade in above Camp 3 (≈7162 m / t≈0.46).
##   Far ridge     — light distant mountain silhouette.
##   Near ridge    — darker, closer mountain wall.
##   Clouds        — fluffy white clusters, fade out above Camp 2 (t≈0.30).
extends Node2D

# ─── Render region ───────────────────────────────────────────────────
## Large enough to cover viewport + maximum parallax drift across
## the 7000 px level height at motion_scale 0.05 (≈350 px drift).
const LEFT   := -5000.0
const RIGHT  :=  5500.0
const TOP    := -7500.0
const BOTTOM :=  3000.0
const STRIPS :=  48

# ─── Pre-generated geometry ──────────────────────────────────────────
var _ridge_far  : PackedVector2Array
var _ridge_near : PackedVector2Array
var _clouds     : Array[Vector4]   # x, y, radius, alpha_seed  (Vector4)
var _stars      : Array[Vector3]   # x, y, radius              (Vector3)

var _altitude: float = 5364.0

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x3A7C91F2

	_ridge_far  = _build_ridge(rng, BOTTOM * 0.28, 260.0, 170.0)
	_ridge_near = _build_ridge(rng, BOTTOM * 0.36, 360.0, 210.0)

	_clouds.clear()
	for _i in 20:
		_clouds.append(Vector4(
			rng.randf_range(LEFT  * 0.65, RIGHT * 0.65),
			rng.randf_range(TOP   * 0.06, BOTTOM * 0.55),
			rng.randf_range(28.0, 68.0),
			rng.randf_range(0.45, 1.0)))

	_stars.clear()
	for _i in 70:
		_stars.append(Vector3(
			rng.randf_range(LEFT  * 0.80, RIGHT * 0.80),
			rng.randf_range(TOP,          TOP   * 0.20),
			rng.randf_range(0.5, 2.5)))

	EventBus.altitude_changed.connect(func(m: float) -> void:
		_altitude = m
		queue_redraw())

# ─── Ridge generator ─────────────────────────────────────────────────
func _build_ridge(rng: RandomNumberGenerator,
				  base_y: float, peak_h: float, spacing: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.append(Vector2(LEFT, base_y))
	var x := LEFT
	while x < RIGHT:
		pts.append(Vector2(x + spacing * 0.5,
						   base_y - rng.randf_range(peak_h * 0.25, peak_h)))
		x += spacing
		pts.append(Vector2(x, base_y - rng.randf_range(8.0, 45.0)))
	pts.append(Vector2(RIGHT, base_y))
	pts.append(Vector2(RIGHT, BOTTOM + 100.0))
	pts.append(Vector2(LEFT,  BOTTOM + 100.0))
	return pts

# ─── Draw ────────────────────────────────────────────────────────────
func _draw() -> void:
	# t = 0 at Base Camp (5364 m), t = 1 at Summit (8849 m)
	var t := clampf((_altitude - 5364.0) / 3485.0, 0.0, 1.0)

	_draw_sky(t)

	# Stars — fade in between Camp 3 and Camp 4 (t ≈ 0.46–0.70)
	if t > 0.42:
		var star_a := clampf((t - 0.42) / 0.28, 0.0, 1.0)
		for sv in _stars:
			draw_circle(Vector2(sv.x, sv.y), sv.z, Color(1, 1, 1, star_a * 0.88))

	# Distant ridge (lighter, further back)
	var far_col := Color(0.34, 0.40, 0.50, 0.42).lerp(
					Color(0.55, 0.64, 0.76, 0.30), t)
	draw_polygon(_ridge_far, PackedColorArray([far_col]))

	# Near ridge (darker, closer)
	var near_col := Color(0.22, 0.28, 0.36, 0.62).lerp(
					 Color(0.38, 0.50, 0.62, 0.45), t)
	draw_polygon(_ridge_near, PackedColorArray([near_col]))

	# Clouds — fade out from Camp 2 onward (t ≈ 0.30)
	if t < 0.55:
		var cloud_a := clampf((0.55 - t) / 0.35, 0.0, 1.0) * 0.28
		for cv in _clouds:
			_draw_cloud(cv.x, cv.y, cv.z, cloud_a * cv.w)

func _draw_sky(t: float) -> void:
	# Gradient colours: day-blue at base → near-space navy at summit.
	var top_lo := Color(0.30, 0.52, 0.86)   # Base Camp top
	var top_hi := Color(0.03, 0.05, 0.13)   # Summit top (approaching space)
	var bot_lo := Color(0.62, 0.78, 0.92)   # Base Camp horizon
	var bot_hi := Color(0.14, 0.20, 0.36)   # Summit horizon

	var top_col := top_lo.lerp(top_hi, t)
	var bot_col := bot_lo.lerp(bot_hi, t)

	var strip_h := (BOTTOM - TOP) / float(STRIPS)
	for i in STRIPS:
		var pct := float(i) / float(STRIPS)
		var col := top_col.lerp(bot_col, pct)
		# +1 overlap prevents sub-pixel gaps between strips
		draw_rect(Rect2(LEFT, TOP + i * strip_h, RIGHT - LEFT, strip_h + 1.0), col)

func _draw_cloud(cx: float, cy: float, r: float, a: float) -> void:
	var col := Color(1.0, 1.0, 1.0, a)
	draw_circle(Vector2(cx,            cy),           r,        col)
	draw_circle(Vector2(cx + r * 0.80, cy + r * 0.20), r * 0.72, col)
	draw_circle(Vector2(cx - r * 0.68, cy + r * 0.28), r * 0.58, col)
	draw_circle(Vector2(cx + r * 0.18, cy - r * 0.52), r * 0.62, col)
