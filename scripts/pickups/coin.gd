extends Area2D
## Coin pickup — adds score and tracks toward 1-UP.

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		GameManager.add_coin()
		# Quick pop animation then remove
		if sprite:
			var tween := create_tween()
			tween.tween_property(sprite, "position:y", sprite.position.y - 20, 0.15)
			tween.parallel().tween_property(sprite, "modulate:a", 0.0, 0.15)
			tween.tween_callback(queue_free)
		else:
			queue_free()
