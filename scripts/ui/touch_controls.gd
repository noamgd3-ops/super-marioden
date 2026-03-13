extends CanvasLayer
## On-screen touch controls for mobile. Auto-hides on desktop.

@onready var left_btn: TouchScreenButton = $LeftButton
@onready var right_btn: TouchScreenButton = $RightButton
@onready var jump_btn: TouchScreenButton = $JumpButton


func _ready() -> void:
	# Only show on mobile / touchscreen devices
	if not _is_touch_device():
		visible = false
		return
	visible = true


func _is_touch_device() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web") or DisplayServer.is_touchscreen_available()
