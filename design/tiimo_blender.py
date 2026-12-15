"""Tiimo, a partir del GLB de Tripo. Blender -b --factory-startup -P design/tiimo_blender.py
Opcional: -- archivo.blend para guardar una copia editable. Las cotas de la cara
se expresan en milímetros (lateral, frente, alto) en la pose de reposo de Tiimo.
"""
from math import cos, exp, pi, sin, sqrt, tau
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.kdtree import KDTree

MODELS = Path(__file__).resolve().parents[1] / "game/assets/models"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(MODELS / "characters/tiimo.glb"))
body = max((o for o in bpy.context.scene.objects if o.type == 'MESH'),
           key=lambda o: len(o.data.vertices))
rig = body.parent
to_local = body.matrix_world.inverted()


def local(x, d, z):
    return to_local @ Vector((x * .001, -d * .001, z * .001))


def smooth(a, b, x):
    t = min(1., max(0., (x - a) / (b - a)))
    return t * t * (3 - 2*t)


def islands():
    # Se sueldan sólo en una copia para identificar las islas de la malla.
    # La original tiene cortes de UV, normales y pesos que se deben conservar.
    welded = bmesh.new()
    welded.from_mesh(body.data)
    welded.transform(body.matrix_world)
    bmesh.ops.remove_doubles(welded, verts=list(welded.verts), dist=1e-5)
    lookup = KDTree(len(welded.verts))
    # Abrir por la hendidura real de la boca. El bigote y el labio comparten
    # altura y profundidad en varios lugares, pero no aristas hasta la comisura.
    lip = min(welded.verts, key=lambda v: (v.co-Vector((0,-.455,.55))).length)
    chin = {lip}
    stack = [lip]
    while stack:
        p = stack.pop()
        for edge in p.link_edges:
            v = edge.other_vert(p)
            x,y,z = v.co
            if abs(x)<.0545 and .471<z<.559 and -y>.38 and v not in chin:
                chin.add(v)
                stack.append(v)
    assert 60 < len(chin) < 180, "Revisar el contorno del labio inferior"

    seen = set()
    for v in welded.verts:
        if v in seen:
            continue
        stack, group = [v], []
        seen.add(v)
        while stack:
            p = stack.pop()
            group.append(p)
            for edge in p.link_edges:
                other = edge.other_vert(p)
                if other not in seen:
                    stack.append(other)
                    seen.add(other)
        kind = 0
        if len(group) < 100 and all(p.co.y < -.33 and .53 < p.co.z < .58 for p in group):
            kind = 1  # Pequeña lengua y puntas de dientes fijos.
        if len(group) > 100 and all(p.co.y < -.28 and .63 < p.co.z < .73 for p in group):
            kind = 2  # Globos oculares.
        for p in group:
            lookup.insert(p.co, 3 if p in chin else kind)
    lookup.balance()
    welded.free()
    return lookup


def close_cheek(mesh):
    # A la izquierda del hocico del original falta una cara. En primeros
    # planos se ve a través del pelo hasta el ojo. Recuperar el triángulo
    # con los pesos existentes y la misma isla de UV del mechón contiguo.
    def corner(x,d,z):
        target = local(x,d,z)
        return {v for v in mesh.verts if (v.co-target).length < .001}
    left = corner(-93,411,636)
    right = corner(-70,419,651)
    top = corner(-82,406,649)
    seam = next(loop for v in right for loop in v.link_loops if loop.link_loop_next.vert in left)
    fur = mesh.faces.new((seam.link_loop_next.vert, seam.vert, min(top,key=lambda v:v.index)))
    fur.smooth = True
    uv = mesh.loops.layers.uv.active
    for new, adjacent in zip(fur.loops,(seam.link_loop_next,seam,seam.link_loop_prev)):
        new[uv].uv = adjacent[uv].uv


