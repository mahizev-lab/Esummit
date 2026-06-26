## AudioManager.gd
## Central audio playback. Manages BGM and SFX buses.
## SFX are played as one-shot via AudioStreamPlayer nodes pooled here.
extends Node

const SFX_POOL_SIZE := 8

var _sfx_pool: Array[AudioStreamPlayer] = []
var _bgm_player: AudioStreamPlayer
var _wind_player: AudioStreamPlayer

# Volume (0–1 range, mapped to dB internally)
var sfx_volume: float = 1.0 :
	set(v):
		sfx_volume = clampf(v, 0.0, 1.0)
		AudioServer.set_bus_volume_db(
			AudioServer.get_bus_index("SFX"),
			linear_to_db(sfx_volume)
		)

var music_volume: float = 0.8 :
	set(v):
		music_volume = clampf(v, 0.0, 1.0)
		AudioServer.set_bus_volume_db(
			AudioServer.get_bus_index("Music"),
			linear_to_db(music_volume)
		)

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	_ensure_buses()
	_build_sfx_pool()
	_create_bgm_player()
	_create_wind_player()
	# Load persisted settings
	sfx_volume   = SaveSystem.get_setting("sfx_volume",   1.0)
	music_volume = SaveSystem.get_setting("music_volume", 0.8)

# ─── Public API ──────────────────────────────────────────────────────
func play_sfx(stream: AudioStream, volume_db: float = 0.0,
		pitch: float = 1.0) -> void:
	if stream == null:
		return
	var player := _get_free_sfx_player()
	if player == null:
		return
	player.stream    = stream
	player.volume_db = volume_db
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
	_wind_player.volume_db = linear_to_db(intensity * sfx_volume)

# ─── Internals ───────────────────────────────────────────────────────
func _ensure_buses() -> void:
	for bus_name in ["SFX", "Music", "Wind"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)

func _build_sfx_pool() -> void:
	for i in SFX_POOL_SIZE:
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
	return _sfx_pool[0]  # Steal oldest slot if all busy
