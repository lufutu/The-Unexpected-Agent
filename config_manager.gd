extends Node
## Persists agent hook + TTS + window settings to user://unexpected_agent_settings.cfg
class_name UnexpectedAgentConfigManager

const SETTINGS_PATH := "user://unexpected_agent_settings.cfg"
const SECTION := "agent"

signal settings_changed

var duck_scale: float = 1.0

var hook_listen_port: int = 9781
var hook_min_interval_sec: float = 2.0
var hook_max_hook_text_chars: int = 900
var hook_verbose_logs: bool = false

var hook_test_mode: bool = false
var auto_merge_cursor_hooks_on_run: bool = false
var auto_merge_claude_hooks_on_run: bool = false
var hook_merge_target: int = 1
var show_menu_bar_icon: bool = true

var tts_enabled: bool = true
var tts_macos_voice: String = ""
var tts_words_per_minute: int = 200


func _ready() -> void:
	load_settings()


func get_duck_scale() -> float:
	return duck_scale


func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) != OK:
		return
	duck_scale = float(cf.get_value(SECTION, "duck_scale", duck_scale))
	hook_listen_port = int(cf.get_value(SECTION, "hook_listen_port", hook_listen_port))
	hook_min_interval_sec = float(cf.get_value(SECTION, "hook_min_interval_sec", hook_min_interval_sec))
	hook_max_hook_text_chars = int(cf.get_value(SECTION, "hook_max_hook_text_chars", hook_max_hook_text_chars))
	hook_verbose_logs = bool(cf.get_value(SECTION, "hook_verbose_logs", hook_verbose_logs))
	hook_test_mode = bool(cf.get_value(SECTION, "hook_test_mode", hook_test_mode))
	auto_merge_cursor_hooks_on_run = bool(cf.get_value(SECTION, "auto_merge_cursor_hooks_on_run", auto_merge_cursor_hooks_on_run))
	auto_merge_claude_hooks_on_run = bool(cf.get_value(SECTION, "auto_merge_claude_hooks_on_run", auto_merge_claude_hooks_on_run))
	hook_merge_target = int(cf.get_value(SECTION, "hook_merge_target", hook_merge_target))
	show_menu_bar_icon = bool(cf.get_value(SECTION, "show_menu_bar_icon", show_menu_bar_icon))
	tts_enabled = bool(cf.get_value(SECTION, "tts_enabled", tts_enabled))
	tts_macos_voice = str(cf.get_value(SECTION, "tts_macos_voice", tts_macos_voice))
	tts_words_per_minute = int(cf.get_value(SECTION, "tts_words_per_minute", tts_words_per_minute))


func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.load(SETTINGS_PATH)
	cf.set_value(SECTION, "duck_scale", duck_scale)
	cf.set_value(SECTION, "hook_listen_port", hook_listen_port)
	cf.set_value(SECTION, "hook_min_interval_sec", hook_min_interval_sec)
	cf.set_value(SECTION, "hook_max_hook_text_chars", hook_max_hook_text_chars)
	cf.set_value(SECTION, "hook_verbose_logs", hook_verbose_logs)
	cf.set_value(SECTION, "hook_test_mode", hook_test_mode)
	cf.set_value(SECTION, "auto_merge_cursor_hooks_on_run", auto_merge_cursor_hooks_on_run)
	cf.set_value(SECTION, "auto_merge_claude_hooks_on_run", auto_merge_claude_hooks_on_run)
	cf.set_value(SECTION, "hook_merge_target", hook_merge_target)
	cf.set_value(SECTION, "show_menu_bar_icon", show_menu_bar_icon)
	cf.set_value(SECTION, "tts_enabled", tts_enabled)
	cf.set_value(SECTION, "tts_macos_voice", tts_macos_voice)
	cf.set_value(SECTION, "tts_words_per_minute", tts_words_per_minute)
	cf.save(SETTINGS_PATH)


func emit_changed_and_save() -> void:
	save_settings()
	settings_changed.emit()


func apply_to_desktop_app(app: Control) -> void:
	if app == null:
		return
	app.set("hook_test_mode", hook_test_mode)
	app.set("auto_merge_cursor_hooks_on_run", auto_merge_cursor_hooks_on_run)
	app.set("auto_merge_claude_hooks_on_run", auto_merge_claude_hooks_on_run)
	app.set("hook_merge_target", hook_merge_target)
	app.set("show_menu_bar_icon", show_menu_bar_icon)


func read_from_desktop_app(app: Control) -> void:
	if app == null:
		return
	hook_test_mode = bool(app.get("hook_test_mode"))
	auto_merge_cursor_hooks_on_run = bool(app.get("auto_merge_cursor_hooks_on_run"))
	auto_merge_claude_hooks_on_run = bool(app.get("auto_merge_claude_hooks_on_run"))
	hook_merge_target = int(app.get("hook_merge_target"))
	show_menu_bar_icon = bool(app.get("show_menu_bar_icon"))


func apply_to_top_down_character(ch: Node) -> void:
	if ch == null or not ch.has_method("apply_duck_settings_from_config"):
		return
	ch.call("apply_duck_settings_from_config", self)
