"""Acabado y cabina del familiar de Tripo.
blender -b --factory-startup --python-exit-code 1 -P design/vestir_familiar.py
"""
import math
import sys
from collections import defaultdict
from pathlib import Path

import bpy
import bmesh
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[1]
INPUT = ROOT/'design'/'auto_familia (1).glb'
OUTPUT = ROOT/'game/assets/models/props/auto_familia.glb'
LENGTH = 4.45


def to_blender(p):
    # Tripo usa Y vertical y el frente hacia +Z. En el plano se ve la luneta.
    x,y,z = p[:3]
    return Vector((-x,z,y-.006+.0195*z))*LENGTH


def shader(name, rgb, rough=.4, metal=.0, alpha=1.):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bs = m.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Base Color'].default_value = [((value/255+.055)/1.055)**2.4 for value in rgb]+[1.]
    bs.inputs['Roughness'].default_value = rough
    bs.inputs['Metallic'].default_value = metal
    bs.inputs['Alpha'].default_value = alpha
    if alpha < 1.:
        m.surface_render_method = 'BLENDED'
        bs.inputs['IOR'].default_value = 1.47
    return m


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(INPUT),merge_vertices=True,import_shading='NORMALS')
source = next(o for o in bpy.context.scene.objects if o.type=='MESH')
main = source.data.materials[0]
main.name = 'Laca granate'
main.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value = .32
main.node_tree.nodes.get('Principled BSDF').inputs['Metallic'].default_value = .16
rubber = shader('Burlete',(23,25,32),.62)
trim = shader('Bisel',(65,76,87),.33,.4)
glass = shader('Cristal',(104,157,190),.135,.078,.14)
lamp = shader('Piloto',(209,29,34),.23,.25)
fog = shader('Lente',(215,229,229),.21,.29)
wheel_mat = main.copy()
wheel_mat.name = 'Neumatico y llanta'
wheel_mat.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value = .62


class Part:
    def __init__(self):
        self.verts, self.indices, self.faces, self.materials = [], {}, [], []
        self.uv, self.normals, self.shading = [], [], []

    def add(self, poly, mat):
        corners = {}
        for p in poly:
            v = to_blender(p)
            key = tuple(round(n,6) for n in v)
            if key not in self.indices:
                self.indices[key] = len(self.verts)
                self.verts.append(v)
            corners[self.indices[key]] = p
        if len(corners)<3:
            return
        self.faces.append(list(corners))
        if mat not in self.materials:
            self.materials.append(mat)
        self.shading.append(self.materials.index(mat))
        for p in corners.values():
            self.uv.append(p[3:5] if len(p)>3 else (0.,0.))
            self.normals.append(Vector((-p[5],p[7],p[6])).normalized() if len(p)>5 else (0,0,0))

    def finish(self,name,origin=None):
        data = bpy.data.meshes.new(name)
        if origin is None:
            origin = Vector()
        data.from_pydata([v-origin for v in self.verts],[],self.faces)
        data.update()
        for m in self.materials:
            data.materials.append(m)
        layer = data.uv_layers.new(name='UVMap')
        for index,face in enumerate(data.polygons):
            face.material_index = self.shading[index]
            face.use_smooth = True
        for i,uv in enumerate(self.uv):
            layer.data[i].uv = uv
        if any(any(n) for n in self.normals):
            data.normals_split_custom_set(self.normals)
        obj = bpy.data.objects.new(name,data)
        bpy.context.collection.objects.link(obj)
        obj.location = origin
        return obj


# Contornos medidos sobre una ortográfica de 1152 px por unidad de Tripo,
# con el piso en y=501 y el centro del vehículo en x=640.
FRONT = [(416,180),(426,139),(444,88),(455,68),(463,61),(485,57),(594,52),
         (689,52),(795,57),(815,61),(825,70),(838,99),(864,180),(857,190),
         (424,190)]
REAR = [(447,155),(470,81),(478,69),(490,63),(531,61),(750,61),(792,63),
        (803,69),(811,81),(833,155),(833,163),(827,170),(453,170),(447,163)]
