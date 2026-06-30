## GameManager.gd
## Central game state authority.
## Tracks altitude, current zone, game phase, session stats, and play time.
extends Node

# ─── Enums ───────────────────────────────────────────────────────────
enum GameState { MENU, PLAYING, PAUSED, DEAD, SUMMIT, CUTSCENE }
enum Zone {
	BASE_CAMP,      # 5364 m
	CAMP_1,         # 6065 m
	CAMP_2,         # 6400 m
	CAMP_3,         # 7162 m
	CAMP_4,         # 7906 m
	DEATH_ZONE,     # 8000–8849 m
	SUMMIT          # 8849 m
}

# ─── Constants ───────────────────────────────────────────────────────
const ALTITUDE_ZONE_THRESHOLDS := {
	Zone.BASE_CAMP:  5364.0,
	Zone.CAMP_1:     6065.0,
	Zone.CAMP_2:     6400.0,
	Zone.CAMP_3:     7162.0,
	Zone.CAMP_4:     7906.0,
	Zone.DEATH_ZONE: 8000.0,
	Zone.SUMMIT:     8849.0,
}

# Oxygen drain multiplier per zone (stacks with altitude)
const ZONE_O2_DRAIN := {
	Zone.BASE_CAMP:  0.5,
	Zone.CAMP_1:     0.75,
	Zone.CAMP_2:     1.0,
	Zone.CAMP_3:     1.5,
	Zone.CAMP_4:     2.0,
	Zone.DEATH_ZONE: 3.0,
	Zone.SUMMIT:     4.0,
}

# Stamina regen multiplier per zone (higher altitude = slower regen)
const ZONE_STAMINA_REGEN := {
	Zone.BASE_CAMP:  1.0,
	Zone.CAMP_1:     0.85,
	Zone.CAMP_2:     0.70,
	Zone.CAMP_3:     0.55,
	Zone.CAMP_4:     0.40,
	Zone.DEATH_ZONE: 0.25,
	Zone.SUMMIT:     0.15,
}

# ─── State ───────────────────────────────────────────────────────────
var current_state: GameState = GameState.MENU
var current_zone:  Zone      = Zone.BASE_CAMP
var player_altitude_m: float = 5364.0   # metres above sea level
var summit_reached:    bool  = false

# Session stats
var session_start_time:       float = 0.0
var total_distance_climbed_m: float = 0.0
var deaths_this_run:          int   = 0

## Cumulative play time (seconds) loaded from save + current session.
## Incremented every frame while PLAYING.  SaveSystem reads this on save.
var play_time_secs: float = 0.0

# Gear score from upgrades (affects all systems)
var gear_score: int = 0

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	EventBus.player_died.connect(_on_player_died)
	EventBus.player_reached_summit.connect(_on_player_reached_summit)
	EventBus.checkpoint_reached.connect(_on_checkpoint_reached)

func _process(delta: float) -> void:
	if current_state == GameState.PLAYING:
		play_time_secs += delta

# ─── Public API ──────────────────────────────────────────────────────
func start_game() -> void:
	current_state      = GameState.PLAYING
	session_start_time = Time.get_unix_time_from_system()
	# Resume cumulative play time from the persisted save.
	play_time_secs     = SaveSystem.save_data.get("play_time_secs", 0.0)
	EventBus.altitude_changed.emit(player_altitude_m)

func pause_game() -> void:
	if current_state == GameState.PLAYING:
		current_state = GameState.PAUSED
		get_tree().paused = true
		EventBus.game_paused.emit(true)

func resume_game() -> void:
	if current_state == GameState.PAUSED:
		current_state = GameState.PLAYING
		get_tree().paused = false
		EventBus.game_paused.emit(false)

func set_altitude(metres: float) -> void:
	player_altitude_m = clampf(metres, 5364.0, 8849.0)
	_update_zone()
	EventBus.altitude_changed.emit(player_altitude_m)

func get_o2_drain_multiplier() -> float:
	return ZONE_O2_DRAIN.get(current_zone, 1.0)

func get_stamina_regen_multiplier() -> float:
	return ZONE_STAMINA_REGEN.get(current_zone, 1.0)

func add_gear_score(amount: int) -> void:
	gear_score += amount
	EventBus.gear_score_changed.emit(gear_score)

# ─── Internals ───────────────────────────────────────────────────────
func _update_zone() -> void:
	# Use ordered zone list so highest matching threshold wins deterministically.
	const ORDERED_ZONES: Array[int] = [
		Zone.SUMMIT, Zone.DEATH_ZONE, Zone.CAMP_4,
		Zone.CAMP_3, Zone.CAMP_2, Zone.CAMP_1, Zone.BASE_CAMP,
	]
	var new_zone := Zone.BASE_CAMP
	for z in ORDERED_ZONES:
		if player_altitude_m >= ALTITUDE_ZONE_THRESHOLDS[z]:
			new_zone = z
			break
	if new_zone != current_zone:
		current_zone = new_zone
		_on_zone_changed(current_zone)

func _on_zone_changed(zone: Zone) -> void:
	var zone_names := ["Base Camp", "Camp 1", "Camp 2", "Camp 3",
					   "Camp 4", "Death Zone", "Summit"]
	var msg := "Entered: %s (%.0f m)" % [zone_names[zone],
			ALTITUDE_ZONE_THRESHOLDS[zone]]
	EventBus.show_notification.emit(msg, 3.0)
	EventBus.zone_changed.emit(zone)

func _on_player_died() -> void:
	deaths_this_run += 1
	current_state = GameState.DEAD

func _on_player_reached_summit() -> void:
	summit_reached = true
	current_state  = GameState.SUMMIT

func _on_checkpoint_reached(_index: int) -> void:
	SaveSystem.save_game()
