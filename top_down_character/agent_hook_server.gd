extends Node
## Localhost HTTP bridge: POST JSON (Cursor / Claude Code hook stdin shape) → duck announcer.
class_name AgentHookServer

const HOOK_HTTP_PATH := "/unexpected-agent/hook"

signal notify_requested(text: String, peck: bool)
## Emitted when Cursor sends sessionStart (true) or sessionEnd (false) so the duck can pause BT / social lines.
signal agent_session_active_changed(active: bool)

@export var listen_port: int = 9781
@export var min_interval_sec: float = 2.0
@export var verbose_logs: bool = false
## Max characters for thought/response bubbles (Cursor sends full text; long replies are clipped).
@export var max_hook_text_chars: int = 900

var _server: TCPServer
var _last_notify_ms: int = 0
## How many Cursor composer sessions are open (sessionStart +1, sessionEnd −1).
## A single bool breaks with multiple composers: extra sessionStarts are ignored but the first
## sessionEnd/stop clears suppression while other sessions are still active — or depth never
## returns to 0 if starts outnumber ends.
var _agent_session_depth: int = 0
## Each entry: { "peer": StreamPeerTCP, "buf": PackedByteArray, "t": int }
var _clients: Array[Dictionary] = []


func _try_open_agent_session() -> void:
	_agent_session_depth += 1
	if _agent_session_depth == 1:
		agent_session_active_changed.emit(true)
	if verbose_logs:
		print("AgentHookServer: agent session depth=%d (sessionStart)" % _agent_session_depth)


func _try_close_agent_session() -> void:
	if _agent_session_depth <= 0:
		return
	_agent_session_depth -= 1
	if _agent_session_depth == 0:
		agent_session_active_changed.emit(false)
	if verbose_logs:
		print("AgentHookServer: agent session depth=%d (sessionEnd)" % _agent_session_depth)


func _try_close_agent_session_via_stop() -> void:
	# stop = "agent loop ended" (Cursor sends often; sessionEnd may be missing or mismatched).
	# If depth was >1 (extra sessionStarts) or stop fires without a paired sessionEnd,
	# the old depth==1 guard left BT paused forever — clear any open session.
	if _agent_session_depth <= 0:
		return
	_agent_session_depth = 0
	agent_session_active_changed.emit(false)
	if verbose_logs:
		print("AgentHookServer: agent session depth=0 (stop — BT resume)")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply_from_config_manager_if_any()
	_apply_env_port()
	if not _start_server():
		return


func _apply_from_config_manager_if_any() -> void:
	var cm: Node = get_node_or_null("../ConfigManager")
	if cm == null:
		return
	if cm.get("hook_listen_port") != null:
		listen_port = int(cm.get("hook_listen_port"))
	if cm.get("hook_min_interval_sec") != null:
		min_interval_sec = float(cm.get("hook_min_interval_sec"))
	if cm.get("hook_max_hook_text_chars") != null:
		max_hook_text_chars = int(cm.get("hook_max_hook_text_chars"))
	if cm.get("hook_verbose_logs") != null:
		verbose_logs = bool(cm.get("hook_verbose_logs"))


## Apply non-port fields without restarting (safe while listening).
func apply_runtime_options_from_values(p_min_interval: float, p_max_chars: int, p_verbose: bool) -> void:
	min_interval_sec = p_min_interval
	max_hook_text_chars = p_max_chars
	verbose_logs = p_verbose


## Stop listener, optionally change port, start again. Returns true if listening.
## When [param apply_env] is true, [method _apply_env_port] runs after setting port (startup-style).
func restart_listener(new_port: int = -1, apply_env: bool = false) -> bool:
	_stop_server()
	if new_port >= 0:
		listen_port = new_port
	if apply_env:
		_apply_env_port()
	return _start_server()


func _stop_server() -> void:
	_clients.clear()
	if _server != null:
		if _server.is_listening():
			_server.stop()
		_server = null


func _apply_env_port() -> void:
	for env_key in ["AGENT_HOOK_PORT", "PETDOCK_HOOK_PORT"]:
		var e := OS.get_environment(env_key)
		if e.is_valid_int():
			listen_port = int(e)
			return


func _start_server() -> bool:
	_server = TCPServer.new()
	var err := _server.listen(listen_port, "127.0.0.1")
	if err != OK:
		_server = null
		push_warning("AgentHookServer: listen failed on %d: %s" % [listen_port, error_string(err)])
		return false
	# Always log once so you can confirm the listener in Output (verbose adds extra detail).
		print("AgentHookServer: listening on http://127.0.0.1:%d%s" % [listen_port, HOOK_HTTP_PATH])
	if verbose_logs:
		print("AgentHookServer: verbose_logs ON")
	return true


