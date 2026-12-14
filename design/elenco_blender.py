"""Genera los accesorios. Conserva los personajes de Tripo tal como se entregaron.
Ejecutar desde la raíz con blender -b --factory-startup -P design/elenco_blender.py.
Las coordenadas de taller (x, frente, alto) están en milímetros.
"""
import bpy
import bmesh
from math import cos, sin, pi, tau, copysign
from mathutils import Vector as V, Euler
from pathlib import Path
import os
import shutil

ROOT = Path(__file__).resolve().parents[1]
DIR = ROOT / 'game/assets/models/characters'
ink, dark, light, gold, leather, cherry = '211a26','303448','fff4d8','f7bb50','613b32','b82b37'


def reset():
    global verts, faces, colors
    verts, faces, colors = [], [], []


def power(x, n):
    return copysign(abs(x)**n, x)


def strips(c, rings):
    n = len(rings[0])
    idx = len(verts)
    rgb = [(a / 255)**2.2 for a in bytes.fromhex(c)]
    for k, row in enumerate(rings):
        # Pincel de luz en los bordes altos y tono más cálido al pie de cada volumen.
        shade = .67 + .38 * k/(len(rings)-1)
        for i, (x, d, h) in enumerate(row):
            factor = shade * (1 + .035 * cos(i*tau/n*3))
            colors.append(tuple(min(1, a*factor) for a in rgb)+(1,))
            verts.append((x*.001, -d*.001, h*.001))
        if k:
            j = idx + k*n
            for i in range(n):
                a, b = j+i, j+(i+1)%n
                faces.append((a-n, b-n, b, a))
    faces.append(tuple(range(idx,idx+n))[::-1])
    faces.append(tuple(range(len(verts)-n,len(verts))))


def profile(c, levels, exp=1., n=24):
    rows = []
    for x,d,h,w,t in levels:
        rows.append([(x+w*power(cos(i*tau/n), exp), d+t*power(sin(i*tau/n), exp), h) for i in range(n)])
    strips(c,rows)


def oval(c, p, size, rot=(0,0,0), exp=1., n=16):
    mat = Euler(rot).to_matrix()
    rows = []
    for j in range(n//2+1):
        b = (2*j/n-.5)*(pi-.025)
        r = power(cos(b), exp)
        rows.append([V(p)+mat@V((size[0]*r*power(cos(i*tau/n),exp), size[1]*r*power(sin(i*tau/n),exp),size[2]*power(sin(b),exp))) for i in range(n)])
    strips(c,rows)


def pipe(c, points, radii, n=10):
    ps = list(map(V,points))
    frames = []
    ref = V((0,1,0))
    for i,p in enumerate(ps):
        t = (ps[min(i+1,len(ps)-1)]-ps[max(i-1,0)]).normalized()
        if abs(t.dot(ref)) > .97:
            ref = V((0,0,1)) if abs(t.z)<.8 else V((1,0,0))
        b = t.cross(ref).normalized()
        ref = b.cross(t)
        r = radii[i] if isinstance(radii, list) else radii
        frames.append([p+r*(cos(a*tau/n)*ref+sin(a*tau/n)*b) for a in range(n)])
    strips(c,frames)


def stitch(c, points, r=2):
    for a,b in zip(points,points[1:]):
        start,end = V(a),V(b)
        count=max(1,round((end-start).length/(r*5)))
        for i in range(count):
            pipe(c,[start.lerp(end,i/count),start.lerp(end,(i+.52)/count)],r,6)


def mesh(name):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts,[],faces)
    b = bmesh.new()
    b.from_mesh(data)
    bmesh.ops.recalc_face_normals(b,faces=b.faces[:])
    b.to_mesh(data)
    b.free()
    data.update()
    data.polygons.foreach_set('use_smooth',[True]*len(data.polygons))
    attr = data.color_attributes.new(name='Color',type='BYTE_COLOR',domain='POINT')
    attr.data.foreach_set('color',[v for rgba in colors for v in rgba])
    data.color_attributes.active_color = attr
    mat = bpy.data.materials.get('Gouache') or bpy.data.materials.new('Gouache')
    mat.use_nodes=True
    shader=mat.node_tree.nodes.get("Principled BSDF")
    if not shader.inputs['Base Color'].is_linked:
        color=mat.node_tree.nodes.new('ShaderNodeVertexColor')
        color.layer_name='Color'
        mat.node_tree.links.new(color.outputs['Color'],shader.inputs['Base Color'])
        shader.inputs['Roughness'].default_value=.76
    data.materials.append(mat)
    obj = bpy.data.objects.new(name,data)
    bpy.context.collection.objects.link(obj)

