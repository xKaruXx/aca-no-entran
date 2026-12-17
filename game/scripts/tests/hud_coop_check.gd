extends Node
## godot --headless --fixed-fps 60 --path game res://scenes/tests/hud_coop_check.tscn
const PADS: Array[int] = [9,13]
var errors := 0
var checks := 0


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		print("FAIL ",message)
		errors += 1


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func hold_lb(i: int, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = PADS[i]
	event.button_index = JOY_BUTTON_LEFT_SHOULDER
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await frames(4)


func check_cameras(rig, m: BaseCharacter, c: BaseCharacter) -> void:
	var viewport := get_viewport()
	var pixels: Vector2i = viewport.size
	var logical := viewport.get_visible_rect().size * Vector2(.5,1.)
	var total_width := 0
	for i in 2:
		var eye: Camera3D = rig._left_camera if i==0 else rig._other_camera
		var pane: SubViewport = eye.get_viewport()
		total_width += pane.size.x
		check(absf(pane.size.x - pixels.x*.5) <= .5 and pane.size.y==pixels.y,
				"cada cámara dibuja media pantalla en píxeles reales "+str(pixels))
		check(pane.world_3d == viewport.world_3d and pane.msaa_3d == viewport.msaa_3d,
				"las dos mitades comparten la casa y el antialiasing")
		var rect: Rect2 = rig._panes[i].get_global_rect()
		check(rect.size.distance_to(logical)<1. and absf(rect.position.x-logical.x*i)<1.,
				"cada textura ocupa su mitad del lienzo lógico")
		var focus := (m if i==0 else c).global_position * Vector3(1,0,1)
		check(eye.unproject_position(focus).distance_to(logical*.5)<1.,
				"la proyección de cada jugador conserva las coordenadas del HUD")
	check(total_width==pixels.x,"las dos mitades cubren el ancho incluso en resoluciones impares")
	check(rig._left_camera.unproject_position(m.global_position).distance_to(
			rig.camera.unproject_position(m.global_position)) < 1., "proyección de P1 alineada con el HUD")


func _ready() -> void:
	await frames(1)
	GameState.progress_file = ""
	GameState.unlocked_act = 6
	InputRouter._pad_source = func(): return PADS
	InputRouter.set_coop_mode("2p_local")
	var main := preload("res://scenes/main.tscn").instantiate()
	add_child(main)
	var hud = main.get_node("PrototypeHUD")
	var layer: HudDesignLayer = hud.get_node("DesignLayer")
	var skills := layer.get_node("SkillsPanel")
	var m: BaseCharacter = main.get_node("Characters/Maximo")
	var c: BaseCharacter = main.get_node("Characters/Constantino")
	GameState.act = 6
	EventBus.start_game_requested.emit()
	await frames(20)
	m.global_position = Vector3(-5.94,0,-.54)
	c.global_position = Vector3(76,0,0)
	await frames(10)
	check(hud.is_split_screen() and layer._map.visible,"dos pisos con el plano activo")
	var rig = main.get_node("CameraRig")
	var viewport := get_viewport()
	check(viewport.disable_3d and viewport.get_camera_3d() == rig.camera,
			"al dividir, la cámara principal sólo proyecta el HUD y los controles")
	var left: Camera3D = rig._left_camera
	check_cameras(rig,m,c)
	if DisplayServer.get_name()=="headless":
		var initial: Vector2i = viewport.size
		for resolution in [Vector2i(1920,1080),Vector2i(1533,900),initial]:
			viewport.size = resolution
			await frames(3)
			check_cameras(rig,m,c)
	check(not skills.visible and not layer.get_node("Hotbar").visible, "sin lista y barra compartidas")
	check(not layer._cards.tiimo.root.visible and not hud._dog_label.visible,"sin cortes ni duplicación de Tiimo")
	var half := layer.size.x*.5
	for i in 2:
		var cid := InputRouter.PLAYABLE_IDS[i]
		var card: Rect2 = layer._cards[cid].root.get_global_rect()
		check(card.size.x <= 260 and card.size.y <= 70 and card.position.x >= half*i and card.end.x <= half*(i+1), "tarjeta "+cid)
		var belt: Dictionary = layer._belts[cid]
		check(belt.root.is_visible_in_tree() and belt.info.get_node("ControlGlyphs").icons == ["X"],"tecla propia "+cid)
		for item in belt.root.get_children():
			if item.visible:
				var bounds: Rect2 = item.get_global_rect()
				check(bounds.position.x >= half*i and bounds.end.x <= half*(i+1),"objeto en su mitad "+cid)
	await hold_lb(1,true)
	check(layer._map.expanded == 2 and skills.visible, "ampliar sólo P2")
	await hold_lb(0,true)
	check(layer._map.expanded == 3, "ambos mandos")
	await hold_lb(1,false)
	check(layer._map.expanded == 1,"soltar P2 no cierra P1")
	await hold_lb(0,false)
	check(layer._map.expanded == 0 and not skills.visible,"soltar ambos")
	c.fear_level = 90.
	hud._refresh_fear_overlay()
	check(hud._fear_p2.color.a > 0. and hud.fear_overlay.color.a == 0., "miedo sólo en P2")
	EventBus.start_wave_requested.emit()
	await frames(8)
	for cid in InputRouter.PLAYABLE_IDS:
		EventBus.escape_qte_updated.emit(cid,true,.6,.4,.65,.7)
	await frames(2)
	var first: Control = hud._escape_panels.maximo.panel
	var second: Control = hud._escape_panels.constantino.panel
	check(first.visible and first.get_global_rect().end.x < half and second.visible and second.position.x > half,"dos escapes separados")
	EventBus.escape_qte_updated.emit("maximo",false,0.,0.,0.,0.)
	check(not first.visible and second.visible,"liberarse no borra el otro aviso")
	EventBus.escape_qte_updated.emit("constantino",false,0.,0.,0.,0.)
	c.global_position = m.global_position + Vector3.RIGHT
	await frames(8)
	check(not hud.is_split_screen() and hud._dog_label.visible, "reunirse y recuperar el cartel de Tiimo")
	check(not viewport.disable_3d and not rig._panes[0].visible and not rig._panes[1].visible,
			"recuperar la pantalla completa y apagar los visores")
	c.global_position = Vector3(76,0,0)
	await frames(6)
	check(viewport.disable_3d and rig._panes.size() == 2 and rig._left_camera == left,
			"separarse otra vez reutiliza los visores")
	InputRouter.set_coop_mode("1p")
	await frames(6)
	check(not viewport.disable_3d, "abandonar 2P recupera el render principal")
	check(skills.visible and layer.get_node("Hotbar").visible and not layer._belts.maximo.root.visible,"regreso a 1P")
	# Dejar que el mezclador libere el aviso de la primera entrada.
	EventBus.return_to_menu_requested.emit()
	await frames(8)
	main.queue_free()
	await frames(12)
	print("HUD COOP ",checks," ERRORES ",errors)
	get_tree().quit(errors)
