@tool
extends Node2D

class SimpleBlackboard:
	var _data: Dictionary = {}
	func set_var(key: StringName, value: Variant) -> void:
		_data[key] = value
	func get_var(key: StringName, default: Variant = null) -> Variant:
		return _data.get(key, default)
	func has_var(key: StringName) -> bool:
		return _data.has(key)

@onready var foot_sprite_l = %FootSpriteL
@onready var foot_sprite_r = %FootSpriteR
@onready var body_sprite = %BodySprite
@onready var beak_sprite = %BeakSprite
@onready var face_sprite_group = %FaceSpriteGroup
@onready var anchors = [%FootAnchorL, %FootAnchorR, %BodyAnchor, %EyesAnchor, %BeakAnchor, body_sprite, beak_sprite]
@onready var animation_tree : AnimationTree = %AnimationTree
@onready var state_machine : AnimationNodeStateMachinePlayback = animation_tree.get("parameters/StateMachine/playback")
@onready var honk_sound = %HonkSound

var honk_sound_loaded = false
var _bb := SimpleBlackboard.new()

@export_range(0.0, 360.0, 0.1, "radians") var direction : float = 0.0 : set = _set_direction

const HALF_PI : float = PI / 2.0
var move_speed : float = 1.0 : set = _set_move_speed


func _ready() -> void:
	_bb.set_var("user_dragging", false)
	load_honk_sound()
	add_custom_animations()


func _set_direction(value : float):
	if !is_inside_tree(): return
	direction = value

	var angle = wrapf(direction, 0.0, TAU)

	for anchor in anchors:
		anchor.rotation = angle

	foot_sprite_l.rotation = angle + 0.5
	foot_sprite_r.rotation = angle - 0.5

	var z_index_value = -1 if angle > HALF_PI and angle < PI + HALF_PI else 1

	face_sprite_group.z_index = z_index_value
	body_sprite.z_index = 1.0 - z_index_value


func _set_move_speed(value : float):
	move_speed = value
	animation_tree.set("parameters/StateMachine/move/MoveSpeed/scale", move_speed)


func get_blackboard() -> SimpleBlackboard:
	return _bb


func set_state(state : String):
	var bb = get_blackboard()
	if bb and bool(bb.get_var("user_dragging", false)) and state != "drag":
		return
	if state == "drag" and state_machine.get_current_node() == &"drag":
		return
	state_machine.travel(state)

	if state == "honk":
		play_honk_sound()


func add_custom_animations() -> void:
	if not animation_tree:
		return

	var anim_player = null

	if animation_tree.anim_player:
		anim_player = get_node_or_null(animation_tree.anim_player)

	if not anim_player and get_parent():
		anim_player = get_parent().get_node_or_null("AnimationPlayer")

	if not anim_player:
		return

	var anim_lib = anim_player.get_animation_library(&"")
	if not anim_lib:
		return

	var AnimHelper = load("res://top_down_character/animations_peck_run.gd")
	if not AnimHelper:
		return

	var peck_anim = AnimHelper.create_peck_animation()
	if peck_anim:
		anim_lib.add_animation(&"peck", peck_anim)

	var run_anim = AnimHelper.create_run_animation()
	if run_anim:
		anim_lib.add_animation(&"run", run_anim)


func load_honk_sound():
	if honk_sound_loaded:
		return

	if not honk_sound:
		return

	var sound_path = "res://sounds/duck-honk.mp3"

	var sound = null

	if ResourceLoader.exists(sound_path):
		sound = load(sound_path)

	if not sound:
		var file = FileAccess.open(sound_path, FileAccess.READ)
		if file:
			var bytes = file.get_buffer(file.get_length())
			file.close()

			var mp3_stream = AudioStreamMP3.new()
			mp3_stream.data = bytes
			sound = mp3_stream

	if not sound:
		var ogg_stream = AudioStreamOggVorbis.new()
		var file = FileAccess.open(sound_path, FileAccess.READ)
		if file:
			var bytes = file.get_buffer(file.get_length())
			file.close()
			ogg_stream.data = bytes
			sound = ogg_stream

	if sound:
		honk_sound.stream = sound
		honk_sound_loaded = true
	else:
		push_warning("Could not load honk sound from: %s" % sound_path)


func play_honk_sound():
	if not honk_sound:
		return

	if not honk_sound_loaded:
		load_honk_sound()

	if honk_sound.stream:
		honk_sound.play()


var _hook_peck_playing: bool = false
var _peck_audio: AudioStreamPlayer


func _ensure_peck_audio() -> void:
	if _peck_audio:
		return
	_peck_audio = AudioStreamPlayer.new()
	_peck_audio.name = "PeckSound"
	_peck_audio.bus = honk_sound.bus if honk_sound else "Master"
	add_child(_peck_audio)
	var peck_path := "res://sounds/duck-peck.mp3"
	if ResourceLoader.exists(peck_path):
		_peck_audio.stream = load(peck_path)


func play_peck_sound() -> void:
	_ensure_peck_audio()
	if not _peck_audio:
		return
	if not _peck_audio.stream:
		load_honk_sound()
		if honk_sound and honk_sound.stream:
			_peck_audio.stream = honk_sound.stream
		else:
			return
	_peck_audio.pitch_scale = randf_range(2.0, 2.6)
	_peck_audio.volume_db = -20.0
	_peck_audio.play()


func play_peck_one_shot() -> void:
	if _hook_peck_playing:
		return
	var bb = get_blackboard()
	if bb and bool(bb.get_var("user_dragging", false)):
		return
	var ap = get_node_or_null("AnimationPlayer")
	if not ap or not animation_tree:
		return
	var lib = ap.get_animation_library(&"")
	if not lib or not lib.has_animation(&"peck"):
		return
	_hook_peck_playing = true
	animation_tree.active = false
	ap.play(&"peck")
	play_peck_sound()
	var t = get_tree().create_timer(0.65)
	t.timeout.connect(_on_hook_peck_timer_done, Object.CONNECT_ONE_SHOT)


func _on_hook_peck_timer_done() -> void:
	_hook_peck_playing = false
	if animation_tree:
		animation_tree.active = true
