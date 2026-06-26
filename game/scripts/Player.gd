## Player.gd
## CharacterBody2D controller for Everest: Summit 8849.
## Handles: walk, jump, coyote-time, ice-axe embed/swing, wall-grab,
##          ladder climbing, wind force, death / respawn.
## Sub-systems (Stamina, Oxygen, Inventory) live in child nodes and
## communicate via EventBus — Player just calls their public API.
extends CharacterBody2D

# ─── Export tuning ───────────────────────────────────────────────────
@export_group("Movement")
@export var walk_speed:        float = 260.0
@export var run_speed:         float = 420.0
@export var acceleration:      float = 1800.0
@export var friction:          float = 2400.0
@export var air_friction:      float = 600.0
@export var jump_velocity:     float = -640.0
@export var double_jump_vel:   float = -520.0
@export var fall_gravity_mult: float = 1.6    # faster fall than rise
@export var max_fall_speed:    float = 1200.0

@export_group("Climbing")
@export var climb_speed:       float = 180.0
@export var wall_slide_speed:  float = 80.0
@export var wall_jump_x:       float = 320.0
@export var wall_jump_y:       float = -560.0

@export_group("Ice Axe")
@export var axe_embed_dist:    float = 40.0   # px — how far axe can reach
@export var axe_haul_force:    float = 700.0  # upward pull force while hanging

