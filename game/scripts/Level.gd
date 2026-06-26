## Level.gd
## Manages the active mountain level: spawns platforms, hazards,
## and tracks the player's world-space altitude mapping.
extends Node2D

# How many world-pixels equal one real metre of altitude.
# At 1080×1920 portrait, the playfield is ~50 000 px tall for 3485 m range.
const PX_PER_METRE := 14.34   # (8849 - 5364) / 50 000 ≈ 14.34 px per metre

# Reference Y position that equals BASE_CAMP altitude (5364 m).
# Positive Y goes down in Godot, so higher altitude = lower Y value.
const BASE_CAMP_Y := 1800.0   # pixels from world origin

@onready var _camera: Camera2D          = $Camera2D
@onready var _terrain: TileMap          = $Mountain/TerrainTileMap
@onready var _checkpoints: Node2D       = $Checkpoints
@onready var _player: CharacterBody2D   = $Player

var _checkpoint_scene := preload("res://scenes/Checkpoint.tscn")

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	_attach_camera_to_player()
	_place_checkpoints()
	EventBus.player_respawned.connect(_on_player_respawned)

func _process(_delta: float) -> void:
	_update_altitude()

# ─── Private ─────────────────────────────────────────────────────────
func _attach_camera_to_player() -> void:
	_camera.global_position = _player.global_position
	# Remote transform target
	var rt := RemoteTransform2D.new()
	rt.remote_path    = _camera.get_path()
	rt.update_rotation = false
	rt.update_scale    = false
	_player.add_child(rt)

func _update_altitude() -> void:
	## Converts player Y position to metres above sea level.
	var metres := BASE_CAMP_Y - _player.global_position.y
	metres      = metres / PX_PER_METRE + 5364.0
	GameManager.set_altitude(metres)

func _place_checkpoints() -> void:
	## Spawn checkpoints at fixed altitudes for prototype.
	## Later replaced by tilemap-authored checkpoint tiles.
	var cp_altitudes := [5364.0, 6065.0, 6400.0, 7162.0, 7906.0, 8400.0]
	var saved_index  := SaveSystem.get_checkpoint()

	for i in cp_altitudes.size():
		var cp := _checkpoint_scene.instantiate() as Node2D
		var y   := BASE_CAMP_Y - (cp_altitudes[i] - 5364.0) * PX_PER_METRE
		cp.global_position      = Vector2(540.0, y)
		cp.checkpoint_index     = i   # set exported property directly
		if i <= saved_index:
			cp.set_activated(true)
		_checkpoints.add_child(cp)

func _on_player_respawned(checkpoint_index: int) -> void:
	var cps := _checkpoints.get_children()
	if checkpoint_index < cps.size():
		_player.global_position = cps[checkpoint_index].global_position + Vector2(0, -40)
		_player.velocity = Vector2.ZERO
