"""Balde de juguete de ¡Acá no entran! Blender 5.2 en modo background.

Las mallas comparten los ejes del vano en Godot (Y vertical, Z hacia el living).
El cuerpo gira alrededor del origen. El arco, el carro y el riel quedan aparte.
"""
from math import cos, pi, sin, tau
from pathlib import Path

import bpy
import bmesh
from mathutils import Matrix, Vector

DEST = Path(__file__).resolve().parents[1] / "game/assets/models/props/balde.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)


def enamel(name, rgb, rough=.34):
    mat = bpy.data.materials.new(name)
    channels = (int(rgb[i:i+2], 16)/255 for i in (0, 2, 4))
    mat.diffuse_color = [((s+.055)/1.055)**2.4 for s in channels] + [1.]
    mat.roughness = rough
    mat.use_nodes = True
    shader = mat.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = mat.diffuse_color
    shader.inputs["Roughness"].default_value = rough
    mat.use_backface_culling = True
    return mat


lagoon = enamel("Laguna", "149fae")
mint = enamel("Menta", "52e4d2", .27)
sea = enamel("Mar", "246da2")
navy = enamel("Profundo", "1c365e", .41)
lemon = enamel("Limon", "ffbf22", .3)
vanilla = enamel("Vainilla", "fff2ca")
orange = enamel("Mandarina", "ff7621")
coral = enamel("Coralino", "ef493d")
sky = enamel("Espuma", "97ecfa")
wood = enamel("Miel", "ca8047", .58)
rim = enamel("Arce", "eab46c", .55)
edge = enamel("Canela", "864531", .58)


