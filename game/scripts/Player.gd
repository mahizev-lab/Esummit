## Player.gd
## CharacterBody2D controller for Everest: Summit 8849.
## Handles: walk, jump, coyote-time, jump-buffer, double-jump,
##          wall-slide, wall-jump, ice-axe hang/haul, ladder climbing,
##          wind force, fall-damage detection.
## Sub-systems (Stamina, Oxygen, Health, Inventory, Upgrades) live as
## child nodes and communicate via EventBus.
extends CharacterBody2D

# ─── Export tuning ───────────────────────────────────────────────────
@export_group("Movement")
@export var walk_speed:        float = 260.0
@export var acceleration:      float = 1800.0
@export var friction:          float = 2400.0
@export var air_friction:      float = 500.0
@export var jump_velocity:     float = -640.0
@export var double_jump_vel:   float = -520.0
@export var fall_gravity_mult: float = 1.6
@export var max_fall_speed:    float = 1200.0

@export_group("Climbing")
@export var climb_speed:       float = 180.0
@export var wall_slide_speed:  float = 80.0
@export var wall_jump_x:       float = 320.0
@export var wall_jump_y:       float = -560.0

@export_group("Ice Axe")
@export var axe_haul_force:    float = 700.0

# ─── State machine ───────────────────────────────────────────────────
enum State {
	IDLE, WALK, JUMP, FALL, WALL_SLIDE,
	WALL_JUMP, CLIMB, AXE_HANG, DEAD
}
var state: State = State.IDLE

# ─── Internal tracking ───────────────────────────────────────────────
var _can_double_jump  := false
var _coyote_active    := false
var _jump_buffered    := false
var _facing_right     := true
var _on_ladder        := false
var _axe_embedded     := false
var _wind_force       := Vector2.ZERO

# Sub-system references (populated in _ready)
var _stamina: Node = null
var _oxygen:  Node = null
var _health:  Node = null
var _inv:     Node = null

# ─── Node references ─────────────────────────────────────────────────
@onready var _sprite:         PlayerSprite = $PlayerSprite
@onready var _axe_node:       IceAxe       = $IceAxe
@onready var _wall_left:      RayCast2D    = $WallDetectorLeft
@onready var _wall_right:     RayCast2D    = $WallDetectorRight
@onready var _coyote_timer:   Timer        = $CoyoteTimer
@onready var _jump_buf_timer: Timer        = $JumpBufferTimer
@onready var _footstep_timer: Timer        = $FootstepTimer

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	_stamina = get_node_or_null("StaminaSystem")
	_oxygen  = get_node_or_null("OxygenSystem")
	_health  = get_node_or_null("HealthSystem")
	_inv     = get_node_or_null("Inventory")
	add_to_group("player")

	_coyote_timer.timeout.connect(func(): _coyote_active = false)
	_jump_buf_timer.timeout.connect(func(): _jump_buffered = false)

	# Ice axe signals
	_axe_node.embedded.connect(_on_axe_embedded)
	_axe_node.released.connect(_on_axe_released)

	EventBus.wind_strength_changed.connect(_on_wind_changed)
	EventBus.player_respawned.connect(_on_respawned)

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return

	# Snapshot grounded state BEFORE gravity/movement alter it (for fall-damage detection).
	var grounded_last_frame := is_on_floor()

	# 1. Gravity (runs before input so floor-push is applied first)
	_apply_gravity(delta)
	# 2. Horizontal movement + vertical (ladder / axe)
	_handle_horizontal(delta)
	_handle_vertical(delta)
	# 3. Jump (may override velocity.y; must come after vertical for axe-hang jump)
	_try_jump()
	# 4. Physics step — capture downward speed just before slide resolves
	var pre_slide_vy := velocity.y
	move_and_slide()
	# 5. Fall-damage: player just landed after being airborne with downward velocity
	if is_on_floor() and not grounded_last_frame and pre_slide_vy > 0.0 and _health != null:
		_health.take_fall_damage(pre_slide_vy)
	# Landing audio and camera shake (runs independently of health threshold)
	if is_on_floor() and not grounded_last_frame and pre_slide_vy > 0.0:
		if pre_slide_vy >= 600.0:
			AudioManager.play_event("land_hard", 0.0, 0.05)
			EventBus.screen_shake.emit(
				clampf((pre_slide_vy - 600.0) / 600.0 * 0.7, 0.10, 0.70), 0.30)
		else:
			AudioManager.play_event("land_soft", 0.0, 0.10)
	# 6. Derive state from collision results
	_update_state(delta)
	# 7. Sync visuals
	_update_sprite()

