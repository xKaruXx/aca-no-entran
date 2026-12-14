"""Prepara el furgón de los novatos a partir de la pintura y la carrocería originales de Tripo.
blender -b --factory-startup --python-exit-code 1 -P design/vestir_furgon.py

Todas las dimensiones del taller están en metros y usan Y vertical y +Z hacia el frente.
Las operaciones de corte conservan el atlas UV, las normales y los mapas PBR del original.
"""
from math import pi, cos, sin, radians, tau
from pathlib import Path

import bpy
import bmesh
from mathutils import Matrix, Vector, Euler


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'design' / 'rusty van 3d model.glb'
DEST = ROOT / 'game/assets/models/props/furgon_novatos.glb'
TO_BLENDER = Matrix.Rotation(pi/2,4,'X')
WHEELBASE = [1.553, -1.29]
RADIUS = .382

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(SOURCE))
body = next(o for o in bpy.context.scene.objects if o.type == 'MESH')
body.name = 'Furgon'
body.data.name = 'Carroceria'
body.data.materials[0].name = 'Chapa gastada'


# Costuras del atlas original. El borde inferior recorre el guardabarros
# delantero por tramos (Z, Y). El mismo contorno guía el corte y los burletes.
THRESHOLD = [(.507, .511), (1.043, .511), (1.135, .746), (1.308, .899),
             (1.405, .927), (1.550, .927)]
DOOR_HINGE = (1.014, 1.238, 1.550)
TIRADOR = (1.060, 1.322, .659)
AGARRE = (.780, 1.120, .800)


def marker(name, at, parent=None):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.empty_display_size = .051
    obj.location = TO_BLENDER @ Vector(at)
    if parent:
        mount(obj, parent)
    return obj


def mount(obj, pivot):
    obj.parent = pivot
    obj.location -= pivot.location


def cut_doors(b):
    # Separar tanto la piel exterior como el revés de cada panel de Tripo.
    # bmesh interpola los UV de las caras seccionadas. No se reproyectan.
    for z,y in (THRESHOLD[0], THRESHOLD[-1]):
        bmesh.ops.bisect_plane(b, geom=list(b.verts)+list(b.edges)+list(b.faces),
                              plane_co=(0,y,z), plane_no=(0,0,1), dist=.000001)
    for (z,y), (z1,y1) in zip(THRESHOLD, THRESHOLD[1:]):
        normal = Vector((0,z1-z,y-y1)).normalized()
        bmesh.ops.bisect_plane(b, geom=list(b.verts)+list(b.edges)+list(b.faces),
                              plane_co=(0,y,z), plane_no=normal, dist=.000001)

    def side(f):
        x,y,z = f.calc_center_median()
        if abs(x) > .79:
            for (z0,y0), (z1,y1) in zip(THRESHOLD, THRESHOLD[1:]):
                if z0 <= z < z1 and y > y0 + (z-z0)*(y1-y0)/(z1-z0):
                    return 1 if x > 0 else -1
        return 0

    for s, suffix in [(-1, 'NegX'), (1, 'PosX')]:
        pivot = marker('Puerta'+suffix, (s*DOOR_HINGE[0], *DOOR_HINGE[1:]))
        marker('Tirador', (s*TIRADOR[0], *TIRADOR[1:]), pivot)
        marker('Agarre', (s*AGARRE[0], *AGARRE[1:]), pivot)
        skin = b.copy()
        bmesh.ops.delete(skin, geom=[f for f in skin.faces if side(f) != s], context='FACES')
        bmesh.ops.triangulate(skin, faces=[f for f in skin.faces if len(f.verts)>3])
        skin.transform(TO_BLENDER)
        data = bpy.data.meshes.new('Chapa'+suffix)
        skin.to_mesh(data)
        skin.free()
        data.materials.append(body.data.materials[0])
        obj = bpy.data.objects.new(data.name, data)
        bpy.context.collection.objects.link(obj)
        mount(obj, pivot)
        door(s, suffix, pivot)
    bmesh.ops.delete(b, geom=[f for f in b.faces if side(f)], context='FACES')


