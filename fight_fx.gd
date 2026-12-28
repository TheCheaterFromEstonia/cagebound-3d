extends Node3D
## Restrained contact sweat from a preallocated GPU particle pool.

const SWEAT_POOL_SIZE := 8
const MAX_SWEAT_AMOUNT := 12

const PRESETS := {
	"jab": {"count": 4, "speed_min": 0.75, "speed_max": 1.55, "spread": 58.0, "life": 0.26},
	"hook": {"count": 5, "speed_min": 0.85, "speed_max": 1.75, "spread": 62.0, "life": 0.29},
	"kick": {"count": 7, "speed_min": 0.95, "speed_max": 2.0, "spread": 64.0, "life": 0.34},
	"teep": {"count": 5, "speed_min": 0.8, "speed_max": 1.7, "spread": 66.0, "life": 0.29},
	"block": {"count": 3, "speed_min": 0.65, "speed_max": 1.35, "spread": 80.0, "life": 0.24},
	"ko": {"count": 10, "speed_min": 1.0, "speed_max": 2.3, "spread": 76.0, "life": 0.40},
}
const PRESET_KEYS := {
	"jab": "jab", "JAB": "jab", "CROSS": "jab", "punch": "jab", "PUNCH": "jab",
	"hook": "hook", "LEFT HOOK": "hook", "RIGHT HOOK": "hook",
	"kick": "kick", "KICK": "kick", "FRONT KICK": "kick", "REAR KICK": "kick", "body_kick": "kick",
	"teep": "teep", "TEEP": "teep",
	"block": "block", "BLOCK": "block", "guard": "block", "GUARD BREAK": "block",
	"ko": "ko", "KO": "ko",
}

var _sweat_pool: Array[GPUParticles3D] = []
var _sweat_free_at := PackedInt64Array()
var _sweat_cursor := 0

func _ready() -> void:
	_build_sweat_pool()
	set_process(true)

func impact(point: Vector3, direction: Vector3, kind: String) -> void:
	var key: String = PRESET_KEYS.get(kind, "jab")
	_spawn_sweat(point, direction, PRESETS[key])

func _build_sweat_pool() -> void:
	_sweat_free_at.resize(SWEAT_POOL_SIZE)
	var droplet := SphereMesh.new()
	droplet.radius = 0.023
	droplet.height = 0.046
	droplet.radial_segments = 5
	droplet.rings = 3
	var surface := StandardMaterial3D.new()
	surface.albedo_color = Color("cbd4d8")
	surface.roughness = 0.34
	surface.metallic = 0.0
	droplet.material = surface
	for i in range(SWEAT_POOL_SIZE):
		var burst := GPUParticles3D.new()
		burst.name = "ImpactSweat_%d" % i
		burst.amount = MAX_SWEAT_AMOUNT
		burst.amount_ratio = 0.35
		burst.lifetime = 0.40
		burst.one_shot = true
		burst.explosiveness = 1.0
		burst.emitting = false
		burst.visible = false
		burst.local_coords = false
		burst.draw_order = GPUParticles3D.DRAW_ORDER_LIFETIME
		var process := ParticleProcessMaterial.new()
		process.direction = Vector3.UP
		process.spread = 62.0
		process.initial_velocity_min = 0.75
		process.initial_velocity_max = 1.55
		process.gravity = Vector3(0, -4.1, 0)
		process.damping_min = 0.25
		process.damping_max = 0.8
		process.scale_min = 0.006
		process.scale_max = 0.014
		process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		process.emission_sphere_radius = 0.03
		process.color = Color("d0d8db")
		burst.process_material = process
		burst.draw_pass_1 = droplet
		add_child(burst)
		_sweat_pool.append(burst)

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	for i in range(_sweat_pool.size()):
		if _sweat_free_at[i] > 0 and now >= _sweat_free_at[i]:
			_sweat_pool[i].emitting = false
			_sweat_pool[i].visible = false
			_sweat_free_at[i] = 0

func _spawn_sweat(point: Vector3, direction: Vector3, preset: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	var slot := _acquire_sweat_slot(now)
	var burst := _sweat_pool[slot]
	var travel := direction.normalized()
	if travel.length_squared() < 0.001:
		travel = Vector3.UP
	var process := burst.process_material as ParticleProcessMaterial
	process.direction = travel
	process.spread = float(preset.spread)
	process.initial_velocity_min = float(preset.speed_min)
	process.initial_velocity_max = float(preset.speed_max)
	burst.global_position = point
	burst.lifetime = float(preset.life)
	burst.amount_ratio = float(preset.count) / float(MAX_SWEAT_AMOUNT)
	burst.visible = true
	burst.emitting = false
	burst.restart()
	burst.emitting = true
	_sweat_free_at[slot] = now + int((float(preset.life) + 0.08) * 1000.0)

func _acquire_sweat_slot(now: int) -> int:
	for offset in range(_sweat_pool.size()):
		var index := (_sweat_cursor + offset) % _sweat_pool.size()
		if _sweat_free_at[index] <= now:
			_sweat_cursor = (index + 1) % _sweat_pool.size()
			return index
	var oldest := _sweat_cursor
	_sweat_cursor = (_sweat_cursor + 1) % _sweat_pool.size()
	return oldest