SIDE = [
    [(190,144),(218,96),(233,76),(245,69),(275,64),(327,62),(303,170),
     (207,169),(195,166),(190,159)],
    [(332,178),(359,59),(445,54),(546,54),(553,57),(566,188)],
    [(590,61),(598,59),(652,63),(685,70),(725,85),(768,110),(799,135),
     (799,205),(605,191)]
]


def cut(poly, test):
    # Se interpola la UV de cada esquina, incluso junto a una costura del atlas.
    inside, outside = [], []
    prev = poly[-1]
    a = test(prev)
    for cur in poly:
        b = test(cur)
        if (a>=0) != (b>=0):
            t = a/(a-b)
            hit = tuple(v+(w-v)*t for v,w in zip(prev,cur))
            inside.append(hit)
            outside.append(hit)
        (inside if b>=0 else outside).append(cur)
        a,prev = b,cur
    return inside,outside


class Window:
    def __init__(self,points,side,axis,tree):
        self.points = points
        self.axis = axis
        self.side = side
        self.horizontal = 2 if axis==0 else 0
        self.factor = 1 if axis==0 else side
        self.u0,self.v0 = np.min(points,axis=0)
        self.u1,self.v1 = np.max(points,axis=0)
        self.center = np.mean(points,axis=0)
        self.edges = []
        for (x,y),(xx,yy) in zip(points,points[1:]+points[:1]):
            self.edges.append((x,y,xx-x,yy-y))
        # Ajustar un paño curvo continuo a la superficie original. Evita conservar
        # agujeros, triángulos cruzados y respaldos pintados en las ventanillas.
        samples,depths = [],[]
        for u in np.linspace(self.u0,self.u1,23):
            for v in np.linspace(self.v0,self.v1,15):
                if min(dx*(v-y)-dy*(u-x) for x,y,dx,dy in self.edges)<0:
                    continue
                direction = Vector()
                direction[axis] = -side
                hit = tree.ray_cast(self.project(u,v,side),direction)[0]
                if hit and hit[axis]*side > (.14 if axis==0 else .04):
                    samples.append(self.terms(u,v))
                    depths.append(hit[axis])
        a,b = np.array(samples),np.array(depths)
        for _ in range(3):
            self.coeff = np.linalg.lstsq(a,b,rcond=None)[0]
            ok = abs(a@self.coeff-b)<.009
            a,b = a[ok],b[ok]

    def terms(self,u,v):
        x,y = (u-self.center[0])*.01,(v-self.center[1])*.01
        return [1,x,y,x*y,x*x,y*y]

    def project(self,u,v,d):
        p = Vector()
        p[self.axis] = d
        p[self.horizontal] = (u-640.)/(1152*self.factor)
        p.y = (501.-v)/1152.
        return p

    def point(self,uv,offset=0.):
        x,y = uv
        depth = np.dot(self.coeff,self.terms(x,y))+self.side*offset
        return self.project(x,y,depth)

    def subtract(self,poly):
        if min(p[1] for p in poly)>.405 or max(p[1] for p in poly)<.25:
            return [poly]
        if max(p[self.axis]*self.side for p in poly)<(.11 if self.axis==0 else .043):
            return [poly]
        scale = 1152*self.factor
        us = [640+scale*p[self.horizontal] for p in poly]
        vs = [501-1152*p[1] for p in poly]
        if max(us)<self.u0 or min(us)>self.u1 or max(vs)<self.v0 or min(vs)>self.v1:
            return [poly]
        # No cortar el montante lateral desde una proyección del parabrisas.
        avg = np.mean(poly,axis=0)
        dep = self.point((np.mean(us),np.mean(vs)))[self.axis]
        if abs(avg[self.axis]-dep)>.067:
            return [poly]
        pieces = []
        for x,y,dx,dy in self.edges:
            poly, off = cut(poly,lambda p:dx*(501-1152*p[1]-y)-dy*(640+scale*p[self.horizontal]-x))
            if len(off)>=3:
                pieces.append(off)
            if len(poly)<3:
                break
        return pieces

    def build(self,panes,rims):
        outer = []
        for x,y,dx,dy in self.edges:
            steps = math.ceil(math.hypot(dx,dy)/19.)
            outer.extend([np.array([x+dx*i/steps,y+dy*i/steps]) for i in range(steps)])
        def ring(f,offset):
            return [self.point(self.center+(v-self.center)*f,offset) for v in outer]
        def link(part,a,b,mat):
            for i in range(len(a)):
                quad = [a[i-1],a[i],b[i],b[i-1]]
                if self.side == -1 or self.axis==2:
                    quad.reverse()
                part.add(quad,mat)
        for j in range(8):
            link(panes,ring((j+1)/8.,0.),ring(j/8.,0.),glass)
        link(rims,ring(1.055,-.013),ring(1.065,.001),rubber)
        link(rims,ring(1.065,.001),ring(1.018,.005),rubber)
        link(rims,ring(1.018,.005),ring(.994,.003),trim)
        link(rims,ring(.994,.003),ring(.986,-.005),rubber)
        link(rims,ring(.986,-.005),ring(1.055,-.013),rubber)


