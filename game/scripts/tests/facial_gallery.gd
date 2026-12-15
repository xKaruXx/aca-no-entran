extends SceneTree
## Galería de planos cortos para inspeccionar los modelos con el controlador del juego.
## Godot --path game --resolution 1600x1050 --script res://scripts/tests/facial_gallery.gd
## El primer argumento tras -- permite guardar la secuencia PNG en una carpeta existente.
const IDS = ["maximo","constantino","mama","papa","ladron_novato_1","ladron_novato_2","ladron_fuerte_1","ladron_salame_1","ladron_acrobata","ladron_cerebro","ladron_jefe"]
const CENTERS = [[0,855,353],[20,841,354],[0,889,237],[0,882,230],[0,862,285],[0,869,300],[0,883,235],[0,861,263],[0,881,229],[0,868,244],[0,803,285],[0,666,568]]
const TITLES = ["Máximo","Constantino","Mamá","Papá","Novato 1","Novato 2","El Grandote","El del Salame","El Acróbata","El Cerebro","El Jefe","Tiimo"]
const HUES = ["305264","733836","62364f","36496a","304843","593448","473c51","6a3e2a","36405d","534438","433350","1d5555"]
const PHRASES = ["Mirá, Tiimo, ¡mi plan!","¡Dale, Maxi!","Hasta mañana, chicos.","¿Todo listo?","¿Qué fue eso?","Por acá.","¡Alto ahí!","¡Tomá salame, perrito!","¡Arriba!","Una pista...","¡Vamos!"]
const REACT = [0,1,5,5,0,1,2,1,2,0,2]
var cast=[]
var dog
var pivots=[]
var frame:=0
var target:=""
var recording:=false
var spoken:={}
var elapsed:=0.


func _initialize():
	run.call_deferred()


func run():
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty():
		target=args[0]
		recording=true
	var back:=ColorRect.new()
	back.color=Color("#101320")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(back)
	var grid:=GridContainer.new()
	grid.columns=4
	grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	grid.add_theme_constant_override("h_separation",4)
	grid.add_theme_constant_override("v_separation",4)
	root.add_child(grid)
	for i in 12:
		var card:=Control.new()
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		card.size_flags_vertical=Control.SIZE_EXPAND_FILL
		grid.add_child(card)
		var holder:=SubViewportContainer.new()
		holder.stretch=true
		card.add_child(holder)
		holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_portrait(i,holder)
		var label:=Label.new()
		label.text=TITLES[i]
		label.add_theme_font_size_override("font_size",21)
		label.add_theme_constant_override("outline_size",6)
		label.add_theme_color_override("font_outline_color",Color("#121623"))
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(label)
		label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		label.offset_top=-40.
	await process_frame
	await process_frame
	var last:=Time.get_ticks_msec()
	while frame<270:
		var dt:=1./30. if recording else minf(.08,(Time.get_ticks_msec()-last)*.001)
		last=Time.get_ticks_msec()
		act(elapsed,dt)
		elapsed+=dt
		await RenderingServer.frame_post_draw
		if recording:
			root.get_texture().get_image().save_png(target.path_join("%03d.png"%frame))
			frame+=1
		elif elapsed>=9.:
			elapsed=0.
			spoken.clear()
			for f in cast: f.reset()
	quit()


func _portrait(i,holder):
	var scene=SubViewport.new()
	scene.own_world_3d=true
	scene.msaa_3d=Viewport.MSAA_4X
	scene.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA
	holder.add_child(scene)
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color(HUES[i])
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#ebeeff")
	env.ambient_light_energy=.58
	var cam=Camera3D.new()
	cam.environment=env
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=1.
	cam.position.z=3
	scene.add_child(cam)
	for params in [[-27,-33,1.03,"ffebe0"],[-16,130,1.25,"adceff"]]:
		var lamp=DirectionalLight3D.new()
		lamp.light_energy=params[2]
		lamp.light_color=Color(params[3])
		lamp.rotation_degrees=Vector3(params[0],params[1],0)
		scene.add_child(lamp)
	var pivot=Node3D.new()
	scene.add_child(pivot)
	pivots.append(pivot)
	var p=CENTERS[i]
	pivot.scale=Vector3.ONE*(1000./p[2])
	if i==11:
		dog=load("res://scripts/characters/prologue_tiimo.gd").new()
		pivot.add_child(dog)
		dog.setup(Vector3.ZERO,0.,1.)
		dog.position=Vector3(0,-.645,-.266)
		return
	var model=load("res://assets/models/characters/"+IDS[i]+".glb").instantiate()
	pivot.add_child(model)
	model.position=Vector3(-p[0],-p[1],-80)*.001
	var sk=model.find_children("*","Skeleton3D",true,false)[0]
	for b in ["LeftUpperArm","RightUpperArm"]:
		var j=sk.find_bone(b)
		if j>=0:
			var basis=sk.get_bone_global_rest(j).basis
			sk.set_bone_pose_rotation(j,sk.get_bone_pose_rotation(j)*Quaternion(basis.inverse()*Vector3.BACK,1.36 if sk.get_bone_global_rest(j).origin.x<0. else -1.36))
	var face=load("res://scripts/characters/facial_performance.gd").new()
	face.bind(sk,model,IDS[i],false)
	cast.append(face)
	if IDS[i]=="ladron_salame_1":
		for child in sk.get_children():
			if String(child.name).begins_with("Vestuario_"): child.hide()
	face.blink_time=.4+fposmod(i*.737,2.3)


func act(t,dt):
	for i in 12:
		var p=pivots[i]
		var phase=t+.4*i
		var tilt=.08*sin(2.07*phase)
		var emotion=smoothstep(3.6,4.2,t)*(1.-smoothstep(5.3,5.65,t))
		var turn=.21*sin(1.38*phase)*(1.-emotion*.79)
		p.rotation=Vector3(.048*sin(3.*phase),turn,tilt)
		p.position.y=.009*sin(4.*phase)
		if i==11:
			var pant=.77+.14*sin(t*10.)
			var howl=smoothstep(5.5,5.96,t)*(1.-smoothstep(6.34,6.88,t))
			dog.face.pose(pant,maxf(dog.face.blink_at(t),howl),pant*(1.-howl),.74-howl,sin(t*2.)*.43)
			p.rotation.x-=.31*howl
			continue
		var f=cast[i]
		var pose=-1
		var delay=.05*((i*5)%7)
		if t>.72+delay and not spoken.has(i):
			spoken[i]=true
			f.say(PHRASES[i],2.36-delay)
		if t>3.55+delay and t<5.45: pose=REACT[i]
		if t>5.72+delay and t<6.52: pose=0 if i<4 else 3
		if t>6.7+delay and t<8.7: pose=5 if i<4 else (2 if i%2==0 else 0)
		f.update(dt,pose)
