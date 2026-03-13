extends Node
## Autoloaded singleton — manages score, lives, coins, and level flow.

signal score_changed(new_score: int)
signal lives_changed(new_lives: int)
signal coins_changed(new_coins: int)
signal game_over

var score := 0
var coins := 0
var lives := 3
var current_world := 1
var current_stage := 1
var is_paused := false

const COINS_FOR_LIFE := 100
const STARTING_LIVES := 3


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		toggle_pause()


func add_score(amount: int) -> void:
	score += amount
	score_changed.emit(score)


func add_coin() -> void:
	coins += 1
	add_score(10)
	coins_changed.emit(coins)
	if coins >= COINS_FOR_LIFE:
		coins -= COINS_FOR_LIFE
		add_life()


func add_life() -> void:
	lives += 1
	lives_changed.emit(lives)


func on_player_died() -> void:
	lives -= 1
	lives_changed.emit(lives)
	if lives < 0:
		_game_over()
	else:
		_respawn()


func _respawn() -> void:
	get_tree().reload_current_scene()


func _game_over() -> void:
	game_over.emit()
	get_tree().change_scene_to_file("res://scenes/ui/game_over.tscn")


func reset_game() -> void:
	score = 0
	coins = 0
	lives = STARTING_LIVES
	current_world = 1
	current_stage = 1


func go_to_stage(world: int, stage: int) -> void:
	current_world = world
	current_stage = stage
	var path := "res://scenes/levels/world_%d_%d.tscn" % [world, stage]
	SceneTransition.change_scene(path)


func toggle_pause() -> void:
	is_paused = !is_paused
	get_tree().paused = is_paused
