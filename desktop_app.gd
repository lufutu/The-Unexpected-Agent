extends Control

const _EditorHookInstaller = preload("res://top_down_character/editor_hook_installer.gd")
const _PetdockStatusIndicator = preload("res://petdock_status_indicator.gd")
const _PetdockSettingsWindow = preload("res://petdock_settings_window.gd")
const _ICON_PATHS := preload("res://petdock_icon_paths.gd")
const _PETW := preload("res://petdock_window_constants.gd")
const _AgentAnnouncer := preload("res://top_down_character/agent_announcer.gd")

const WINDOW_WIDTH = _PETW.WIDTH
const WINDOW_HEIGHT = _PETW.HEIGHT

@onready var character = %TopDownCharacter

@export var show_menu_bar_icon: bool = true
var _status_indicator_node: Node
var _settings_window: Window
var _announcer: Node

var window_configured = false

var target_window_pos = Vector2()
var current_window_pos = Vector2()

var is_dragging_user: bool = false
var drag_offset_screen: Vector2 = Vector2.ZERO
var _last_drag_mouse_screen: Vector2 = Vector2.ZERO

var all_screen_bounds: Rect2i = Rect2i()
var screen_bounds_dirty = true
var _last_clamp_screen: int = -1

var agent_session_active: bool = false

@export var hook_test_mode: bool = false
@export var auto_merge_cursor_hooks_on_run: bool = false
@export var auto_merge_claude_hooks_on_run: bool = false
@export_enum("Project only", "User only", "Project and User") var hook_merge_target: int = 1

var _bubble_queue: PackedStringArray = []


func update_screen_bounds() -> void:
	var screen_count := DisplayServer.get_screen_count()
	if screen_count == 0:
		all_screen_bounds = Rect2i(0, 0, 1920, 1080)
		screen_bounds_dirty = false
		return
	var r0 := DisplayServer.screen_get_usable_rect(0)
	var min_x := r0.position.x
	var min_y := r0.position.y
	var max_x := r0.position.x + r0.size.x
	var max_y := r0.position.y + r0.size.y
	for i in range(1, screen_count):
		var r := DisplayServer.screen_get_usable_rect(i)
		min_x = mini(min_x, r.position.x)
		min_y = mini(min_y, r.position.y)
		max_x = maxi(max_x, r.position.x + r.size.x)
		max_y = maxi(max_y, r.position.y + r.size.y)
	all_screen_bounds = Rect2i(min_x, min_y, max_x - min_x, max_y - min_y)
	screen_bounds_dirty = false


func get_all_screen_bounds() -> Rect2i:
	if screen_bounds_dirty:
		update_screen_bounds()
	return all_screen_bounds


func clamp_window_top_left_to_combined_bounds(top_left: Vector2) -> Vector2:
	var window := get_window()
	if not window:
		return top_left
	var ws := Vector2(window.size)
	return _clamp_top_left_to_usable_rect(top_left, ws, get_all_screen_bounds())


func _clamp_top_left_to_usable_rect(top_left: Vector2, ws: Vector2, r: Rect2i) -> Vector2:
	var rx := float(r.position.x)
	var ry := float(r.position.y)
	var rw := float(r.size.x)
	var rh := float(r.size.y)
	var min_x := rx
	var min_y := ry
	var max_x := rx + rw - ws.x
	var max_y := ry + rh - ws.y
	if max_x < min_x:
		var cx := rx + rw * 0.5
		min_x = cx - ws.x * 0.5
		max_x = min_x
	if max_y < min_y:
		var cy := ry + rh * 0.5
		min_y = cy - ws.y * 0.5
		max_y = min_y
	return Vector2(
		clampf(top_left.x, min_x, max_x),
		clampf(top_left.y, min_y, max_y)
	)


func _find_screen_for_window_rect(top_left: Vector2, ws: Vector2) -> int:
	var wr := Rect2(top_left, ws)
	var count := DisplayServer.get_screen_count()
	if count <= 0:
		return 0
	var best_i := 0
	var best_area := -1.0
	for i in range(count):
		var sr := Rect2(DisplayServer.screen_get_usable_rect(i))
		var inter := wr.intersection(sr)
		var area := inter.get_area()
		if area > best_area:
			best_area = area
			best_i = i
		elif is_equal_approx(area, best_area) and area > 0.0 and _last_clamp_screen == i:
			best_i = i
	if best_area <= 0.0:
		var center := top_left + ws * 0.5
		var best_d := INF
		for i in range(count):
			var sr2 := Rect2(DisplayServer.screen_get_usable_rect(i))
			var d := center.distance_to(sr2.get_center())
			if d < best_d:
				best_d = d
				best_i = i
	_last_clamp_screen = best_i
	return best_i


func set_window_position(target_pos: Vector2) -> void:
	var clamped_pos = clamp_window_top_left_to_combined_bounds(target_pos)
	var window = get_window()
	if window:
		window.position = Vector2i(clamped_pos)
		current_window_pos = clamped_pos
		target_window_pos = clamped_pos


