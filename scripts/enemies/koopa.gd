class_name Koopa
extends CharacterBody2D
## Turtle enemy with two states:
##   PATROL — walks back and forth like Goomba
##   SHELL  — stomped once → retreats into shell, can be kicked

enum State { PATROL, SHELL, SHELL_MOVING }

@export var patrol_speed := 40.0
@export var shell_speed := 250.0
@export var score_stomp := 100
@export var score_kick := 200

var state := State.PATROL
var direction := -1

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	add_to_group("enemies")


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += ProjectSettings.get_setting("physics/2d/default_gravity") * delta
	else:
		velocity.y = 0.0

	match state:
		State.PATROL:
			velocity.x = direction * patrol_speed
			if is_on_wall():
				direction *= -1
			if sprite:
				sprite.flip_h = (direction == 1)
				sprite.play("walk")

		State.SHELL:
			velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
			if sprite:
				sprite.play("shell_idle")

		State.SHELL_MOVING:
			velocity.x = direction * shell_speed
			if is_on_wall():
				direction *= -1
			if sprite:
				sprite.play("shell_spin")

	move_and_slide()


func stomped() -> void:
	match state:
		State.PATROL:
			state = State.SHELL
			velocity = Vector2.ZERO
			GameManager.add_score(score_stomp)
		State.SHELL:
			_kick_shell()
		State.SHELL_MOVING:
			state = State.SHELL
			velocity = Vector2.ZERO
			GameManager.add_score(score_stomp)


func _kick_shell() -> void:
	state = State.SHELL_MOVING
	GameManager.add_score(score_kick)
