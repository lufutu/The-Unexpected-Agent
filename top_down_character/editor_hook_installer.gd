extends Object
## Merges localhost curl forwarding into Cursor hooks.json and Claude Code settings.json (optional on run).
class_name EditorHookInstaller

const HOOK_HTTP_PATH := "/unexpected-agent/hook"

const CURSOR_EVENTS: PackedStringArray = [
	"afterAgentThought", "afterAgentResponse",
	"afterFileEdit", "beforeShellExecution", "afterShellExecution", "stop",
	"sessionStart", "sessionEnd", "preToolUse", "postToolUse",
]

const CLAUDE_EVENTS: PackedStringArray = [
	"SessionStart", "Stop", "UserPromptSubmit", "Notification", "PermissionRequest",
]


static func _curl_cmd(port: int) -> String:
	# 2>/dev/null silences curl "connection refused"; || true keeps hook exit code 0 when the app is off
	return (
		"curl -fsS -X POST http://127.0.0.1:%d%s "
		+ "-H \"Content-Type: application/json\" --data-binary @- 2>/dev/null || true"
	) % [port, HOOK_HTTP_PATH]


static func _cmd_has_hook(cmd: String, port: int) -> bool:
	return cmd.contains(HOOK_HTTP_PATH) and cmd.contains(str(port))


static func _cursor_event_ok(arr: Variant, port: int) -> bool:
	if typeof(arr) != TYPE_ARRAY:
		return false
	for item in arr as Array:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var c := str((item as Dictionary).get("command", ""))
		if _cmd_has_hook(c, port):
			return true
	return false




static func _merge_cursor(data: Dictionary, port: int) -> bool:
	var cmd := _curl_cmd(port)
	if not data.has("version"):
		data["version"] = 1
	if not data.has("hooks") or typeof(data["hooks"]) != TYPE_DICTIONARY:
		data["hooks"] = {}
	var hooks: Dictionary = data["hooks"]
	var changed := false
	for ev in CURSOR_EVENTS:
		if _cursor_event_ok(hooks.get(ev, null), port):
			continue
		if not hooks.has(ev) or typeof(hooks[ev]) != TYPE_ARRAY:
			hooks[ev] = []
		var ev_arr: Array = hooks[ev] as Array
		ev_arr.append({"command": cmd})
		changed = true
	return changed


static func _merge_claude(data: Dictionary, port: int) -> bool:
	var cmd := _curl_cmd(port)
	if not data.has("hooks") or typeof(data["hooks"]) != TYPE_DICTIONARY:
		data["hooks"] = {}
	var hooks: Dictionary = data["hooks"]
	var changed := false
	for ev in CLAUDE_EVENTS:
		if not hooks.has(ev) or typeof(hooks[ev]) != TYPE_ARRAY:
			hooks[ev] = []
		var existing: Array = hooks[ev] as Array
		# Check if app hook already installed for this event
		var already_installed := false
		for item in existing:
			if typeof(item) == TYPE_DICTIONARY:
				var d: Dictionary = item as Dictionary
				var raw_inner = d.get("hooks", null)
				if typeof(raw_inner) != TYPE_ARRAY:
					continue
				var inner_hooks: Array = raw_inner as Array
				for h in inner_hooks:
					if typeof(h) == TYPE_DICTIONARY:
						var hook_d: Dictionary = h as Dictionary
						var c := str(hook_d.get("command", ""))
						if _cmd_has_hook(c, port):
							already_installed = true
							break
				if already_installed:
					break
		if already_installed:
			continue
		# Add new nested hook structure for Claude Code
		existing.append({
			"matcher": ".*",
			"hooks": [{"type": "command", "command": cmd}]
		})
		changed = true
	return changed


static func _home_dir() -> String:
	var h := OS.get_environment("HOME")
	if h.is_empty():
		h = OS.get_environment("USERPROFILE")
	return h