func _ready():
	var cm0 = get_node_or_null("ConfigManager")
	if cm0:
		cm0.apply_to_desktop_app(self)
	if OS.get_environment("UNEXPECTED_AGENT_HOOK_TEST_MODE") == "1" or OS.get_environment("PETDOCK_HOOK_TEST_MODE") == "1":
		hook_test_mode = true
	if OS.get_environment("UNEXPECTED_AGENT_AUTO_MERGE_HOOKS") == "1" or OS.get_environment("PETDOCK_AUTO_MERGE_HOOKS") == "1":
		auto_merge_cursor_hooks_on_run = true

	RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))
	modulate = Color(1, 1, 1, 1)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	update_screen_bounds()
	_configure_window()
	if not window_configured:
		await get_tree().process_frame
		_configure_window()

	await get_tree().process_frame
	if character:
		character.position = Vector2(WINDOW_WIDTH / 2, WINDOW_HEIGHT / 2)
		var svc = character.get_node_or_null("SubViewportContainer")
		if svc:
			svc.gui_input.connect(_on_subviewport_gui_input)
		if character.speech_bubble and character.speech_bubble.has_signal("bubble_finished"):
			character.speech_bubble.bubble_finished.connect(_on_speech_bubble_finished)
	await get_tree().process_frame
	_update_mouse_hit_region()
	_setup_agent_hook_bridge()

	_announcer = _AgentAnnouncer.new()
	_announcer.name = "AgentAnnouncer"
	add_child(_announcer)
	_apply_announcer_from_config()

	call_deferred("_maybe_auto_merge_hook_configs")

	_settings_window = _PetdockSettingsWindow.new()
	var root_win := get_window()
	if root_win:
		root_win.add_child(_settings_window)
	else:
		add_child(_settings_window)
	if cm0:
		_settings_window.configure(self, cm0)

	call_deferred("apply_config_after_settings", false)

	if show_menu_bar_icon:
		_status_indicator_node = _PetdockStatusIndicator.new()
		add_child(_status_indicator_node)
		_status_indicator_node.call_deferred("setup", self)


func _apply_announcer_from_config() -> void:
	var cm := get_node_or_null("ConfigManager")
	if cm == null or _announcer == null:
		return
	_announcer.configure(
		bool(cm.get("tts_enabled")),
		str(cm.get("tts_macos_voice")),
		int(cm.get("tts_words_per_minute"))
	)


func _configure_window():
	if window_configured:
		return

	var window = get_window()
	if not window:
		return

	window.get_viewport().gui_embed_subwindows = false

	var window_id = window.get_window_id()

	var window_size = Vector2i(WINDOW_WIDTH, WINDOW_HEIGHT)

	window.transparent = true
	window.transparent_bg = true
	window.borderless = true
	window.always_on_top = true

	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true, window_id)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_TRANSPARENT, true, window_id)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH, false, window_id)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_ALWAYS_ON_TOP, true, window_id)

	window.size = window_size

	if DisplayServer.has_feature(DisplayServer.FEATURE_ICON):
		var app_icon_tex := load(_ICON_PATHS.WINDOW) as Texture2D
		if app_icon_tex:
			var app_img := app_icon_tex.get_image()
			if app_img:
				DisplayServer.set_icon(app_img)

	var screen_size = DisplayServer.screen_get_size()
	var screen_pos = DisplayServer.screen_get_position()
	var initial_pos = Vector2i(
		screen_pos.x + (screen_size.x - WINDOW_WIDTH) / 2,
		screen_pos.y + (screen_size.y - WINDOW_HEIGHT) / 2
	)
	window.position = initial_pos
	current_window_pos = Vector2(initial_pos)
	target_window_pos = current_window_pos

	var viewport = get_viewport()
	if viewport:
		viewport.transparent_bg = true
		viewport.size = window_size

	window_configured = true


func _update_mouse_hit_region() -> void:
	if not character:
		return
	var svc = character.get_node_or_null("SubViewportContainer") as Control
	if not svc:
		return
	var rect = svc.get_global_rect()
	var p = rect.position
	var s = rect.size
	var pts = PackedVector2Array([
		p,
		p + Vector2(s.x, 0),
		p + s,
		p + Vector2(0, s.y)
	])
	var window = get_window()
	if window:
		DisplayServer.window_set_mouse_passthrough(pts, window.get_window_id())


func _on_subviewport_gui_input(event: InputEvent) -> void:
	if not character or not character.duck:
		return
	if event is InputEventMouseButton:
		var mb = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			is_dragging_user = true
			var mouse_screen = Vector2(DisplayServer.mouse_get_position())
			drag_offset_screen = mouse_screen - current_window_pos
			_last_drag_mouse_screen = mouse_screen
			var bb = character.duck.get_blackboard()
			if bb:
				bb.set_var("user_dragging", true)
			character.duck.set_state("drag")


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var e := event as InputEventKey
		if e.keycode == KEY_F9 or (e.ctrl_pressed and e.keycode == KEY_COMMA):
			open_agent_settings()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and event.keycode == KEY_H:
		if is_dragging_user:
			return
		if character and character.duck:
			character.duck.set_state("honk")


