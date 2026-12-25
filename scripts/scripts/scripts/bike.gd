class_name Bike
extends Node2D

signal telemetry_updated(speed_kmh: float, rpm: float, max_rpm: float, gear: int, max_gears: int, is_manual: bool, stalled: bool, fuel: float)
signal crashed(reason: String)

var chassis: RigidBody2D
var rear_wheel: RigidBody2D
var front_wheel: RigidBody2D
var visuals: BikeVisuals
var engine_audio: EngineAudio

var stats: Dictionary = {}
var current_vehicle_id: int = GameData.VehicleId.PITBIKE

# Ввод с мобильных кнопок
var input_gas: bool = false
var input_brake: bool = false
var input_clutch: bool = false

# Состояние двигателя, КПП и топлива
var current_gear: int = 1
var current_rpm: float = 1600.0
var is_stalled: bool = false
var fuel: float = 100.0
var is_dead: bool = false

var jump_cooldown: float = 0.0
var roof_upside_timer: float = 0.0

func _ready() -> void:
	visuals = BikeVisuals.new()
	engine_audio = EngineAudio.new()
	add_child(engine_audio)
	build_vehicle(GameData.selected_vehicle, Vector2(200.0, 200.0))

func build_vehicle(v_id: int, spawn_pos: Vector2) -> void:
	current_vehicle_id = v_id
	stats = GameData.get_vehicle_stats(v_id)
	is_dead = false
	is_stalled = false
	fuel = 100.0
	current_gear = 1
	current_rpm = stats["idle_rpm"]
	roof_upside_timer = 0.0

	# Удаляем старые физические тела при смене транспорта
	for child in get_children():
		if child != engine_audio:
			child.queue_free()

	var wheel_r: float = stats["wheel_radius"]
	var half_wb: float = stats["wheelbase"] * 0.5

	# 1. Рама (Chassis)
	chassis = RigidBody2D.new()
	chassis.position = spawn_pos
	chassis.mass = 12.0
	chassis.linear_damp = 0.05
	chassis.angular_damp = 2.2
	chassis.collision_layer = 2
	chassis.collision_mask = 1
	add_child(chassis)

	var body_col := CollisionShape2D.new()
	var capsule := CapsuleShape2D.new()
	capsule.radius = 16.0
	capsule.height = stats["wheelbase"] * 0.85
	body_col.rotation = PI * 0.5
	body_col.position = Vector2(0.0, -14.0)
	body_col.shape = capsule
	chassis.add_child(body_col)

	# Датчик переворота (голова водителя)
	var head_area := Area2D.new()
	head_area.position = Vector2(-4.0, -54.0)
	head_area.collision_layer = 0
	head_area.collision_mask = 1
	var head_shape := CollisionShape2D.new()
	var head_circle := CircleShape2D.new()
	head_circle.radius = 12.0
	head_shape.shape = head_circle
	head_area.add_child(head_shape)
	head_area.body_entered.connect(_on_head_hit_ground)
	chassis.add_child(head_area)

	visuals = BikeVisuals.new()
	visuals.setup(v_id, stats)
	chassis.add_child(visuals)

	# 2. Заднее и переднее колёса
	rear_wheel = _create_wheel(spawn_pos + Vector2(-half_wb, 26.0), wheel_r)
	front_wheel = _create_wheel(spawn_pos + Vector2(half_wb, 26.0), wheel_r)

	# 3. Пружинная подвеска (DampedSpringJoint2D + ограничивающий паз GrooveJoint2D)
	_attach_suspension(Vector2(-half_wb, -10.0), Vector2(-half_wb, 26.0), rear_wheel)
	_attach_suspension(Vector2(half_wb, -10.0), Vector2(half_wb, 26.0), front_wheel)

func _create_wheel(pos: Vector2, radius: float) -> RigidBody2D:
	var w := RigidBody2D.new()
	w.position = pos
	w.mass = 2.8
	w.angular_damp = 0.2
	w.collision_layer = 2
	w.collision_mask = 1

	var mat := PhysicsMaterial.new()
	mat.friction = 2.6 # Мощный зацеп с грунтом
	mat.bounce = 0.05
	w.physics_material_override = mat

	var col := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	col.shape = circle
	w.add_child(col)

	add_child(w)
	return w

