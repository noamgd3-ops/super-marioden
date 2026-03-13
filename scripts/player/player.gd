class_name Player
extends CharacterBody2D
## Super Marioden — main player character.
##
## Professional-grade 2D platformer physics:
##   - Acceleration / friction (not instant — feels like Mario)
##   - Coyote time (jump grace period after leaving edge)
##   - Jump buffering (press jump slightly before landing)
##   - Variable jump height (tap = short hop, hold = full jump)
##   - Wall slide + wall jump
##   - Stomp-kill enemies by landing on them
##   - Death + respawn flow via GameManager

# ── Exported tunables (tweak in Inspector or from code) ────────
@export_group("Movement")
@export var walk_speed := 130.0
@export var run_speed := 210.0
@export var acceleration := 900.0
@export var friction := 1100.0
@export var air_acceleration := 600.0
@export var air_friction := 300.0

@export_group("Jumping")
@export var jump_velocity := -330.0
@export var jump_cut_multiplier := 0.4
@export var coyote_time := 0.08
@export var jump_buffer_time := 0.1
@export var max_fall_speed := 500.0

@export_group("Wall Mechanics")
@export var wall_slide_max_speed := 60.0
@export var wall_jump_force := Vector2(200.0, -300.0)
@export var wall_jump_lock_time := 0.15

# ── Node references ────────────────────────────────────────────
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var stomp_detector: Area2D = $StompDetector
@onready var hurtbox: Area2D = $Hurtbox

# ── Runtime state ──────────────────────────────────────────────
var coyote_timer := 0.0
var jump_buffer_timer := 0.0
var wall_jump_lock_timer := 0.0
var facing := 1                  # 1 right, -1 left
var is_dead := false
var is_wall_sliding := false


func _ready() -> void:
	if stomp_detector:
		stomp_detector.body_entered.connect(_on_stomp_detector_body_entered)
	if hurtbox:
		hurtbox.body_entered.connect(_on_hurtbox_body_entered)


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	var on_floor := is_on_floor()

	_apply_gravity(delta, on_floor)
	_update_timers(delta, on_floor)
	_handle_jump(on_floor)
	_handle_movement(delta, on_floor)
	_handle_wall_slide(delta, on_floor)
	_clamp_velocity()
	move_and_slide()
	_update_animation(on_floor)


# ── Gravity ────────────────────────────────────────────────────
func _apply_gravity(delta: float, on_floor: bool) -> void:
	if not on_floor:
		velocity.y += ProjectSettings.get_setting("physics/2d/default_gravity") * delta


# ── Timers ─────────────────────────────────────────────────────
func _update_timers(delta: float, on_floor: bool) -> void:
	# Coyote time
	if on_floor:
		coyote_timer = coyote_time
	else:
		coyote_timer = max(coyote_timer - delta, 0.0)

	# Jump buffer
	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = jump_buffer_time
	else:
		jump_buffer_timer = max(jump_buffer_timer - delta, 0.0)

	# Wall jump movement lock
	wall_jump_lock_timer = max(wall_jump_lock_timer - delta, 0.0)


# ── Jumping ────────────────────────────────────────────────────
func _handle_jump(on_floor: bool) -> void:
	# Grounded / coyote jump
	if jump_buffer_timer > 0.0 and coyote_timer > 0.0:
		velocity.y = jump_velocity
		jump_buffer_timer = 0.0
		coyote_timer = 0.0

	# Variable height — release early for short hop
	if Input.is_action_just_released("jump") and velocity.y < 0.0:
		velocity.y *= jump_cut_multiplier


# ── Horizontal movement ───────────────────────────────────────
func _handle_movement(delta: float, on_floor: bool) -> void:
	if wall_jump_lock_timer > 0.0:
		return  # Brief lock after wall jump so player doesn't stick back

	var dir := Input.get_axis("move_left", "move_right")
	var is_running := Input.is_action_pressed("run")
	var target_speed := (run_speed if is_running else walk_speed) * dir

	if dir != 0.0:
		facing = int(sign(dir))
		var accel := acceleration if on_floor else air_acceleration
		velocity.x = move_toward(velocity.x, target_speed, accel * delta)
	else:
		var fric := friction if on_floor else air_friction
		velocity.x = move_toward(velocity.x, 0.0, fric * delta)


# ── Wall slide / wall jump ─────────────────────────────────────
func _handle_wall_slide(_delta: float, on_floor: bool) -> void:
	is_wall_sliding = false

	if on_floor or not is_on_wall():
		return

	var dir := Input.get_axis("move_left", "move_right")
	var wall_normal := get_wall_normal()

	# Only slide if pushing toward wall
	if dir != 0.0 and sign(dir) != sign(wall_normal.x):
		is_wall_sliding = true
		velocity.y = min(velocity.y, wall_slide_max_speed)

		if Input.is_action_just_pressed("jump"):
			velocity.x = wall_normal.x * wall_jump_force.x
			velocity.y = wall_jump_force.y
			facing = int(sign(wall_normal.x))
			wall_jump_lock_timer = wall_jump_lock_time


func _clamp_velocity() -> void:
	velocity.y = min(velocity.y, max_fall_speed)


# ── Animation ──────────────────────────────────────────────────
func _update_animation(on_floor: bool) -> void:
	if sprite == null:
		return
	sprite.flip_h = (facing == -1)

	if is_dead:
		sprite.play("die")
	elif is_wall_sliding:
		sprite.play("wall_slide")
	elif not on_floor:
		sprite.play("jump" if velocity.y < 0.0 else "fall")
	elif abs(velocity.x) > 10.0:
		sprite.play("run")
	else:
		sprite.play("idle")


# ── Stomp enemies (player lands on top) ────────────────────────
func _on_stomp_detector_body_entered(body: Node2D) -> void:
	if is_dead:
		return
	if body.has_method("stomped") and velocity.y > 0.0:
		body.stomped()
		bounce()


# ── Take damage (enemy touches player from side) ──────────────
func _on_hurtbox_body_entered(body: Node2D) -> void:
	if is_dead:
		return
	if body.is_in_group("enemies"):
		kill()


# ── Public API ─────────────────────────────────────────────────
func bounce(force := -250.0) -> void:
	velocity.y = force


func kill() -> void:
	if is_dead:
		return
	is_dead = true
	velocity = Vector2.ZERO
	# Play death animation, then tell GameManager
	if sprite:
		sprite.play("die")
	# Brief pause before respawn
	var tween := create_tween()
	tween.tween_property(self, "position:y", position.y - 40, 0.3)
	tween.tween_property(self, "position:y", position.y + 400, 0.6)
	tween.tween_callback(func(): GameManager.on_player_died())
