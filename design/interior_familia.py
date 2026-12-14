"""Habitáculo del familiar en metros. +Y arriba, +Z hacia la luneta."""
from math import cos, sin, pi, tau, copysign

import bpy
import bmesh
from mathutils import Vector as V, Matrix, Euler


COLORES = {
    # Color, rugosidad, metalicidad
    "Tinta": ("131928", .56, 0.),
    "Azul": ("243956", .64, 0.),
    "Tela": ("395978", .83, 0.),
    "Crema": ("efcd97", .68, 0.),
    "Miel": ("bd7348", .49, 0.),
    "Metal": ("b4c8d6", .29, .59),
    "Coral": ("da5242", .47, 0.),
    "Verde": ("58d9ca", .34, .07),
}


def _material(key):
    rgb, rough, metal = COLORES[key]
    mat = bpy.data.materials.new("Int_" + key)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    rgba = [((int(rgb[i:i+2], 16)/255+.055)/1.055)**2.4 for i in (0,2,4)] + [1.]
    mat.diffuse_color = rgba
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    return mat


def _oval(x, y, a, b, power=.5, n=20):
    def arc(v):
        return copysign(abs(v)**power, v)
    return [(x+a*arc(cos(i*tau/n)), y+b*arc(sin(i*tau/n))) for i in range(n)]


class _Grupo:
    """Construye superficies por conjuntos para poder editar cada zona en Blender."""
    def __init__(self, mats):
        self.mats = mats
        self.objects = []
        self.geo = bmesh.new()
        self.used = []

    def _append(self, piece, color):
        if color not in self.used:
            self.used.append(color)
        index = self.used.index(color)
        vs = {v:self.geo.verts.new(v.co) for v in piece.verts}
        for polygon in piece.faces:
            f = self.geo.faces.new([vs[v] for v in polygon.verts])
            f.material_index = index
            f.smooth = polygon.smooth
        piece.free()

    def finish(self, name):
        self.geo.transform(Matrix.Rotation(pi/2, 4, 'X'))
        bmesh.ops.recalc_face_normals(self.geo, faces=list(self.geo.faces))
        data = bpy.data.meshes.new("Cabina" + name)
        self.geo.to_mesh(data)
        self.geo.free()
        for col in self.used:
            data.materials.append(self.mats[col])
        obj = bpy.data.objects.new(data.name, data)
        bpy.context.collection.objects.link(obj)
        self.objects.append(obj)
        self.geo = bmesh.new()
        self.used = []

    def box(self, p, size, color, r=.011, rot=(0.,0.,0.)):
        part = bmesh.new()
        bmesh.ops.create_cube(part, size=1.)
        part.transform(Matrix.Diagonal((*size,1.)))
        if r:
            result = bmesh.ops.bevel(part, geom=list(part.edges), offset=min(r, min(size)*.48),
                                     segments=2, profile=.55, affect='EDGES')
            for f in result["faces"]:
                f.smooth = True
        part.transform(Matrix.Translation(p) @ Euler(rot).to_matrix().to_4x4())
        self._append(part, color)

    def loft(self, color, rows, closed=False):
        piece = bmesh.new()
        rings = [[piece.verts.new(v) for v in row] for row in rows]
        if closed:
            rings.append(rings[0])
        else:
            piece.faces.new(rings[0])
            piece.faces.new(rings[-1][::-1])
        for left,right in zip(rings, rings[1:]):
            for i in range(len(left)):
                f = piece.faces.new((left[i-1],left[i],right[i],right[i-1]))
                f.smooth = True
        self._append(piece, color)

    def cord(self, color, points, r=.004, n=6, closed=False):
        path = list(map(V, points))
        axis = (path[1]-path[0]).orthogonal().normalized()
        rings = []
        for i, p in enumerate(path):
            left = path[i-1] if closed or i>0 else path[0]
            right = path[(i+1)%len(path)] if closed or i<len(path)-1 else p
            direction = (right-left).normalized()
            across = direction.cross(axis).normalized()
            axis = across.cross(direction).normalized()
            rings.append([p+r*(cos(tau*k/n)*axis + sin(tau*k/n)*across) for k in range(n)])
        self.loft(color, rings, closed)

    def dial(self, x, y, z, r, d, color, n=16):
        edge = min(r*.17,d*.28)
        self.loft(color, [[(a,b,z+h) for a,b in _oval(x,y,size,size,1.,n)]
                          for h,size in [(-d*.5,r),(d*.5-edge,r),(d*.5,r-edge)]])