# ─── Input ───────────────────────────────────────────────────────────
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_just_pressed("jump"):
		_jump_buffered = true
		_jump_buf_timer.start()
	if event.is_action_just_pressed("use_ice_axe"):
		_try_swing_axe()
	if event.is_action_just_pressed("open_inventory"):
		EventBus.inventory_opened.emit()

# ─── Gravity ─────────────────────────────────────────────────────────
func _apply_gravity(delta: float) -> void:
	# Ladder and axe-hang both suppress gravity
	if _on_ladder or _axe_embedded:
		return
	if is_on_floor():
		velocity.y = 4.0  # keeps is_on_floor() reliable on slopes
		return
	var grav: float = ProjectSettings.get_setting("physics/2d/default_gravity")
	if velocity.y > 0.0:
		grav *= fall_gravity_mult
	velocity.y = minf(velocity.y + grav * delta, max_fall_speed)
	# Wall-slide clamps fall speed (applied in gravity so it's before move_and_slide)
	if _is_wall_touching() and velocity.y > wall_slide_speed:
		velocity.y = wall_slide_speed

# ─── Horizontal movement ─────────────────────────────────────────────
func _handle_horizontal(delta: float) -> void:
	var dir := Input.get_axis("move_left", "move_right")

	# Speed multipliers — evaluated in priority order (worst penalty wins first).
	var speed_mult := 1.0
	if _stamina != null and _stamina.is_exhausted:
		speed_mult *= 0.50   # exhausted: 50% speed
	elif _oxygen != null and _oxygen.is_low_oxygen:
		speed_mult *= 0.70   # low O₂: 70% speed (not stacked with exhaustion)
	# Frostbite speed penalty stacks on top of the above.
	if _health != null:
		match _health.frostbite_stage:
			1: speed_mult *= 0.90   # mild frostbite: −10%
			2: speed_mult *= 0.75   # severe frostbite: −25%

	if dir != 0.0:
		_facing_right = dir > 0.0
		var target := walk_speed * speed_mult * dir + _wind_force.x
		velocity.x   = move_toward(velocity.x, target, acceleration * delta)
		# Sustained running drains stamina (on ground only, not when already exhausted).
		# Severe frostbite increases all stamina costs by 20%.
		if is_on_floor() and _stamina != null and not _stamina.is_exhausted:
			_stamina.drain_per_second(6.0 * _frostbite_drain_mult(), delta)
	else:
		var frict := friction if is_on_floor() else air_friction
		velocity.x = move_toward(velocity.x, _wind_force.x, frict * delta)

# ─── Vertical (ladder / ice-axe) ─────────────────────────────────────
func _handle_vertical(delta: float) -> void:
	var dir := Input.get_axis("climb_up", "climb_down")

	if _on_ladder:
		velocity.y = dir * climb_speed
		if _stamina and absf(dir) > 0.1:
			_stamina.drain_per_second(12.0 * _frostbite_drain_mult(), delta)

	elif _axe_embedded:
		# dir < 0 = climb_up: haul toward axe
		if dir < 0.0:
			var to_axe := _axe_node.get_embed_pos() - global_position
			if to_axe.length() < 28.0:
				# Reached the axe — release and give a small upward boost
				_release_axe_embed()
				velocity.y = jump_velocity * 0.35
			else:
				velocity = to_axe.normalized() * axe_haul_force
			if _stamina:
				_stamina.drain_per_second(18.0 * _frostbite_drain_mult(), delta)
		elif dir > 0.0:
			# Hold down to slide down the rope slowly
			velocity.y = move_toward(velocity.y, 150.0, 500.0 * delta)
			velocity.x = move_toward(velocity.x, 0.0, 300.0 * delta)
		else:
			# Neutral hang — dampen all motion
			velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)

# ─── Jump ────────────────────────────────────────────────────────────
func _try_jump() -> void:
	if not _jump_buffered:
		return

	# Cannot jump at all when exhausted
	if _stamina != null and _stamina.is_exhausted:
		_jump_buffered = false
		_jump_buf_timer.stop()
		return

	# Axe-hang jump: release axe and leap
	if _axe_embedded:
		_release_axe_embed()
		_do_jump(jump_velocity * 0.85)
		return

	if is_on_floor() or _coyote_active:
		_do_jump(jump_velocity)
		return

	# Wall jump
	if _is_wall_touching() and not is_on_floor():
		var dir := 1.0 if _wall_left.is_colliding() else -1.0
		velocity.x    = dir * wall_jump_x
		_do_jump(wall_jump_y)
		_can_double_jump = true   # wall-jump restores double-jump
		return

	# Double jump (costs stamina)
	if _can_double_jump and (_stamina == null or _stamina.current >= 20.0):
		_do_jump(double_jump_vel)
		_can_double_jump = false
		if _stamina:
			_stamina.drain(20.0)

