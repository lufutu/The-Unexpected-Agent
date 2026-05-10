extends Window

var _cm: Node
var _desktop: Control

var _scale_slider: HSlider
var _tts_en: CheckBox
var _tts_voice: LineEdit
var _tts_wpm: SpinBox
var _hook_port: SpinBox
var _hook_interval: SpinBox
var _hook_max_chars: SpinBox
var _hook_verbose: CheckBox
var _merge_target: OptionButton


func _ready() -> void:
	title = "The Unexpected Agent — settings"
	size = Vector2i(560, 520)
	min_size = Vector2i(440, 380)
	unresizable = false
	transient = false
	exclusive = false
	borderless = false
	visible = false
	close_requested.connect(hide)
	_build_ui()


func configure(desktop: Control, cm: Node) -> void:
	_desktop = desktop
	_cm = cm
	_sync_from_config()


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(vbox)

	vbox.add_child(_label("Duck"))
	_scale_slider = HSlider.new()
	_scale_slider.min_value = 0.5
	_scale_slider.max_value = 2.0
	_scale_slider.step = 0.05
	vbox.add_child(_row("Scale", _scale_slider))

	vbox.add_child(_sep())

	vbox.add_child(_label("Speech (macOS: `say`, other OS: DisplayServer.tts_speak)"))
	_tts_en = CheckBox.new()
	_tts_en.text = "Enable spoken announcements"
	vbox.add_child(_tts_en)
	_tts_voice = LineEdit.new()
	_tts_voice.placeholder_text = "Voice name (empty = default), e.g. Samantha"
	vbox.add_child(_row("macOS voice", _tts_voice))

	_tts_wpm = SpinBox.new()
	_tts_wpm.min_value = 80
	_tts_wpm.max_value = 480
	_tts_wpm.step = 10
	vbox.add_child(_row("Words per minute (macOS)", _tts_wpm))

	vbox.add_child(_sep())

	vbox.add_child(_label("Agent hook server (localhost)"))
	_hook_port = SpinBox.new()
	_hook_port.min_value = 1024
	_hook_port.max_value = 65535
	_hook_port.step = 1
	vbox.add_child(_row("Listen port", _hook_port))

	_hook_interval = SpinBox.new()
	_hook_interval.min_value = 0.0
	_hook_interval.max_value = 120.0
	_hook_interval.step = 0.1
	vbox.add_child(_row("Min interval (s)", _hook_interval))

	_hook_max_chars = SpinBox.new()
	_hook_max_chars.min_value = 32
	_hook_max_chars.max_value = 4000
	_hook_max_chars.step = 1
	vbox.add_child(_row("Max hook text chars", _hook_max_chars))

	_hook_verbose = CheckBox.new()
	_hook_verbose.text = "Verbose hook logs (Output panel)"
	vbox.add_child(_hook_verbose)

	vbox.add_child(_sep())

	vbox.add_child(_label("Editor hook merge (on run / merge now)"))
	_merge_target = OptionButton.new()
	_merge_target.add_item("Project only", 0)
	_merge_target.add_item("User only", 1)
	_merge_target.add_item("Project and User", 2)
	vbox.add_child(_row("Merge target", _merge_target))

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	var ok_btn := Button.new()
	ok_btn.text = "Save & apply"
	ok_btn.pressed.connect(_on_save)
	btn_row.add_child(ok_btn)
	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.pressed.connect(_on_cancel)
	btn_row.add_child(cancel_btn)
	vbox.add_child(btn_row)


func _label(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 16)
	return l


func _sep() -> HSeparator:
	return HSeparator.new()


func _row(desc: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lab := Label.new()
	lab.text = desc
	lab.custom_minimum_size.x = 180
	row.add_child(lab)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	return row


func _sync_from_config() -> void:
	if _cm == null:
		return
	_scale_slider.set_value_no_signal(_cm.duck_scale)
	_tts_en.button_pressed = _cm.tts_enabled
	_tts_voice.text = _cm.tts_macos_voice
	_tts_wpm.value = _cm.tts_words_per_minute
	_hook_port.value = _cm.hook_listen_port
	_hook_interval.value = _cm.hook_min_interval_sec
	_hook_max_chars.value = _cm.hook_max_hook_text_chars
	_hook_verbose.button_pressed = _cm.hook_verbose_logs
	_merge_target.select(_cm.hook_merge_target)


func _on_save() -> void:
	if _cm == null or _desktop == null:
		hide()
		return
	_cm.duck_scale = float(_scale_slider.value)
	_cm.tts_enabled = _tts_en.button_pressed
	_cm.tts_macos_voice = _tts_voice.text.strip_edges()
	_cm.tts_words_per_minute = int(_tts_wpm.value)
	var new_port: int = int(_hook_port.value)
	var port_changed: bool = new_port != int(_cm.get("hook_listen_port"))
	_cm.hook_listen_port = new_port
	_cm.hook_min_interval_sec = float(_hook_interval.value)
	_cm.hook_max_hook_text_chars = int(_hook_max_chars.value)
	_cm.hook_verbose_logs = _hook_verbose.button_pressed
	_cm.hook_merge_target = _merge_target.selected

	_cm.read_from_desktop_app(_desktop)
	_cm.emit_changed_and_save()

	_cm.apply_to_desktop_app(_desktop)
	if _desktop.has_method("apply_hook_test_side_effects"):
		_desktop.call("apply_hook_test_side_effects")
	if _desktop.has_method("apply_config_after_settings"):
		_desktop.call("apply_config_after_settings", port_changed)
	hide()


func _on_cancel() -> void:
	_sync_from_config()
	hide()


func open_centered() -> void:
	_sync_from_config()
	var pet: Window = _desktop.get_window() if _desktop else null
	if pet:
		var gap := 16
		var sw := size.x
		var sh := size.y
		var screen_idx := DisplayServer.window_get_current_screen(pet.get_window_id())
		var usable := DisplayServer.screen_get_usable_rect(screen_idx)
		var px := pet.position.x + pet.size.x + gap
		var py := pet.position.y + int((pet.size.y - sh) / 2.0)
		if px + sw > usable.position.x + usable.size.x:
			px = pet.position.x - sw - gap
		px = clampi(px, usable.position.x, max(usable.position.x, usable.position.x + usable.size.x - sw))
		py = clampi(py, usable.position.y, max(usable.position.y, usable.position.y + usable.size.y - sh))
		position = Vector2i(px, py)
	else:
		popup_centered()
	show()