def _asientos(g):
    for sign in (-1,1):
        x = sign*.419
        g.box((x,.502,-.228),(.548,.161,.56),"Tinta",.058)
        g.box((x,.632,-.226),(.652,.164,.632),"Azul",.074)
        g.box((x,.694,-.247),(.458,.054,.536),"Tela",.024)
        # Los costados se estrechan al llegar al cuello.
        g.loft("Azul", [[(a,h,b) for a,b in _oval(x,z,w,d,.45)]
                        for h,z,w,d in [(.58,-.008,.26,.075),(.65,-.006,.313,.12),
                                        (.82,.014,.305,.1),(1.066,.062,.27,.102),
                                        (1.157,.077,.246,.096),(1.184,.08,.168,.066)]])
        g.box((x,.938,-.042),(.405,.497,.09),"Tela",.037,(.154,0,0))
        for s in (-1,1):
            g.cord("Crema", [(x+s*w,y,z) for w,y,z in [
                (.251,.688,-.507),(.248,.713,-.44),(.242,.715,-.154),(.234,.763,-.091),
                (.221,1.034,-.041),(.19,1.166,-.003),(.154,1.177,.011)]], .007)
            g.box((x+s*.114,1.165,.09),(.026,.104,.026),"Metal")
        for y in (.79,.856,.922,.988):
            g.box((x,y,-.089+.154*(y-.938)),(.37,.009,.008),"Azul",.003)
        g.box((x,1.241,.098),(.361,.181,.187),"Azul",.091,(.041,0,0))
        g.box((x,1.242,.023),(.29,.148,.064),"Crema",.031,(.041,0,0))
        piping = []
        for corner in range(4):
            u = .1075 if corner in (0,3) else -.1075
            v = .0185 if corner in (0,1) else -.0185
            for k in range(3):
                angle = (2*corner+k)*pi/4.
                dy = v+.072*sin(angle)
                piping.append((x+u+.073*cos(angle),1.241+dy,.098+.041*dy))
        g.cord("Miel",piping,.005,closed=True)
        g.box((x, .929,.123),(.425,.238,.057),"Tela",.027,(.142,0,0))
        g.box((x,1.035,.171),(.415,.019,.017),"Miel")
        g.box((sign*.127,.712,-.028),(.05,.057,.076),"Coral")
    # La banqueta trasera queda debajo de la línea de la luneta.
    g.box((0,.505,.954),(1.57,.175,.65),"Tinta",.056)
    g.box((0,.605,.922),(1.635,.146,.647),"Azul",.065)
    g.box((0,.851,1.22),(1.636,.493,.166),"Azul",.079,(.124,0,0))
    for s in (-1,1):
        g.box((s*.416,.665,.911),(.686,.039,.559),"Tela",.016)
        g.box((s*.416,.87,1.159),(.626,.368,.102),"Tela",.043,(.124,0,0))
        g.cord("Crema",[(s*.748,.641,.609),(s*.748,.664,.731),(s*.748,.672,1.081),
                       (s*.731,.796,1.105),(s*.709,1.036,1.151),(s*.624,1.078,1.196)],.007)
        g.box((s*.461,1.058,1.155),(.512,.025,.036),"Miel")
    g.finish("Butacas")


