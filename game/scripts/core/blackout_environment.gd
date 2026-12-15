extends Node3D
## Configura el entorno 3D del apagón (WorldEnvironment, luz lunar y haz por ventanal) desde game_config.json.

@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var moonlight: DirectionalLight3D = $Moonlight
@onready var window_moon_spot: SpotLight3D = $WindowMoonSpot

var _env_ref: Environment = null
var _ambient_lit: float = 0.018

var _blackout_ambient_color: Color = Color("#15223b")
var _blackout_moon_energy: float = 0.04
var _restored_ambient_energy: float = 0.48
var _restored_ambient_color: Color = Color("#fff3d6")
var _restored_light_energy: float = 1.15
var _power_restored: bool = false
var _transition: Tween


func _ready() -> void:
	if not ConfigLoader.is_valid:
		push_error("[BlackoutEnvironment] FAIL FAST: ConfigLoader no es valido.")
		return

	var cfg: Dictionary = ConfigLoader.get_lighting_config()
	if cfg.is_empty():
		return

	_apply_world_environment(cfg)
	_apply_moonlight(cfg)
	_apply_window_spot(cfg)
	if EventBus != null:

		EventBus.power_restored_changed.connect(_on_power_restored_changed)


func _apply_world_environment(cfg: Dictionary) -> void:
	if world_environment == null:
		return

	var env: Environment = world_environment.environment
	if env == null:
		env = Environment.new()
		world_environment.environment = env

	_env_ref = env
	_ambient_lit = float(cfg.get("ambient_energy_lit", cfg.get("ambient_energy", 0.018)))

	_blackout_ambient_color = Color(str(cfg.get("ambient_color", "#15223b")))
	_restored_ambient_energy = float(cfg.get("power_restored_ambient_energy", 0.48))
	_restored_ambient_color = Color(str(cfg.get("power_restored_ambient_color", "#fff3d6")))
	_restored_light_energy = float(cfg.get("power_restored_light_energy", 1.15))

	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(str(cfg.get("background_color", "#020308")))
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _blackout_ambient_color
	env.ambient_light_energy = _ambient_lit
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ssao_enabled = bool(cfg.get("ssao_enabled", false)) and RenderingServer.get_current_rendering_method() == "forward_plus"
	env.ssao_radius = .86
	env.ssao_intensity = 2.45
	env.ssao_power = 1.73
	env.ssao_light_affect = .27
	env.glow_enabled = true
	env.glow_intensity = float(cfg.get("glow_intensity", 0.35))
	env.glow_bloom = float(cfg.get("glow_bloom", 0.12))


func _apply_moonlight(cfg: Dictionary) -> void:
	if moonlight == null:
		return

	_blackout_moon_energy = float(cfg.get("moonlight_energy", 0.04))
	moonlight.light_color = Color(str(cfg.get("moonlight_color", "#7aa2e3")))
	moonlight.light_energy = _blackout_moon_energy
	moonlight.shadow_enabled = true
	moonlight.light_angular_distance = 1.55
	moonlight.shadow_blur = 1.35

	var rot_arr: Array = cfg.get("moonlight_rotation_deg", [-42.0, -32.0, 0.0])
	if rot_arr.size() >= 3:
		moonlight.rotation_degrees = Vector3(float(rot_arr[0]), float(rot_arr[1]), float(rot_arr[2]))


func _apply_window_spot(cfg: Dictionary) -> void:
	if window_moon_spot == null:
		return

	window_moon_spot.light_color = Color(str(cfg.get("window_spot_color", "#8bb8ff")))
	window_moon_spot.light_energy = float(cfg.get("window_spot_energy", 2.4))
	window_moon_spot.spot_range = float(cfg.get("window_spot_range", 11.0))
	window_moon_spot.spot_angle = float(cfg.get("window_spot_angle_deg", 42.0))
	# El vidrio no proyecta sombra, los parantes y las hojas móviles sí.
	# La fuente exterior atraviesa el vano y dibuja el marco sobre el suelo.
	window_moon_spot.position = Vector3(3.85,4.1,-10.35)
	window_moon_spot.look_at(to_global(Vector3(1.4,0,-2.81)),Vector3.UP)
	window_moon_spot.spot_attenuation = .53
	window_moon_spot.spot_angle_attenuation = 1.1
	window_moon_spot.light_size = .084
	window_moon_spot.shadow_blur = 1.5
	window_moon_spot.shadow_bias = .026
	window_moon_spot.shadow_enabled = true
	window_moon_spot.add_to_group("window_moonlight")


func _on_power_restored_changed(restored: bool) -> void:
	if _transition:
		_transition.kill()
	_power_restored = restored
	if _env_ref != null:
		_env_ref.ambient_light_color = _restored_ambient_color if restored else _blackout_ambient_color
		_env_ref.ambient_light_energy = _restored_ambient_energy if restored else _ambient_lit
	if moonlight != null:
		moonlight.light_energy = _restored_light_energy if restored else _blackout_moon_energy
	# Un encendido cálido que se estabiliza sin destellos repetidos. El corte es inmediato.
	if restored and _env_ref and moonlight:
		_transition = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_transition.tween_property(_env_ref,"ambient_light_energy",_restored_ambient_energy,.34).from(_restored_ambient_energy*.76)
		_transition.tween_property(moonlight,"light_energy",_restored_light_energy,.52).from(_restored_light_energy*1.16)