labels = islands()
original = bmesh.new()
original.from_mesh(body.data)
old = [v for v in original.verts if labels.find(body.matrix_world @ v.co)[1] == 1]
assert old, "Falta identificar los dientes y la lengua originales"
bmesh.ops.delete(original, geom=old, context='VERTS')
close_cheek(original)
original.to_mesh(body.data)
original.free()
body.name = "Tiimo"
body.shape_key_add(name="Base")
jaw = body.shape_key_add(name="Mandibula")
eyes = body.shape_key_add(name="Mirada")
brows = body.shape_key_add(name="Gesto")
eyes.slider_min = brows.slider_min = -1
for v in body.data.vertices:
    w = body.matrix_world @ v.co
    x, d, z = w.x*1000, -w.y*1000, w.z*1000
    ax = abs(x)
    part = labels.find(w)[1]
    if part == 2:
        # Giro de las dos pupilas sin arrastrar el pelo bajo los ojos.
        eyes.data[v.index].co = local(x+.21*(d-328), d-.21*(x-(67.5 if x>0 else -67.5)), z)
        continue
    if d < 300 or z < 427 or ax > 130:
        continue
    # No llevarse las puntas del bigote superior al bajar la mandíbula.
    chin = smooth(304, 400, d) * smooth(444, 494, z) * (1 - smooth(54, 82, ax))
    if part != 3:
        if ax<54.5 and d>380 and z>471:
            chin = 0.
        else:
            chin *= (1-smooth(534,552,z))*(1-smooth(457-.009*ax*ax, 461-.009*ax*ax, d))
    if chin > 0:
        angle = (.49-.13*smooth(8,65,ax))*chin
        depth = 323 + (d-323)*cos(angle) + (z-558)*sin(angle)
        height = 558 - (d-323)*sin(angle) + (z-558)*cos(angle)
        jaw.data[v.index].co = local(x*(1+.16*chin*smooth(496,548,z)), depth, height)
    forehead = smooth(703, 734, z) * (1-smooth(760, 796, z))
    forehead *= smooth(343, 385, d) * smooth(21, 46, ax) * (1-smooth(104,126,ax))
    smile = smooth(35, 67, ax) * (1-smooth(78,114,ax)) * smooth(360,409,d)
    smile *= smooth(511,545,z)*(1-smooth(560,610,z))
    dy = forehead*(4-.21*(ax-70))
    brows.data[v.index].co = local(x+smile*x*.07, d+dy*.28, z+dy+8*smile)


def tint(name, code, roughness=.8):
    def linear(s):
        v = int(s,16)/255
        return v/12.92 if v<.04045 else ((v+.055)/1.055)**2.4
    mat = bpy.data.materials.new(name)
    color = tuple(linear(code[i:i+2]) for i in (0,2,4))+(1.,)
    mat.diffuse_color = color
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = color
    shader.inputs["Roughness"].default_value = roughness
    return mat


class Sculpt:
    """Superficies paramétricas que comparten topología entre poses."""
    def __init__(self, name, *keys):
        self.name = name
        self.keys = {"Base": [], **{k: [] for k in keys}}
        self.faces, self.materials, self.indices = [], [], []

    def grid(self, material, rows, cols, point, wrap=True, flip=False):
        n = len(self.keys["Base"])
        stride = cols if wrap else cols+1
        if material not in self.materials:
            self.materials.append(material)
        for i in range(rows+1):
            for j in range(stride):
                for key, coords in self.keys.items():
                    coords.append(local(*point(i/rows,j/cols,key)))
                if i<rows and j<cols:
                    a = n+i*stride+j
                    b = n+i*stride+(j+1)%stride
                    face = (a,b,b+stride,a+stride)
                    self.faces.append(face[::-1] if flip else face)
                    self.indices.append(self.materials.index(material))

    def finish(self):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.keys["Base"], [], self.faces)
        mesh.update()
        for mat in self.materials:
            mesh.materials.append(mat)
        for p, i in zip(mesh.polygons, self.indices):
            p.use_smooth = True
            p.material_index = i
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        obj.parent = rig
        obj.matrix_world = body.matrix_world
        obj.vertex_groups.new(name="tripo::Head_1").add(list(range(len(mesh.vertices))), 1, 'REPLACE')
        obj.modifiers.new("Cabeza",'ARMATURE').object = rig
        for key, coords in self.keys.items():
            shape = obj.shape_key_add(name=key)
            if key in ("Gesto", "LamidaX", "LamidaY"):
                shape.slider_min = -1
            for pt, co in zip(shape.data, coords):
                pt.co = co
        return obj

