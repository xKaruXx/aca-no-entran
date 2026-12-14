extends InteractableBase
## Una trampa agotada aporta su propio mecanismo. Para cambiar de diseño
## hace falta, además, una pieza recuperada de otro mecanismo.
const ART := preload("res://scripts/world/home_furniture.gd")
const TrapContacts := preload("res://scripts/characters/trap_contacts.gd")
var assembly: TrapContacts
var contacts := {}
var source_id: String
var option := ""
var parts: MeshInstance3D
var delay := 1.65
var sparkle := MeshInstance3D.new()
var preview: Node3D
var choices: Array[String] = []
var used := false


func _ready() -> void:
	super._ready()
	interact_radius = 1.17
	prompt_offset.y = .68
	add_to_group("remnants")
	parts = ART.spawn(self,"Piezas")
	parts.scale = Vector3.ONE*.01
	var star := QuadMesh.new()
	star.size = Vector2(.183,.231)
	var glint := ShaderMaterial.new()
	glint.shader = preload("res://shaders/pickup_glint.gdshader")
	glint.set_shader_parameter("tint",Color("#58e1c6"))
	sparkle.mesh = star
	sparkle.material_override = glint
	sparkle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparkle.position = Vector3.UP*.414
	sparkle.hide()
	add_child(sparkle)
	for id in GameState.TRAP_ORDER:
		if id != source_id and GameState.knows_trap(id):
			choices.append(id)
	option = source_id if GameState.knows_trap(source_id) else "parts"


func _physics_process(delta: float) -> void:
	if GameState.is_notebook_open or not contacts.is_empty():
		return
	delay -= delta
	parts.scale = Vector3.ONE*maxf(.001,1.38*smoothstep(0.,.45,-delay))
	if delay < -.46:
		sparkle.show()
		set_physics_process(false)


func can_interact(actor: BaseCharacter) -> bool:
	if used or delay>0. or actor.character_id != InputRouter.CHAR_MAXIMO or actor.is_captured or actor.is_hidden or actor.is_carrying_chair:
		return false
	if GameState.phase != GameState.PHASE_SIEGE or global_position.distance_to(actor.global_position) > interact_radius:
		return false
	var ray := PhysicsRayQueryParameters3D.create(actor.global_position+Vector3.UP*.55,global_position+Vector3.UP*.26,1,[actor.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func cycle_recovery(actor: BaseCharacter) -> void:
	var options := ["parts"]
	if GameState.knows_trap(source_id):
		options.push_front(source_id)
	if actor.spare_parts > 0:
		options.append_array(choices)
	option = options[(options.find(option)+1)%options.size()]


func get_prompt_text(actor: BaseCharacter) -> String:
	if option == "parts":
		return tr("RECOVER_PART") % actor.spare_parts
	var title := tr("TRAP_"+option.to_upper())
	return tr("REPAIR_TRAP" if source_id==option else "CRAFT_TRAP") % title


func get_busy_label() -> String:
	return "PROMPT_BUSY_TRAP" if option != "parts" else "BUSY_SALVAGE"


func get_use_seconds(actor: BaseCharacter) -> float:
	if option == "parts":
		return 1.05
	return maxf(1.36,actor.trap_place_seconds(option)) + (.52 if option != source_id else 0.)


func update_use(actor: BaseCharacter, progress: float) -> void:
	sparkle.hide()
	var split := 1. if option=="parts" else .42
	contacts = TrapContacts.recover(actor,parts,clampf(progress/split,0.,1.))
	parts.get_node("Contacto").hide()
	if option != "parts":
		if not preview:
			preview = preload("res://scripts/traps/scatter.gd").new()
			add_child(preview)
			preview.build(option,float(ConfigLoader.get_trap_config(option).trigger_radius),true)
			assembly = TrapContacts.new(preview,option,true,false)
		assembly.advance(preview,actor,clampf((progress-.29)/.71,0.,1.))
		if progress>.39:
			contacts = assembly.contacts


func cancel_use(_actor: BaseCharacter) -> void:
	if preview:
		preview.queue_free()
		preview = null
		assembly = null
	contacts = {}
	parts.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*1.38),Vector3.ZERO)
	parts.get_node("Contacto").show()
	parts.visible = true
	sparkle.show()


func interact(actor: BaseCharacter) -> bool:
	if not can_interact(actor):
		return false
	if option == "parts":
		actor.spare_parts += 1
		EventBus.onomatopoeia_requested.emit("GOT_PART",global_position+Vector3.UP,Color("#64ebdc"))
	else:
		var cost := int(option != source_id)
		if not GameState.knows_trap(option) or actor.spare_parts < cost:
			return false
		var director := get_tree().get_first_node_in_group("wave_director")
		if not director or not director.place_pocket_trap(option,global_position,actor.character_id,true):
			return false
		actor.spare_parts -= cost
	used = true
	queue_free()
	return true
