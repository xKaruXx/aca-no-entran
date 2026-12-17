extends Node3D
## El cuadernillo gira alrededor del lomo. Las dos hojas finas se curvan
## por separado y la mano puede seguir el borde libre de la primera.
const WIDTH := .178
const DEPTH := .238
const DUCK := """<g stroke="#26394a" stroke-width="8" stroke-linejoin="round" stroke-linecap="round">
<path fill="#f8b945" d="M100 237Q60 256 41 209Q36 299 100 309L226 300Q234 227 191 209Z"/>
<path fill="#ffdd64" d="M102 253C132 223 79 195 118 157L98 137Q126 128 144 139Q151 124 145 110Q170 112 178 134C248 135 267 247 199 251L175 286L126 280Z"/>
<path fill="#ea6a37" d="M215 180Q240 197 270 182Q283 203 246 215Q274 238 213 235Q192 224 191 206Z"/>
<path fill="none" d="M202 220L248 214M133 166Q147 154 158 166"/>
<ellipse fill="#26394a" cx="158" cy="187" rx="8" ry="11"/><circle fill="white" stroke="none" cx="161" cy="183" r="5"/>
<ellipse fill="#f29a40" stroke="none" cx="138" cy="213" rx="17" ry="9"/>
<path fill="#4687aa" d="M57 276L80 373Q149 404 247 373L268 276Z"/>
<path fill="#84ced2" d="M50 267Q140 248 269 265L265 288Q155 276 56 290Z"/>
<path fill="none" d="M69 306Q148 399 253 302"/>
<path fill="#f7b941" d="M112 258Q75 267 89 299Q91 316 110 302Q117 324 132 303Q151 306 155 285Q146 250 112 258Z"/>
<path fill="#96dbe2" d="M63 247Q3 196 20 253Q34 263 63 247M234 247Q303 235 289 267Q272 284 234 247"/>
<path fill="none" stroke="#fff1be" d="M133 151L141 146M94 341L100 360M79 274L102 270"/>
</g>"""
const COVER := """<rect width="320" height="430" rx="17" fill="#194955"/>
<path d="M12 4H321V430H16L8 392L17 330L10 227L16 122Z" fill="#257576"/>
<path d="M26 11H309V415H25Z M32 18H302V407H32Z" stroke="#e9ae58" stroke-width="3" fill="none"/>
<path fill="#df9e43" d="M320 0L264 0L320 56ZM320 430L260 430L320 359Z"/>
<g fill="#f6dd92"><circle cx="293" cy="24" r="6"/><circle cx="293" cy="405" r="6"/></g>
<path d="M14 8L10 43L27 22L31 4M270 428L312 381L303 400L320 396V430M307 95L313 43L315 101L305 155M9 369L18 360L20 408L10 402" fill="#ae7651"/>
<circle cx="172" cy="231" r="124" fill="#fce9b2"/>
<path d="M24 46L271 25L295 69L281 98L38 116L49 80Z" fill="#b84935" stroke="#482f3f" stroke-width="6"/>
<g fill="none" stroke="#fff3cc" stroke-width="12" transform="rotate(-4 160 67)">
<path d="M79 96V56H98Q113 56 113 68Q113 80 98 80H80M124 96L138 56H143L158 96M130 84H152M178 96V56H196Q212 56 212 68Q212 80 196 80H178M220 96L234 56H239L254 96M226 84H248M231 46L244 36"/>
</g>"""
const RULED := """<rect width="320" height="430" fill="#ffe8b6"/>
<path fill="#e7c493" d="M0 0H14L25 144L14 333L22 430H0ZM320 430L275 430L305 407L305 391L320 380"/>
<path fill="none" stroke="#689393" stroke-width="3" opacity=".38" d="M18 62H300M18 92H300M18 122H300M18 152H300M18 182H300M18 212H300M18 242H300M18 272H300M18 302H300M18 332H300M18 362H300M18 392H300"/>
<path fill="none" stroke="#bc5243" stroke-width="3" opacity=".48" d="M45 18V418"/>"""
const WHEEL := """<g fill="none" stroke="#2b5268" stroke-width="8" stroke-linejoin="round" stroke-linecap="round">
<path d="M87 330V148C87 63 240 63 240 148V301M151 68V42M168 68V42M119 42H196"/>
<circle fill="#f0ae56" cx="163" cy="152" r="57"/>
<circle fill="#fbe3a7" cx="163" cy="152" r="17"/>
<path d="M115 152H143M183 152H211M163 104V132M163 172V200"/>
<path stroke="#cb4a36" d="M117 251V341M96 317L117 341L137 317M189 341V251M168 277L189 251L209 277"/>
<path d="M48 330H125L114 381Q90 393 60 381Z" fill="#81d2d2"/>
<path d="M227 298H254V343Q240 358 227 343Z" fill="#cc4c38"/>
<path d="M218 371L239 390L286 342" stroke="#4e9768" stroke-width="14"/>
</g>"""
const DRAWING := """<g fill="none" stroke="#315672" stroke-width="8" stroke-linejoin="round" stroke-linecap="round">
<path d="M44 246L62 318Q142 375 249 318L272 246Z" fill="#7fc8ca"/>
<path d="M62 265Q151 388 249 265M39 235H279V251H39Z"/>
<path d="M141 168C121 200 124 219 145 218C164 215 154 193 141 168ZM81 119Q46 191 85 187Q117 170 81 119ZM185 79Q128 147 189 143Q217 148 185 79Z" fill="#7fc8ca"/>
<path d="M229 179L253 198L295 139" stroke="#c34a30" stroke-width="14"/>
<path d="M67 54L100 42M75 71L116 61M64 379Q139 368 222 374M73 396L193 388"/>
</g>"""
static var _art: Array[StandardMaterial3D] = []
var cover: Node3D
var leaves: Array[MeshInstance3D] = []
var turn := 0.