func _do_jump(v: float) -> void:
	velocity.y     = v
	AudioManager.play_event("jump", 0.0, 0.06)
	_coyote_active = false
	_jump_buffered = false
	_jump_buf_timer.stop()
	if _stamina:
		_stamina.drain(8.0)

# ─── State machine ───────────────────────────────────────────────────
func _update_state(delta: float) -> void:
	var was_grounded := state in [State.IDLE, State.WALK]

	if state == State.AXE_HANG and _axe_embedded:
		return  # IceAxe signals drive exit from this state

	if is_on_floor():
		_can_double_jump = true
		state = State.IDLE if absf(velocity.x) < 10.0 else State.WALK
	elif _on_ladder:
		state = State.CLIMB
	elif _is_wall_touching() and velocity.y > 0.0:
		state = State.WALL_SLIDE
		if _stamina:
			_stamina.drain_per_second(6.0 * _frostbite_drain_mult(), delta)
	elif velocity.y < 0.0:
		state = State.JUMP
	else:
		state = State.FALL
		# Coyote window: only activate when walking off a ledge (not from jump)
		if was_grounded:
			_coyote_active = true
			_coyote_timer.start()

# ─── Sprite update ───────────────────────────────────────────────────
func _update_sprite() -> void:
	_sprite.set_facing(_facing_right)
	var ds: PlayerSprite.DrawState
	match state:
		State.WALK:       ds = PlayerSprite.DrawState.WALK
		State.JUMP:       ds = PlayerSprite.DrawState.JUMP
		State.FALL:       ds = PlayerSprite.DrawState.FALL
		State.WALL_SLIDE: ds = PlayerSprite.DrawState.WALL_SLIDE
		State.CLIMB:      ds = PlayerSprite.DrawState.CLIMB
		State.AXE_HANG:   ds = PlayerSprite.DrawState.AXE_HANG
		State.DEAD:       ds = PlayerSprite.DrawState.DEAD
		_:                ds = PlayerSprite.DrawState.IDLE
	_sprite.set_state(ds)

# ─── Ice Axe ─────────────────────────────────────────────────────────
func _try_swing_axe() -> void:
	if _axe_embedded:
		_release_axe_embed()
		return
	if _axe_node.is_in_flight():
		return
	if _stamina and _stamina.current < 10.0:
		EventBus.show_notification.emit("Too tired to swing!", 1.5)
		return
	_axe_node.swing(_facing_right)
	AudioManager.play_event("axe_swing", -2.0, 0.08)
	if _stamina:
		_stamina.drain(10.0)

func _on_axe_embedded(_world_pos: Vector2) -> void:
	AudioManager.play_event("axe_embed", 0.0, 0.05)
	_axe_embedded = true
	state         = State.AXE_HANG
	velocity.y    = 0.0

func _on_axe_released() -> void:
	_axe_embedded = false
	# _update_state will set the correct state (FALL/JUMP) next frame

func _release_axe_embed() -> void:
	_axe_embedded = false
	_axe_node.release()

# ─── Ladder callbacks (called by ladder Area2D bodies) ───────────────
func enter_ladder() -> void:
	_on_ladder = true

func exit_ladder() -> void:
	_on_ladder = false
	velocity.y = 0.0

# ─── Wind ────────────────────────────────────────────────────────────
func _on_wind_changed(strength: float) -> void:
	_wind_force = Vector2(strength * 140.0, 0.0)

# ─── Death / Respawn ─────────────────────────────────────────────────
func die() -> void:
	if state == State.DEAD:
		return
	state    = State.DEAD
	velocity = Vector2.ZERO
	EventBus.player_died.emit()

func _on_respawned(_cp_index: int) -> void:
	state         = State.IDLE
	_axe_embedded = false
	_on_ladder    = false
	velocity      = Vector2.ZERO

# ─── Helpers ─────────────────────────────────────────────────────────
func _is_wall_touching() -> bool:
	return _wall_left.is_colliding() or _wall_right.is_colliding()

## Returns 1.2 under severe frostbite, 1.0 otherwise.
## Multiplied into all stamina drain calls so frostbite increases expenditure.
func _frostbite_drain_mult() -> float:
	if _health != null and _health.frostbite_stage >= 2:
		return 1.20
	return 1.0