def export(name):
    bpy.context.preferences.filepaths.save_version=0
    if os.getenv("ANE_BLEND_DIR"):
        bpy.ops.wm.save_as_mainfile(filepath=str(Path(os.environ['ANE_BLEND_DIR'])/(name+'.blend')),compress=True)
    bpy.ops.export_scene.gltf(filepath=str(DIR/(name+'.glb')),export_format='GLB',
        export_animations=False,export_yup=True,export_vertex_color='ACTIVE',
        export_materials='EXPORT',export_texcoords=True,export_tangents=False)


def tripo():
    # Reexportar desde Blender cambiaría los nodos de la jerarquía y el mapeo de huesos.
    # Godot conserva el identificador y los ajustes de importación de cada personaje.
    for source,actor in [('ninja','acrobata'),('trampero','cerebro'),('jefe','jefe')]:
        original=ROOT/'design'/('ladron_'+source+'.glb')
        target=DIR/('ladron_'+actor+'.glb')
        if not target.exists() or original.read_bytes()!=target.read_bytes():
            shutil.copyfile(original,target)


def wardrobe():
    # Accesorios en reposo. Cada conjunto sigue un hueso sin tocar la piel original.
    bpy.ops.wm.read_factory_settings(use_empty=True)
    reset()
    def part(actor, joint):
        mesh(actor+'__'+joint)
        reset()
    def patch(x,d,h,r,c,edge):
        oval(edge,(x,d,h),(r,5,r),n=22)
        oval(c,(x,d+3,h),(r-3,4,r-3),n=22)
    def bolt(x,d,h,r):
        pipe(gold,[(x+6,d,h+r),(x-6,d,h-1),(x+6,d,h+1),(x-5,d,h-r)],[2,5,5,2])
    def paw(x,d,h,k):
        oval(light,(x,d,h-6*k),(9*k,3*k,7*k))
        for i in range(-1,2):
            oval(light,(x+9*i*k,d,h+(9-abs(i)*5)*k),(3.5*k,2*k,4.5*k))
    def button(x,d,h):
        oval(gold,(x,d,h),(6,4,6))
        oval(leather,(x,d+3,h),(2,2,2))
    def ribbon(d,h,s,t,c):
        profile(c,[(0,d,h-23,s*.84,t*.89),(0,d,h-18,s,t),
                   (2,d,h-5,s+4,t+5),(0,d,h+8,s,t),(0,d,h+22,s*.82,t*.92)],.91)
        profile('ffcc75',[(0,d,h-12,s+3,t+4),(0,d,h-8,s+4,t+5)],.91)

    # Máximo. Cartuchera de lona encerada con tres lápices y parche de compás.
    oval('58332a',(69,71,399),(49,22,49),exp=.47)
    oval('b16b38',(69,84,399),(46,14,44),exp=.44)
    oval('e5a252',(69,96,388),(43,7,32),exp=.48)
    for i,c in enumerate(['2f7489','e34139','edaf27']):
        x=44+i*13
        tip=464+9*sin(i*4)
        pipe(c,[(x,96,417),(x+i*3,95,tip)],5,8)
        pipe('ffe0b9',[(x+i*3,95,tip),(x+i*3,95,tip+10)],[5,1],8)
        oval(ink,(x+i*3,95,tip+9),(2,2,3),n=8)
    oval(leather,(93,102,408),(11,6,25),exp=.5)
    button(93,107,396)
    stitch(light,[(36,101,411),(77,104,411)],1.2)
    part('maximo','Hips')
    patch(48,78,578,22,'26677a','f8d38d')
    pipe(light,[(38,85,569),(49,86,590),(58,85,569)],2)
    button(49,86,590)
    part('maximo','UpperChest')
    # Constantino. Rayo, tiradores, silbato y cordones amarillos de la capucha.
    patch(59,78,567,21,'a42530',light)
    bolt(59,87,567,13)
    for s in (-1,1):
        pipe('f2c06b',[(s*43,41,640),(s*45,59,621),(s*40,75,589),(s*43,76,563)],[3,3,2,3])
        oval('f8d186',(s*43,76,563),(4,4,8),exp=.45)
    part('constantino','UpperChest')
    pipe('307195',[(-57,70,448),(-72,82,417),(-69,86,389)],4)
    oval('154869',(-69,86,378),(15,9,17))
    oval('6dbcc7',(-69,90,380),(12,8,13))
    pipe('e9bd58',[(-66,89,384),(-53,87,403)],6)
    part('constantino','Hips')
    # Tiimo. Pañuelo doblado y placa esmaltada con huella.
    profile('ae2336',[(0,280,311,7,20),(0,252,359,69,71),(0,174,418,156,165),
                    (0,154,450,168,186),(0,154,469,152,175)],.89)
    for s in (-1,1):
        pipe('ffc260',[(0,303,316),(s*66,301,368),(s*117,283,415),(s*154,222,431)],5)
    patch(0,343,414,43,'177d95',gold)
    paw(0,351,414,2.3)
    oval(cherry,(120,0,443),(48,47,43))
    pipe(cherry,[(117,3,441),(142,-39,438),(163,-110,414)],[41,36,3])
    part('tiimo','Spine_4')
    # Novatos. Dos gorros distintos y un par de guantes olvidados en la cintura.
    for i,(c,edge,d,h) in enumerate([('28374a','475774',14,920),('df8f26','ffbf44',15,919)]):
        # Copa inclinada de tejido continuo hasta el pompón.
        profile(c,[(0,d,h+1,87,102),(0,d-3,h+19,85,99),(1,d-8,h+40,76,90),
                   (4,d-16,h+58,62,77),(10,d-23,h+71,46,55),(12,d-30,h+76,22,29)],.91,32)
        for k in range(12):
            a=k*tau/12
            pipe(edge,[(83*cos(a),d-3+98*sin(a),h+17),(76*cos(a),d-8+90*sin(a),h+40),
                (4+62*cos(a),d-16+77*sin(a),h+58),(10+46*cos(a),d-23+55*sin(a),h+71)],[2,2,2,1],7)
        profile(c,[(0,d,h-15,85,99),(0,d,h-8,89,103),(0,d,h+19,84,100),
                   (0,d,h+27,77,95),(0,d,h+25,61,78)],.98,32)
        for j in range(30):
            a=j*tau/30
            pipe(edge,[(88*cos(a),d+102*sin(a),h-9),(88*cos(a),d+102*sin(a),h+5),
                       (83*cos(a),d+99*sin(a),h+19)],[2,3,2],6)
        oval('8f542e',(20,115,h+3),(18,6,14),exp=.41)
        stitch(light,[(7,122,h+10),(33,121,h+10)],1)
        if i:
            for j in range(9):
                oval(edge,(11+15*cos(j*tau/9),-16+14*sin(j*tau/9),996+7*sin(j*4)),(17,18,20),n=10)
        part('ladron_novato_'+str(i+1),'Head')
    ribbon(-18,740,79,70,'a54528')
    pipe('b35131',[(43,-58,746),(67,-87,715),(56,-110,657),(68,-116,621)],[19,24,23,21])
    for i in range(4):
        pipe(gold,[(53+10*i,-118,624),(57+10*i,-121,606)],3)
    part('ladron_novato_1','UpperChest')
    oval('5a342c',(-8,65,481),(74,30,42),exp=.64)
    oval('9f573b',(-8,84,484),(65,16,31),exp=.58)
    pipe(ink,[(-63,93,486),(0,102,492),(48,95,485)],3)
    oval(gold,(-41,100,480),(4,3,10),exp=.45)
    part('ladron_novato_2','Hips')
    # El del fiambre. Pañuelo de almacenero y bolsillo remendado.
    ribbon(-8,770,101,106,'b3313d')
    oval(cherry,(26,97,750),(21,19,17))
    for s in (-1,1):
        pipe('cd303c',[(25,96,755),(27+s*16,104,726),(32+s*28,117,691+7*s)],[12,14,3])
    part('ladron_salame_1','UpperChest')
    oval('417585',(20,146,532),(63,19,46),exp=.39)
    stitch('fce4b1',[(-35,163,556),(73,163,556)])
    for x in (-22,-7):
        pipe('aa513c',[(x,153,559),(x-8,150,597)],8)
        oval('eaa385',(x-8,150,597),(8,8,6))
    patch(34,164,527,21,'8f3535',light)
    paw(34,172,527,1)
    part('ladron_salame_1','Spine')
    # Grandote. Tirantes reforzados y hebilla de latón con remaches.
    oval('553124',(0,104,486),(62,17,29),exp=.51)
    oval('d39246',(0,121,486),(42,8,26),exp=.35)
    oval(leather,(0,127,486),(32,6,17),exp=.32)
    pipe(gold,[(-40,135,486),(9,135,486)],4)
    for x in (-50,50):
        button(x,119,486)
    part('ladron_fuerte_1','Hips')
    for s in (-1,1):
        oval('835333',(s*86,80,675),(29,14,27),exp=.5)
        button(s*85,93,681)
    part('ladron_fuerte_1','UpperChest')
    export('vestuario')


if __name__ == '__main__':
    tripo()
    wardrobe()
