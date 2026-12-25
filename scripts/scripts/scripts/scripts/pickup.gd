class_name Pickup
extends Area2D

enum Type {
	COIN,
	FUEL
}

signal collected(pickup_type: int, value: int)

var pickup_type: int = Type.COIN
var coin_value: int = 25
var base_y: float = 0.0
var bob_time: float = 0.0
var is_collected: bool = false

func setup(p_type: int, pos: Vector2, value: int = 25) -> void:
	pickup_type = p_type
	coin_value = value
	position = pos
	base_y = pos.y
	bob_time = randf() * TAU

func _ready() -> void:
	collision_layer = 4
	collision_mask = 2

	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 26.0
	col.shape = circle
	add_child(col)

	body_entered.connect(_on_body_entered)
	queue_redraw()

func _process(delta: float) -> void:
	if is_collected:
		return
	bob_time += delta * 4.5
	position.y = base_y + sin(bob_time) * 6.0

func _on_body_entered(body: Node) -> void:
	if is_collected:
		return
	if body is RigidBody2D:
		is_collected = true
		collected.emit(pickup_type, coin_value)
		queue_free()

func _draw() -> void:
	if pickup_type == Type.COIN:
		# Векторная золотая монета
		draw_circle(Vector2.ZERO, 17.0, Color("#f59e0b"))
		draw_circle(Vector2.ZERO, 13.0, Color("#fbbf24"))
		draw_arc(Vector2.ZERO, 17.0, 0.0, TAU, 24, Color("#78350f"), 2.0, true)
		draw_rect(Rect2(-2.5, -7.0, 5.0, 14.0), Color("#b45309"), true)
	else:
		# Векторная красная канистра бензина
		var body_rect := Rect2(-14.0, -16.0, 28.0, 32.0)
		draw_rect(body_rect, Color("#ef4444"), true)
		draw_rect(body_rect, Color("#7f1d1d"), false, 2.5)
		# Ручка и горлышко канистры
		draw_rect(Rect2(-8.0, -21.0, 14.0, 5.0), Color("#dc2626"), true)
		draw_rect(Rect2(7.0, -22.0, 5.0, 6.0), Color("#facc15"), true)
		# Крестообразная выштамповка на боку
		draw_line(Vector2(-8, -8), Vector2(8, 8), Color("#fca5a5"), 2.5, true)
		draw_line(Vector2(8, -8), Vector2(-8, 8), Color("#fca5a5"), 2.5, true)