def bodywork():
    b = bmesh.new()
    b.from_mesh(body.data)
    b.transform(Matrix.Scale(4.85,4) @ TO_BLENDER.inverted() @ body.matrix_world)
    body.parent = None
    body.matrix_world = Matrix.Identity(4)

    # Despejar los dos lados de la chapa por encima del tablero.
    # Seccionar antes de retirar caras evita dientes en los pilares.
    bmesh.ops.bisect_plane(b,geom=list(b.verts)+list(b.edges)+list(b.faces),
                          plane_co=(0,1.467,0), plane_no=(0,1,0),dist=.00001)

    def cut(face):
        x,y,z = face.calc_center_median()
        x = abs(x)
        if y > 1.467:
            return True
        if x > 1.028 and 1.241 < y < 1.467 and .79 < z < 1.35:
            return True
        if x > .55 and y<.94:
            # El original tiene una segunda piel en los pasos de rueda.
            for hub in WHEELBASE:
                clearance = [(v.co.y-RADIUS)**2 + (v.co.z-hub)**2 for v in face.verts]
                if (y-RADIUS)**2+(z-hub)**2 < .437**2 or min(clearance)<.403**2:
                    return True
        return False

    bmesh.ops.delete(b,geom=[f for f in b.faces if cut(f)],context='FACES')
    # Eliminar los picos que dejó el espejo fundido en la malla antigua.
    for v in b.verts:
        x,y,z = v.co
        if 1.17 < y and .788 < z < 1.46:
            outer = 1.001 - .055*(z-.85) - .29*max(0.,y-1.315)
            if abs(x) > outer:
                v.co.x = outer if x > 0 else -outer
    cut_doors(b)
    bmesh.ops.triangulate(b,faces=[f for f in b.faces if len(f.verts)>3])
    b.transform(TO_BLENDER)
    b.to_mesh(body.data)
    b.free()
    body.data.update()