# ─── State machine ───────────────────────────────────────────────────
enum State {
	IDLE, WALK, RUN, JUMP, FALL, WALL_SLIDE,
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
var _wind_force      := Vector2.ZERO   # set by WeatherSystem via EventBus

# Sub-system references
var _stamina: Node  = null
var _oxygen:  Node  = null
var _inv:     Node  = null

# ─── Node references ─────────────────────────────────────────────────
@onready var _sprite:         Sprite2D       = $Sprite2D
@onready var _anim:           AnimationPlayer = $AnimationPlayer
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
	_stamina = $StaminaSystem
	_oxygen  = $OxygenSystem
	_inv     = $Inventory
	_coyote_timer.timeout.connect(func(): _coyote_active = false)
	_jump_buf_timer.timeout.connect(func(): _jump_buffered = false)
	_axe_embed_tmr.timeout.connect(_release_axe_embed)
	_axe_hitbox.body_entered.connect(_on_axe_hit_terrain)
	EventBus.wind_strength_changed.connect(_on_wind_changed)
	EventBus.player_respawned.connect(_on_respawned)

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	_read_inputs(delta)
	_apply_gravity(delta)
	_handle_movement(delta)
	move_and_slide()
	_update_state()
	_update_animation()
	_emit_footsteps()

# ─── Input reading ───────────────────────────────────────────────────
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_just_pressed("jump"):
		_jump_buffered = true
		_jump_buf_timer.start()
	if event.is_action_just_pressed("use_ice_axe"):
		_try_swing_axe()

func _read_inputs(delta: float) -> void:
	var dir_x := Input.get_axis("move_left", "move_right")
	var dir_y := Input.get_axis("climb_up",  "climb_down")
	_handle_horizontal(dir_x, delta)
	if _on_ladder or _axe_embedded:
		_handle_vertical(dir_y, delta)
	_try_jump()

# ─── Movement ────────────────────────────────────────────────────────
func _handle_horizontal(dir: float, delta: float) -> void:
	if dir != 0.0:
		_facing_right = dir > 0.0
		_sprite.flip_h = !_facing_right
		var target := walk_speed * dir
		# Burn stamina while running (sprinting not yet toggled — reserved)
		velocity.x = move_toward(velocity.x, target + _wind_force.x,
								 acceleration * delta)
	else:
		var frict := friction if is_on_floor() else air_friction
		velocity.x = move_toward(velocity.x, _wind_force.x, frict * delta)

func _handle_vertical(dir: float, delta: float) -> void:
	if _on_ladder:
		velocity.y = dir * climb_speed
		if _stamina:
			_stamina.drain(abs(dir) * 12.0 * delta)
	elif _axe_embedded:
		# Haul up on the axe
		if dir < 0.0:
			velocity.y = move_toward(velocity.y, -axe_haul_force, 2000.0 * delta)
			if _stamina:
				_stamina.drain(18.0 * delta)
		else:
			velocity.y = move_toward(velocity.y, 0.0, 600.0 * delta)

func _apply_gravity(delta: float) -> void:
	if _on_ladder or _axe_embedded:
		return
	if is_on_floor():
		return
	var grav: float = ProjectSettings.get_setting("physics/2d/default_gravity")
	if velocity.y > 0.0:
		grav *= fall_gravity_mult
	velocity.y = minf(velocity.y + grav * delta, max_fall_speed)
	# Wall slide slows descent
	if _is_wall_sliding():
		velocity.y = minf(velocity.y, wall_slide_speed)

func _try_jump() -> void:
	if not _jump_buffered:
		return
	# Ground jump
	if is_on_floor() or _coyote_active:
		_do_jump(jump_velocity)
		return
	# Wall jump
	if _is_wall_sliding():
		var dir := -1.0 if _wall_right.is_colliding() else 1.0
		velocity.x = dir * wall_jump_x
		_do_jump(wall_jump_y)
		return
	# Double jump (costs stamina)
	if _can_double_jump and _stamina and _stamina.current >= 20.0:
		_do_jump(double_jump_vel)
		_can_double_jump = false
		_stamina.drain(20.0)

func _do_jump(v: float) -> void:
	velocity.y    = v
	_coyote_active = false
	_jump_buffered = false
	_jump_buf_timer.stop()
	if _stamina:
		_stamina.drain(8.0)

# ─── State transitions ───────────────────────────────────────────────
func _update_state() -> void:
	var was_on_floor := state in [State.IDLE, State.WALK, State.RUN]
	if is_on_floor():
		_can_double_jump = true
		if not was_on_floor:
			pass  # Landing — play land SFX (future)
		state = _walking_state()
	elif _is_wall_sliding():
		state = State.WALL_SLIDE
	elif _axe_embedded:
		state = State.AXE_HANG
	elif _on_ladder:
		state = State.CLIMB
	elif velocity.y < 0.0:
		state = State.JUMP
	else:
		state = State.FALL
		# Enable coyote when falling off ledge
		if was_on_floor:
			_coyote_active = true
			_coyote_timer.start()

func _walking_state() -> State:
	if abs(velocity.x) > 10.0:
		return State.WALK
	return State.IDLE

func _is_wall_sliding() -> bool:
	return (not is_on_floor()) and \
		   (_wall_left.is_colliding() or _wall_right.is_colliding()) and \
		   velocity.y > 0.0

# ─── Animation ───────────────────────────────────────────────────────
func _update_animation() -> void:
	var anim_name := match_state_to_anim()
	if _anim.has_animation(anim_name) and _anim.current_animation != anim_name:
		_anim.play(anim_name)

func match_state_to_anim() -> String:
	match state:
		State.IDLE:       return "idle"
		State.WALK:       return "walk"
		State.RUN:        return "run"
		State.JUMP:       return "jump"
		State.FALL:       return "fall"
		State.WALL_SLIDE: return "wall_slide"
		State.CLIMB:      return "climb"
		State.AXE_HANG:   return "axe_hang"
		State.DEAD:       return "dead"
		_:                return "idle"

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
	_axe_embedded = true
	_axe_embed_tmr.stop()
	state = State.AXE_HANG
	velocity.y = 0.0

func _release_axe_embed() -> void:
	_axe_embedded = false
	_axe_hitbox.monitoring = false

# ─── Ladder zone callbacks (called by LadderZone area) ───────────────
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
	state = State.DEAD
	velocity = Vector2.ZERO
	EventBus.player_died.emit()

func _on_respawned(_cp_index: int) -> void:
	state         = State.IDLE
	_axe_embedded = false
	_on_ladder    = false
	velocity      = Vector2.ZERO

# ─── Footsteps ───────────────────────────────────────────────────────
func _emit_footsteps() -> void:
	if state == State.WALK and is_on_floor() and _footstep_timer.is_stopped():
		_footstep_timer.start()
		# AudioManager.play_sfx(footstep_sound) — wired in Step 7