static func _illustration(content: String) -> StandardMaterial3D:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="320" height="430">'+content+'</svg>'
	var image := Image.new()
	var err := image.load_svg_from_string(svg,1.5)
	assert(err==OK)
	image.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.emission_enabled = true
	mat.emission_texture = mat.albedo_texture
	mat.emission = Color.WHITE
	mat.albedo_color = Color(.65,.67,.69)
	mat.metallic_specular = .08
	mat.emission_energy_multiplier = .16
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = .82
	return mat


func _slab(parent: Node3D, at: Vector3, size: Vector3, tint: String) -> void:
	var slab := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	slab.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint)
	mat.roughness = .77
	slab.material_override = mat
	slab.position = at
	parent.add_child(slab)


func _print_on(parent: Node3D, y: float, index: int, verso := false) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(WIDTH,DEPTH)
	var sheet := MeshInstance3D.new()
	sheet.mesh = plane
	sheet.material_override = _art[index]
	sheet.position = Vector3(WIDTH*.5,y,0.)
	sheet.rotation.z = PI if verso else 0.
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sheet)


func _ready() -> void:
	name = "ManualDePapa"
	if _art.is_empty():
		_art.append(_illustration(COVER+'<g transform="translate(40 39) scale(.84)">'+DUCK+'</g>'))
		_art.append(_illustration(RULED+DRAWING))
		_art.append(_illustration(RULED+'<g transform="translate(28 -15) rotate(-8 160 215) scale(.88)">'+DUCK+'</g>'))
		_art.append(_illustration(RULED+WHEEL))
		_art.append(_illustration(RULED+'<g transform="rotate(-9 160 215)"><circle cx="160" cy="215" r="103" stroke="#304f6e" fill="#b1e3c7" stroke-width="8"/><path d="M97 211L144 259L226 160" stroke="#147458" fill="none" stroke-width="26" stroke-linecap="round" stroke-linejoin="round"/></g>'))
	_slab(self,Vector3(.089,-.014,0),Vector3(.18,.007,.24),"#1f555a")
	_slab(self,Vector3(.086,-.001,0),Vector3(.17,.019,.228),"#e1bc82")
	for i in 3:
		_slab(self,Vector3(.086,-.006+.005*i,0),Vector3(.171,.001,.23),"#ac7041")
	_slab(self,Vector3(.126,-.006,.095),Vector3(.018,.002,.108),"#ca4133")
	_slab(self,Vector3(-.002,0,0),Vector3(.009,.035,.239),"#194955")
	for z in [-.087,.087]:
		_slab(self,Vector3(-.002,0,z),Vector3(.012,.038,.009),"#d99547")
	_print_on(self,.009,2)
	cover = Node3D.new()
	add_child(cover)
	cover.position.y = .016
	_slab(cover,Vector3(.089,0,0),Vector3(.18,.006,.24),"#23585c")
	_print_on(cover,.0034,0)
	_print_on(cover,-.0034,3,true)
	for i in 2:
		var paper := MeshInstance3D.new()
		paper.mesh = ImmediateMesh.new()
		paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		leaves.append(paper)
		add_child(paper)
	pose(0.,0.)


func pose(opening: float, turning: float) -> void:
	cover.rotation.z = PI*opening
	turn = turning
	for i in 2:
		var sheet := leaves[i]
		sheet.visible = opening>.05
		if not sheet.visible:
			continue
		var phase := clampf((turning-.15*i)/.85,0.,1.)*opening
		var back := phase>.5
		var mesh := sheet.mesh as ImmediateMesh
		mesh.clear_surfaces()
		var ink := (4 if i==0 else 1) if back else (1 if i==0 else 3)
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,_art[ink])
		for j in 15:
			var u := j/14.
			var angle := phase*PI+sin(phase*PI)*(.42-.73*u)
			for k in 2:
				mesh.surface_set_uv(Vector2(1.-u if back else u,k))
				mesh.surface_set_normal(Vector3(-sin(angle),cos(angle),0.)*(-1. if back else 1.))
				mesh.surface_add_vertex(page_point(phase,u,k-.5,i))
		mesh.surface_end()


func page_point(phase: float, u: float, v: float, sheet: int) -> Vector3:
	var angle := phase*PI+sin(phase*PI)*(.42-.73*u)
	var base := lerpf(.012-.001*sheet,.021+.001*sheet,phase)
	return Vector3(cos(angle)*u*.171,base+sin(angle)*u*.171,v*.23)
