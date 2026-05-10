extends Control

signal bubble_finished

@onready var label = $Panel/Label
@onready var panel = $Panel
@onready var tween: Tween = null

var display_duration: float = 4.0
var target_position: Vector2 = Vector2.ZERO

func _ready():
	visible = false
	modulate.a = 0.0

func show_text(text: String, duration: float = 4.0):
	display_duration = duration
	label.text = text
	
	# Auto-size panel based on text
	await get_tree().process_frame
	
	# Get font and calculate text size
	var font = label.get_theme_font("font")
	var font_size = label.get_theme_font_size("font_size")
	if not font:
		# Fallback to default font
		font = ThemeDB.fallback_font
		font_size = 16
	
	var text_size = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	
	# Larger padding for better visibility
	var padding = Vector2(32, 20)
	var min_width = 120.0  # Minimum width for better appearance
	var calculated_width = max(text_size.x + padding.x, min_width)
	
	panel.custom_minimum_size = Vector2(calculated_width, text_size.y + padding.y)
	size = panel.custom_minimum_size
	
	# Position above duck (will be updated by parent)
	position = target_position - Vector2(size.x / 2, size.y + 30)
	
	# Fade in with scale animation
	visible = true
	scale = Vector2(0.8, 0.8)
	if tween:
		tween.kill()
	tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "modulate:a", 1.0, 0.3)
	tween.tween_property(self, "scale", Vector2(1.0, 1.0), 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(self, "position:y", target_position.y - size.y - 30, 0.3).from(target_position.y - size.y - 40)
	
	# Auto-hide after duration
	await get_tree().create_timer(display_duration).timeout
	await hide_bubble()

func hide_bubble():
	if not visible:
		return
	
	if tween:
		tween.kill()
	tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "modulate:a", 0.0, 0.2)
	tween.tween_property(self, "scale", Vector2(0.8, 0.8), 0.2)
	await tween.finished
	visible = false
	scale = Vector2(1.0, 1.0)  # Reset scale for next time
	bubble_finished.emit()

func set_target_position(pos: Vector2):
	target_position = pos
	if visible:
		position = target_position - Vector2(size.x / 2, size.y + 30)

