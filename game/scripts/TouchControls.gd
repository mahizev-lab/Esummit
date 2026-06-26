## TouchControls.gd
## Translates on-screen touch buttons and virtual joystick into
## Godot InputEvent actions so the rest of the game needs no changes.
## Attach this node to a CanvasLayer (layer 5) in the HUD scene.
extends Control

# ─── Virtual button config ───────────────────────────────────────────
# Each entry maps a Control node name to an input action string.
const BUTTON_ACTIONS := {
	"BtnLeft":      "move_left",
	"BtnRight":     "move_right",
	"BtnJump":      "jump",
	"BtnClimbUp":   "climb_up",
	"BtnClimbDown": "climb_down",
	"BtnAxe":       "use_ice_axe",
	"BtnInventory": "open_inventory",
}

# Joystick deadzone (0–1 of joystick radius)
const DEADZONE := 0.2
const JOYSTICK_RADIUS := 70.0

# ─── Touch tracking ──────────────────────────────────────────────────
var _button_touch_map: Dictionary = {}   # touch_index -> action
var _joy_touch_index: int = -1
var _joy_base_pos: Vector2  = Vector2.ZERO
var _joy_knob_offset: Vector2 = Vector2.ZERO

# ─── Node refs (assigned in _ready after scene is built) ─────────────
var _joy_base:  Control = null
var _joy_knob:  Control = null
var _buttons:   Dictionary = {}   # action_name -> Control

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	_joy_base = get_node_or_null("Joystick/Base")
	_joy_knob = get_node_or_null("Joystick/Knob")
	for node_name in BUTTON_ACTIONS:
		var btn := get_node_or_null(node_name)
		if btn:
			_buttons[BUTTON_ACTIONS[node_name]] = btn

# ─── Touch input ─────────────────────────────────────────────────────
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_handle_touch(event)
	elif event is InputEventScreenDrag:
		_handle_drag(event)

func _handle_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		_on_touch_press(event.index, event.position)
	else:
		_on_touch_release(event.index)

func _handle_drag(event: InputEventScreenDrag) -> void:
	if event.index == _joy_touch_index:
		_update_joystick(event.position)

# ─── Press ───────────────────────────────────────────────────────────
func _on_touch_press(index: int, pos: Vector2) -> void:
	# Check joystick zone (left half of screen)
	if pos.x < get_viewport_rect().size.x * 0.45:
		if _joy_touch_index == -1:
			_joy_touch_index = index
			_joy_base_pos    = pos
			_update_joystick(pos)
		return
	# Check right-side buttons
	for action in _buttons:
		var btn: Control = _buttons[action]
		if btn.get_global_rect().has_point(pos):
			_button_touch_map[index] = action
			_fire_action(action, true)
			return

func _on_touch_release(index: int) -> void:
	if index == _joy_touch_index:
		_joy_touch_index  = -1
		_joy_knob_offset  = Vector2.ZERO
		_fire_action("move_left",  false)
		_fire_action("move_right", false)
		if _joy_knob:
			_joy_knob.position = Vector2.ZERO
		return
	if _button_touch_map.has(index):
		_fire_action(_button_touch_map[index], false)
		_button_touch_map.erase(index)

# ─── Joystick ────────────────────────────────────────────────────────
func _update_joystick(pos: Vector2) -> void:
	var delta  := pos - _joy_base_pos
	var clamped := delta.limit_length(JOYSTICK_RADIUS)
	_joy_knob_offset = clamped
	if _joy_knob:
		_joy_knob.position = clamped

	var norm := clamped / JOYSTICK_RADIUS
	if abs(norm.x) > DEADZONE:
		_fire_action("move_right", norm.x >  DEADZONE)
		_fire_action("move_left",  norm.x < -DEADZONE)
	else:
		_fire_action("move_right", false)
		_fire_action("move_left",  false)

	if abs(norm.y) > DEADZONE:
		_fire_action("climb_up",   norm.y < -DEADZONE)
		_fire_action("climb_down", norm.y >  DEADZONE)
	else:
		_fire_action("climb_up",   false)
		_fire_action("climb_down", false)

# ─── Action injection ────────────────────────────────────────────────
func _fire_action(action: String, pressed: bool) -> void:
	var ev := InputEventAction.new()
	ev.action  = action
	ev.pressed = pressed
	Input.parse_input_event(ev)
