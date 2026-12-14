extends SubViewport
## Una cámara y un mundo privado por viñeta. Cada actor avanza con el reloj del cómic.
const ACTORS := {
	"mama": preload("res://assets/models/characters/mama.glb"),
	"papa": preload("res://assets/models/characters/papa.glb"),
	"maximo": preload("res://assets/models/characters/maximo.glb"),
	"constantino": preload("res://assets/models/characters/constantino.glb"),
}
const Face := preload("res://scripts/characters/facial_performance.gd")

var panel := 0
var lens := Camera3D.new()
var env := Environment.new()
var actors: Dictionary[String,Node3D] = {}
var players: Dictionary[String,AnimationPlayer] = {}
var faces: Dictionary[String,Face] = {}
var last := 0.


func _ready() -> void:
	size = Vector2i(1120,748)
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	msaa_3d = Viewport.MSAA_2X
	var light := WorldEnvironment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#223b68")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#e6dcff")
	env.ambient_light_energy = .30
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = .79
	light.environment = env
	add_child(light)
	add_child(lens)
	lens.current = true
	build()
	present(0.)


func build() -> void:
	pass


func present(_t: float) -> void:
	pass


func _sun(angles: Vector3, color: Color, power: float, shadows: bool) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = angles
	sun.light_color = color
	sun.light_energy = power
	sun.shadow_enabled = shadows
	sun.directional_shadow_max_distance = 7.
	sun.shadow_blur = 1.9
	add_child(sun)


func _cast(id: String, pos: Vector3, height: float, angle: float, clip := "familia/Idle") -> void:
	var model: Node3D = ACTORS[id].instantiate()
	model.name = id
	model.position = pos
	model.rotation.y = angle
	model.scale = Vector3.ONE*height
	add_child(model)
	actors[id] = model
	var sk := model.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	var player := model.find_child("*AnimationPlayer*",true,false) as AnimationPlayer
	if not player:
		player = AnimationPlayer.new()
		model.add_child(player)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.add_animation_library("familia",HumanoidAnimator._load_library())
	player.play(clip)
	player.advance(0.)
	players[id] = player
	if panel == 0 and id in ["maximo","constantino"]:
		preload("res://scripts/characters/wardrobe.gd").bind(sk,model,id)
	else:
		var face := Face.new()
		face.bind(sk,model,id,true)
		face.blink_time = 1.21 if id in ["mama","maximo"] else 2.84
		faces[id] = face


func _speech(t: float, start: float, pause: float, end: float) -> float:
	var phrase := smoothstep(start,start+.14,t)*(1.-smoothstep(end-.23,end,t))
	phrase *= smoothstep(.055,.21,absf(t-pause))
	var beat := (t-start)*23. + .56*sin(9.*t)
	return phrase*(.49-.36*cos(beat)+.14*sin(13.*t))
