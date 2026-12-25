class_name GameData
extends RefCounted

const SAVE_PATH := "user://save_data.cfg"

enum VehicleId {
	PITBIKE,
	SUZUKI_LETS4,
	KARPATY
}

const VEHICLES := {
	VehicleId.PITBIKE: {
		"name": "Питбайк 300cc",
		"transmission": "manual", # Механика со сцеплением
		"gears": 5,
		# Лимиты скорости (км/ч) на передачах 1..5 (базовые, растут с прокачкой)
		"gear_limits": [45.0, 95.0, 180.0, 420.0, 1000.0],
		"base_power": 1850.0,
		"max_rpm": 11500.0,
		"idle_rpm": 1600.0,
		"base_spring": 260.0,
		"base_damping": 22.0,
		"base_downforce": 950.0,
		"wheel_radius": 28.0,
		"wheelbase": 118.0,
		"body_color": Color("#f97316"),
		"accent_color": Color("#1e293b"),
		"engine_tone": 1.0
	},
	VehicleId.SUZUKI_LETS4: {
		"name": "Suzuki Lets 4",
		"transmission": "cvt", # Вариатор (без ручного сцепления)
		"gears": 1,
		"gear_limits": [1000.0],
		"base_power": 1350.0,
		"max_rpm": 9500.0,
		"idle_rpm": 1800.0,
		"base_spring": 220.0,
		"base_damping": 20.0,
		"base_downforce": 880.0,
		"wheel_radius": 22.0,
		"wheelbase": 102.0,
		"body_color": Color("#38bdf8"),
		"accent_color": Color("#f8fafc"),
		"engine_tone": 1.35
	},
	VehicleId.KARPATY: {
		"name": "Мопед «Карпаты»",
		"transmission": "manual", # 2-ступенчатая механика со сцеплением
		"gears": 2,
		"gear_limits": [65.0, 1000.0],
		"base_power": 1200.0,
		"max_rpm": 8500.0,
		"idle_rpm": 1400.0,
		"base_spring": 195.0,
		"base_damping": 17.0,
		"base_downforce": 820.0,
		"wheel_radius": 26.0,
		"wheelbase": 110.0,
		"body_color": Color("#ef4444"),
		"accent_color": Color("#e2e8f0"),
		"engine_tone": 0.78
	}
}

static var coins: int = 500
static var selected_vehicle: int = VehicleId.PITBIKE
static var upgrades := {
	VehicleId.PITBIKE: {"engine": 1, "suspension": 1, "downforce": 1},
	VehicleId.SUZUKI_LETS4: {"engine": 1, "suspension": 1, "downforce": 1},
	VehicleId.KARPATY: {"engine": 1, "suspension": 1, "downforce": 1}
}

static func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		coins = cfg.get_value("player", "coins", 500)
		selected_vehicle = cfg.get_value("player", "selected_vehicle", VehicleId.PITBIKE)
		for v_id in upgrades.keys():
			upgrades[v_id]["engine"] = cfg.get_value("upg_%d" % v_id, "engine", 1)
			upgrades[v_id]["suspension"] = cfg.get_value("upg_%d" % v_id, "suspension", 1)
			upgrades[v_id]["downforce"] = cfg.get_value("upg_%d" % v_id, "downforce", 1)

static func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "coins", coins)
	cfg.set_value("player", "selected_vehicle", selected_vehicle)
	for v_id in upgrades.keys():
		cfg.set_value("upg_%d" % v_id, "engine", upgrades[v_id]["engine"])
		cfg.set_value("upg_%d" % v_id, "suspension", upgrades[v_id]["suspension"])
		cfg.set_value("upg_%d" % v_id, "downforce", upgrades[v_id]["downforce"])
	cfg.save(SAVE_PATH)

static func get_upgrade_cost(v_id: int, stat: String) -> int:
	var lvl: int = upgrades[v_id][stat]
	return 150 * lvl

static func try_upgrade(v_id: int, stat: String) -> bool:
	var lvl: int = upgrades[v_id][stat]
	if lvl >= 15:
		return false
	var cost := get_upgrade_cost(v_id, stat)
	if coins < cost:
		return false
	coins -= cost
	upgrades[v_id][stat] = lvl + 1
	save_progress()
	return true

static func get_vehicle_stats(v_id: int) -> Dictionary:
	var base: Dictionary = VEHICLES[v_id].duplicate(true)
	var u: Dictionary = upgrades[v_id]
	var eng_mult := 1.0 + (u["engine"] - 1) * 0.14
	var susp_mult := 1.0 + (u["suspension"] - 1) * 0.10
	var df_mult := 1.0 + (u["downforce"] - 1) * 0.16

	base["power"] = base["base_power"] * eng_mult
	base["spring"] = base["base_spring"] * susp_mult
	base["damping"] = base["base_damping"] * susp_mult
	base["downforce"] = base["base_downforce"] * df_mult
	return base
