extends Node
## Menu bar (macOS) / system tray (Windows) via Godot StatusIndicator.

const _ID_MERGE_NOW := 4
const _ID_OPEN_CURSOR := 10
const _ID_SETTINGS := 50
const _ID_QUIT := 99

const _AGENT_TTS := 20
const _AGENT_VERBOSE := 21

const _ED_HOOK_TEST := 1
const _ED_MERGE_CURSOR := 2
const _ED_MERGE_CLAUDE := 3

const _ICON_PATHS := preload("res://petdock_icon_paths.gd")

var _desktop: Control
var _indicator: Variant
var _menu: PopupMenu
var _menu_agent: PopupMenu
var _menu_editor: PopupMenu


func setup(desktop: Control) -> void:
	_desktop = desktop
	if not ClassDB.class_exists(&"StatusIndicator"):
		push_warning("UnexpectedAgent: StatusIndicator unavailable (Godot 4.3+ desktop build)")
		return
	var osn := OS.get_name()
	if osn != "macOS" and osn != "Windows":
		return

	_menu = PopupMenu.new()
	_menu.name = "UnexpectedAgentTrayMenu"

	_menu_agent = PopupMenu.new()
	_menu_agent.name = "UnexpectedAgentSpeechMenu"
	_menu.add_child(_menu_agent)
	_menu_agent.add_check_item("Speak announcements (TTS)", _AGENT_TTS)
	_menu_agent.add_check_item("Verbose hook logs", _AGENT_VERBOSE)
	_menu_agent.id_pressed.connect(_on_agent_menu_id)
	_menu.add_submenu_item("Speech & hooks", _menu_agent.name)

	_menu_editor = PopupMenu.new()
	_menu_editor.name = "UnexpectedAgentEditorMenu"
	_menu.add_child(_menu_editor)
	_menu_editor.add_check_item("Hook test mode (quiet logs)", _ED_HOOK_TEST)
	_menu_editor.add_check_item("Auto-merge Cursor hooks on run", _ED_MERGE_CURSOR)
	_menu_editor.add_check_item("Auto-merge Claude hooks on run", _ED_MERGE_CLAUDE)
	_menu_editor.id_pressed.connect(_on_editor_menu_id)
	_menu.add_submenu_item("Editor hooks", _menu_editor.name)

	_menu.add_item("Settings…", _ID_SETTINGS)
	_menu.add_separator()
	_menu.add_item("Run hook merge now…", _ID_MERGE_NOW)
	_menu.add_separator()
	_menu.add_item("Open project .cursor folder", _ID_OPEN_CURSOR)
	_menu.add_separator()
	_menu.add_item("Quit", _ID_QUIT)

	_menu.about_to_popup.connect(_sync_checks)
	_menu.id_pressed.connect(_on_main_menu_id)
	add_child(_menu)

	_indicator = ClassDB.instantiate(&"StatusIndicator")
	_indicator.tooltip = "The Unexpected Agent"
	var icon_tex: Texture2D = load(_ICON_PATHS.TRAY) as Texture2D
	if icon_tex:
		_indicator.icon = icon_tex
	add_child(_indicator)
	_indicator.menu = _indicator.get_path_to(_menu)


func _sync_checks() -> void:
	if not _desktop:
		return
	var cm: Node = _desktop.get_node_or_null("ConfigManager")

	for i in range(_menu_editor.get_item_count()):
		var eid := _menu_editor.get_item_id(i)
		match eid:
			_ED_HOOK_TEST:
				_menu_editor.set_item_checked(i, bool(_desktop.get("hook_test_mode")))
			_ED_MERGE_CURSOR:
				_menu_editor.set_item_checked(i, bool(_desktop.get("auto_merge_cursor_hooks_on_run")))
			_ED_MERGE_CLAUDE:
				_menu_editor.set_item_checked(i, bool(_desktop.get("auto_merge_claude_hooks_on_run")))

	if cm:
		for i in range(_menu_agent.get_item_count()):
			var aid := _menu_agent.get_item_id(i)
			match aid:
				_AGENT_TTS:
					_menu_agent.set_item_checked(i, bool(cm.get("tts_enabled")))
				_AGENT_VERBOSE:
					_menu_agent.set_item_checked(i, bool(cm.get("hook_verbose_logs")))


func _on_main_menu_id(id: int) -> void:
	if not _desktop:
		return
	match id:
		_ID_SETTINGS:
			if _desktop.has_method("open_agent_settings"):
				_desktop.call("open_agent_settings")
		_ID_MERGE_NOW:
			if _desktop.has_method("merge_hook_configs_now"):
				_desktop.call("merge_hook_configs_now")
		_ID_OPEN_CURSOR:
			var root := ProjectSettings.globalize_path("res://").trim_suffix("/")
			var dir := root.path_join(".cursor")
			DirAccess.make_dir_recursive_absolute(dir)
			OS.shell_open(dir)
		_ID_QUIT:
			_desktop.get_tree().quit()


func _on_agent_menu_id(id: int) -> void:
	if not _desktop:
		return
	var cm: Node = _desktop.get_node_or_null("ConfigManager")
	match id:
		_AGENT_TTS:
			var v := true
			if cm:
				v = not bool(cm.get("tts_enabled"))
			if cm:
				cm.tts_enabled = v
				cm.emit_changed_and_save()
				if _desktop.has_method("apply_config_after_settings"):
					_desktop.call("apply_config_after_settings", false)
		_AGENT_VERBOSE:
			var v2 := true
			if cm:
				v2 = not bool(cm.get("hook_verbose_logs"))
			if _desktop.has_method("set_hook_verbose_enabled"):
				_desktop.call("set_hook_verbose_enabled", v2)


func _on_editor_menu_id(id: int) -> void:
	if not _desktop:
		return
	match id:
		_ED_HOOK_TEST:
			_desktop.set("hook_test_mode", not bool(_desktop.get("hook_test_mode")))
			if _desktop.has_method("apply_hook_test_side_effects"):
				_desktop.call("apply_hook_test_side_effects")
			if _desktop.has_method("sync_tray_settings_to_config"):
				_desktop.call("sync_tray_settings_to_config")
		_ED_MERGE_CURSOR:
			_desktop.set("auto_merge_cursor_hooks_on_run", not bool(_desktop.get("auto_merge_cursor_hooks_on_run")))
			if _desktop.has_method("sync_tray_settings_to_config"):
				_desktop.call("sync_tray_settings_to_config")
		_ED_MERGE_CLAUDE:
			_desktop.set("auto_merge_claude_hooks_on_run", not bool(_desktop.get("auto_merge_claude_hooks_on_run")))
			if _desktop.has_method("sync_tray_settings_to_config"):
				_desktop.call("sync_tray_settings_to_config")