def _mando(g):
    g.box((0,.656,-1.052),(1.651,.498,.201),"Tinta",.042)
    g.box((0,.888,-.971),(1.726,.421,.449),"Azul",.083)
    g.loft("Tinta", [[(a,h,b) for a,b in _oval(0,-.991,w,d,.46,32)]
                    for h,w,d in [(1.01,.831,.237),(1.063,.881,.29),
                                  (1.109,.85,.259),(1.125,.765,.229)]])
    g.box((.465,.894,-.747),(.61,.208,.048),"Tela")
    g.box((.477,.962,-.716),(.194,.026,.019),"Metal")
    for s in (-1,1):
        g.cord("Miel", [(s*.166,1.025,-.733),(s*.642,1.025,-.737),(s*.774,1.022,-.755),
                         (s*.835,1.021,-.79)],.011)
        g.box((s*.723,1.067,-.737),(.148,.091,.05),"Tinta")
        for i in range(3):
            g.box((s*.723,1.047+i*.021,-.711),(.122,.006,.01),"Metal",0)
    # Instrumentos analógicos con índices y agujas a distinta altura.
    g.box((-.411,1.084,-.793),(.474,.236,.23),"Tinta",.082)
    for x, needle in [(-.32,3.53),(-.511,2.45)]:
        g.dial(x,1.096,-.682,.09,.028,"Metal",24)
        g.dial(x,1.096,-.666,.079,.014,"Tinta",24)
        for i in range(15):
            a=pi*(1.24-i*1.48/14.)
            g.box((x+.066*cos(a),1.096+.066*sin(a),-.657),(.014,.005,.003),
                  "Coral" if i>=13 else "Crema",0,(0,0,a))
        g.cord("Coral",[(x,1.096,-.653),(x+.056*cos(needle),1.096+.056*sin(needle),-.653)],.004)
        g.dial(x,1.096,-.652,.011,.011,"Metal",8)
    g.box((0,.932,-.725),(.302,.366,.088),"Metal",.024)
    g.box((0,.933,-.693),(.28,.354,.041),"Tinta",.016)
    for s in (-1,1):
        for i in range(4):
            g.box((s*.069,1.029+.015*i,-.666),(.107,.005,.016),"Tela",0)
    g.box((0,.951,-.669),(.208,.082,.017),"Azul")
    for i in range(3):
        x = (i-1)*.086
        g.dial(x,.829,-.669,.033,.051,"Metal")
        g.dial(x,.829,-.641,.026,.014,"Azul")
        g.box((x,.843,-.631),(.005,.015,.01),"Crema",0)
    # El reloj coincide con la salida del viernes.
    for x, digits in zip((-.068,-.027,.027,.068),("abged","abcdef","abgcd","abcdef")):
        for key,(u,v) in zip("abcdefg",[(0,1),(1,.5),(1,-.5),(0,-1),(-1,-.5),(-1,.5),(0,0)]):
            if key in digits:
                size = (.022,.004,.004) if u==0 else (.004,.021,.004)
                g.box((x+u*.012,.951+.026*v,-.658),size,"Verde",0)
    for h in (.941,.961):
        g.box((0,h,-.658),(.005,.005,.004),"Verde",0)
    g.box((0,.519,-.337),(.232,.217,.878),"Azul",.06)
    g.box((0,.626,-.43),(.209,.052,.394),"Tinta",.025)
    g.cord("Metal",[(0,.65,-.467),(0,.733,-.44),(0,.799,-.39)],.016,10)
    g.box((0,.806,-.383),(.079,.075,.092),"Miel",.037)
    g.box((0,.699,.028),(.218,.128,.296),"Tela",.041)
    g.finish("Tablero")

    def wheel(x,y,z=0):
        return (-.389+x,1.016+y,-.511-y*.31+z)
    g.cord("Azul",[(-.393,.945,-.803),wheel(0,0)],.062,12)
    g.cord("Tinta",[wheel(.202*cos(a*tau/36),.198*sin(a*tau/36)) for a in range(36)],.022,10,True)
    for s in (-1,1):
        g.cord("Miel",[wheel(s*.202*cos(a*.106),.198*sin(a*.106)) for a in range(-4,5)],.023,10)
        g.cord("Metal",[wheel(0,-.023),wheel(s*.134,.003),wheel(s*.186,.012)],.023,8)
        g.cord("Azul",[wheel(s*.03,-.023),wheel(s*.046,-.18)],.019,8)
    g.box(wheel(0,0,.008),(.164,.133,.067),"Azul",.031,(-.3,0,0))
    g.dial(-.389,1.016,-.455,.041,.013,"Metal")
    g.dial(-.389,1.016,-.446,.033,.009,"Coral")
    g.dial(-.389,1.01,-.44,.012,.004,"Crema",10)
    for i in range(-1,2):
        g.dial(-.389+.014*i,1.028-.005*abs(i),-.44,.005,.004,"Crema",8)
    g.finish("Volante")