static func _project_root() -> String:
	return ProjectSettings.globalize_path("res://").trim_suffix("/")


static func _backup_file(path: String) -> void:
	if not FileAccess.file_exists(path):
		return
	var txt := FileAccess.get_file_as_string(path)
	var bak := "%s.unexpected-agent-backup-%d.json" % [path, int(Time.get_unix_time_from_system())]
	var f := FileAccess.open(bak, FileAccess.WRITE)
	if f:
		f.store_string(txt)
		f.close()


static func _write_json(path: String, data: Dictionary) -> Error:
	var parent := path.get_base_dir()
	var mk := DirAccess.make_dir_recursive_absolute(parent)
	if mk != OK:
		return mk
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return OK


static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var txt := FileAccess.get_file_as_string(path)
	if txt.is_empty():
		return {}
	var v: Variant = JSON.parse_string(txt)
	if v == null or typeof(v) != TYPE_DICTIONARY:
		return {}
	return v as Dictionary


static func _install_cursor(path: String, port: int) -> Dictionary:
	var data := _read_json(path)
	var before := JSON.stringify(data, "\t")
	_merge_cursor(data, port)
	var after := JSON.stringify(data, "\t")
	if before == after:
		return {"ok": true, "skipped": true, "path": path}
	_backup_file(path)
	var err := _write_json(path, data)
	if err != OK:
		return {"ok": false, "message": "Cursor hooks write failed: %s (%s)" % [path, error_string(err)]}
	return {"ok": true, "skipped": false, "path": path}


static func _install_claude(path: String, port: int) -> Dictionary:
	var data := _read_json(path)
	var before := JSON.stringify(data, "\t")
	_merge_claude(data, port)
	var after := JSON.stringify(data, "\t")
	if before == after:
		return {"ok": true, "skipped": true, "path": path}
	_backup_file(path)
	var err := _write_json(path, data)
	if err != OK:
		return {"ok": false, "message": "Claude settings write failed: %s (%s)" % [path, error_string(err)]}
	return {"ok": true, "skipped": false, "path": path}


## scope: 0 = project only, 1 = user only, 2 = both
static func run_install(port: int, do_cursor: bool, do_claude: bool, scope: int) -> Dictionary:
	if port < 1 or port > 65535:
		return {"ok": false, "message": "Invalid port %d" % port}
	var root := _project_root()
	var home := _home_dir()
	if home.is_empty():
		return {"ok": false, "message": "Could not resolve HOME/USERPROFILE"}

	var results: Array = []
	match scope:
		0:
			if do_cursor:
				results.append(_install_cursor(root.path_join(".cursor").path_join("hooks.json"), port))
			if do_claude:
				results.append(_install_claude(root.path_join(".claude").path_join("settings.json"), port))
		1:
			if do_cursor:
				results.append(_install_cursor(home.path_join(".cursor").path_join("hooks.json"), port))
			if do_claude:
				results.append(_install_claude(home.path_join(".claude").path_join("settings.json"), port))
		2:
			if do_cursor:
				results.append(_install_cursor(root.path_join(".cursor").path_join("hooks.json"), port))
				results.append(_install_cursor(home.path_join(".cursor").path_join("hooks.json"), port))
			if do_claude:
				results.append(_install_claude(root.path_join(".claude").path_join("settings.json"), port))
				results.append(_install_claude(home.path_join(".claude").path_join("settings.json"), port))
		_:
			return {"ok": false, "message": "Invalid hook merge scope %d (use 0–2)" % scope}

	for r in results:
		if r is Dictionary and not (r as Dictionary).get("ok", false):
			return r as Dictionary

	var parts: PackedStringArray = []
	for r in results:
		if r is Dictionary:
			var d: Dictionary = r
			if d.get("skipped", false):
				parts.append("skip %s" % d.get("path", "?"))
			else:
				parts.append("wrote %s" % d.get("path", "?"))
	return {"ok": true, "message": ", ".join(parts)}
