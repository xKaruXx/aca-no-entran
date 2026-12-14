"""Carrocerías y fachadas del prólogo. blender -b --factory-startup -P design/prologue_street.py"""
from pathlib import Path
from math import pi, sin, cos, copysign, radians
from mathutils import Matrix, Vector, Euler
import bpy
import bmesh

bpy.ops.wm.read_factory_settings(use_empty=True)
dest = Path(__file__).resolve().parents[1] / "game/assets/models/props/prologue_street.glb"
palette = dict(Cherry="bf2a42", Maroon="832334", Enamel="53657a", Shadow="192332",
               Ink="121727", Steel="9faab7", Iron="3b4151", Glass="92d3f4",
               Amber="ed8d39", Tail="ff3244", Lens="758aa0", Plate="d6d9cc",
               Seat="4f3a42", Rubber="23202d", Ivory="e2c799", Brick="9c655c",
               Roof="664555", Shutter="426269", Window="ffd9a2", Render="97a5b0",
               Rust="914332", Patch="6d7b87", Midnight="2d3748", Headlamp="ffd493",
               Ruby="bb1734", Blue="35547d")
mats = {}
for key, hex_color in palette.items():
    mat = bpy.data.materials.new(key)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    rgba = [((int(hex_color[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4)]+[1]
    shader.inputs["Base Color"].default_value = rgba
    shader.inputs["Roughness"].default_value = .32 if key in ("Cherry","Enamel","Steel","Lens") else .69
    shader.inputs["Metallic"].default_value = .23 if key in ("Enamel","Steel","Iron") else 0.
    mats[key] = mat

# Igual que en muebles_blender, Y es la altura y +Z apunta hacia la cámara.
def start():
    global mesh, used
    mesh, used = bmesh.new(), []

def add(b, color, p=(0,0,0), angles=(0,0,0)):
    if color not in used:
        used.append(color)
    b.transform(Matrix.Translation(p) @ Euler(tuple(map(radians, angles))).to_matrix().to_4x4())
    vertices = {v:mesh.verts.new(v.co) for v in b.verts}
    for face in b.faces:
        f = mesh.faces.new([vertices[v] for v in face.verts])
        f.material_index = used.index(color)
        f.smooth = True
    b.free()

def finish(name):
    mesh.transform(Matrix.Rotation(pi/2,4,'X'))
    bmesh.ops.recalc_face_normals(mesh, faces=list(mesh.faces))
    data = bpy.data.meshes.new(name)
    mesh.to_mesh(data)
    mesh.free()
    for color in used:
        data.materials.append(mats[color])
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    mod = obj.modifiers.new("Normals","WEIGHTED_NORMAL")
    mod.weight = 66
    bpy.ops.object.modifier_apply(modifier=mod.name)

def box(p, size, color, r=.018, angles=(0,0,0)):
    b = bmesh.new()
    bmesh.ops.create_cube(b,size=1)
    b.transform(Matrix.Diagonal((*size,1)))
    if r:
        bmesh.ops.bevel(b,geom=list(b.edges),offset=min(r,min(size)*.47),segments=3,profile=.58,affect='EDGES')
    add(b,color,p,angles)

def sections(rows, color):
    b = bmesh.new()
    rings = [[b.verts.new(point) for point in row] for row in rows]
    for a,c in zip(rings,rings[1:]):
        for i in range(len(a)):
            b.faces.new((a[i-1],a[i],c[i],c[i-1]))
    b.faces.new(rings[0])
    b.faces.new(rings[-1][::-1])
    add(b,color)

def shell(profiles,color):
    def arc(v):
        return copysign(abs(v)**.44,v)
    sections([[(x*arc(cos(i*pi/20)),(lo+hi)/2+(hi-lo)*.5*arc(sin(i*pi/20)),z)
               for i in range(40)] for z,x,lo,hi in profiles],color)

def tube(points,r,color):
    points=list(map(Vector,points))
    rings=[]
    up=(points[1]-points[0]).orthogonal()
    for i,p in enumerate(points):
        forward=(points[min(i+1,len(points)-1)]-points[max(i-1,0)]).normalized()
        right=forward.cross(up).normalized()
        up=right.cross(forward).normalized()
        rings.append([p+(right*sin(j*pi/6)+up*cos(j*pi/6))*r for j in range(12)])
    sections(rings,color)

def bezel(p,size,c,r=.05,angles=(0,0,0)):
    """Rounded die-cut panel, with a rolled edge independent of its thickness."""
    w,h,d = size
    r = min(r,.493*min(w,h))
    b = min(.33*d,.49*r)
    rot = Euler(tuple(map(radians,angles))).to_matrix()
    layers=[]
    for z,m in [(-d/2,b),(-d/2+b*.66,.08*b),(d/2-b*.66,.08*b),(d/2,b)]:
        ring=[]
        for k,(sx,sy) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)]):
            for j in range(5):
                a=(k+j/4)*pi/2
                v=Vector(((w/2-r)*sx+(r-m)*cos(a),(h/2-r)*sy+(r-m)*sin(a),z))
                ring.append(Vector(p)+rot@v)
        layers.append(ring)
    sections(layers,c)