def fragments(mesh):
    links = defaultdict(list)
    for a,b in mesh.edge_keys:
        links[a].append(b)
        links[b].append(a)
    left = set(range(len(mesh.vertices)))
    pieces = {}
    while left:
        pending = [left.pop()]
        island = []
        while pending:
            v = pending.pop()
            island.append(v)
            for x in links[v]:
                if x in left:
                    pending.append(x)
                    left.remove(x)
        for v in island:
            pieces[v] = len(island)
    return pieces


# Proyección lateral de la junta. Se usa la misma frontera para las dos piezas
# de chapa, incluida la curva superior, sin tapar el vano con una copia fija.
DOOR = [(575,46),(630,46),(671,51),(713,65),(762,92),(799,120),(820,142),
        (846,178),(863,207),(873,238),(876,335),(871,393),(865,405),(850,408),
        (614,408),(598,404),(592,395)]


class Door:
    def __init__(self, sign, tree):
        self.sign = sign
        self.name = 'NegX' if sign<0 else 'PosX'
        self.sheet, self.panes, self.rims, self.liner = Part(), Part(), Part(), Part()
        self.tree = tree
        self.edges = [(u,v,x-u,y-v) for (u,v),(x,y) in zip(DOOR, DOOR[1:]+DOOR[:1])]

    def separate(self, poly, chassis):
        if (max(-self.sign*p[0] for p in poly)<.14 or
                max(p[1] for p in poly)<.08 or min(p[1] for p in poly)>.4 or
                max(p[2] for p in poly)<-.057 or min(p[2] for p in poly)>.206):
            chassis.add(poly,main)
            return
        # Las caras del piso suben por detrás del zócalo exterior. Deben
        # permanecer en el auto, aunque coincidan con la proyección del borde.
        poly, off = cut(poly,lambda p:-self.sign*p[0]-.226+max(0.,p[1]-.207)*.54)
        if len(off)>=3:
            chassis.add(off,main)
        if len(poly)<3:
            return
        if any(all(du*(501-1152*p[1]-v)<dv*(640+1152*p[2]-u) for p in poly)
               for u,v,du,dv in self.edges):
            chassis.add(poly,main)
            return
        for u,v,du,dv in self.edges:
            poly, off = cut(poly,lambda p:du*(501-1152*p[1]-v)-dv*(640+1152*p[2]-u))
            if len(off)>=3:
                chassis.add(off,main)
            if len(poly)<3:
                return
        self.sheet.add(poly,main)
        # Cara interior detrás del guarnecido y de los montantes. Cerca del
        # vidrio el grosor disminuye hasta coincidir con su junta.
        inner = []
        for x,y,z,*_ in reversed(poly):
            inset = .010+.013*min(1,max(0,(.258-y)*19))
            inner.append((x+self.sign*inset,y,z))
        self.liner.add(inner,rubber)

    def surround(self, moving, fixed):
        # Pliegues del canto, junta y contramarco, apoyados sobre la chapa
        # curva de Tripo. Cada sección queda en el lado correcto de la junta.
        s = self.sign
        edge, surround = [], []
        for u,v,du,dv in self.edges:
            steps = math.ceil(math.hypot(du,dv)/(23 if v>235 and v+dv>235 else 16))
            for i in range(steps):
                a,b = u+du*i/steps,v+dv*i/steps
                z,y = (640-a)*LENGTH/1152,(501-b)*LENGTH/1152
                ray = (-s,y/LENGTH,-z/LENGTH)
                hit = self.tree.ray_cast(ray,(s,0,0))[0]
                assert hit and -s*hit.x>.14, (self.name,a,b,hit)
                x = -s*hit.x*LENGTH
                y -= .006*LENGTH+.0195*z
                depth = .048+.064*min(1,max(0,(1.135-y)*4.25))
                # Vector hacia el centro de la puerta en el plano YZ.
                dy, dz = .99-y,-.34-z
                def section(points):
                    return [(s*(x-offset),y+rate*dy,z+rate*dz) for offset,rate in points]
                edge.append(section([(-.002,.002),(.008,.001),(depth,.004),
                                     (depth,.036),(.019,.021),(.002,.011)]))
                surround.append(section([(-.003,-.001),(.007,-.002),(depth+.028,-.007),
                                         (depth+.021,-.042),(.006,-.014)]))
        moving.loft('Laca',edge,True)
        moving.cord('Goma',[row[2] for row in edge],.009,6,True)
        fixed.loft('Laca',surround,True)
        fixed.cord('Goma',[row[2] for row in surround],.012,6,True)
        fixed.cord('Goma',[row[0] for row in surround],.004,5,True)

    def assemble(self, mats, fixed):
        from interior_familia import _Grupo
        s, name = self.sign, self.name
        moving = _Grupo(mats)
        self.surround(moving,fixed)
        fixed.box((s*.915,.362,-.334),(.199,.099,1.096),'Goma',.025)
        fixed.box((s*.922,.409,-.335),(.098,.014,.793),'Metal',.006)
        fixed.box((s*.905,.734,.235),(.131,.685,.097),'Laca',.036)
        fixed.box((s*.904,.739,-.92),(.114,.699,.102),'Laca',.026)
        for h in (.538,.941):
            fixed.box((s*.978,h,-.891),(.051,.104,.069),'Metal')
            moving.box((s*.976,h,-.828),(.054,.063,.104),'Metal')
            fixed.cord('Goma',[(s*.99,h-.057,-.867),(s*.99,h+.057,-.867)],.017,10)
        fixed.cord('Metal',[(s*.963,.874,.211),(s*.943,.874,.171),
                            (s*.943,.921,.171),(s*.963,.921,.211)],.009,8)
        moving.box((s*.938,.896,.165),(.064,.101,.023),'Goma')
        moving.box((s*.942,.899,.178),(.032,.043,.009),'Metal')
        # Manija exterior en relieve, con dos apoyos sobre la chapa.
        for z in (-.035,.122):
            moving.box((s*1.028,1.02,z),(.054,.047,.046),'Laca',.014)
        moving.cord('Laca',[(s*1.043,1.02,-.035),(s*1.071,1.02,-.022),
                            (s*1.084,1.02,.005),(s*1.084,1.02,.092),
                            (s*1.073,1.02,.112),(s*1.043,1.02,.122)],.023,10)
        moving.box((s*1.104,1.024,.05),(.009,.016,.113),'Metal',.004)
        moving.finish('Herrajes'+name)
        moving.geo.free()

        def empty(label, x, y, z):
            obj = bpy.data.objects.new(label,None)
            bpy.context.collection.objects.link(obj)
            obj.empty_display_size = .045
            obj.location = (s*x,-z,y)
            return obj
        pivot = empty('Puerta'+name,.99,.78,-.867)
        for obj in [self.sheet.finish('Chapa'+name), self.panes.finish('Vidrio'+name),
                    self.rims.finish('Marco'+name), self.liner.finish('Forro'+name),
                    moving.objects[0], bpy.data.objects['CabinaPanel'+name],
                    empty('Tirador',1.084,1.02,.055), empty('Agarre',.76,.862,-.295)]:
            obj.parent = pivot
            obj.location -= pivot.location


