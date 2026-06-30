## SummitScreen.gd
## Full-screen end-game stats overlay shown when the player reaches the summit.
## Call setup() immediately after instantiating.
extends Control

signal quit_pressed

# ─── Lifecycle ───────────────────────────────────────────────────────
func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP

func setup(play_time_secs: float, deaths: int, gear_score: int) -> void:
	_build_ui(play_time_secs, deaths, gear_score)
	# Animate in
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.6)

func _build_ui(play_time_secs: float, deaths: int, gear_score: int) -> void:
	# ── Deep background ──────────────────────────────────────────────
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.04, 0.10, 0.94)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bg)

	# ── Central VBox ─────────────────────────────────────────────────
	var vbox := VBoxContainer.new()
	vbox.theme_override_constants = {"separation": 32}
	vbox.set_anchors_and_offsets_preset(PRESET_CENTER)
	vbox.anchor_left   = 0.5
	vbox.anchor_right  = 0.5
	vbox.anchor_top    = 0.5
	vbox.anchor_bottom = 0.5
	vbox.offset_left   = -300.0
	vbox.offset_right  =  300.0
	vbox.offset_top    = -440.0
	vbox.offset_bottom =  440.0
	add_child(vbox)

	# ── Trophy ───────────────────────────────────────────────────────
	vbox.add_child(_lbl("🏔", 96, Color(1, 0.88, 0.4), HORIZONTAL_ALIGNMENT_CENTER))
	vbox.add_child(_lbl("SUMMIT REACHED", 44, Color(0.9, 0.96, 1.0), HORIZONTAL_ALIGNMENT_CENTER))
	vbox.add_child(_lbl("8849 m — The Roof of the World", 22,
			Color(0.6, 0.78, 0.95), HORIZONTAL_ALIGNMENT_CENTER))

	var sep := HSeparator.new()
	vbox.add_child(sep)

	# ── Stats ────────────────────────────────────────────────────────
	vbox.add_child(_stat_row("⏱  Total Time",  _fmt_time(play_time_secs)))
	vbox.add_child(_stat_row("💀  Deaths",      str(deaths)))
	vbox.add_child(_stat_row("⚙  Gear Score",  str(gear_score)))

	var sep2 := HSeparator.new()
	vbox.add_child(sep2)

	# ── Return button ────────────────────────────────────────────────
	var btn := Button.new()
	btn.text                            = "Return to Base Camp"
	btn.theme_override_font_sizes       = {"font_size": 30}
	btn.custom_minimum_size             = Vector2(0, 72)
	btn.pressed.connect(_on_quit)
	vbox.add_child(btn)

# ─── Helpers ─────────────────────────────────────────────────────────
func _lbl(text: String, size: int, col: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text                        = text
	l.theme_override_font_sizes   = {"font_size": size}
	l.modulate                    = col
	l.horizontal_alignment        = align
	l.autowrap_mode               = TextServer.AUTOWRAP_WORD_SMART
	return l

func _stat_row(label: String, value: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.theme_override_constants = {"separation": 12}
	var lbl := _lbl(label, 26, Color(0.7, 0.85, 1.0))
	lbl.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(lbl)
	row.add_child(_lbl(value, 26, Color(1.0, 0.95, 0.6)))
	return row

static func _fmt_time(secs: float) -> String:
	var s := int(secs)
	var h := s / 3600
	var m := (s % 3600) / 60
	var sc := s % 60
	if h > 0:
		return "%dh %dm %ds" % [h, m, sc]
	return "%dm %ds" % [m, sc]

func _on_quit() -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func(): quit_pressed.emit())