def lens(p,w,h,d,c):
    x,y,z=p
    sections([[(x+w*r*cos(j*pi/16),y+h*r*sin(j*pi/16),z+d*t) for j in range(32)]
              for r,t in [(.66,-.96),(.95,-.63),(1,0),(.95,.63),(.66,.96),(.22,1)]],c)

def glass(shapes,thickness):
    # Las cuatro esquinas de cada paño comparten los montantes de la carrocería.
    sections([shapes,[Vector(p)+Vector(thickness) for p in shapes]],"Glass")

def plate(y,z,label,side=1):
    bezel((0,y,z),(.626,.189,.056),"Rubber",.037)
    bezel((0,y,z+side*.026),(.582,.164,.038),"Steel",.027)
    bezel((0,y,z+side*.047),(.553,.145,.017),"Plate",.019)
    box((0,y+.059,z+side*.057),(.523,.018,.01),"Blue",.002)
    for s in [-1,1]:
        lens((s*.252,y,z+side*.062),.011,.011,.007,"Iron")
    # Extruded type travels with the plate. No texture or external font required.
    font = bpy.data.curves.new("Matricula","FONT")
    font.body = label
    font.align_x = font.align_y = 'CENTER'
    font.size = .135
    font.offset = .0017
    font.extrude = .004
    font.resolution_u = 3
    tmp = bpy.data.objects.new("Texto",font)
    bpy.context.collection.objects.link(tmp)
    bpy.context.view_layer.update()
    b = bmesh.new()
    b.from_mesh(tmp.to_mesh())
    bmesh.ops.remove_doubles(b, verts=list(b.verts),dist=.00001)
    add(b,"Ink",(0,y-.009,z+side*.062),(0,180 if side<0 else 0,0))
    tmp.to_mesh_clear()
    bpy.data.objects.remove(tmp,do_unlink=True)
    bpy.data.curves.remove(font)

def wheel():
    start()
    def lathe(rings,color):
        sections([[(x,r*cos(i*pi/24),r*sin(i*pi/24)) for i in range(48)] for x,r in rings],color)
    lathe([(-.136,.298),(-.13,.342),(-.112,.368),(-.083,.383),(-.014,.384),(.083,.383),
           (.109,.37),(.135,.342),(.14,.317),(.14,.254),(.134,.233)],"Rubber")
    for x in (-.074,0,.073):
        lathe([(x-.005,.384),(x+.005,.385)],"Ink")
    lathe([(.138,.318),(.143,.314),(.143,.305),(.14,.302)],"Midnight")
    lathe([(.132,.243),(.146,.255),(.157,.234),(.158,.216),(.147,.199)],"Steel")
    lathe([(.148,.201),(.153,.2)],"Shadow")
    lathe([(.144,.109),(.171,.102),(.173,.067),(.184,.05)],"Iron")
    lathe([(.178,.049),(.193,.045),(.201,.032)],"Steel")
    for i in range(6):
        a=i*pi/3
        box((.157,.153*cos(a),.153*sin(a)),(.031,.133,.061),"Steel",.013,(i*60,0,0))
        tube([(.17,.074*cos(a),.074*sin(a)),(.184,.074*cos(a),.074*sin(a))],.012,"Steel")
    finish("Rueda")

