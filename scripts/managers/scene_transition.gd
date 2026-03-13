extends CanvasLayer
## Autoloaded singleton — fade-to-black scene transitions.

@onready var color_rect: ColorRect = ColorRect.new()
var is_transitioning := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	color_rect.color = Color.BLACK
	color_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	color_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	color_rect.modulate.a = 0.0
	add_child(color_rect)


func change_scene(path: String, duration := 0.4) -> void:
	if is_transitioning:
		return
	is_transitioning = true
	# Fade out
	var tween := create_tween()
	tween.tween_property(color_rect, "modulate:a", 1.0, duration / 2.0)
	tween.tween_callback(func(): get_tree().change_scene_to_file(path))
	tween.tween_interval(0.1)
	tween.tween_property(color_rect, "modulate:a", 0.0, duration / 2.0)
	tween.tween_callback(func(): is_transitioning = false)