func _process(_delta):
	if not window_configured:
		return
	var window = get_window()
	if not window:
		return
	if not character or not character.duck:
		return
	if is_dragging_user:
		_handle_user_drag(_delta, window)


func _handle_user_drag(delta: float, window: Window) -> void:
	var bb = character.duck.get_blackboard()
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		is_dragging_user = false
		current_window_pos = Vector2(window.position)
		target_window_pos = current_window_pos
		if bb:
			bb.set_var("user_dragging", false)
		character.duck.set_state("idle")
		return

	var mouse_screen = Vector2(DisplayServer.mouse_get_position())
	var new_pos = mouse_screen - drag_offset_screen
	new_pos = clamp_window_top_left_to_combined_bounds(new_pos)
	current_window_pos = new_pos
	target_window_pos = new_pos
	window.position = Vector2i(new_pos)

	var vel = (mouse_screen - _last_drag_mouse_screen) / maxf(delta, 0.0001)
	_last_drag_mouse_screen = mouse_screen

	var move_direction = -atan2(vel.x, vel.y)
	if vel.length() > 8.0:
		character.duck.direction = rotate_toward(
			character.duck.direction,
			move_direction,
			14.0 * delta
		)
	character.duck.set_state("drag")


func _maybe_auto_merge_hook_configs() -> void:
	if not auto_merge_cursor_hooks_on_run and not auto_merge_claude_hooks_on_run:
		return
	var srv = get_node_or_null("AgentHookServer")
	var port = 9781
	if srv:
		port = int(srv.get("listen_port"))
	var r = _EditorHookInstaller.run_install(port, auto_merge_cursor_hooks_on_run, auto_merge_claude_hooks_on_run, hook_merge_target)
	if r.get("ok", false):
		print("EditorHookInstaller: ", r.get("message", ""))
	else:
		push_warning("EditorHookInstaller: " + str(r.get("message", r)))


func _effective_hook_verbose() -> bool:
	if hook_test_mode:
		return true
	var cmv = get_node_or_null("ConfigManager")
	if cmv:
		return cmv.hook_verbose_logs
	return false


func apply_hook_test_side_effects() -> void:
	var srv = get_node_or_null("AgentHookServer")
	if srv:
		srv.set("verbose_logs", _effective_hook_verbose())
	if hook_test_mode:
		print("DesktopApp: hook_test_mode ON — verbose hook logs")


func apply_config_after_settings(port_changed: bool) -> void:
	var cm = get_node_or_null("ConfigManager")
	if cm == null:
		return
	var srv = get_node_or_null("AgentHookServer")
	if character:
		cm.apply_to_top_down_character(character)
	if srv:
		srv.apply_runtime_options_from_values(cm.hook_min_interval_sec, cm.hook_max_hook_text_chars, _effective_hook_verbose())
		if port_changed:
			srv.restart_listener(cm.hook_listen_port, false)
	_apply_announcer_from_config()
	apply_hook_test_side_effects()


func sync_tray_settings_to_config() -> void:
	var cm = get_node_or_null("ConfigManager")
	if cm == null:
		return
	cm.read_from_desktop_app(self)
	cm.emit_changed_and_save()


func open_agent_settings() -> void:
	if _settings_window:
		_settings_window.open_centered()


func set_hook_verbose_enabled(enabled: bool) -> void:
	var cm = get_node_or_null("ConfigManager")
	if cm == null:
		return
	cm.hook_verbose_logs = enabled
	cm.emit_changed_and_save()
	apply_hook_test_side_effects()


func merge_hook_configs_now() -> void:
	_maybe_auto_merge_hook_configs()


func _setup_agent_hook_bridge() -> void:
	var srv = get_node_or_null("AgentHookServer")
	if srv and srv.has_signal("notify_requested") and not srv.notify_requested.is_connected(_on_agent_hook_notify):
		srv.notify_requested.connect(_on_agent_hook_notify)
	if srv and srv.has_signal("agent_session_active_changed") and not srv.agent_session_active_changed.is_connected(_on_agent_session_active_changed):
		srv.agent_session_active_changed.connect(_on_agent_session_active_changed)


func _on_agent_session_active_changed(active: bool) -> void:
	agent_session_active = active
	if active:
		print("DesktopApp: agent session started")
	else:
		print("DesktopApp: agent session ended")


func _on_agent_hook_notify(text: String, peck: bool) -> void:
	if not character or not character.duck:
		return
	var bb = character.duck.get_blackboard()
	if bb and bool(bb.get_var("user_dragging", false)):
		return
	if peck:
		character.duck.play_peck_one_shot()
	if _announcer:
		_announcer.announce(text)
	_show_bubble_line(text)
	if hook_test_mode:
		print("DesktopApp: agent hook → ", text)


func _show_bubble_line(text: String) -> void:
	if character == null or character.speech_bubble == null:
		return
	if character.speech_bubble.visible:
		_bubble_queue.append(text)
		return
	character.speech_bubble.show_text(text, 3.5)


func _on_speech_bubble_finished() -> void:
	if _bubble_queue.is_empty():
		return
	var t := String(_bubble_queue[0])
	_bubble_queue.remove_at(0)
	character.speech_bubble.show_text(t, 3.5)