mouth = Sculpt("Fauces", "Mandibula", "Lengua", "Alzar", "LamidaX", "LamidaY", "LamidaZ")
cavity = tint("Paladar", "360F1A")
enamel = tint("Marfil", "FFF3D9", .31)
pink = tint("Lengua", "D65F71", .42)


def palate(t, a, key):
    u = 2*a-1
    gap = 63*(1-u*u) if key == "Mandibula" else 0.
    return 72*u, 421-15*u*u-12*sin(pi*t), 536+36*t-gap*(1-t)


mouth.grid(cavity, 6, 24, palate, wrap=False)
for side in (-1,1):
    for x, d, radius, length in [(5,445,5.3,13), (15,444,5.3,14), (25,440,5.3,15), (42,429,8.5,28)]:
        def tooth(t, a, key):
            r = radius*(1.-(.31 if length>20 else .035)*t)*sqrt(1.-t**(3 if length>20 else 7))
            return side*(x-(1.3 if length>20 else .05)*t)+r*cos(tau*a), d+r*sin(tau*a)-4*t*t, 562-length*t*(1 if key=="Mandibula" else .05)
        mouth.grid(enamel, 9, 12, tooth)


def tongue(t, a, key):
    # La raíz queda en el piso de la boca incluso durante el jadeo.
    t = sin(t*pi/2)
    c, s = cos(tau*a), sin(tau*a)
    taper = sqrt(1.-t**6)
    x = 30*taper*c
    h = taper*(10*s - 4.2*exp(-(c/.16)**2)*max(s,0))
    d = 366 + t*74
    z = 551 - 8*t + h
    if key == "Mandibula":
        z -= 25 + 21*t
    if key == "Lengua":
        d += 67*t + 19*sin(pi*t) + h*t**2
        z += 7*t - 38*t**3 + 11*sin(pi*t) - .85*h*t**2
    # Elevar la punta al pasar por el labio. Las tres últimas claves
    # permiten orientar esta misma lengua hacia cada mejilla en el reencuentro.
    if key == "Alzar":
        z += 18*t*t
    if key == "LamidaX":
        x += 160*t*t
    if key == "LamidaY":
        z += 160*t**3
    if key == "LamidaZ":
        d += 160*t
        z -= 13*sin(pi*t)
        x *= 1-.47*t
    return x, d, z


mouth.grid(pink, 28, 32, tongue)
mouth_obj = mouth.finish()

lid = Sculpt("Parpados", "Cierre", "Curva", "Gesto", "Alerta")
cream = tint("Pelo corto", "EBD6BE")
lash = tint("Pestanas", "4C2E25")
hazel = tint("Ceja", "926952")


def lid_point(t, u, key, upper):
    # Cierre desde los dos bordes del globo, siguiendo la córnea.
    arc = sqrt(1-.998*u*u)
    z0 = (37 if upper else -40)*arc
    z1 = (-11*arc + (0 if upper else 2))*(1-t) + z0*t
    z = z1 if key == "Cierre" else z0
    if key == "Alerta" and upper:
        z -= (18-16*u)*arc*(1-t)
    dx = 45*u
    def depth(h):
        return sqrt(max(0., 49**2-dx**2-h**2))
    d = depth(z)
    if key == "Curva":
        d += depth((z0+z1)*.5) - .5*(depth(z0)+depth(z1))
    return side*(67.5+dx), 328+d, 682.5+z


for side in (-1,1):
    for upper in (False,True):
        lid.grid(cream,8,32,lambda t,a,k: lid_point(t,2*a-1,k,upper),
                 wrap=False,flip=(side<0)==upper)

    def outline(t,a,key):
        x,d,z = lid_point(0,2*t-1,key,True)
        w = (sin(t*pi)**.5)*2.15+.02
        return x,d+w*cos(tau*a)+1,z+w*sin(tau*a)
    lid.grid(lash,32,8,outline,flip=side>0)

    def brow(t,a,key):
        x = 45+61*t
        w = .02+1.36*sqrt(sin(t*pi))
        dy = (4-.21*(x-70)) if key == "Gesto" else 0.
        d = 425-17*t+4*sin(pi*t)+dy*.28
        z = 752-11*t+10*sin(pi*t)+dy
        return side*x,d+w*cos(tau*a),z+w*sin(tau*a)
    lid.grid(hazel,20,8,brow,flip=side>0)