def fender(s,z,paint):
    arch=[(s*1.081,.383+.443*sin(a*pi/24),z+.449*cos(a*pi/24)) for a in range(25)]
    tube(arch,.064,paint)
    tube([(s*1.107,.383+.406*sin(a*pi/24),z+.415*cos(a*pi/24)) for a in range(25)],.024,"Rubber")

def wagon():
    start()
    # Panza de dos volúmenes y remate del portón.
    shell([(-2.183,.706,.427,.789),(-2.144,.921,.336,.863),(-2.033,1.003,.281,.967),
           (-1.754,1.042,.245,1.036),(-1.359,1.071,.228,1.099),(-.78,1.058,.237,1.038),
           (.56,1.044,.234,1.053),(1.297,1.071,.252,1.113),(1.702,1.059,.267,1.1),
           (1.923,1.043,.283,1.064),(2.066,.97,.362,.983),(2.124,.836,.444,.907)],"Cherry")
    shell([(-1.239,.74,1.631,1.706),(-1.018,.83,1.718,1.821),(-.62,.905,1.773,1.911),
           (.233,.937,1.804,1.953),(1.112,.953,1.797,1.934),(1.46,.907,1.76,1.883),
           (1.635,.839,1.716,1.805)],"Cherry")
    # Viserita, luneta, medallón central y limpialuneta.
    shell([(1.554,.854,1.742,1.82),(1.709,.901,1.735,1.821),(1.803,.85,1.74,1.767)],"Maroon")
    bezel((0,1.756,1.807),(.56,.058,.028),"Tail",.022)
    glass([(-.933,.962,1.962),(.933,.962,1.962),(.841,1.764,1.589),
           (-.841,1.764,1.589)],(0,0,-.017))
    tube([(-.796,1.013,1.956),(-.352,1.,1.98),(0,.997,1.982),(.409,.999,1.98),(.796,1.013,1.956)],.026,"Ink")
    tube([(.336,1.002,1.994),(.252,1.061,1.952),(-.34,1.09,1.925)],.014,"Rubber")
    tube([(-.497,1.124,1.906),(.12,1.068,1.938)],.01,"Shadow")
    lens((.348,1.009,1.987),.04,.033,.02,"Iron")
    bezel((0,.724,2.116),(1.271,.497,.061),"Maroon",.131)
    bezel((0,.724,2.135),(1.234,.476,.058),"Cherry",.127)
    bezel((0,.67,2.146),(.785,.265,.083),"Maroon",.085)
    plate(.647,2.184,"TIIMO")
    tube([(-.63,.859,2.143),(-.533,.829,2.161),(0,.824,2.189),(.533,.829,2.161),(.63,.859,2.143)],.019,"Steel")
    # Huella de Tiimo en esmalte.
    lens((0,.852,2.202),.109,.091,.021,"Steel")
    lens((0,.852,2.215),.093,.079,.019,"Maroon")
    lens((0,.829,2.236),.046,.029,.012,"Ivory")
    for j in range(4):
        a=(j-1.5)*.675
        lens((.059*sin(a),.838+.061*cos(a),2.235),.012,.018,.01,"Ivory")
    # Paragolpes de dos tonos y salida de escape.
    shell([(1.812,1.026,.307,.483),(1.983,1.083,.263,.504),(2.146,1.049,.27,.483),(2.224,.861,.313,.419)],"Maroon")
    bezel((0,.348,2.219),(1.662,.124,.059),"Shadow",.062)
    tube([(-.98,.459,2.153),(-.739,.434,2.215),(0,.429,2.227),(.739,.434,2.215),(.98,.459,2.153)],.019,"Steel")
    lens((-.604,.24,2.084),.096,.056,.118,"Steel")
    lens((-.604,.24,2.195),.073,.039,.013,"Ink")
    # Capot y frente, visibles también por el ventanal durante el juego.
    glass([(-.936,.912,-1.68),(.936,.912,-1.68),(.844,1.759,-.965),
           (-.844,1.759,-.965)],(0,0,.017))
    tube([(-.901,1.039,-1.59),(0,1.066,-1.603),(.901,1.039,-1.59)],.023,"Rubber")
    shell([(-2.206,.71,.371,.472),(-2.17,.967,.276,.49),(-2.041,1.062,.246,.51),(-1.814,1.041,.315,.474)],"Maroon")
    bezel((0,.634,-2.181),(1.025,.338,.073),"Maroon",.15)
    bezel((0,.636,-2.207),(.943,.289,.058),"Ink",.123)
    for i in range(3):
        bezel((0,.565+.069*i,-2.239),(.793+.039*i,.028,.031),"Steel",.013)
    lens((0,.81,-2.172),.099,.073,.037,"Steel")
    lens((0,.81,-2.204),.078,.054,.014,"Maroon")
    plate(.406,-2.207,"TIIMO",-1)
    for s in (-1,1):
        for z in (-1.414,1.418):
            fender(s,z,"Cherry")
        x=s*.929
        # Techo en arco, juntas y molduras de las puertas.
        tube([(x,.971,1.965),(x*.98,1.134,1.92),(x*.96,1.46,1.774),
              (x*.886,1.728,1.603),(x*.857,1.767,1.54)],.087,"Cherry")
        tube([(x*.897,1.751,1.565),(x*.951,1.802,.722),(x*.953,1.812,-.127),
              (x*.908,1.757,-.963),(x,1.007,-1.608),(x,.921,-1.686)],.066,"Cherry")
        tube([(x*.791,1.734,1.605),(x*.86,1.503,1.761),(x*.886,1.019,1.961)],.018,"Maroon")
        tube([(x,.988,.3),(x*.937,1.789,.24)],.061,"Midnight")
        glass([(s*.937,.923,-1.68),(s*.937,.946,1.923),(s*.841,1.764,1.589),
               (s*.876,1.802,.718),(s*.878,1.813,-.127),(s*.844,1.759,-.965)],(-s*.018,0,0))
        tube([(s*.942,.98,-1.589),(s*.862,1.704,-.954),(s*.905,1.749,-.123),
              (s*.904,1.744,.711),(s*.868,1.68,1.525),(s*.945,.984,1.857)],.019,"Rubber")
        tube([(s*.699,1.764,-.813),(s*.693,1.923,-.669),(s*.697,1.976,-.552),
              (s*.697,1.987,1.061),(s*.697,1.921,1.191),(s*.697,1.818,1.264)],.031,"Steel")
        tube([(x,1.02,-1.62),(x*1.039,1.032,-.31),(x*1.04,1.043,.3),
              (x*1.034,1.071,1.219),(x,1.039,1.794)],.018,"Steel")
        tube([(s*.982,1.024,.306),(s*1.035,.88,.262),(s*1.049,.764,.249),
              (s*1.048,.555,.231),(s*1.006,.339,.222)],.012,"Maroon")
        bezel((s*1.049,.389,.002),(1.93,.068,.052),"Steel",.03,(0,90,0))
        for z in (.052,.885):
            bezel((s*1.049,.889,z),(.241,.069,.028),"Maroon",.028,(0,90,0))
            bezel((s*1.066,.903,z),(.194,.034,.052),"Steel",.017,(0,90,0))
        tube([(s*.956,1.044,-1.078),(s*1.12,1.142,-1.127)],.037,"Shadow")
        lens((s*1.142,1.149,-1.137),.151,.084,.108,"Cherry")
        lens((s*1.142,1.15,-1.057),.127,.064,.039,"Steel")
        # Ópticas escalonadas, LED en arco y reflectores.
        bezel((s*.816,.751,2.068),(.378,.399,.096),"Maroon",.121)
        bezel((s*.816,.753,2.113),(.343,.355,.061),"Ruby",.099)
        for y in (.713,.851):
            bezel((s*.816,y,2.147),(.281,.082,.041),"Tail",.038)
            for j in (-1,0,1):
                box((s*.816+.066*j,y,2.166),(.01,.061,.014),"Ruby",.005)
        bezel((s*.816,.611,2.139),(.203,.039,.033),"Plate",.019)
        bezel((s*.816,.366,2.235),(.169,.049,.022),"Ruby",.019)
        lens((s*.729,.755,-2.124),.227,.184,.086,"Maroon")
        lens((s*.729,.755,-2.174),.205,.16,.072,"Steel")
        lens((s*.729,.755,-2.206),.183,.139,.062,"Headlamp")
        lens((s*.901,.655,-2.159),.058,.049,.047,"Amber")
        lens((s*.746,.414,-2.179),.088,.072,.044,"Shadow")
        lens((s*.746,.414,-2.215),.06,.043,.026,"Headlamp")
        tube([(s*.467,.877,-2.096),(s*.53,.961,-2.013),(s*.601,1.046,-1.587)],.016,"Maroon")
        tube([(s*.742,1.101,-1.54),(s*.119,1.154,-1.483)],.016,"Ink")
        # Butacas, reposacabezas y costuras.
        bezel((s*.408,1.157,.415),(.68,.648,.223),"Seat",.119)
        bezel((s*.408,1.479,.425),(.349,.253,.196),"Seat",.111)
        bezel((s*.408,1.483,.518),(.268,.152,.019),"Maroon",.07)
        bezel((s*.426,1.181,-.633),(.657,.58,.194),"Seat",.091)
        tube([(s*.426,1.389,-.635),(s*.426,1.522,-.635)],.023,"Steel")
        bezel((s*.426,1.568,-.635),(.338,.234,.137),"Seat",.092)
    bezel((0,1.043,-1.181),(1.802,.177,.419),"Iron",.074)
    tube([(.406+.191*cos(i*pi/16),1.205+.181*sin(i*pi/16),-1.009-.059*sin(i*pi/16)) for i in range(33)],.023,"Rubber")
    finish("Familiar")