def _laterales(g):
    for s, name in [(-1, "NegX"), (1, "PosX")]:
        z = -.341
        g.box((s*.903,.762,z),(.087,.691,1.014),"Azul",.042)
        g.box((s*.861,.918,z),(.055,.26,.882),"Tela",.023)
        g.box((s*.814,.812,z),(.136,.078,.669),"Miel",.035)
        g.box((s*.835,.991,z-.174),(.029,.075,.227),"Tinta")
        g.cord("Metal", [(s*.821,.977,z-.257),(s*.796,1.004,z-.244),
                         (s*.795,1.005,z-.103)],.011)
        g.box((s*.847,.587,z+.038),(.075,.106,.662),"Tinta",.031)
        g.box((s*.862,1.079,z),(.037,.019,.932),"Crema")
        g.box((s*.806,.597,z+.045),(.035,.098,.563),"Tela",.017)
        g.cord("Crema",[(s*.798,.643,z-.21),(s*.789,.644,z-.20),
                         (s*.789,.644,z+.3),(s*.798,.643,z+.312)],.004)
        g.cord("Tinta",[(s*.834,.916,-.411),(s*.772,.876,-.384),
                         (s*.76,.862,-.345),(s*.76,.862,-.227),
                         (s*.777,.832,-.193)],.019,8)
        g.box((s*.788,.853,-.533),(.049,.014,.097),"Tinta")
        g.box((s*.787,.862,-.548),(.033,.011,.044),"Metal")
        g.finish("Panel"+name)
    g.box((0,.376,.211),(1.72,.08,2.763),"Tinta",.033)
    for s in (-1,1):
        z, length = .808, 1.038
        g.box((s*.912,.764,z),(.099,.726,length),"Azul",.049)
        g.box((s*.861,.918,z),(.047,.261,length*.823),"Tela",.021)
        g.box((s*.813,.818,z),(.139,.079,length*.69),"Miel",.037)
        g.box((s*.835,.991,z-.174),(.029,.075,.227),"Tinta")
        g.cord("Metal", [(s*.821,.977,z-.257),(s*.796,1.004,z-.244),
                          (s*.795,1.005,z-.103)],.011)
        g.box((s*.847,.587,z+.038),(.075,.106,length*.64),"Tinta")
        g.box((s*.862,1.079,z),(.037,.019,length*.93),"Crema")
        g.box((s*.857,.846,1.626),(.098,.521,.638),"Azul",.048)
        g.cord("Azul",[(s*.894,1.095,.218),(s*.792,1.444,.211),(s*.696,1.666,.248)],.037,8)
        g.cord("Tinta",[(s*.781,1.429,.206),(s*.709,1.069,.178),(s*.701,.587,.158)],.021)
        g.box((s*.78,1.431,.213),(.05,.069,.066),"Metal")
    g.loft("Tela", [[(a,h,b) for a,b in _oval(0,.664,w,d,.25,36)]
                    for h,w,d in [(1.701,.56,1.009),(1.719,.646,1.019),(1.744,.636,.997)]])
    g.box((0,1.692,.442),(.197,.041,.168),"Azul")
    g.box((0,1.665,.442),(.144,.02,.09),"Crema")
    for s in (-1,1):
        g.box((s*.367,1.656,-.242),(.413,.041,.173),"Crema",.019,(.17,0,0))
        g.box((s*.261,1.692,-.283),(.052,.053,.037),"Miel")
    g.cord("Tinta",[(0,1.693,-.293),(0,1.548,-.237)],.02)
    g.box((0,1.532,-.225),(.338,.11,.052),"Tinta",.025,(.067,.141,0))
    g.box((0,1.532,-.201),(.301,.081,.018),"Metal",.008,(.067,.141,0))
    g.finish("TechoYPaneles")


def _equipaje(g):
    g.box((0,.555,1.66),(1.671,.09,.83),"Tinta",.04)
    # Guarnecido interior del portón. La patente queda del lado de afuera.
    g.box((0,.831,1.986),(1.684,.565,.099),"Azul",.045)
    g.box((0,.947,1.931),(1.438,.276,.048),"Tela",.023)
    g.box((0,1.012,1.9),(.322,.069,.024),"Tinta",.012)
    g.box((0,1.036,1.879),(.272,.022,.028),"Metal",.01)
    for side in (-1,1):
        g.box((side*.663,1.042,1.897),(.064,.029,.019),"Crema",.007)
    g.box((-.322,.762,1.643),(.738,.33,.508),"Miel",.073)
    g.box((-.322,.815,1.643),(.749,.043,.519),"Tinta",.019)
    for x in (-.536,-.116):
        g.cord("Crema",[(x,a,b) for a,b in _oval(.765,1.643,.168,.261,.38)],.017,8,True)
        g.box((x,.833,1.903),(.061,.059,.02),"Metal")
    g.cord("Tinta",[(-.414,.916,1.649),(-.414,.97,1.649),(-.397,.993,1.649),
                    (-.267,.993,1.649),(-.24,.97,1.649),(-.24,.916,1.649)],.016,8)
    g.loft("Coral", [[(a,h,b) for a,b in _oval(.416,1.657,w,d,.67)]
                  for h,w,d in [(.598,.24,.154),(.628,.296,.217),(.769,.306,.231),
                                (.882,.268,.209),(.951,.24,.121),(.963,.192,.027)]])
    for x in (.264,.57):
        g.cord("Crema",[(x,.623,1.849),(x,.744,1.878),(x,.91,1.817),
                        (x,1.029,1.683),(x,1.036,1.642),(x,.899,1.5),(x,.677,1.454)],.014,8)
    g.box((.41,.781,1.878),(.152,.105,.017),"Azul")
    g.dial(.41,.77,1.89,.024,.01,"Crema",12)
    for i in range(-1,2):
        g.dial(.41+i*.027,.803-abs(i)*.009,1.89,.011,.01,"Crema",8)
    g.finish("Equipaje")


def construir():
    grupo = _Grupo({k:_material(k) for k in COLORES})
    _asientos(grupo)
    _mando(grupo)
    _laterales(grupo)
    _equipaje(grupo)
    grupo.geo.free()
    return grupo.objects