def material(name, color, roughness=.65, metal=0., transparency=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    node = m.node_tree.nodes.get('Principled BSDF')
    rgb = [((int(color[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4)]
    node.inputs['Base Color'].default_value = (*rgb,1)
    node.inputs['Roughness'].default_value = roughness
    node.inputs['Metallic'].default_value = metal
    if transparency:
        node.inputs['Alpha'].default_value = .064
        m.surface_render_method = 'BLENDED'
    return m


glass = material('Cristal','91c7ed',.43,0,True)
steel = material('Acero mate','a8a59c',.47,.56)
charcoal = material('Goma','222431',.87)
leather = material('Tapizado','584641',.86)
ink = material('Interior','131923',.93)
metal = material('Metal ennegrecido','485261',.48,.39)
paint = material('Gris pizarra','535e71',.54,.21)
rust = material('Oxido','834428',.87)
rope = material('Soga','b99769',.89)
sand = material('Chapa clara','bfb5a3',.64,.22)
brown = material('Madera','855434',.78)
fern = material('Manta','37635c',.94)
boxboard = material('Carton','a17643',.94)
belt = material('Cincha','463333',.73)
orange = material('Hebilla','ce5c35',.67)
gauge = material('Indicadores','5faca5',.33)


class Parts:
    def __init__(self):
        self.mesh = bmesh.new()
        self.mats = []

    def add(self, src, mat, p=(0,0,0), rotation=(0,0,0)):
        if mat not in self.mats:
            self.mats.append(mat)
        transform = Matrix.Translation(p) @ Euler(tuple(map(radians,rotation))).to_matrix().to_4x4()
        verts = {v:self.mesh.verts.new(transform @ v.co) for v in src.verts}
        for f in src.faces:
            face = self.mesh.faces.new([verts[v] for v in f.verts])
            face.material_index = self.mats.index(mat)
            face.smooth = True
        src.free()

    def finish(self, name, pivot=(0,0,0)):
        b = self.mesh
        b.transform(TO_BLENDER)
        bmesh.ops.recalc_face_normals(b, faces=list(b.faces))
        data = bpy.data.meshes.new(name)
        b.to_mesh(data)
        b.free()
        for m in self.mats:
            data.materials.append(m)
        obj = bpy.data.objects.new(name,data)
        bpy.context.collection.objects.link(obj)
        bpy.context.view_layer.objects.active = obj
        mod = obj.modifiers.new('Bordes','WEIGHTED_NORMAL')
        mod.weight = 64
        bpy.ops.object.modifier_apply(modifier=mod.name)
        obj.location = TO_BLENDER @ Vector(pivot)
        return obj

    def box(self, mat, p, size, radius=.012, rot=(0,0,0)):
        b = bmesh.new()
        bmesh.ops.create_cube(b,size=1.)
        b.transform(Matrix.Diagonal((*size,1.)))
        if radius:
            bmesh.ops.bevel(b,geom=list(b.edges),offset=min(min(size)*.485,radius),segments=3,affect='EDGES')
        self.add(b,mat,p,rot)

    def sweep(self, mat, rings, at=(0,0,0), rot=(0,0,0)):
        b = bmesh.new()
        profiles = [[b.verts.new(p) for p in row] for row in rings]
        for first,second in zip(profiles,profiles[1:]):
            for i in range(len(first)):
                b.faces.new((first[i-1],first[i],second[i],second[i-1]))
        b.faces.new(profiles[0])
        b.faces.new(profiles[-1][::-1])
        self.add(b,mat,at,rot)

    def rod(self, mat, line, radius, count=10):
        points = list(map(Vector,line))
        normal = (points[1]-points[0]).orthogonal()
        rings = []
        for i,p in enumerate(points):
            axis = (points[min(len(points)-1,i+1)]-points[max(0,i-1)]).normalized()
            right = axis.cross(normal).normalized()
            normal = right.cross(axis)
            rings.append([p+radius*(cos(tau*j/count)*normal+sin(tau*j/count)*right) for j in range(count)])
        self.sweep(mat,rings)

    def hub(self,mat,rings,side=1,at=(0,0,0),rot=(0,0,0),count=40):
        self.sweep(mat,[[(x*side,r*cos(tau*i/count),r*sin(tau*i/count))
                         for i in range(count)] for x,r in rings],at,rot)


def tire(p,side,name):
    wheel = Parts()
    wheel.hub(charcoal,[(-.153,.24),(-.142,.326),(-.122,.363),(-.085,.38),(-.056,RADIUS),
                        (.076,RADIUS),(.117,.366),(.134,.315),(.138,.24)],side)
    wheel.hub(ink,[(.137,.317),(.141,.309),(.14,.302),(.138,.299)],side)
    wheel.hub(charcoal,[(.14,.291),(.145,.28),(.14,.253),(.137,.229)],side)
    wheel.hub(steel,[(.136,.229),(.146,.232),(.153,.221),(.144,.213)],side)
    wheel.hub(rust,[(.143,.212),(.147,.202)],side)
    wheel.hub(sand,[(.148,.19),(.164,.157),(.158,.109)],side)
    wheel.hub(metal,[(.159,.109),(.175,.096),(.193,.071)],side)
    wheel.hub(steel,[(.19,.063),(.2,.053)],side)
    for i in range(10):
        a = pi*i/5
        wheel.hub(ink,[(.147,.029),(.166,.024)],side,(0,.161*cos(a),.161*sin(a)),count=10)
        if i%2 == 0:
            wheel.hub(steel,[(.162,.017),(.18,.015)],side,(0,.104*cos(a),.104*sin(a)),count=6)
    wheel.finish(name,p)


def door(s, suffix, pivot):
    panel, window = Parts(), Parts()
    # Envolvente de la hoja y junta de goma que sella todo su perímetro.
    # El canto se afina abajo, en el encuentro con el estribo.
    profile = [(z,y) for z,y in THRESHOLD]+[(1.55,1.467),(.507,1.467)]
    panel.sweep(metal, [[(s*x,y,z) for z,y in profile] for x in (.864,.925)])
    edge = [(s*x,y,z) for x,y,z in [
        (.929,.516,.511),(.923,.516,1.039),(.964,.748,1.132),(.97,.899,1.308),
        (.96,.927,1.405),(.966,.927,1.544),(.964,1.365,1.544),(.917,1.457,1.544),
        (.949,1.457,.511),(.986,1.343,.511),(.994,1.032,.511),(.982,.71,.511),
        (.929,.516,.511)]]
    panel.rod(charcoal,edge,.014)
    panel.sweep(paint,[[(s*.916,y,z) for x,y,z in edge[:-1]], edge[:-1]])
    # Forro interior acolchado, bolsillo, mecanismo de cierre y manivela.
    inner = [(.535,.687),(.547,.673),(1.062,.673),(1.12,.808),(1.283,.951),
             (1.283,1.347),(1.271,1.364),(.553,1.364),(.535,1.35)]
    panel.sweep(metal,[[(s*x,y,z) for z,y in inner] for x in (.818,.875)])
    panel.rod(charcoal,[(s*.82,y,z) for z,y in inner[:5]],.009,8)
    panel.box(orange,(s*.862,.592,.608),(.014,.043,.132),.006)
    panel.box(steel,(s*.862,.592,.688),(.011,.041,.013),.005)
    panel.box(steel,(s*.862,.592,.528),(.011,.041,.013),.005)
    for j in range(3):
        z = .792+j*.064
        panel.rod(charcoal,[(s*.861,.557,z),(s*.861,.605,z+.025)],.007,6)
    panel.box(ink,(s*.818,1.087,.889),(.036,.458,.695),.017)
    panel.box(leather,(s*.798,1.088,.829),(.093,.073,.365),.033)
    panel.rod(steel,[(s*.813,1.11,.698),(s*.78,1.12,.719),(s*.78,1.12,.9),
                      (s*.813,1.11,.922)],.022)
    panel.box(charcoal,(s*.801,1.251,1.116),(.039,.088,.206),.021)
    panel.rod(steel,[(s*.801,1.245,1.046),(s*.761,1.245,1.061),(s*.762,1.245,1.198)],.014)
    panel.hub(metal,[(.796,.039),(.774,.036)],s,(0,.988,1.09),count=16)
    panel.rod(steel,[(s*.774,.988,1.09),(s*.774,.923,1.163)],.012)
    panel.hub(charcoal,[(.777,.022),(.741,.021)],s,(0,.923,1.163),count=12)
    panel.box(belt,(s*.81,.825,.826),(.069,.128,.49),.029)
    panel.box(ink,(s*.806,.889,.832),(.045,.009,.425),.004)
    panel.box(charcoal,(s*.826,1.404,.935),(.114,.126,.841),.024)
    panel.box(metal,(s*.875,1.131,.505),(.05,.077,.021),.008)
    panel.box(ink,(s*.874,1.126,.491),(.027,.032,.011),.005)
    # Tirador cromado sobre la manija pintada en cada lado.
    panel.box(charcoal,(s*1.013,1.326,.663),(.043,.075,.218),.021)
    panel.rod(steel,[(s*1.022,1.323,.575),(s*1.054,1.322,.59),
                     (s*1.060,1.322,.615),(s*1.060,1.322,.728),
                     (s*1.052,1.322,.744),(s*1.022,1.323,.75)],.016)
    panel.hub(steel,[(1.001,.019),(1.022,.018)],s,(0,1.116,.589),count=12)
    panel.hub(ink,[(1.022,.009),(1.024,.009)],s,(0,1.116,.589),count=10)
    # Marco superior, cristal, deflector y espejo con su soporte. Los montantes
    # del parabrisas y del techo se quedan en la carrocería durante el giro.
    panel.box(paint,(s*.958,1.469,1.026),(.117,.068,1.035),.02)
    panel.box(charcoal,(s*.907,1.467,1.018),(.091,.063,1.018),.016)
    frame = [(s*x,y,z) for x,y,z in [
        (.963,1.477,.529),(.854,1.966,.529),(.85,1.991,.551),
        (.85,1.991,1.112),(.853,1.978,1.142),(.961,1.476,1.515)]]
    panel.rod(paint,frame,.034)
    panel.rod(charcoal,[(s*x,y,z) for x,y,z in [
        (.963,1.483,.559),(.854,1.942,.559),(.85,1.962,.577),
        (.85,1.962,1.105),(.962,1.484,1.464),(.963,1.483,.559)]],.016)
    panel.rod(metal,[(s*.965,1.461,1.092),(s*.856,1.975,1.092)],.014)
    sections = []
    for y,x,z in [(1.468,.963,1.515),(1.986,.854,1.119)]:
        sections.append([(s*(x+dx),y,zz) for dx,zz in [(-.006,.531),(.006,.531),(.006,z),(-.006,z)]])
    window.sweep(glass,sections)
    panel.rod(metal,[(s*.989,1.344,1.196),(s*1.164,1.4,1.295),(s*1.158,1.575,1.292)],.026)
    panel.box(charcoal,(s*.957,1.411,1.126),(.083,.109,.515),.027,(0,s*-3,s*10))
    panel.box(metal,(s*.979,1.357,1.148),(.09,.224,.31),.036,(0,s*-3,s*6))
    for z in (1.036,1.257):
        for y in (1.284,1.426):
            panel.hub(steel,[(1.002,.011),(1.031-.105*(y-1.284)-.043*(z-1.036),.011)],
                      s,(0,y,z),count=8)
    panel.box(charcoal,(s*1.033,1.372,1.188),(.047,.143,.119),.022)
    panel.box(charcoal,(s*1.168,1.567,1.291),(.229,.214,.149),.052,(0,s*16,0))
    panel.box(steel,(s*1.158,1.571,1.224),(.196,.18,.028),.012,(0,s*16,0))
    for y in (.992,1.395):
        panel.box(metal,(s*.981,y,1.51),(.079,.07,.083),.013)
    mount(panel.finish('Panel'+suffix),pivot)
    mount(window.finish('Vidrio'+suffix),pivot)


def door_frame(cab, s):
    # El escalón y las guías de asiento quedan visibles al abrir.
    cab.box(ink,(s*.517,.556,.95),(.563,.195,1.065),.042)
    cab.box(metal,(s*.47,.775,.815),(.517,.287,.56),.05)
    for x in (.208,.611):
        cab.box(charcoal,(s*x,.878,.827),(.062,.084,.657),.015)
    cab.box(metal,(s*.789,.491,.769),(.301,.046,.569),.012)
    for i in range(3):
        cab.box(ink,(s*(.746+.069*i),.517,.767),(.032,.011,.489),.005)
    cab.box(metal,(s*.838,.97,.454),(.169,.993,.102),.018)
    cab.rod(steel,[(s*.895,1.143,.488),(s*.895,1.143,.523),
                   (s*.895,1.102,.523),(s*.895,1.102,.488)],.008,8)
    # Labio interior del guardabarros y alojamiento de los pies.
    cab.sweep(charcoal,[[(s*x,y-.016,z),(s*x,y-.111,z),(s*(x-.17),y-.111,z),
                         (s*(x-.17),y-.016,z)] for x,(z,y) in
                        zip((.903,.944,.963,.957,.953),THRESHOLD[1:])])
    cab.box(charcoal,(s*.814,1.705,.462),(.122,.599,.078),.031,(0,0,s*9))
    cab.box(metal,(s*.849,1.11,1.631),(.175,.735,.171),.021)
    cab.rod(charcoal,[(s*.826,y,z) for z,y in [(.492,1.453),*THRESHOLD,(1.56,1.459)]],.027)
    for y in (.992,1.395):
        cab.box(metal,(s*.973,y,1.59),(.095,.089,.087),.013)
        cab.rod(steel,[(s*1.014,y-.053,1.55),(s*1.014,y+.053,1.55)],.018)
    cab.box(paint,(s*.963,1.468,1.601),(.104,.068,.105),.017)


def cockpit(cab):
    # Butacas en dos cuerpos, cabezales en guías de metal y cinturones con hebilla.
    for s in (-1,1):
        x = s*.418
        cab.box(leather,(x,.968,.803),(.649,.225,.663),.089)
        cab.box(leather,(x,1.324,.507),(.624,.689,.21),.083,(-6,0,0))
        cab.box(belt,(x,1.332,.401),(.459,.487,.031),.015,(-6,0,0))
        cab.box(leather,(x,1.783,.455),(.371,.199,.156),.071)
        for dx in [-.104,.104]:
            cab.rod(steel,[(x+dx,1.617,.472),(x+dx,1.741,.456)],.014)
        for j in range(4):
            cab.rod(belt,[(x-.2,1.233+j*.081,.619-j*.008),(x+.203,1.233+j*.081,.619-j*.008)],.006)
        cab.box(charcoal,(x-s*.328,1.063,.696),(.052,.169,.059))
        cab.box(orange,(x-s*.328,1.15,.696),(.051,.024,.063))
        door_frame(cab, s)
        cab.box(metal,(s*.796,1.939,.392),(.062,.097,.076))
        cab.box(ink,(s*.788,1.407,.38),(.035,1.028,.071))
    cab.box(ink,(0,.648,1.017),(1.417,.114,.804),.033)
    cab.box(charcoal,(0,.939,1.485),(1.639,.62,.128),.043,(-6,0,0))
    cab.box(charcoal,(0,1.316,1.561),(1.691,.282,.444),.079)
    cab.box(metal,(0,1.441,1.57),(1.701,.065,.451),.031)
    for x in (-.512,.479):
        cab.box(ink,(x,1.468,1.568),(.336,.016,.107))
        for j in range(8):
            cab.box(metal,(x-.14+j*.04,1.479,1.564),(.008,.012,.093),.003)
    cab.box(ink,(0,1.285,1.323),(.302,.187,.108))
    cab.box(gauge,(0,1.335,1.266),(.211,.028,.012),.004)
    for j in range(16):
        cab.box(ink,(.012*j-.09,1.331,1.258),(.003,.012 if j%4==0 else .006,.003),0)
    cab.box(orange,(.033,1.336,1.256),(.005,.023,.004),0)
    # Relojes de aguja bajo la visera y asa de la guantera.
    cab.box(ink,(.416,1.426,1.38),(.482,.221,.163),.047)
    for x,angle in [(.324,.68),(.514,2.47)]:
        def arc(a,r,z):
            return (x+r*cos(a),1.425+r*sin(a),z)
        cab.rod(steel,[arc(0,0,1.309),arc(0,0,1.291)],.084,32)
        cab.rod(charcoal,[arc(0,0,1.295),arc(0,0,1.288)],.077,32)
        for j in range(13):
            a=tau*(.625-j/16.)
            cab.rod(gauge if j<11 else orange,[arc(a,.055,1.285),arc(a,.069,1.285)],.0026,5)
        cab.rod(orange,[arc(angle,-.016,1.28),arc(angle,.061,1.28)],.0035,6)
        cab.rod(metal,[arc(0,0,1.287),arc(0,0,1.273)],.013)
    cab.box(metal,(-.476,1.308,1.336),(.536,.176,.034),.016)
    cab.box(ink,(-.476,1.351,1.312),(.138,.039,.022),.009)
    cab.box(steel,(-.476,1.363,1.296),(.124,.012,.015),.005)
    for j in [-1,0,1]:
        cab.rod(metal,[(j*.077,1.266,1.244),(j*.077,1.266,1.282)],.027)
    cab.rod(charcoal,[(0,.68,1.16),(0,.987,1.14),(.05,1.104,.961)],.027)
    cab.hub(leather,[(-.055,.024),(0,.05),(.043,.039),(.057,.017)],at=(.05,1.112,.96),rot=(0,0,90),count=14)

    # Aro de radio de 19 cm. Las dos manos del conductor se calculan sobre este círculo.
    def wheel_pt(i, r=.19):
        a = tau*i/48
        return (.418+r*cos(a),1.455+r*sin(a)*.942,1.185+r*sin(a)*.336)
    cab.rod(metal,[(.418,1.31,1.472),(.418,1.456,1.186)],.066)
    cab.rod(ink,[wheel_pt(i) for i in range(49)],.026)
    cab.rod(charcoal,[wheel_pt(i,.166) for i in range(49)],.006)
    for i in [1,23,36]:
        cab.rod(charcoal,[wheel_pt(i,0.),wheel_pt(i,.189)],.021)
    cab.box(charcoal,(.418,1.451,1.18),(.245,.101,.089),.039,(19,0,0))
    cab.box(steel,(.418,1.452,1.134),(.082,.046,.019),.009,(19,0,0))
    cab.rod(metal,[(.384,1.411,1.242),(.21,1.392,1.301)],.012)
    cab.box(charcoal,(.2,1.392,1.301),(.089,.037,.04),.014)

    # Espejo central y los dos dados de la ilustración colgando en la cabina.
    cab.rod(metal,[(0,2.112,1.241),(0,2.004,1.187)],.012)
    cab.box(charcoal,(0,2.011,1.178),(.236,.074,.06),.026,(9,0,0))
    cab.box(steel,(0,2.013,1.15),(.212,.054,.012),.005,(9,0,0))
    for s in [-1,1]:
        x = s*.031
        y = 1.898+.017*s
        cab.rod(belt,[(0,2.016,1.196),(x,y,1.192)],.003)
        cab.box(sand,(x,y,1.192),(.049,.049,.049),.007,(0,s*9,s*20))
        for j in (-1,0,1):
            if s<0 and not j:
                continue
            cab.rod(ink,[(x+j*.011,y+j*.012,1.213),(x+j*.011,y+j*.012,1.219)],.0042,7)


def compartment(cab):
    # Guarnecidos bajos, suelo de listones, cortina enrollada y carga atada.
    cab.box(ink,(0,.643,-.766),(1.81,.102,2.898),.037)
    for j in range(9):
        cab.box(brown,((j-4)*.197,.708,-.772),(.189,.044,2.776))
    for s in [-1,1]:
        cab.box(metal,(s*.865,1.098,-.865),(.113,.718,2.509),.035)
        cab.box(ink,(s*.748,.781,-1.312),(.264,.341,.931),.067)
        for j in range(4):
            cab.box(paint,(s*.809,1.176,.089-j*.66),(.032,.483,.566),.015)
        cab.box(metal,(s*.414,1.146,-2.175),(.816,.619,.136),.05)
        cab.box(ink,(s*.414,1.155,-2.099),(.627,.368,.034))
        cab.rod(steel,[(s*.131,1.332,-2.115),(s*.131,1.332,-2.069),(s*.27,1.332,-2.069)],.018)
    cab.box(ink,(0,2.1,-.446),(1.658,.122,3.316),.05)
    for z in [-1.76,-.79,.24,1.092]:
        cab.box(metal,(0,2.034,z),(1.628,.088,.047))
    for j,(x,y,z,w,h,d) in enumerate([(-.31,.978,-1.37,.593,.482,.669),(.302,1.007,-1.436,.586,.556,.69),
                                      (.244,1.491,-1.472,.453,.412,.638),(-.286,1.385,-1.39,.502,.331,.582)]):
        cab.box(boxboard if j!=2 else brown,(x,y,z),(w,h,d),.017)
        cab.box(rope,(x,y,z),(.071,h+.009,d+.01),.003)
        cab.box(sand,(x+.123,y+.035,z+d*.5),(.138,.109,.01),.004)
    for j in [-1,1]:
        x=j*.422
        cab.rod(belt,[(x,.694,-1.981),(x,1.583,-1.781),(x,1.721,-1.14),(x,.718,-.989)],.023)
    for i in range(4):
        cab.box(fern if i%2==0 else belt,(-.354,.81+i*.164,-.504),(.693,.17,.786),.079)
    cab.hub(fern,[(-.68,.129),(-.648,.142),(.64,.142),(.68,.124)],at=(.05,2.,-.078))
    for x in [-.411,.451]:
        cab.hub(belt,[(-.047,.148),(.047,.148)],at=(x,2.,-.078),count=16)


def glazing(cab,windows):
    # Paneles laterales y puertas traseras inclinados igual que las superficies de Tripo.
    for s in [-1,1]:
        for y,x,end in [(1.473,.971,.505),(2.038,.839,1.369)]:
            cab.box(paint,(s*x,y,(end-2.19)/2),(.105,.066,end+2.19),.021)
            cab.rod(charcoal,[(s*x,y,-2.101),(s*x,y,end)],.036)
        for j,z in enumerate([.406,-.778,-1.976]):
            cab.box(paint,(s*.896,1.761,z),(.116,.684,.141 if j<2 else .226),.048,(0,0,s*11))
            cab.rod(charcoal,[(s*.973,1.459,z+.076),(s*.85,2.057,z+.076)],.023)
            cab.rod(charcoal,[(s*.973,1.459,z-.076),(s*.85,2.057,z-.076)],.023)
        for low,high in [(-1.996,-.81),(-.768,.411)]:
            sections = []
            for y,x,z in [(1.463,.965,high),(2.061,.839,min(high,1.251))]:
                sections.append([(s*(x+dx),y,zz) for dx,zz in [(-.006,low),(.006,low),(.006,z),(-.006,z)]])
            windows.sweep(glass,sections)
        cab.rod(steel,[(s*.972,1.472,-.185),(s*.852,2.048,-.185)],.019)
        # Reja de la ventanilla de carga.
        for i in range(9):
            z=-1.824+i*.113
            cab.rod(metal,[(s*.986,1.475,z),(s*.867,2.028,z)],.008,6)
        for i in range(5):
            y=1.541+i*.101
            x=.975-i*.022
            cab.rod(metal,[(s*x,y,-1.944),(s*x,y,-.842)],.009,6)
        cab.rod(paint,[(s*.939,1.461,1.649),(s*.819,2.046,1.214)],.079)
        cab.rod(charcoal,[(s*.873,1.476,1.698),(s*.771,2.056,1.282)],.041)
        cab.rod(charcoal,[(s*.938,1.464,1.604),(s*.829,2.053,1.167)],.031)
        # Montantes de las dos puertas de atrás.
        cab.box(paint,(s*.792,1.757,-2.096),(.217,.644,.245),.063,(15,0,s*9))
        cab.rod(charcoal,[(s*.738,1.459,-2.286),(s*.711,2.053,-2.148)],.034)
        sections = []
        for y,z in [(1.465,-2.273),(2.049,-2.115)]:
            sections.append([(s*x,y,z+dz) for x,dz in [(0.,0.),(.77,0.),(.77,.014),(0.,.014)]])
        windows.sweep(glass,sections)
    for y,z in [(1.464,-2.256),(2.043,-2.125)]:
        cab.box(paint,(0,y,z),(1.712,.112,.155),.045)
        cab.rod(charcoal,[(-.766,y,-.067+z),(.766,y,-.067+z)],.028)
    cab.box(paint,(0,1.756,-2.201),(.134,.658,.135),.043,(15,0,0))
    cab.box(charcoal,(0,1.762,-2.266),(.014,.627,.014),.005,(15,0,0))


def wheel_arch(cab):
    # Paso de rueda interior sin salientes sobre los neumáticos.
    for side in [-1,1]:
        for z in WHEELBASE:
            # Cerrar el hueco por detrás del neumático sin invadir el piso.
            cab.box(ink,(side*.581,.566,z),(.159,.633,.95),.062)
            profiles=[]
            for i in range(33):
                a = -0.23+(pi+.46)*i/32
                profiles.append([(side*x,RADIUS+r*sin(a),z+r*cos(a)) for x,r in [
                    (.513,.411),(.961,.411),(.992,.448),(.978,.469),(.517,.528)]])
            cab.sweep(ink,profiles)
            path=[(side*.993,RADIUS+.455*sin(i*pi/24),z+.461*cos(i*pi/24)) for i in range(25)]
            cab.rod(metal,path,.017,8)


def text(parts, label, position, size, rotation):
    curve = bpy.data.curves.new('Tipo', 'FONT')
    curve.body = label
    curve.align_x = curve.align_y = 'CENTER'
    curve.size = size
    curve.extrude = .002
    curve.offset = .0008
    curve.resolution_u = 3
    tmp = bpy.data.objects.new('Patente',curve)
    bpy.context.collection.objects.link(tmp)
    bpy.context.view_layer.update()
    mesh = bmesh.new()
    mesh.from_mesh(tmp.to_mesh())
    bmesh.ops.remove_doubles(mesh,verts=list(mesh.verts),dist=.00001)
    parts.add(mesh,ink,position,rotation)
    tmp.to_mesh_clear()
    bpy.data.objects.remove(tmp,do_unlink=True)
    bpy.data.curves.remove(curve)


def details():
    trim = Parts()
    # Señales, burletes de las hojas traseras y patente torcida de la ficha de arte.
    trim.rod(charcoal,[(0,.651,-2.34),(0,1.02,-2.343),(0,1.455,-2.319)],.011)
    trim.box(metal,(0,1.138,-2.373),(.223,.123,.081),.031)
    trim.rod(steel,[(.153,1.133,-2.364),(.152,1.14,-2.433),(.006,1.139,-2.433)],.017)
    trim.box(ink,(.394,.861,-2.351),(.597,.228,.084),.025,(0,0,8))
    trim.box(sand,(.394,.861,-2.393),(.554,.193,.014),.007,(0,0,8))
    text(trim,'XWZ 404',(.394,.861,-2.407),.115,(0,180,8))
    for s in [-1,1]:
        trim.box(steel,(s*.709,1.335,-2.296),(.072,.116,.053),.01)
        trim.box(steel,(s*.709,.806,-2.304),(.072,.105,.062),.012)
        # Ribetes de óptica y pequeñas nervaduras de la lente. Sin emisión en el apagón.
        x = s*.758
        lamp = [(x+s*dx,y,2.296-.121*dx) for dx,y in
                [(-.115,1.139),(.115,1.139),(.14,1.122),(.14,.962),(.116,.937),
                 (-.115,.937),(-.143,.955),(-.143,1.12),(-.115,1.139)]]
        trim.rod(steel,lamp,.009,8)
        for j in range(-2,3):
            dx = .045*j
            trim.rod(metal,[(x+s*dx,.966,2.297-.121*dx),(x+s*dx,1.115,2.297-.121*dx)],.003,6)
    trim.rod(steel,[(-.55,1.156,2.332),(0,1.155,2.37),(.55,1.156,2.332)],.009,8)
    trim.box(metal,(0,.603,2.409),(.481,.163,.045),.017)
    for s in [-1,1]:
        trim.rod(steel,[(s*.205,.61,2.427),(s*.205,.61,2.438)],.012,8)
    trim.finish('Molduras')


def cabin():
    cab = Parts()
    windows = Parts()
    cockpit(cab)
    compartment(cab)
    glazing(cab,windows)
    wheel_arch(cab)
    # Cristal curvo y junta de goma, ambos contorneados con los mismos arcos.
    glass_sections = []
    top, bottom = [],[]
    for i in range(25):
        u = i/12-1.
        lower = (u*.89,1.464,1.83-.132*u*u)
        upper = (u*.788,2.055,1.357-.081*u*u)
        top.append(upper)
        bottom.append(lower)
        glass_sections.append([lower,upper,(upper[0],upper[1],upper[2]-.008),(lower[0],lower[1],lower[2]-.008)])
    windows.sweep(glass,glass_sections)
    cab.rod(charcoal,top,.03)
    cab.rod(charcoal,bottom,.034)
    for x in (-.394,.394):
        cab.rod(ink,[(x-.254,1.512,1.815-.169*(x-.254)**2),(x,1.537,1.816-.169*x*x),
                     (x+.254,1.509,1.823-.169*(x+.254)**2)],.013)
    cab.finish('Cabina')
    windows.finish('Parabrisas')


def cargo():
    rack = Parts()
    rack.box(paint,(0,2.113,-.418),(1.754,.204,3.491),.098)
    rack.box(metal,(0,2.071,-.422),(1.786,.053,3.522),.024)
    for y in [2.219,2.298]:
        for s in [-1,1]:
            rack.rod(metal,[(s*.805,y,-2.12),(s*.805,y,.865)],.021)
    for z in [-2.094,-1.38,-.64,.09,.82]:
        rack.rod(metal,[(-.809,2.313,z),(-.809,2.256,z),(.809,2.256,z),(.809,2.313,z)],.026)
        for s in [-1,1]:
            rack.box(steel,(s*.808,2.198,z),(.096,.046,.117))
            rack.box(rust,(s*.816,2.243,z),(.019,.11,.044))
    for s in (-1,1):
        rack.box(steel,(-.381+s*.22,2.419,-.738),(.064,.114,3.392),.011,(-2,0,0))
        rack.box(metal,(-.381+s*.22,2.418,-.739),(.071,.043,3.376),.007,(-2,0,0))
    for j in range(11):
        z = -2.308+j*.313
        rack.rod(steel,[(-.601,2.42+.0349*(z+.738),z),(-.16,2.42+.0349*(z+.738),z)],.023)
    rack.hub(charcoal,[(-.136,.285),(-.111,.35),(-.083,.371),(.094,.371),(.129,.325),(.143,.225)],
             at=(.378,2.414,-1.486),rot=(0,0,90))
    rack.hub(steel,[(.142,.205),(.156,.211),(.17,.193)],at=(.378,2.414,-1.486),rot=(0,0,90))
    for z in [-1.546,-1.481,-1.409]:
        rack.rod(rope,[(.012,2.249,z),(.064,2.503,z),(.36,2.615,z),(.694,2.54,z),(.808,2.277,z)],.017)
    for j in range(4):
        rack.rod(rope,[(.364+.297*cos(i*pi/17),2.317+j*.044,-.31+.365*sin(i*pi/17))
                       for i in range(35)],.024)
    for z in [-1.914,.64]:
        for j in range(3):
            t = z+.03*j
            y = 2.495+.0349*(t+.738)
            rack.rod(rope,[(-.814,2.207,t),(-.627,y,t),(-.125,y,t),(-.027,2.236,t)],.013)
    rack.finish('Portaequipajes')


bodywork()
details()
cabin()
cargo()
for side in [-1,1]:
    for i,z in enumerate(WHEELBASE):
        tire((side*.824,RADIUS,z),side,'Rueda'+('D' if i==0 else 'T')+('I' if side<0 else 'D'))
bpy.ops.export_scene.gltf(filepath=str(DEST), export_format='GLB', export_yup=True,
                          export_animations=False, export_materials='EXPORT',export_tangents=True)