class Toy:
    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.palette = []

    def add(self, piece, tone):
        if tone not in self.palette:
            self.palette.append(tone)
        index = self.palette.index(tone)
        verts = {v: self.bm.verts.new(v.co) for v in piece.verts}
        for f in piece.faces:
            face = self.bm.faces.new([verts[v] for v in f.verts])
            face.material_index = index
            face.smooth = True
        piece.free()

    def skin(self, rings, tone, closed=False):
        b = bmesh.new()
        loops = [[b.verts.new(p) for p in ring] for ring in rings]
        for a, c in zip(loops, loops[1:]+(loops[:1] if closed else [])):
            for i in range(len(a)):
                b.faces.new((a[i-1], a[i], c[i], c[i-1]))
        if not closed:
            b.faces.new(loops[0][::-1])
            b.faces.new(loops[-1])
        self.add(b, tone)

    def lathe(self, profile, tone, count=56, closed=False):
        self.skin([[(r*cos(i*tau/count), y, r*sin(i*tau/count))
                    for i in range(count)] for y, r in profile], tone, closed)

    def round_box(self, p, size, radius, tone):
        b = bmesh.new()
        bmesh.ops.create_cube(b, size=1.)
        b.transform(Matrix.Diagonal((*size, 1.)))
        bmesh.ops.bevel(b, geom=list(b.edges), offset=radius, segments=4, profile=.54, affect='EDGES')
        b.transform(Matrix.Translation(p))
        self.add(b, tone)

    def oval(self, p, size, tone, rot=0., wrap=False, count=16):
        b = bmesh.new()
        bmesh.ops.create_uvsphere(b, u_segments=count, v_segments=max(6, count//2), radius=1.)
        b.transform(Matrix.Translation(p) @ Matrix.Rotation(rot, 4, 'Z') @ Matrix.Diagonal((*size, 1.)))
        if wrap:
            for v in b.verts:
                v.co = print_on_wall(*v.co)
        self.add(b, tone)

    def cord(self, points, r, tone, n=10, loop=False):
        path = list(map(Vector, points))
        rings = []
        normal = None
        for i, p in enumerate(path):
            delta = (path[(i+1) % len(path)]-path[i-1] if loop else
                     path[min(len(path)-1, i+1)]-path[max(0, i-1)])
            axis = delta.normalized()
            if normal is None:
                normal = axis.orthogonal()
            second = axis.cross(normal).normalized()
            normal = second.cross(axis)
            radius = r[i] if isinstance(r, list) else r
            rings.append([p+(normal*cos(tau*j/n)+second*sin(tau*j/n))*radius for j in range(n)])
        self.skin(rings, tone, loop)

    def finish(self):
        self.bm.transform(Matrix.Rotation(pi/2, 4, 'X'))
        bmesh.ops.recalc_face_normals(self.bm, faces=list(self.bm.faces))
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        for mat in self.palette:
            mesh.materials.append(mat)
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        bpy.context.view_layer.objects.active = obj
        obj.modifiers.new("Normales suaves", "WEIGHTED_NORMAL").weight = 52
        bpy.ops.object.modifier_apply(modifier="Normales suaves")
        mesh.calc_loop_triangles()
        print(self.name, len(mesh.loop_triangles), "triángulos")


def print_on_wall(x, y, z):
    # La gráfica respeta la conicidad. Los relieves asoman sólo unos milímetros.
    radius = .211 + y*.115 + z
    return (radius*sin(x/.211), y, radius*cos(x/.211))


def hoop(bucket, y, radius, width, paint, waves=0.):
    points = [(radius*sin(i*tau/72), y+waves*sin(i*tau*7/72), radius*cos(i*tau/72))
              for i in range(72)]
    bucket.cord(points, width, paint, 8, True)


def tub():
    t = Toy("Cubo")
    # El perfil continúa por el interior hasta el fondo para el plano del vuelco.
    t.lathe([(-.212,.141),(-.212,.171),(-.208,.181),(-.201,.186),(-.179,.190),
             (-.118,.1974),(.000,.211),(.158,.229),(.177,.232),(.193,.234),
             (.213,.233),(.217,.222),(.212,.214),(.186,.212),(.008,.194),
             (-.155,.173),(-.177,.168),(-.186,.159),(-.188,.138)], lagoon)
    t.lathe([(-.224,.162),(-.224,.178),(-.220,.188),(-.212,.193),(-.192,.195),
             (-.186,.192),(-.185,.185),(-.207,.161)], sea, closed=True)
    hoop(t, -.188, .19, .006, mint)
    t.lathe([(.17,.227),(.172,.238),(.18,.245),(.187,.246),(.193,.242),
             (.194,.227)], sea, closed=True)
    t.lathe([(.189,.222),(.19,.241),(.194,.249),(.204,.253),(.217,.25),
             (.225,.239),(.225,.224),(.22,.215),(.209,.211),(.2,.213)], lemon, closed=True)
    hoop(t, .193, .245, .0047, orange)
    hoop(t, .218, .244, .0034, vanilla)
    hoop(t, .15, .229, .005, mint)
    # Espuma ondulada bajo el patito.
    for y, r, mat in [(-.132,.011,sea),(-.117,.0065,sky),(-.151,.004,mint)]:
        points = [print_on_wall(i*tau*.211/96, y+.012*sin(tau*7*i/96), .0001)
                  for i in range(96)]
        t.cord(points,r,mat,7,True)
    for sign in [-1, 1]:
        t.oval((sign*.226,0.,0.),(.026,.066,.062), sea)
        for dx, y, radius in [(.156,.067,.025),(.188,.105,.011),(.208,.039,.012),(.162,-.064,.012)]:
            x = dx*sign
            t.oval((x,y,.001),(radius,radius,.0026),sky,wrap=True)
            t.oval((x+.002,y-.001,.003),(.72*radius,.72*radius,.0015),lagoon,wrap=True)
            t.oval((x-.24*radius,y+.38*radius,.005),(.22*radius,.19*radius,.001),vanilla,wrap=True,count=10)
    # Patito en bajorrelieve, con copete y reflejo en el ojo.
    t.oval((.083,-.012,.002),(.055,.024,.0045),lemon,.72,True)
    t.oval((.011,-.039,.003),(.107,.061,.006),lemon,.07,True,28)
    t.oval((-.047,.032,.006),(.069,.071,.007),lemon,-.12,True,26)
    t.oval((-.028,.1,.004),(.032,.011,.003),lemon,.5,True)
    t.oval((-.113,.014,.012),(.038,.016,.0036),orange,-.24,True)
    t.oval((-.119,.025,.014),(.037,.013,.004),coral,.11,True)
    t.oval((-.073,.05,.013),(.012,.015,.0035),navy,wrap=True)
    t.oval((-.076,.055,.017),(.0039,.0046,.0012),vanilla,wrap=True,count=10)
    t.oval((-.051,.022,.013),(.017,.009,.003),orange,wrap=True)
    t.oval((.027,-.042,.010),(.052,.03,.004),orange,.25,True)
    t.oval((.031,-.034,.013),(.051,.027,.004),lemon,.27,True)
    t.oval((.005,-.03,.018),(.017,.005,.0015),vanilla,.30,True)
    t.oval((-.022,.074,.013),(.021,.005,.002),vanilla,-.52,True)
    # Una flor simple en la base aparece sólo durante la vuelta.
    for i in range(5):
        a = i*tau/5
        t.oval((.061*sin(a),-.213,.061*cos(a)),(.031,.003,.031),mint,count=12)
    t.oval((0.,-.214,0.),(.041,.005,.041),lemon,count=18)
    t.finish()


def cradle():
    c = Toy("Cuna")
    arch = [(.283*cos(j*pi/36),.182+.173*sin(j*pi/36),-.009) for j in range(37)]
    path = [(.273,0.,-.009),(.281,.098,-.009)] + arch + [(-.281,.098,-.009),(-.273,0.,-.009)]
    c.cord(path,.019,coral,12)
    c.cord(arch[13:24],.026,lemon,14)
    for sign in (-1,1):
        c.oval((sign*.253,0.,0.),(.026,.05,.049),orange)
        c.oval((sign*.275,0.,0.),(.019,.038,.038),lemon)
        c.oval((sign*.289,0.,0.),(.013,.021,.021),vanilla)
        c.oval((sign*arch[13][0],arch[13][1],-.009),(.026,.026,.026),navy)
    c.round_box((0.,.377,-.022),(.088,.068,.11),.022,sea)
    c.oval((0.,.377,.036),(.034,.034,.014),mint)
    c.oval((0.,.377,.047),(.014,.014,.006),vanilla)
    c.finish()


def backing(r):
    # El travesaño se lee contra el cielo del escenario sin techo. Dos pies
    # abrazan las esquinas del marco y los extremos descansan sobre los azulejos.
    r.round_box((-.071,.361,-.343),(2.81,.155,.106),.03,wood)
    r.round_box((-.071,.431,-.343),(2.855,.056,.136),.024,rim)
    r.round_box((-.071,.288,-.342),(2.795,.048,.122),.021,edge)
    for x, bottom in [(-1.38,.043),(-.775,-.18),(.775,-.18),(1.24,.043)]:
        r.round_box((x,(bottom+.34)/2,-.342),(.126,.34-bottom,.104),.023,wood)
        r.round_box((x,bottom+.026,-.324),(.179,.085,.16),.024,edge)
        r.round_box((x,bottom+.065,-.318),(.19,.04,.176),.016,rim)
        r.oval((x,bottom+.027,-.244),(.017,.017,.009),lemon,count=12)
    for sign in (-1,1):
        x = sign*.775
        for side in (-1,1):
            r.cord([(x,.069,-.34),(x+.225*side,.297,-.34)],.043,wood,8)
        r.round_box((x,.294,-.288),(.15,.132,.069),.03,edge)
        r.oval((x,.292,-.25),(.044,.044,.015),rim)
        r.oval((x,.292,-.24),(.021,.021,.013),lemon)

    # El cordón de color crema se continúa en el tirador de Godot.
    z = -.215
    curve = [(0.,.427,z),(.13,.389,z),(1.14,.389,z)]
    curve += [(1.14+.1*sin(i*pi/16),.289+.1*cos(i*pi/16),z) for i in range(1,9)]
    r.cord(curve+[(1.24,.127,z)],.011,vanilla)
    r.round_box((1.15,.322,-.283),(.213,.168,.104),.039,sea)
    r.oval((1.15,.306,-.203),(.081,.081,.036),lemon)
    r.oval((1.15,.306,-.169),(.058,.058,.024),coral)
    r.oval((1.15,.306,-.15),(.023,.023,.013),vanilla,count=12)
    r.round_box((1.24,.136,-.244),(.087,.072,.097),.021,sea)
    r.round_box((1.24,.136,-.191),(.101,.044,.035),.016,mint)
    for x in (.25,.76):
        r.round_box((x,.39,-.256),(.069,.08,.128),.022,sea)
        r.oval((x,.39,-.19),(.018,.019,.01),lemon,count=12)


def rail():
    r = Toy("Guia")
    backing(r)
    r.round_box((-.69,.427,-.036),(1.566,.075,.088),.031,sea)
    r.round_box((-.69,.433,.008),(1.514,.024,.019),.008,mint)
    for x in [-1.38,0.]:
        r.round_box((x,.427,-.196),(.105,.075,.356),.028,navy)
        r.round_box((x,.427,-.359),(.16,.159,.068),.03,sea)
        r.oval((x,.429,.014),(.06,.058,.032),lemon)
        r.oval((x,.43,.041),(.035,.034,.013),coral)
        r.oval((x-.009,.443,.053),(.01,.008,.003),vanilla)
    for j in range(5):
        r.oval((-.69+.18*(j-2),.434,.02),(.015,.015,.007),vanilla if j%2 else lemon,count=12)
    r.finish()


tub()
cradle()
rail()
bpy.ops.export_scene.gltf(filepath=str(DEST), export_format='GLB', export_yup=True,
                          export_animations=False, export_cameras=False)
