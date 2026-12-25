class_name BikeVisuals
extends Node2D

var vehicle_id: int = GameData.VehicleId.PITBIKE
var body_color: Color = Color("#f97316")
var accent_color: Color = Color("#1e293b")
var wheel_radius: float = 28.0
var wheelbase: float = 118.0

var rear_wheel_pos: Vector2 = Vector2(-59.0, 26.0)
var front_wheel_pos: Vector2 = Vector2(59.0, 26.0)
var rear_wheel_rot: float = 0.0
var front_wheel_rot: float = 0.0

func setup(v_id: int, stats: Dictionary) -> void:
	vehicle_id = v_id
	body_color = stats["body_color"]
	accent_color = stats["accent_color"]
	wheel_radius = stats["wheel_radius"]
	wheelbase = stats["wheelbase"]
	queue_redraw()

func update_wheels(rear_pos: Vector2, front_pos: Vector2, rear_rot: float, front_rot: float) -> void:
	rear_wheel_pos = rear_pos
	front_wheel_pos = front_pos
	rear_wheel_rot = rear_rot
	front_wheel_rot = front_rot
	queue_redraw()

func _draw() -> void:
	# 1. Маятник и вилка подвески (от рамы к центрам колёс)
	var swingarm_pivot := Vector2(-18.0, 6.0)
	var triple_clamp := Vector2(32.0, -24.0)
	draw_line(swingarm_pivot, rear_wheel_pos, Color("#475569"), 5.5, true)
	draw_line(triple_clamp, front_wheel_pos, Color("#cbd5e1"), 4.5, true)

	# Пружина заднего амортизатора
	var shock_top := Vector2(-12.0, -14.0)
	var shock_mid := swingarm_pivot.lerp(rear_wheel_pos, 0.45)
	draw_line(shock_top, shock_mid, Color("#facc15"), 4.0, true)

	# 2. Колёса (шина, обод, спицы/диски)
	_draw_wheel(rear_wheel_pos, rear_wheel_rot)
	_draw_wheel(front_wheel_pos, front_wheel_rot)

	# 3. Кузов, рама и водитель под выбранный аппарат
	match vehicle_id:
		GameData.VehicleId.PITBIKE:
			_draw_pitbike()
		GameData.VehicleId.SUZUKI_LETS4:
			_draw_scooter()
		GameData.VehicleId.KARPATY:
			_draw_karpaty()

	_draw_rider()

func _draw_wheel(pos: Vector2, rot: float) -> void:
	# Резиновая покрышка
	draw_circle(pos, wheel_radius, Color("#0f172a"))
	# Обод
	draw_arc(pos, wheel_radius * 0.68, 0.0, TAU, 32, Color("#94a3b8"), 3.0, true)
	# Спицы или литые лучи
	var spokes := 6 if vehicle_id == GameData.VehicleId.SUZUKI_LETS4 else 8
	var stroke_w := 3.2 if vehicle_id == GameData.VehicleId.SUZUKI_LETS4 else 1.8
	for i in range(spokes):
		var a := rot + (TAU / float(spokes)) * float(i)
		var dir := Vector2(cos(a), sin(a))
		draw_line(pos + dir * 4.0, pos + dir * (wheel_radius * 0.65), Color("#cbd5e1"), stroke_w, true)
	# Ступица
	draw_circle(pos, 5.5, Color("#334155"))

func _draw_pitbike() -> void:
	# Рама и двигатель
	var frame := PackedVector2Array([
		Vector2(-24, 4), Vector2(-6, -18), Vector2(28, -22), Vector2(12, 8), Vector2(-14, 10)
	])
	draw_colored_polygon(frame, accent_color)
	draw_rect(Rect2(-10, -4, 24, 16), Color("#64748b"), true)

	# Заднее крыло и сиденье кроссового питбайка
	var rear_fender := PackedVector2Array([
		Vector2(-56, -24), Vector2(-14, -18), Vector2(-10, -11), Vector2(-50, -17)
	])
	draw_colored_polygon(rear_fender, body_color)

	var seat := PackedVector2Array([
		Vector2(-36, -21), Vector2(8, -21), Vector2(12, -14), Vector2(-34, -15)
	])
	draw_colored_polygon(seat, Color("#0f172a"))

	# Бак, боковой пластик и переднее крыло
	var shroud := PackedVector2Array([
		Vector2(4, -24), Vector2(30, -28), Vector2(26, -10), Vector2(6, -10)
	])
	draw_colored_polygon(shroud, body_color)

	var front_fender := PackedVector2Array([
		Vector2(30, -24), Vector2(58, -19), Vector2(54, -14), Vector2(28, -19)
	])
	draw_colored_polygon(front_fender, body_color)

	# Глушитель
	draw_line(Vector2(6, 6), Vector2(-42, -12), Color("#94a3b8"), 4.5, true)
	# Руль
	draw_line(Vector2(28, -24), Vector2(22, -42), Color("#e2e8f0"), 3.5, true)

