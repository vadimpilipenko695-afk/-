class_name Terrain
extends Node2D

signal pickup_collected(pickup_type: int, value: int)

const SEGMENT_WIDTH := 48.0
const CHUNK_SEGMENTS := 32
const DEPTH_BOTTOM := 1600.0

var active_chunks: Dictionary = {}
var height_cache: Dictionary = {}
var next_fuel_x: float = 1650.0
var seed_offset: float = 0.0

func reset_terrain() -> void:
	for chunk in active_chunks.values():
		chunk.queue_free()
	active_chunks.clear()
	height_cache.clear()
	next_fuel_x = 1650.0
	seed_offset = randf_range(0.0, 500.0)
	update_around(200.0)

func update_around(player_x: float) -> void:
	var chunk_px := float(CHUNK_SEGMENTS) * SEGMENT_WIDTH
	var current_chunk := int(floor(player_x / chunk_px))

	# Держим 2 чанка позади и 4 чанка впереди (с запасом под 1000 км/ч)
	var min_c := current_chunk - 2
	var max_c := current_chunk + 4

	for c_idx in range(min_c, max_c + 1):
		if not active_chunks.has(c_idx):
			_spawn_chunk(c_idx)

	var to_remove: Array = []
	for c_idx in active_chunks.keys():
		if c_idx < min_c - 1 or c_idx > max_c + 1:
			active_chunks[c_idx].queue_free()
			to_remove.append(c_idx)
	for c_idx in to_remove:
		active_chunks.erase(c_idx)

func get_ground_y(world_x: float) -> float:
	var seg_f := world_x / SEGMENT_WIDTH
	var s0 := int(floor(seg_f))
	var t := seg_f - float(s0)
	var y0 := _get_segment_y(s0)
	var y1 := _get_segment_y(s0 + 1)
	return lerpf(y0, y1, t)

func _get_segment_y(seg_idx: int) -> float:
	if height_cache.has(seg_idx):
		return height_cache[seg_idx]

	var x := float(seg_idx) * SEGMENT_WIDTH
	var base_y := 460.0

	if x <= 450.0:
		# Ровная стартовая площадка и плавная стена слева, чтобы не уехать назад
		if x < -120.0:
			base_y -= clampf((-120.0 - x) * 0.85, 0.0, 500.0)
	else:
		var dist := x - 450.0
		var difficulty := clampf(dist / 22000.0, 0.12, 1.0)
		var s := seed_offset

		# Комбинация длинных холмов, средних волн и резких трамплинов
		var macro_hills := sin((dist * 0.00085) + s) * 260.0 * difficulty
		var medium_waves := sin((dist * 0.0028) + s * 1.7) * 95.0 * difficulty
		var sharp_bumps := sin((dist * 0.0075) + s * 2.3) * 32.0 * difficulty

		# Периодические трамплины с резким обрывом
		var ramp_cycle := fmod(dist, 3400.0)
		var ramp_offset := 0.0
		if ramp_cycle > 2600.0 and ramp_cycle < 3050.0:
			var ramp_t := (ramp_cycle - 2600.0) / 450.0
			ramp_offset = -pow(ramp_t, 1.6) * (150.0 + 140.0 * difficulty)

		base_y += macro_hills + medium_waves + sharp_bumps + ramp_offset

	height_cache[seg_idx] = base_y
	return base_y

func _spawn_chunk(c_idx: int) -> void:
	var chunk_root := Node2D.new()
	add_child(chunk_root)
	active_chunks[c_idx] = chunk_root

	var start_seg := c_idx * CHUNK_SEGMENTS
	var end_seg := start_seg + CHUNK_SEGMENTS

	var surface_pts := PackedVector2Array()
	var poly_pts := PackedVector2Array()

	for s in range(start_seg, end_seg + 1):
		var px := float(s) * SEGMENT_WIDTH
		var py := _get_segment_y(s)
		surface_pts.append(Vector2(px, py))
		poly_pts.append(Vector2(px, py))

	var last_x := float(end_seg) * SEGMENT_WIDTH
	var first_x := float(start_seg) * SEGMENT_WIDTH
	var max_depth := 900.0
	for p in surface_pts:
		max_depth = maxf(max_depth, p.y + DEPTH_BOTTOM)

	poly_pts.append(Vector2(last_x, max_depth))
	poly_pts.append(Vector2(first_x, max_depth))

	# 1. Слой грунта (полигон)
	var ground_poly := Polygon2D.new()
	ground_poly.polygon = poly_pts
	ground_poly.color = Color("#5c3a21")
	ground_poly.antialiased = true
	chunk_root.add_child(ground_poly)

	# 2. Верхний слой травы/асфальта (толстая сглаженная линия)
	var grass_line := Line2D.new()
	grass_line.points = surface_pts
	grass_line.width = 16.0
	grass_line.default_color = Color("#22c55e")
	grass_line.antialiased = true
	grass_line.joint_mode = Line2D.LINE_JOINT_ROUND
	chunk_root.add_child(grass_line)

	# 3. Физический коллайдер поверхности
	var static_body := StaticBody2D.new()
	static_body.collision_layer = 1
	static_body.collision_mask = 2
	var mat := PhysicsMaterial.new()
	mat.friction = 1.6
	static_body.physics_material_override = mat
	chunk_root.add_child(static_body)

	for i in range(surface_pts.size() - 1):
		var seg_col := CollisionShape2D.new()
		var seg_shape := SegmentShape2D.new()
		seg_shape.a = surface_pts[i]
		seg_shape.b = surface_pts[i + 1]
		seg_col.shape = seg_shape
		static_body.add_child(seg_col)

	# 4. Спавн монеток и канистр бензина на чанке
	if c_idx >= 0:
		_populate_pickups(chunk_root, first_x, last_x)

func _populate_pickups(chunk_root: Node2D, start_x: float, end_x: float) -> void:
	# Канистра бензина каждые ~1900-2300 пикселей
	while next_fuel_x < end_x:
		if next_fuel_x >= start_x:
			var fy := get_ground_y(next_fuel_x) - 34.0
			var fuel_item := Pickup.new()
			fuel_item.setup(Pickup.Type.FUEL, Vector2(next_fuel_x, fy), 100)
			fuel_item.collected.connect(_on_pickup_collected)
			chunk_root.add_child(fuel_item)
		next_fuel_x += randf_range(1950.0, 2450.0)

	# Группа из 4-6 монеток на случайном холме чанка
	if randf() < 0.78:
		var group_start := randf_range(maxf(start_x + 120.0, 600.0), end_x - 320.0)
		var count := randi_range(4, 6)
		for i in range(count):
			var cx := group_start + float(i) * 56.0
			var cy := get_ground_y(cx) - 32.0
			var val := 25 if i < count - 1 else 100
			var coin := Pickup.new()
			coin.setup(Pickup.Type.COIN, Vector2(cx, cy), val)
			coin.collected.connect(_on_pickup_collected)
			chunk_root.add_child(coin)

func _on_pickup_collected(p_type: int, val: int) -> void:
	pickup_collected.emit(p_type, val)