func _process(_delta: float) -> void:
	if _server == null or not _server.is_listening():
		return
	while _server.is_connection_available():
		var peer: StreamPeerTCP = _server.take_connection()
		if peer:
			_clients.append({"peer": peer, "buf": PackedByteArray(), "t": Time.get_ticks_msec()})

	var now := Time.get_ticks_msec()
	var i := 0
	while i < _clients.size():
		var c: Dictionary = _clients[i]
		var peer: StreamPeerTCP = c["peer"]
		if not is_instance_valid(peer):
			_clients.remove_at(i)
			continue
		peer.poll()
		var n := peer.get_available_bytes()
		while n > 0:
			var chunk := _read_peer_bytes(peer, n)
			if chunk.is_empty():
				break
			# Must reassign: (c["buf"] as PackedByteArray).append_array() mutates a cast temp, not the dict.
			var acc: PackedByteArray = c.get("buf", PackedByteArray())
			acc.append_array(chunk)
			c["buf"] = acc
			n = peer.get_available_bytes()

		var buf: PackedByteArray = c["buf"]
		var done := false
		if buf.size() > 0:
			var s := buf.get_string_from_utf8()
			var sep := s.find("\r\n\r\n")
			if sep != -1:
				var headers := s.substr(0, sep)
				var body_start := sep + 4
				var content_length := _parse_content_length(headers)
				var need := body_start + content_length
				if content_length >= 0 and s.length() >= need:
					var body := s.substr(body_start, content_length)
					_handle_http(peer, headers, body)
					done = true
				elif content_length < 0 and s.length() > body_start:
					var body_rest := s.substr(body_start)
					_handle_http(peer, headers, body_rest)
					done = true

		if done:
			_clients.remove_at(i)
			continue
		if now - int(c["t"]) > 10000:
			_clients.remove_at(i)
			continue
		i += 1


func _read_peer_bytes(peer: StreamPeerTCP, nbytes: int) -> PackedByteArray:
	var res := peer.get_data(nbytes)
	var err: Error = res[0]
	var data: Variant = res[1] if res.size() > 1 else null
	if err != OK:
		return PackedByteArray()
	if data is PackedByteArray:
		return data
	return PackedByteArray()


func _parse_content_length(headers: String) -> int:
	for line in headers.split("\r\n"):
		var low := line.to_lower().strip_edges()
		if low.begins_with("content-length:"):
			var v := line.substr(line.find(":") + 1).strip_edges()
			if v.is_valid_int():
				return int(v)
	return -1


func _handle_http(peer: StreamPeerTCP, headers: String, body: String) -> void:
	var first := headers.get_slice("\r\n", 0)
	var parts := first.split(" ", false, 2)
	if parts.size() < 2:
		_write_http(peer, 400, '{"ok":false,"error":"bad request"}')
		return
	var path := parts[1].split("?", false, 1)[0]
	if path != HOOK_HTTP_PATH:
		_write_http(peer, 404, '{"ok":false,"error":"not found"}')
		return
	if not first.to_upper().begins_with("POST "):
		_write_http(peer, 405, '{"ok":false,"error":"method not allowed"}')
		return

	var data: Variant = JSON.parse_string(body)
	if data == null:
		_write_http(peer, 400, '{"ok":false,"error":"invalid json"}')
		return
	if typeof(data) != TYPE_DICTIONARY:
		_write_http(peer, 400, '{"ok":false,"error":"json object expected"}')
		return

	var ddict: Dictionary = data as Dictionary
	var hn := str(ddict.get("hook_event_name", ddict.get("hookEventName", "")))
	match hn:
		"SessionStart", "sessionStart":
			_try_open_agent_session()
		"SessionEnd", "sessionEnd":
			_try_close_agent_session()
		"Stop", "stop":
			# Prefer sessionEnd for pairing; when Cursor omits it, a single open session may clear here.
			_try_close_agent_session_via_stop()

	var mapped := _map_hook_payload(ddict)
	if mapped.get("ignored", false):
		_write_http(peer, 200, '{"ok":true,"ignored":true}')
		return

	var text := str(mapped.get("text", ""))
	if text.is_empty():
		_write_http(peer, 200, '{"ok":true,"ignored":true}')
		return

	var now_ms := Time.get_ticks_msec()
	if min_interval_sec > 0.0:
		var min_gap_ms := int(min_interval_sec * 1000.0)
		if now_ms - _last_notify_ms < min_gap_ms:
			_write_http(peer, 200, '{"ok":true,"throttled":true}')
			return
	_last_notify_ms = now_ms

	if verbose_logs:
		print("AgentHookServer: hook → ", text)

	var peck := bool(mapped.get("peck", false))
	notify_requested.emit(text, peck)
	_write_http(peer, 200, '{"ok":true}')


