## AudioManager.gd
## Central audio playback. Manages BGM and SFX buses.
## SFX are played as one-shot via AudioStreamPlayer nodes pooled here.
##
## Audio assets are NOT bundled yet — all named events are null by default.
## Wire streams by calling register_sfx() / register_bgm() from any _ready().
extends Node

const SFX_POOL_SIZE := 8

var _sfx_pool: Array[AudioStreamPlayer] = []
var _bgm_player: AudioStreamPlayer
var _wind_player: AudioStreamPlayer

# ─── Named SFX event slots ────────────────────────────────────────────
## All entries null at start.  play_event() is a silent no-op when null.
var _sfx_events: Dictionary = {
	"jump":           null,
	"land_soft":      null,
	"land_hard":      null,
	"axe_swing":      null,
	"axe_embed":      null,
	"axe_return":     null,
	"footstep_rock":  null,
	"footstep_snow":  null,
	"checkpoint":     null,
	"item_use":       null,
	"death":          null,
	"blizzard_start": null,
	"summit":         null,
}

# Zone → BGM stream (null = silence for that zone)
var _bgm_events: Dictionary = {
	GameManager.Zone.BASE_CAMP:  null,
	GameManager.Zone.CAMP_1:     null,
	GameManager.Zone.CAMP_2:     null,
	GameManager.Zone.CAMP_3:     null,
	GameManager.Zone.CAMP_4:     null,
	GameManager.Zone.DEATH_ZONE: null,
	GameManager.Zone.SUMMIT:     null,
}

# Volume (0–1 range, mapped to dB internally)
var sfx_volume: float = 1.0 :
	set(v):
		sfx_volume = clampf(v, 0.0, 1.0)
		AudioServer.set_bus_volume_db(
			AudioServer.get_bus_index("SFX"),
			linear_to_db(sfx_volume))

var music_volume: float = 0.8 :
	set(v):
		music_volume = clampf(v, 0.0, 1.0)
		AudioServer.set_bus_volume_db(
			AudioServer.get_bus_index("Music"),
			linear_to_db(music_volume))

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	_ensure_buses()
	_build_sfx_pool()
	_create_bgm_player()
	_create_wind_player()
	# Apply persisted volume settings
	sfx_volume   = SaveSystem.get_setting("sfx_volume",   1.0)
	music_volume = SaveSystem.get_setting("music_volume", 0.8)
	# Zone BGM transitions
	EventBus.zone_changed.connect(_on_zone_changed)

# ─── Public API ──────────────────────────────────────────────────────
## Play a named SFX event.  Silent no-op when stream is null.
func play_event(event_name: String, volume_db: float = 0.0,
		pitch_range: float = 0.0) -> void:
	var stream: AudioStream = _sfx_events.get(event_name, null)
	if stream == null:
		return
	var pitch := 1.0 + randf_range(-pitch_range, pitch_range)
	play_sfx(stream, volume_db, pitch)

## Assign an AudioStream to a named SFX slot.
func register_sfx(event_name: String, stream: AudioStream) -> void:
	_sfx_events[event_name] = stream

## Assign an AudioStream to a zone BGM slot.
func register_bgm(zone: int, stream: AudioStream) -> void:
	_bgm_events[zone] = stream

func play_sfx(stream: AudioStream, volume_db: float = 0.0,
		pitch: float = 1.0) -> void:
	if stream == null:
		return
	var player := _get_free_sfx_player()
	if player == null:
		return
	player.stream     = stream
	player.volume_db  = volume_db
	player.pitch_scale = pitch
	player.play()

func play_music(stream: AudioStream, fade_in: float = 1.0) -> void:
	if stream == null:
		return
	_bgm_player.stream = stream
	_bgm_player.volume_db = -80.0
	_bgm_player.play()
	var tween := create_tween()
	tween.tween_property(_bgm_player, "volume_db",
		linear_to_db(music_volume), fade_in)

func stop_music(fade_out: float = 1.0) -> void:
	var tween := create_tween()
	tween.tween_property(_bgm_player, "volume_db", -80.0, fade_out)
	tween.tween_callback(_bgm_player.stop)

func set_wind_intensity(intensity: float) -> void:
	## intensity 0–1: 0 = silent, 1 = blizzard howl
	_wind_player.volume_db = linear_to_db(maxf(intensity * sfx_volume, 0.0001))

# ─── Zone BGM ────────────────────────────────────────────────────────
func _on_zone_changed(zone: int) -> void:
	var bgm: AudioStream = _bgm_events.get(zone, null)
	if bgm == null:
		return
	if _bgm_player.playing and _bgm_player.stream == bgm:
		return
	stop_music(1.5)
	# Fade in new track after the fade-out gap
	get_tree().create_timer(1.6).timeout.connect(
		func(): play_music(bgm, 2.0), CONNECT_ONE_SHOT)

# ─── Internals ───────────────────────────────────────────────────────
func _ensure_buses() -> void:
	for bus_name in ["SFX", "Music", "Wind"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)

func _build_sfx_pool() -> void:
	for _i in SFX_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx_pool.append(p)

func _create_bgm_player() -> void:
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.bus = "Music"
	_bgm_player.volume_db = -80.0
	add_child(_bgm_player)

func _create_wind_player() -> void:
	_wind_player = AudioStreamPlayer.new()
	_wind_player.bus = "Wind"
	_wind_player.volume_db = -80.0
	add_child(_wind_player)

func _get_free_sfx_player() -> AudioStreamPlayer:
	for p in _sfx_pool:
		if not p.playing:
			return p
	return _sfx_pool[0]   # steal oldest slot if all busy
