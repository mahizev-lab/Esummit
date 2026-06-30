## SettingsScreen.gd
## Slide-up settings panel created entirely in code.
## Shows SFX and music volume sliders; saves on close.
extends Control

signal closed

var _panel:        PanelContainer
var _sfx_slider:   HSlider
var _music_slider: HSlider

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	_build_ui()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP

	# Dim backdrop
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.mouse_filter = MOUSE_FILTER_STOP
	add_child(bg)
	move_child(bg, 0)

	# Animate in
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.25)

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.size_flags_horizontal = SIZE_SHRINK_CENTER
	_panel.size_flags_vertical   = SIZE_SHRINK_CENTER
	_panel.custom_minimum_size   = Vector2(540, 0)

	# Position panel in centre
	_panel.set_anchors_and_offsets_preset(PRESET_CENTER)
	_panel.anchor_left   = 0.5
	_panel.anchor_right  = 0.5
	_panel.anchor_top    = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left   = -270.0
	_panel.offset_right  =  270.0
	_panel.offset_top    = -300.0
	_panel.offset_bottom =  300.0
	add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.theme_override_constants = {"separation": 28}
	_panel.add_child(vbox)

	# ── Title ────────────────────────────────────────────────────────
	var title := Label.new()
	title.text = "Settings"
	title.theme_override_font_sizes = {"font_size": 36}
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	# ── SFX Volume ───────────────────────────────────────────────────
	vbox.add_child(_make_label("🔊  SFX Volume"))
	_sfx_slider = _make_slider(SaveSystem.get_setting("sfx_volume", 1.0))
	_sfx_slider.value_changed.connect(_on_sfx_changed)
	vbox.add_child(_sfx_slider)

	# ── Music Volume ─────────────────────────────────────────────────
	vbox.add_child(_make_label("🎵  Music Volume"))
	_music_slider = _make_slider(SaveSystem.get_setting("music_volume", 0.8))
	_music_slider.value_changed.connect(_on_music_changed)
	vbox.add_child(_music_slider)

	var sep2 := HSeparator.new()
	vbox.add_child(sep2)

	# ── Close ────────────────────────────────────────────────────────
	var close_btn := Button.new()
	close_btn.text = "Done"
	close_btn.theme_override_font_sizes = {"font_size": 28}
	close_btn.custom_minimum_size = Vector2(0, 64)
	close_btn.pressed.connect(_on_close)
	vbox.add_child(close_btn)

# ─── Helpers ─────────────────────────────────────────────────────────
func _make_label(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.theme_override_font_sizes = {"font_size": 22}
	return lbl

func _make_slider(initial_value: float) -> HSlider:
	var s := HSlider.new()
	s.min_value     = 0.0
	s.max_value     = 1.0
	s.step          = 0.01
	s.value         = initial_value
	s.custom_minimum_size = Vector2(0, 40)
	return s

# ─── Signal handlers ─────────────────────────────────────────────────
func _on_sfx_changed(v: float) -> void:
	AudioManager.sfx_volume = v

func _on_music_changed(v: float) -> void:
	AudioManager.music_volume = v

func _on_close() -> void:
	SaveSystem.set_setting("sfx_volume",   AudioManager.sfx_volume)
	SaveSystem.set_setting("music_volume", AudioManager.music_volume)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.20)
	tw.tween_callback(func(): closed.emit())