def van():
    start()
    # Nariz corta y ancha, esquinas redondeadas, nervaduras de chapa estampada.
    shell([(-2.555,.907,.317,1.105),(-2.449,1.05,.28,1.122),(-2.174,1.074,.26,1.16),
           (.355,1.071,.255,1.157),(.741,1.068,.248,1.084),(1.302,1.078,.257,1.091),
           (1.758,1.084,.269,1.102),(2.006,1.074,.301,1.066),(2.17,1.036,.343,1.012),
           (2.253,.95,.362,.956),(2.272,.807,.412,.922)],"Enamel")
    shell([(-2.576,.88,.917,2.166),(-2.503,1.018,.923,2.315),(-2.34,1.067,.915,2.372),
           (-2.012,1.076,.908,2.396),(.15,1.072,.917,2.384),(.303,1.063,.927,2.349),
           (.363,1.023,.935,2.283)],"Enamel")
    shell([(-2.556,.823,2.241,2.333),(-2.375,.988,2.257,2.407),(-2.06,1.041,2.244,2.442),
           (.617,1.037,2.229,2.433),(.967,1.018,2.201,2.406),(1.193,.993,2.177,2.359),
           (1.343,.934,2.145,2.28),(1.389,.849,2.134,2.217)],"Enamel")
    for x in [-.73,-.37,0,.37,.73]:
        tube([(x,2.39,-2.288),(x,2.439,-1.959),(x,2.444,.645),(x,2.395,.925)],.023,"Patch")
    # Marco, goma, parabrisas y salpicadero. El volante queda delante de la columna.
    bezel((0,1.651,1.597),(1.921,1.281,.019),"Glass",.106,(-24,0,0))
    bezel((0,1.571,.361),(1.89,1.226,.053),"Midnight",.105)
    bezel((0,1.108,1.638),(1.94,.209,.377),"Shadow",.076)
    bezel((0,1.207,1.608),(1.916,.047,.306),"Midnight",.023)
    bezel((0,1.18,1.738),(1.89,.046,.132),"Rubber",.023)
    for x in [-.601,.679]:
        bezel((x,1.229,1.629),(.368,.019,.102),"Shadow",.009)
    tube([(-.91,2.123,1.359),(0,2.121,1.389),(.91,2.123,1.359)],.022,"Shadow")
    tube([(-.92,1.071,1.853),(0,1.093,1.884),(.92,1.071,1.853)],.022,"Shadow")
    tube([(0,2.176,1.275),(0,2.08,1.267)],.016,"Iron")
    bezel((0,2.071,1.26),(.286,.084,.058),"Rubber",.034)
    # Suspensión y paragolpes en tres piezas.
    bezel((0,.335,2.218),(2.063,.218,.237),"Iron",.106)
    bezel((0,.41,2.292),(2.142,.197,.198),"Rubber",.081)
    bezel((0,.442,2.386),(2.012,.039,.025),"Steel",.019)
    bezel((0,.668,2.289),(2.01,.354,.085),"Midnight",.079)
    bezel((0,.692,2.343),(.972,.339,.065),"Iron",.064)
    bezel((0,.698,2.376),(.904,.294,.048),"Ink",.051)
    for i in range(4):
        bezel((0,.595+i*.068,2.406),(.829,.028,.029),"Iron",.012)
    for x in [-.316,-.156,.156,.316]:
        box((x,.692,2.419),(.017,.229,.016),"Midnight",.006)
    # Marca propia: una tuerca con disco avellanado.
    lens((0,.705,2.429),.092,.092,.023,"Steel")
    lens((0,.705,2.446),.076,.076,.019,"Iron")
    tube([(0,.67,2.463),(0,.699,2.472),(0,.745,2.464)],.013,"Amber")
    plate(.377,2.418,"UPS 02")
    # Capot con junquillo de goma y canales longitudinales.
    tube([(-.969,.869,2.168),(-.841,.915,2.251),(0,.917,2.277),
          (.841,.915,2.251),(.969,.869,2.168)],.013,"Shadow")
    tube([(-1.018,.854,2.273),(-.813,.875,2.345),(0,.878,2.365),
          (.813,.875,2.345),(1.018,.854,2.273)],.019,"Steel")
    for s in (-1,1):
        x=s*1.065
        # Portón lateral con estampado profundo y guía visible.
        for color,w,h,dx in [("Shadow",2.389,1.061,.004),("Patch",2.347,1.019,.017),
                             ("Enamel",2.286,.954,.024)]:
            bezel((x+s*dx,1.708,-1.119),(w,h,.036),color,.106,(0,90,0))
        for y in (1.417,1.714,2.011):
            bezel((x+s*.043,y,-1.114),(1.958,.118,.029),"Enamel",.061,(0,90,0))
        tube([(x,.959,-2.357),(x*1.024,1.021,-2.186),(x*1.026,1.026,-.018)],.029,"Midnight")
        tube([(x,2.216,-2.399),(x*1.018,2.262,-2.201),(x*1.012,2.258,.641),
              (x*.956,2.231,1.145),(x*.856,2.149,1.382)],.023,"Patch")
        bezel((x*1.017,.718,-.121),(.231,.087,.065),"Rubber",.041,(0,90,0))
        bezel((x*1.016,.941,.498),(.217,.072,.062),"Shadow",.036,(0,90,0))
        bezel((x*1.041,.952,.498),(.172,.032,.024),"Steel",.014,(0,90,0))
        for z in (.299,1.824):
            tube([(x,.319,z),(x*1.017,.595,z),(x*.977,1.118,z)],.013,"Shadow")
        for z in (-1.702,1.454):
            fender(s,z,"Enamel")
            box((x,.271,z-.435),(.172,.28,.059),"Rubber")
        bezel((x*1.012,.459,-.092),(2.234,.112,.079),"Rubber",.049,(0,90,0))
        bezel((x*1.049,.464,-.088),(2.159,.033,.019),"Iron",.016,(0,90,0))
        bezel((x*.983,.963,1.952),(.181,.064,.037),"Amber",.031,(0,90,0))
        # Ópticas apagadas. Reflector interno, estrías verticales, aro y luz de giro.
        bezel((s*.726,.688,2.344),(.476,.274,.064),"Iron",.046)
        bezel((s*.697,.685,2.377),(.362,.234,.039),"Steel",.038)
        bezel((s*.697,.685,2.401),(.325,.194,.023),"Lens",.031)
        for j in (-1,1):
            lens((s*.697+j*.077,.691,2.418),.069,.069,.019,"Steel")
            lens((s*.697+j*.077,.691,2.429),.046,.047,.013,"Lens")
        for k in range(-3,4):
            box((s*.697+.044*k,.689,2.442),(.006,.155,.008),"Patch",.003)
        bezel((s*.928,.689,2.379),(.081,.211,.045),"Amber",.039)
        for y in (.634,.687,.738):
            box((s*.928,y,2.403),(.049,.008,.012),"Rust",.004)
        bezel((s*.907,.401,2.389),(.154,.188,.091),"Rubber",.038)
        bezel((s*.632,.344,2.388),(.246,.074,.041),"Ink",.032)
        bezel((s*.632,.344,2.404),(.197,.041,.028),"Lens",.017)
        tube([(s*.622,.969,2.203),(s*.652,1.059,2.005),(s*.704,1.089,1.884)],.025,"Enamel")
        # Montantes, caucho del parabrisas y retrovisores con garganta.
        tube([(x*.958,1.02,1.866),(x*.91,1.671,1.591),(x*.839,2.205,1.299)],.071,"Enamel")
        tube([(x*.892,1.072,1.861),(x*.851,1.671,1.596),(x*.774,2.149,1.366)],.024,"Shadow")
        tube([(x*.937,1.089,.355),(x*.905,2.248,.334)],.088,"Enamel")
        bezel((x*.935,1.618,.897),(1.04,1.143,.022),"Glass",.086,(0,90,0))
        tube([(x*.952,1.115,1.652),(x*1.133,1.172,1.685),(x*1.133,1.478,1.679)],.038,"Iron")
        bezel((x*1.144,1.46,1.656),(.231,.391,.137),"Rubber",.062)
        bezel((x*1.144,1.46,1.706),(.199,.329,.081),"Iron",.052)
        bezel((x*1.144,1.46,1.586),(.194,.349,.023),"Steel",.051)
        tube([(s*.821,1.132,1.89),(s*.773,1.147,1.881),(s*.394,1.221,1.838)],.012,"Iron")
        tube([(s*.749,1.175,1.884),(s*.053,1.232,1.837)],.016,"Rubber")
        bezel((s*.448,1.393,.547),(.642,.829,.206),"Shadow",.077)
        bezel((s*.448,1.822,.558),(.373,.28,.211),"Iron",.079)
    tube([(.419+.216*cos(i*pi/20),1.411+.204*sin(i*pi/20),1.296+.071*sin(i*pi/20)) for i in range(41)],.026,"Rubber")
    tube([(.419,1.399,1.312),(.419,1.109,1.661)],.044,"Iron")
    for i in range(3):
        a=(i*2+1)*pi/3 + pi/6
        tube([(.419,1.411,1.303),(.419+.204*cos(a),1.411+.204*sin(a),1.296+.071*sin(a))],.021,"Rubber")
    lens((.419,1.411,1.312),.083,.066,.038,"Iron")
    lens((.419,1.411,1.344),.044,.036,.021,"Rubber")
    finish("Furgon")