def assemble_doors(doors):
    from interior_familia import _Grupo
    mats = {'Laca':shader('Canto granate',(144,39,48),.37,.14),
            'Goma':rubber, 'Metal':bpy.data.materials['Int_Metal']}
    fixed = _Grupo(mats)
    for door in doors.values():
        door.assemble(mats,fixed)
    fixed.finish('Umbrales')
    fixed.geo.free()


def prepare():
    data = source.data
    coords = [(v.co.x,v.co.z,-v.co.y) for v in data.vertices]
    groups = fragments(data)
    tree = BVHTree.FromPolygons(coords,[p.vertices[:] for p in data.polygons if groups[p.vertices[0]]>1000])
    windows = [Window(FRONT,1,2,tree),Window(REAR,-1,2,tree)]
    for s in [1,-1]:
        windows.extend(Window(c,s,0,tree) for c in SIDE)
    finish,panes,rims = Part(),Part(),Part()
    doors = {s:Door(s,tree) for s in (-1,1)}
    wheels = defaultdict(Part)
    uv = data.uv_layers.active.data
    ns = data.corner_normals
    for f in data.polygons:
        count = groups[f.vertices[0]]
        poly = []
        for i in f.loop_indices:
            n = ns[i].vector
            poly.append((*coords[data.loops[i].vertex_index],*uv[i].uv,n.x,n.z,-n.y))
        x,y,z = np.mean(poly,axis=0)[:3]
        if count in (269,270):
            wheels[('D' if z>0 else 'T')+('I' if x>0 else 'D')].add(poly,wheel_mat)
            continue
        if count in (17,10,8) and y>.256 and abs(x)>.14:
            continue
        if count in (22,24) and abs(x)>.213 and .24<y<.28:
            continue
        if count in (46,57) and abs(x)<.075 and z<-.46:
            continue
        door = doors[-1 if x>0 else 1]
        if count in (116,117) and abs(x)>.19 and .12<z<.19:
            door.sheet.add(poly,main)
            continue
        pieces = [poly]
        if count>1000:
            for win in windows:
                pieces = [q for tri in pieces for q in win.subtract(tri)]
        for patch in pieces:
            door.separate(patch,finish)
    assert len(wheels)==4, 'Comprobar las islas de las ruedas de la exportación'
    finish.finish('Familiar')
    for win in windows:
        if win.points is SIDE[-1]:
            door = doors[-win.side]
            win.build(door.panes,door.rims)
        else:
            win.build(panes,rims)
    panes.finish('Ventanas')
    rims.finish('Marcos')
    for name,wheel in wheels.items():
        positions = np.array(wheel.verts)
        center = Vector((positions.min(0)+positions.max(0))*.5)
        wheel.finish('Rueda'+name,center)
    bpy.data.objects.remove(source,do_unlink=True)
    return windows,doors