func _attach_suspension(anchor_top: Vector2, anchor_wheel: Vector2, wheel: RigidBody2D) -> void:
	# Направляющая хода подвески (чтобы колесо ходило строго вверх-вниз)
	var groove := GrooveJoint2D.new()
	groove.position = chassis.position + anchor_top
	groove.length = 28.0
	groove.initial_offset = 18.0
	groove.node_a = chassis.get_path()
	groove.node_b = wheel.get_path()
	groove.bias = 0.9
	add_child(groove)

	# Пружина с демпфером
	var spring := DampedSpringJoint2D.new()
	spring.position = chassis.position + anchor_top
	spring.length = anchor_top.distance_to(anchor_wheel)
	spring.rest_length = spring.length
	spring.stiffness = stats["spring"]
	spring.damping = stats["damping"]
	spring.node_a = chassis.get_path()
	spring.node_b = wheel.get_path()
	spring.bias = 0.85
	add_child(spring)

func trigger_jump() -> void:
	if is_dead or chassis == null or jump_cooldown > 0.0:
		return
	jump_cooldown = 0.55
	var up_dir := -chassis.transform.y
	chassis.apply_central_impulse(up_dir * 4800.0 + Vector2(0, -1800.0))
	rear_wheel.apply_central_impulse(up_dir * 1100.0)
	front_wheel.apply_central_impulse(up_dir * 1100.0)

func shift_up() -> void:
	if is_dead or stats["transmission"] != "manual":
		return
	if not input_clutch:
		return
	if current_gear < stats["gears"]:
		current_gear += 1
		current_rpm = maxf(stats["idle_rpm"], current_rpm * 0.68)

func shift_down() -> void:
	if is_dead or stats["transmission"] != "manual":
		return
	if not input_clutch:
		return
	if current_gear > 1:
		current_gear -= 1
		current_rpm = minf(stats["max_rpm"], current_rpm * 1.32)

func refuel() -> void:
	fuel = 100.0

