## Player.gd
## CharacterBody2D controller for Everest: Summit 8849.
## Handles: walk, jump, coyote-time, jump-buffer, double-jump,
##          wall-slide, wall-jump, ice-axe embed/hang, ladder climbing,
##          wind force. Sub-systems (Stamina, Oxygen, Inventory, Upgrades)
##          live as child nodes and communicate via EventBus.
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
@export var axe_embed_dist:    float = 40.0
@export var axe_haul_force:    float = 700.0

# ─── State machine ───────────────────────────────────────────────────
enum State {
	IDLE, WALK, JUMP, FALL, WALL_SLIDE,
	WALL_JUMP, CLIMB, AXE_HANG, DEAD
}
var state: State = State.IDLE

# ─── Internal tracking ───────────────────────────────────────────────
var _can_double_jump := false
var _coyote_active   := false
var _jump_buffered   := false
var _facing_right    := true
var _on_ladder       := false
var _axe_embedded    := false
var _wind_force      := Vector2.ZERO

# Sub-system references (populated in _ready)
var _stamina: Node = null
var _oxygen:  Node = null
var _inv:     Node = null

# ─── Node references ─────────────────────────────────────────────────
@onready var _sprite:         PlayerSprite   = $PlayerSprite
@onready var _wall_left:      RayCast2D      = $WallDetectorLeft
@onready var _wall_right:     RayCast2D      = $WallDetectorRight
@onready var _coyote_timer:   Timer          = $CoyoteTimer
@onready var _jump_buf_timer: Timer          = $JumpBufferTimer
@onready var _axe_embed_tmr:  Timer          = $AxeEmbedTimer
@onready var _axe_node:       Node2D         = $IceAxe
@onready var _axe_hitbox:     Area2D         = $IceAxe/AxeHitbox
@onready var _footstep_timer: Timer          = $FootstepTimer

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	_stamina = get_node_or_null("StaminaSystem")
	_oxygen  = get_node_or_null("OxygenSystem")
	_inv     = get_node_or_null("Inventory")
	add_to_group("player")

	_coyote_timer.timeout.connect(func(): _coyote_active = false)
	_jump_buf_timer.timeout.connect(func(): _jump_buffered = false)
	_axe_embed_tmr.timeout.connect(_release_axe_embed)
	_axe_hitbox.body_entered.connect(_on_axe_hit_terrain)
	EventBus.wind_strength_changed.connect(_on_wind_changed)
	EventBus.player_respawned.connect(_on_respawned)

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return

	# 1. Gravity (modifies velocity.y before input is read)
	_apply_gravity(delta)
	# 2. Horizontal movement + vertical (ladder/axe)
	_handle_horizontal(delta)
	_handle_vertical(delta)
	# 3. Jump attempt (may override velocity.y)
	_try_jump()
	# 4. Apply physics step
	move_and_slide()
	# 5. Derive new state from collision results
	_update_state(delta)
	# 6. Visual update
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
	if _on_ladder or _axe_embedded:
		return
	if is_on_floor():
		# Push into floor to keep is_on_floor() reliable
		velocity.y = 4.0
		return
	var grav: float = ProjectSettings.get_setting("physics/2d/default_gravity")
	# Faster fall than rise
	if velocity.y > 0.0:
		grav *= fall_gravity_mult
	velocity.y = minf(velocity.y + grav * delta, max_fall_speed)
	# Wall-slide clamps fall speed
	if _is_wall_touching() and velocity.y > wall_slide_speed:
		velocity.y = wall_slide_speed

# ─── Horizontal movement ─────────────────────────────────────────────
func _handle_horizontal(delta: float) -> void:
	var dir := Input.get_axis("move_left", "move_right")
	if dir != 0.0:
		_facing_right = dir > 0.0
		var target := walk_speed * dir + _wind_force.x
		velocity.x   = move_toward(velocity.x, target, acceleration * delta)
	else:
		var frict := friction if is_on_floor() else air_friction
		velocity.x = move_toward(velocity.x, _wind_force.x, frict * delta)

# ─── Vertical (ladder / axe) ─────────────────────────────────────────
func _handle_vertical(delta: float) -> void:
	var dir := Input.get_axis("climb_up", "climb_down")
	if _on_ladder:
		velocity.y = dir * climb_speed
		if _stamina and abs(dir) > 0.1:
			_stamina.drain_per_second(12.0, delta)
	elif _axe_embedded:
		if dir < 0.0:
			velocity.y = move_toward(velocity.y, -axe_haul_force, 2000.0 * delta)
			if _stamina:
				_stamina.drain_per_second(18.0, delta)
		else:
			velocity.y = move_toward(velocity.y, 0.0, 600.0 * delta)

# ─── Jump ────────────────────────────────────────────────────────────
func _try_jump() -> void:
	if not _jump_buffered:
		return
	if is_on_floor() or _coyote_active:
		_do_jump(jump_velocity)
		return
	if _is_wall_touching() and not is_on_floor():
		var dir := 1.0 if _wall_left.is_colliding() else -1.0
		velocity.x    = dir * wall_jump_x
		_do_jump(wall_jump_y)
		_can_double_jump = true   # wall-jump restores double-jump
		return
	if _can_double_jump and (_stamina == null or _stamina.current >= 20.0):
		_do_jump(double_jump_vel)
		_can_double_jump = false
		if _stamina:
			_stamina.drain(20.0)

func _do_jump(v: float) -> void:
	velocity.y     = v
	_coyote_active = false
	_jump_buffered = false
	_jump_buf_timer.stop()
	if _stamina:
		_stamina.drain(8.0)

# ─── State machine ───────────────────────────────────────────────────
func _update_state(delta: float) -> void:
	var was_grounded := state in [State.IDLE, State.WALK]

	if is_on_floor():
		_can_double_jump = true
		if was_grounded == false:
			pass  # landing — reserved for land SFX
		state = State.IDLE if absf(velocity.x) < 10.0 else State.WALK
	elif _axe_embedded:
		state = State.AXE_HANG
	elif _on_ladder:
		state = State.CLIMB
	elif _is_wall_touching() and velocity.y > 0.0:
		state = State.WALL_SLIDE
		# Drain stamina while clinging to wall
		if _stamina:
			_stamina.drain_per_second(6.0, delta)
	elif velocity.y < 0.0:
		state = State.JUMP
	else:
		state = State.FALL
		# Enable coyote window when walking off a ledge
		if was_grounded:
			_coyote_active = true
			_coyote_timer.start()

# ─── Sprite update ───────────────────────────────────────────────────
func _update_sprite() -> void:
	# Facing direction
	_sprite.set_facing(_facing_right)

	# Map player state to sprite draw-state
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
	if _stamina and _stamina.current < 10.0:
		EventBus.show_notification.emit("Too tired to swing!", 1.5)
		return
	_axe_hitbox.monitoring = true
	_axe_embed_tmr.start()
	if _stamina:
		_stamina.drain(10.0)

func _on_axe_hit_terrain(_body: Node2D) -> void:
	_axe_hitbox.monitoring = false
	_axe_embedded          = true
	_axe_embed_tmr.stop()
	state = State.AXE_HANG
	velocity.y = 0.0

func _release_axe_embed() -> void:
	_axe_embedded          = false
	_axe_hitbox.monitoring = false

# ─── Ladder callbacks ────────────────────────────────────────────────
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
