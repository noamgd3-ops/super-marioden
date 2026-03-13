extends Control
## Game Over screen — shows score and offers retry.


func _ready() -> void:
	$VBoxContainer/RetryButton.pressed.connect(_on_retry)
	$VBoxContainer/ScoreLabel.text = "Score: %d" % GameManager.score


func _on_retry() -> void:
	GameManager.reset_game()
	get_tree().change_scene_to_file("res://scenes/levels/world_1_1.tscn")