func _physics_process(delta: float) -> void:
	if chassis == null or is_dead:
		return

	if jump_cooldown > 0.0:
		jump_cooldown -= delta

	# Проверка топлива
	if fuel <= 0.0:
		fuel = 0.0
		is_stalled = true
	elif not is_stalled:
		var burn := (1.1 + (2.4 if input_gas else 0.0)) * delta
		fuel = maxf(0.0, fuel - burn)

	var forward_dir := chassis.transform.x
	var down_dir := chassis.transform.y
	var speed_px := chassis.linear_velocity.dot(forward_dir)
	# Перевод пикселей/сек в км/ч (масштаб для разгона 0..1000 км/ч)
	var speed_kmh := clampf(absf(speed_px) * 0.22, 0.0, 1000.0)

	var is_manual: bool = stats["transmission"] == "manual"
	var max_rpm: float = stats["max_rpm"]
	var idle_rpm: float = stats["idle_rpm"]
	var gear_limits: Array = stats["gear_limits"]
	var gear_limit: float = gear_limits[current_gear - 1]

	# Логика сцепления, оборотов и заглыхания для механики
	if is_manual:
		if not is_stalled and not input_clutch and speed_kmh < 12.0 and not input_gas:
			is_stalled = true
		if is_stalled and input_gas and (input_clutch or speed_kmh > 15.0):
			is_stalled = false

	var target_rpm := idle_rpm
	if is_stalled:
		target_rpm = 0.0
	elif input_clutch and is_manual:
		target_rpm = max_rpm if input_gas else idle_rpm
	else:
		var ratio := clampf(speed_kmh / maxf(gear_limit, 1.0), 0.0, 1.05)
		target_rpm = lerpf(idle_rpm, max_rpm, ratio)
		if input_gas:
			target_rpm = maxf(target_rpm, lerpf(idle_rpm + 1500.0, max_rpm, ratio))

	current_rpm = lerpf(current_rpm, target_rpm, delta * 9.0)

	# Проверяем контакт колёс с землёй
	var grounded := rear_wheel.get_contact_count() > 0 or front_wheel.get_contact_count() > 0

	# Прогрессивный разгон от 0 до 1000 км/ч + отсечка на передаче
	var can_drive := not is_stalled and (not is_manual or not input_clutch)
	if input_gas and can_drive:
		if speed_kmh < gear_limit:
			# Прогрессивный буст мощности по мере набора скорости (чтобы уверенно брать 1000 км/ч)
			var speed_factor := 1.0 + (speed_kmh / 250.0) * 1.45
			var torque_power: float = stats["power"] * speed_factor
			rear_wheel.apply_torque_impulse(torque_power * 18.0 * delta)
			front_wheel.apply_torque_impulse(torque_power * 7.5 * delta)
			if grounded:
				chassis.apply_central_force(forward_dir * torque_power * 4.2)

	# Тормоз и задний ход
	if input_brake:
		if speed_px > 25.0:
			rear_wheel.angular_velocity = lerpf(rear_wheel.angular_velocity, 0.0, delta * 12.0)
			front_wheel.angular_velocity = lerpf(front_wheel.angular_velocity, 0.0, delta * 12.0)
			if grounded:
				chassis.apply_central_force(-forward_dir * 4200.0)
		else:
			rear_wheel.apply_torque_impulse(-18000.0 * delta)
			if grounded:
				chassis.apply_central_force(-forward_dir * 2600.0)

	# Сальто (флипы) вперёд и назад в воздухе при нажатии газа и тормоза
	if not grounded:
		var flip_torque := 46000.0
		if input_gas:
			# Газ в воздухе — сальто назад (поднимает переднее колесо)
			chassis.apply_torque_impulse(-flip_torque * delta)
		if input_brake:
			# Тормоз в воздухе — сальто вперёд (наклоняет нос вниз)
			chassis.apply_torque_impulse(flip_torque * delta)

	# Магнитная прижимная сила к трассе (Downforce) — приклеивает к холмам на любой скорости
	var base_df: float = stats["downforce"]
	var dynamic_df := base_df * (1.2 + pow(speed_kmh / 180.0, 1.35) * 4.5)
	chassis.apply_central_force(down_dir * dynamic_df * 10.0)
	rear_wheel.apply_central_force(down_dir * dynamic_df * 2.5)
	front_wheel.apply_central_force(down_dir * dynamic_df * 2.5)

	# Обновляем положение колёс на векторной модели
	var r_local := chassis.to_local(rear_wheel.global_position)
	var f_local := chassis.to_local(front_wheel.global_position)
	visuals.update_wheels(r_local, f_local, rear_wheel.rotation - chassis.rotation, front_wheel.rotation - chassis.rotation)

	# Обновляем звук двигателя
	var throttle_val := 1.0 if (input_gas and not is_stalled) else 0.0
	engine_audio.set_engine_state(current_rpm, throttle_val, stats["engine_tone"], is_stalled)

	# Проверка застревания вверх колёсами
	if absf(wrapf(chassis.rotation, -PI, PI)) > 2.35 and chassis.linear_velocity.length() < 40.0:
		roof_upside_timer += delta
		if roof_upside_timer > 1.6:
			_trigger_crash("ПЕРЕВОРОТ!")
	else:
		roof_upside_timer = 0.0

	if fuel <= 0.0 and chassis.linear_velocity.length() < 35.0:
		_trigger_crash("КОНЧИЛСЯ БЕНЗИН!")

	telemetry_updated.emit(speed_kmh, current_rpm, max_rpm, current_gear, stats["gears"], is_manual, is_stalled, fuel)

func _on_head_hit_ground(_body: Node) -> void:
	if not is_dead:
		_trigger_crash("УДАР ГОЛОВОЙ!")

func _trigger_crash(reason: String) -> void:
	if is_dead:
		return
	is_dead = true
	is_stalled = true
	engine_audio.set_engine_state(0.0, 0.0, 1.0, true)
	crashed.emit(reason)