def accessories(rear):
    # Relieves nítidos en los primeros planos, independientes de los píxeles del atlas.
    from math import pi, sin, cos
    from interior_familia import _Grupo
    decals = _Grupo({
        'Negro':rubber, 'Borde':trim,'Blanco':fog,'Rojo':lamp,
        'Amarillo':shader('Senal',(255,195,47),.56),
        'Noche':shader('Placa',(22,31,44),.36),
    })

    def label(string, size, pos, color, back=False, rotation=None):
        font = bpy.data.curves.new('Detalle','FONT')
        font.body, font.size, font.offset = string,size,.0008
        font.align_x, font.align_y = 'CENTER','CENTER'
        font.extrude, font.resolution_u = .0012,3
        obj = bpy.data.objects.new('Letra',font)
        bpy.context.collection.objects.link(obj)
        bpy.context.view_layer.update()
        geom = bmesh.new()
        geom.from_mesh(obj.to_mesh())
        from mathutils import Euler, Matrix
        rot = rotation if rotation else (0,pi if back else 0,0)
        geom.transform(Matrix.Translation(pos) @ Euler(rot).to_matrix().to_4x4())
        decals._append(geom,color)
        obj.to_mesh_clear()
        bpy.data.objects.remove(obj,do_unlink=True)
        bpy.data.curves.remove(font)

    for side,h,z,w in [(1,.839,2.141,.663),(-1,.492,-2.222,.518)]:
        decals.box((0,h,z),(w,.234,.05),'Negro',.023)
        decals.box((0,h,z+side*.028),(w-.021,.207,.02),'Blanco',.009)
        decals.box((0,h+.074,z+side*.039),(w-.042,.032,.005),'Borde',.002)
        for x in [-w*.426,w*.426]:
            decals.dial(x,h+.073,z+side*.044,.009,.008,'Blanco')
        label('MCT 000',w*.215,(0,h-.018,z+side*.042),'Noche',side<0)
    # Señal pequeña sobre la luneta, a la derecha del limpiaparabrisas.
    p = rear.point((782,131),-.003)
    b = to_blender(p)
    center = Vector((b.x,b.z,-b.y))
    from mathutils import Euler
    normal = Euler((-.49,.12,0)).to_matrix()
    for off,size,c in [(0,.148,'Negro'),(.004,.133,'Amarillo')]:
        decals.box(center+normal@Vector((0,0,off)),(size,size,.006),c,.003,
                   (normal@Euler((0,0,pi/4)).to_matrix()).to_euler())
    for msg,dy in [('FAMILIA',.014),('A BORDO',-.015)]:
        label(msg,.024,center+normal@Vector((0,dy,.009)),'Noche',rotation=normal.to_euler())
    # Calco de los dos padres, gemelos y Tiimo siguiendo la curvatura del vidrio.
    def sticker(line,width=.0035):
        path = []
        for u,v in line:
            loc = to_blender(rear.point((u,v),-.0034))
            path.append((loc.x,loc.z,-loc.y))
        decals.cord('Blanco',path,width,6)
    for x,h in [(491,22),(507,24),(522,17),(534,17)]:
        r = .21*h
        sticker([(x+r*cos(i*pi/6),156-h+r*sin(i*pi/6)) for i in range(13)])
        sticker([(x,156-h+r),(x,151)])
        sticker([(x-6,151),(x,159-h+r),(x+6,151)])
        sticker([(x-4,157),(x,151),(x+4,157)])
    sticker([(544,156),(542,149),(543,144),(547,147),(551,144),(552,150),(550,156),(544,156)])
    sticker([(551,153),(554,153),(556,150)])
    # Pasos de rueda interiores y bandas de los pilotos traseros.
    hull = bpy.data.objects['Familiar'].data
    rear_surface = BVHTree.FromPolygons([v.co for v in hull.vertices],[f.vertices[:] for f in hull.polygons])
    for side in [-1,1]:
        for z in [-1.387,1.29]:
            # El guardabarros sigue el arco del neumático sin girar con él.
            decals.loft('Negro',[[(side*x,.35+r*sin(i*pi/28),z+r*cos(i*pi/28))
                for x,r in [(.716,.367),(.997,.368),(.989,.381),(.716,.396)]] for i in range(29)])
        for level in [.948,.746]:
            # Apoyar la lente sobre la curva real del portón.
            rings = []
            for x in np.linspace(.848,.994,12):
                hit = rear_surface.ray_cast((side*x,-2.5,level),(0,1,0))[0]
                if hit and -hit.y > 1.89:
                    h = .026 if .854<x<.988 else .018
                    rings.append([(side*x,level+dy,-hit.y+dz) for dy,dz in
                        [(-h,-.024),(h,-.024),(h,.005),(.8*h,.012),(-.8*h,.012),(-h,.005)]])
            if len(rings)>1:
                decals.loft('Rojo',rings)
    decals.finish('Acabados')
    decals.geo.free()


frames,doors = prepare()

sys.dont_write_bytecode = True
sys.path.insert(0,str(INPUT.parent))
from interior_familia import construir
construir()
assemble_doors(doors)
accessories(frames[1])
bpy.ops.export_scene.gltf(filepath=str(OUTPUT), export_format='GLB', export_yup=True,
                          export_animations=False, export_materials='EXPORT',export_tangents=False)
