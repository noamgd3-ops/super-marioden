extends CanvasLayer
## In-game HUD — shows score, coins, lives, world, and timer.

@onready var score_label: Label = $MarginContainer/HBoxContainer/ScoreLabel
@onready var coin_label: Label = $MarginContainer/HBoxContainer/CoinLabel
@onready var lives_label: Label = $MarginContainer/HBoxContainer/LivesLabel
@onready var world_label: Label = $MarginContainer/HBoxContainer/WorldLabel
@onready var timer_label: Label = $MarginContainer/HBoxContainer/TimerLabel

var level_time := 300.0  # seconds


func _ready() -> void:
	GameManager.score_changed.connect(_on_score_changed)
	GameManager.coins_changed.connect(_on_coins_changed)
	GameManager.lives_changed.connect(_on_lives_changed)
	_refresh_all()


func _process(delta: float) -> void:
	if not GameManager.is_paused:
		level_time = max(level_time - delta, 0.0)
		if timer_label:
			timer_label.text = "TIME\n%d" % int(level_time)
		if level_time <= 0.0:
			GameManager.on_player_died()


func _refresh_all() -> void:
	_on_score_changed(GameManager.score)
	_on_coins_changed(GameManager.coins)
	_on_lives_changed(GameManager.lives)
	if world_label:
		world_label.text = "WORLD\n%d-%d" % [GameManager.current_world, GameManager.current_stage]


func _on_score_changed(val: int) -> void:
	if score_label:
		score_label.text = "MARIODEN\n%06d" % val

func _on_coins_changed(val: int) -> void:
	if coin_label:
		coin_label.text = "×%02d" % val

func _on_lives_changed(val: int) -> void:
	if lives_label:
		lives_label.text = "LIVES\n×%d" % val
