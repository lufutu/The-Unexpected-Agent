extends Node
## Queues spoken announcements for agent hook lines (macOS `say`, or DisplayServer.tts_speak with a time estimate).
class_name AgentAnnouncer

var tts_enabled: bool = true
var macos_voice: String = ""
var words_per_minute: int = 200

var _queue: Array[String] = []
var _speech_busy: bool = false


func configure(enabled: bool, voice: String, wpm: int) -> void:
	tts_enabled = enabled
	macos_voice = voice.strip_edges()
	words_per_minute = clampi(wpm, 80, 480)


func announce(text: String) -> void:
	if text.is_empty() or not tts_enabled:
		return
	_queue.append(text)
	if not _speech_busy:
		_start_next()


func _start_next() -> void:
	if _queue.is_empty():
		_speech_busy = false
		return
	_speech_busy = true
	var line: String = String(_queue.pop_front())
	var os_name := OS.get_name()
	if os_name == "macOS":
		var t := Thread.new()
		t.start(_thread_say_macos.bind(line, t))
	elif _try_display_server_tts(line):
		pass
	else:
		push_warning("AgentAnnouncer: no TTS on this platform (macOS `say` or DisplayServer.tts_speak expected).")
		_after_utterance()


func _thread_say_macos(line: String, thread: Thread) -> void:
	var args := PackedStringArray()
	if words_per_minute > 0:
		args.append("-r")
		args.append(str(words_per_minute))
	if not macos_voice.is_empty():
		args.append("-v")
		args.append(macos_voice)
	args.append(line)
	var out: Array = []
	OS.execute("/usr/bin/say", args, out, true)
	call_deferred("_join_say_thread", thread)


func _join_say_thread(thread: Thread) -> void:
	thread.wait_to_finish()
	_after_utterance()


func _try_display_server_tts(line: String) -> bool:
	if not DisplayServer.has_method("tts_speak"):
		return false
	DisplayServer.tts_speak(line, "", 85, 1.0, 1.0)
	var est := maxf(0.8, float(line.length()) * 0.05)
	get_tree().create_timer(est).timeout.connect(_on_tts_timer_done, Object.CONNECT_ONE_SHOT)
	return true


func _on_tts_timer_done() -> void:
	_after_utterance()


func _after_utterance() -> void:
	_speech_busy = false
	if _queue.is_empty():
		return
	_start_next()
