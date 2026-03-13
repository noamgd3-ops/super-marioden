class_name Goomba
extends CharacterBody2D
## Basic patrol enemy. Walks back and forth, turns at walls and edges.
## Dies when stomped from above, hurts player on side contact.

@export var speed := 50.0
@export var score_value := 100

var direction := -1
var is_dead := false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var edge_left: RayCast2D = $EdgeDetectLeft
@onready var edge_right: RayCast2D = $EdgeDetectRight


func _ready() -> void:
	add_to_group("enemies")


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	if not is_on_floor():
		velocity.y += ProjectSettings.get_setting("physics/2d/default_gravity") * delta
	else:
		velocity.y = 0.0

	velocity.x = direction * speed

	if is_on_wall():
		_flip()

	if is_on_floor():
		if direction == -1 and edge_left and not edge_left.is_colliding():
			_flip()
		elif direction == 1 and edge_right and not edge_right.is_colliding():
			_flip()

	move_and_slide()

	if sprite:
		sprite.flip_h = (direction == 1)
		sprite.play("walk")


func _flip() -> void:
	direction *= -1


func stomped() -> void:
	if is_dead:
		return
	is_dead = true
	GameManager.add_score(score_value)
	velocity = Vector2.ZERO
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	if sprite:
		sprite.play("squished")
	var tween := create_tween()
	tween.tween_interval(0.5)
	tween.tween_callback(queue_free)
