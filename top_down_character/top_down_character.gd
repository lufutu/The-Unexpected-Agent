extends Node2D

@onready var duck = %Duck
@onready var speech_bubble = %SpeechBubble

var config_manager = null
var _bob_phase: float = 0.0
const BOB_SPEED := 1.2
const BOB_AMP := 3.0
var _duck_base_y: float = 0.0


func _ready():
	config_manager = get_node_or_null("/root/DesktopApp/ConfigManager")
	if not config_manager:
		config_manager = get_node_or_null("/root/ConfigManager")

	if config_manager and duck:
		var duck_scale = config_manager.get_duck_scale()
		if duck_scale != 1.0:
			duck.scale = Vector2(duck_scale, duck_scale)

	await get_tree().process_frame
	if duck:
		_duck_base_y = duck.position.y


func _process(delta):
	if duck and not _is_dragging():
		_bob_phase += delta * BOB_SPEED
		duck.position.y = _duck_base_y + sin(_bob_phase) * BOB_AMP

	if speech_bubble:
		speech_bubble.set_target_position(Vector2(0, -80))


func _is_dragging() -> bool:
	if duck == null:
		return false
	var bb = duck.get_blackboard()
	return bb != null and bool(bb.get_var("user_dragging", false))


func apply_duck_settings_from_config(cm: Node) -> void:
	if cm == null or duck == null:
		return
	var s = cm.get_duck_scale()
	duck.scale = Vector2(s, s)
	_duck_base_y = duck.position.y