def facade():
    start()
    box((0,1.791,-2.44),(6.42,3.58,4.88),"Render",.047)
    box((0,.273,.029),(6.5,.548,.167),"Brick")
    box((0,2.687,.429),(2.146,.173,1.54),"Roof",.049,(11,0,0))
    box((0,.117,.69),(1.888,.233,1.487),"Brick")
    box((0,.067,1.442),(2.04,.134,.596),"Ivory")
    box((0,1.31,.048),(1.358,2.44,.125),"Ivory")
    box((0,1.31,.119),(1.167,2.282,.111),"Roof")
    box((0,1.78,.182),(.818,.833,.033),"Window")
    box((1.76,4.156,-1.37),(.602,2.93,.622),"Brick")
    box((1.76,5.6,-1.37),(.723,.244,.749),"Ivory")
    for i in range(10):
        width=6.446-.599*i
        box((0,3.601+.156*i,.007),(width,.174,.161),"Render")
    for s in (-1,1):
        box((s*1.723,4.403,-2.28),(4.084,.206,5.57),"Roof",.039,(0,0,-s*27))
        box((s*1.723,4.388,.488),(4.088,.154,.132),"Ivory",.026,(0,0,-s*27))
        x=s*2.12
        box((x,1.79,.072),(1.384,1.584,.15),"Ivory")
        box((x,1.79,.157),(1.184,1.389,.039),"Window")
        box((x,.978,.149),(1.566,.144,.352),"Ivory")
        for direction in (-1,1):
            box((x+.849*direction,1.791,.101),(.272,1.55,.168),"Shutter")
        box((x,1.79,.198),(.069,1.417,.049),"Roof")
        box((x,1.804,.195),(1.223,.079,.055),"Roof")
        box((s*.797,1.343,1.041),(.112,2.33,.119),"Ivory")
    finish("Vecino")

wheel()
wagon()
van()
facade()
bpy.ops.export_scene.gltf(filepath=str(dest), export_format="GLB", export_yup=True, export_animations=False)