func _draw_scooter() -> void:
	# Плоский полик и унитаз скутера Suzuki Lets 4
	var floorboard := PackedVector2Array([
		Vector2(-38, -14), Vector2(-10, -10), Vector2(22, 8), Vector2(34, -22),
		Vector2(44, -20), Vector2(30, 14), Vector2(-14, 12), Vector2(-42, -4)
	])
	draw_colored_polygon(floorboard, body_color)

	# Внутренний черный пластик и сиденье
	var inner := PackedVector2Array([
		Vector2(-12, -10), Vector2(24, 6), Vector2(32, -22), Vector2(24, -22), Vector2(16, 0), Vector2(-8, -12)
	])
	draw_colored_polygon(inner, Color("#1e293b"))

	var seat := PackedVector2Array([
		Vector2(-36, -18), Vector2(-4, -18), Vector2(-2, -11), Vector2(-34, -11)
	])
	draw_colored_polygon(seat, Color("#0f172a"))

	# Голова руля и фара
	draw_circle(Vector2(30, -36), 7.5, body_color)
	draw_circle(Vector2(36, -36), 4.0, Color("#fef08a"))
	draw_line(Vector2(32, -22), Vector2(28, -36), Color("#cbd5e1"), 4.0, true)

func _draw_karpaty() -> void:
	# Трубчатая рама мопеда «Карпаты»
	draw_line(Vector2(-26, -12), Vector2(28, -22), body_color, 5.0, true)
	draw_line(Vector2(28, -22), Vector2(4, 8), body_color, 4.5, true)
	draw_line(Vector2(-26, -12), Vector2(-12, 8), body_color, 4.5, true)

	# Характерный каплевидный бензобак «Карпаты»
	var tank := PackedVector2Array([
		Vector2(-4, -22), Vector2(24, -26), Vector2(26, -16), Vector2(-2, -14)
	])
	draw_colored_polygon(tank, body_color)

	# Двухместное прямое сиденье
	var seat := PackedVector2Array([
		Vector2(-38, -20), Vector2(-6, -20), Vector2(-6, -13), Vector2(-38, -13)
	])
	draw_colored_polygon(seat, Color("#1e293b"))

	# Хромированные крылья и двигатель V-50
	draw_arc(rear_wheel_pos, wheel_radius + 5.0, PI * 1.1, PI * 1.75, 16, accent_color, 3.0, true)
	draw_arc(front_wheel_pos, wheel_radius + 5.0, PI * 1.25, PI * 1.85, 16, accent_color, 3.0, true)
	draw_rect(Rect2(-10, -2, 20, 14), Color("#94a3b8"), true)
	draw_line(Vector2(4, 10), Vector2(-46, 10), Color("#cbd5e1"), 4.0, true)

	# Высокий руль и круглая фара
	draw_line(Vector2(28, -24), Vector2(20, -44), Color("#e2e8f0"), 3.2, true)
	draw_circle(Vector2(34, -32), 5.0, Color("#fef08a"))

func _draw_rider() -> void:
	var hip := Vector2(-18.0, -22.0)
	var shoulder := Vector2(-6.0, -48.0)
	var hand := Vector2(22.0, -40.0)
	var foot := Vector2(-4.0, 6.0)

	# Нога и рука
	draw_line(hip, Vector2(0.0, -10.0), Color("#1d4ed8"), 6.0, true)
	draw_line(Vector2(0.0, -10.0), foot, Color("#1e293b"), 5.5, true)
	# Куртка
	draw_line(hip, shoulder, Color("#334155"), 9.0, true)
	draw_line(shoulder, hand, Color("#475569"), 5.5, true)
	# Шлем с визором
	var head := shoulder + Vector2(4.0, -13.0)
	draw_circle(head, 10.5, body_color)
	draw_arc(head, 10.5, 0.0, TAU, 24, Color("#0f172a"), 2.0, true)
	var visor := PackedVector2Array([
		head + Vector2(2, -4), head + Vector2(11, -2), head + Vector2(10, 4), head + Vector2(2, 3)
	])
	draw_colored_polygon(visor, Color("#38bdf8"))