func _map_hook_payload(data: Dictionary) -> Dictionary:
	var event := str(data.get("hook_event_name", ""))
	# Claude / variants
	if event.is_empty():
		event = str(data.get("hookEventName", ""))

	var e := event
	# Normalize common shapes (Cursor docs use camelCase; some builds send PascalCase)
	match e:
		"SessionStart":
			e = "sessionStart"
		"Stop":
			e = "stop"
		"AfterAgentThought":
			e = "afterAgentThought"
		"AfterAgentResponse":
			e = "afterAgentResponse"
		"SessionEnd":
			e = "sessionEnd"

	match e:
		"afterAgentThought":
			# Cursor: fully aggregated thinking block + optional duration_ms
			var th := str(data.get("text", ""))
			if th.is_empty():
				return {"ignored": true}
			var dms: Variant = data.get("duration_ms", 0)
			var dur_hint := ""
			var tnum := typeof(dms)
			if (tnum == TYPE_INT or tnum == TYPE_FLOAT) and float(dms) > 0.0:
				dur_hint = " (~%.1fs)" % (float(dms) / 1000.0)
			return {
				"text": "Thought%s: %s" % [dur_hint, _sanitize_hook_text(th, max_hook_text_chars)],
				"peck": false,
				"ignored": false,
			}

		"afterAgentResponse":
			# Cursor: assistant message final text
			var resp := str(data.get("text", ""))
			if resp.is_empty():
				return {"ignored": true}
			return {
				"text": "Reply: %s" % _sanitize_hook_text(resp, max_hook_text_chars),
				"peck": false,
				"ignored": false,
			}

		"afterFileEdit":
			var fp := str(data.get("file_path", data.get("filePath", "")))
			var base := fp.get_file()
			if base.is_empty():
				base = fp
			return {"text": "Edited: %s" % base, "peck": true, "ignored": false}

		"beforeShellExecution", "afterShellExecution":
			var cmd := str(data.get("command", ""))
			if cmd.length() > 120:
				cmd = cmd.substr(0, 117) + "..."
			var label := "Shell" if e == "beforeShellExecution" else "Shell done"
			return {"text": "%s: %s" % [label, cmd], "peck": false, "ignored": false}

		"stop":
			# Cursor often sends status (e.g. completed), model (e.g. composer-2), loop_count, etc.
			var st := str(data.get("status", data.get("subtype", "done")))
			var model := str(data.get("model", ""))
			var line := "Agent: %s" % st
			if not model.is_empty():
				line = "Done — %s (%s)" % [st, model]
			return {"text": line, "peck": false, "ignored": false}

		"sessionStart":
			var mode := str(data.get("composer_mode", data.get("source", "session")))
			return {"text": "Session: %s" % mode, "peck": true, "ignored": false}

		"sessionEnd":
			# Used only to flip agent_session_active via signal; no duck line.
			return {"ignored": true}

		"preToolUse":
			var tool := str(data.get("tool_name", data.get("toolName", "")))
			if tool != "Shell" and tool != "Write":
				return {"ignored": true}
			return {"text": "Tool: %s" % tool, "peck": false, "ignored": false}

		"postToolUse":
			var tool2 := str(data.get("tool_name", data.get("toolName", "")))
			if tool2 != "Shell":
				return {"ignored": true}
			return {"text": "Tool done: %s" % tool2, "peck": false, "ignored": false}

		_:
			return {"ignored": true}


func _sanitize_hook_text(raw: String, max_len: int) -> String:
	var t := raw.strip_edges()
	t = t.replace("\r\n", "\n").replace("\n", " ")
	while t.contains("  "):
		t = t.replace("  ", " ")
	if max_len > 8 and t.length() > max_len:
		t = t.substr(0, max_len - 1) + "…"
	return t


func _write_http(peer: StreamPeerTCP, code: int, json_body: String) -> void:
	var status := "OK"
	match code:
		400:
			status = "Bad Request"
		404:
			status = "Not Found"
		405:
			status = "Method Not Allowed"
	var raw := (
		"HTTP/1.1 %d %s\r\n"
		+ "Content-Type: application/json; charset=utf-8\r\n"
		+ "Connection: close\r\n"
		+ "Content-Length: %d\r\n"
		+ "\r\n"
		+ "%s"
	) % [code, status, json_body.to_utf8_buffer().size(), json_body]
	peer.put_data(raw.to_utf8_buffer())
	peer.disconnect_from_host()