lid_obj = lid.finish()


def save_demo(filepath):
    """Copia editable con una prueba de actuación. No se exporta al juego."""
    scene = bpy.context.scene
    scene.render.fps = 24
    scene.frame_end = 139
    samples = [
        # cuadro, marcador, mandíbula, cierre, lengua, gesto, mirada
        (1, "Reposo", 0,0,0,0,-.5), (15, "", 0,0,0,.12,0),
        (17, "Parpadeo", 0,1,0,.2,0), (18, "", 0,1,0,.2,.5),
        (21, "", .22,0,0,.5,.55), (30, "Jadeo", .88,0,.95,.84,.55),
        (38, "", .64,.04,.68,.72,.12), (45, "", .94,0,1,.84,0),
        (54, "", .75,0,.81,.75,-.3), (62, "", .92,0,.94,.8,-.65),
        (70, "Escucha", 0,0,0,.96,-.84), (78, "", 0,0,0,.42,0),
        (83, "Ladrido", 1,.23,0,-1,0), (88, "", .07,.03,0,-.78,0),
        (92, "", .93,.26,0,-1,.18), (99, "", 0,0,0,.4,.16),
        (108, "Aullido", .9,1,0,.85,0), (114, "", .81,1,0,.79,0),
        (119, "", .96,1,0,.85,0), (129, "", .13,0,0,.6,-.45),
        (139, "", 0,0,0,0,-.5)
    ]
    for frame, label, opening, closing, out, mood, look in samples:
        if label:
            scene.timeline_markers.new(label, frame=frame)
        values = dict(Mandibula=opening, Cierre=closing, Curva=4*closing*(1-closing),
                      Alerta=max(0,-mood)*(1-closing), Gesto=mood, Lengua=out,
                      Alzar=4*out*(1-out), Mirada=look)
        for obj in (body, mouth_obj, lid_obj):
            for key in obj.data.shape_keys.key_blocks:
                if key.name in values:
                    key.value = values[key.name]
                    key.keyframe_insert(data_path="value", frame=frame)
    # Recalcular las correctivas también entre fotogramas de actuación.
    for frame in range(1, scene.frame_end+1):
        scene.frame_set(frame)
        for obj, driver, correction in ((mouth_obj, "Lengua", "Alzar"),
                                         (lid_obj, "Cierre", "Curva")):
            keys = obj.data.shape_keys.key_blocks
            a = keys[driver].value
            keys[correction].value = 4*a*(1-a)
            keys[correction].keyframe_insert(data_path="value", frame=frame)
    scene.frame_set(45)
    for obj in scene.objects:
        if obj.type == "ARMATURE" or obj.name == "Icosphere":
            obj.hide_set(True)
            obj.hide_render = True
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            view = area.spaces.active
            view.overlay.show_overlays = False
            view.shading.type = "MATERIAL"
            view.region_3d.view_location = (0,-.28,.634)
            view.region_3d.view_rotation = Vector((.24,-1.,.045)).to_track_quat("Z","Y")
            view.region_3d.view_distance = .82
            view.region_3d.view_perspective = "ORTHO"
    bpy.context.preferences.filepaths.file_preview_type = "NONE"
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(filepath).resolve()))


# Blender puede crear las claves con peso inicial 1. El GLB debe quedar neutro.
for mesh_obj in (body, mouth_obj, lid_obj):
    for shape in list(mesh_obj.data.shape_keys.key_blocks)[1:]:
        shape.value = 0.

bpy.ops.object.select_all(action='DESELECT')
for obj in (body, rig, mouth_obj, lid_obj):
    obj.select_set(True)
while rig.parent:
    rig = rig.parent
    rig.select_set(True)
bpy.context.view_layer.objects.active = body
out = MODELS / "faces/tiimo.glb"
out.parent.mkdir(parents=True, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB", use_selection=True,
                          export_animations=False, export_morph=True, export_morph_normal=True,
                          export_try_sparse_sk=True, export_yup=True)
if "--" in sys.argv:
    save_demo(sys.argv[sys.argv.index("--")+1])
