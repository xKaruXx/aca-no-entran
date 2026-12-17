"""Generate the furniture library in Godot metres. Run in Blender background mode."""
from pathlib import Path
from math import pi, cos, sin, radians
import bpy
import bmesh
from mathutils import Matrix, Vector

root = Path(__file__).resolve().parents[1]
dest = root / "game/assets/models/props/hogar.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)
mats = {}
def color(name, hex_value):
    m = bpy.data.materials.new(name)
    rgb = [int(hex_value[i:i+2],16)/255 for i in (0,2,4)]
    m.diffuse_color = [((c+.055)/1.055)**2.4 for c in rgb]+[1.]
    m.roughness = .38 if name in ["Brass","Ceramic","Porcelain"] else .79
    m.use_nodes = True
    shader = m.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = m.diffuse_color
    shader.inputs["Roughness"].default_value = m.roughness
    m.use_backface_culling = True
    mats[name] = m
    return name

oak=color("Oak","a06b45")
rim=color("Honey","bd8855")
wal=color("Walnut","69442e")
dark=color("Mocha","422e27")
ivory=color("Linen","d9bf99")
cord=color("Piping","a18467")
cream=color("Damask","eadaba")
lake=color("Teal","46777a")
sky=color("Sky","94b8b6")
red=color("Coral","bf6045")
gold=color("Brass","dfaa51")
black=color("Ink","292535")
blue=color("Ceramic","5b8696")
white=color("Porcelain","e4e3cd")
steel=color("Metal","819099")
wine=color("Cherry","a04134")
glass=color("Glass","35495c")

# Build as single multi-material meshes, preserving the exact pivot of each interactable.
def begin():
    global bm, used
    bm=bmesh.new()
    used=[]
def part(b,pos,mat,rotation=(0,0,0)):
    from mathutils import Euler
    if mat not in used: used.append(mat)
    for f in b.faces:
        f.material_index=used.index(mat)
        f.smooth=True
    b.transform(Matrix.Translation(pos) @ Euler(tuple(map(radians,rotation))).to_matrix().to_4x4())
    # Merge without applying transforms to previously built pieces.
    offset=len(bm.verts)
    b.verts.index_update()
    verts=[bm.verts.new(v.co) for v in b.verts]
    for face in b.faces:
        f=bm.faces.new([verts[v.index] for v in face.verts])
        f.material_index=face.material_index
        f.smooth=True
    b.free()
def box(p,size,m,r=.015,rot=(0,0,0),puff=0):
    b=bmesh.new()
    bmesh.ops.create_cube(b,size=1)
    b.transform(Matrix.Diagonal((*size,1)))
    if r:
        # Un bisel de hasta 12 mm requiere dos tramos. Se mantiene el perfil en los bordes mayores.
        radius=min(r,min(size)*.47)
        segments=5 if puff else (2 if radius<=.012 else 3)
        bmesh.ops.bevel(b,geom=list(b.edges),offset=radius,segments=segments,profile=.53,affect='EDGES')
    if puff:
        bmesh.ops.subdivide_edges(b,edges=list(b.edges),cuts=1,use_grid_fill=True)
        for v in b.verts:
            a=[max(0.,1.-(2*v.co[i]/size[i])**2) for i in range(3)]
            for i in range(3):
                v.co[i]+=puff*a[(i+1)%3]*a[(i+2)%3]*2*v.co[i]/size[i]
    part(b,p,m,rot)
def oval(p,size,m,rot=(0,0,0)):
    b=bmesh.new()
    # Menos anillos en tachas, botones y remaches. Conservar los volúmenes grandes.
    radius=max(size)
    u,v=(8,6) if radius<=.025 else ((12,8) if radius<=.055 else (18,10))
    bmesh.ops.create_uvsphere(b,u_segments=u,v_segments=v,radius=1)
    b.transform(Matrix.Diagonal((*size,1)))
    part(b,p,m,rot)
def turn(p,profile,m,rot=(0,0,0),n=18):
    if n==18 and max(r for y,r in profile)<=.05: n=12
    b=bmesh.new()
    rings=[[b.verts.new((r*cos(i*2*pi/n),y,r*sin(i*2*pi/n))) for i in range(n)] for y,r in profile]
    for a,c in zip(rings,rings[1:]):
        for i in range(n): b.faces.new([a[i-1],c[i-1],c[i],a[i]])
    b.faces.new(rings[0])
    b.faces.new(rings[-1][::-1])
    part(b,p,m,rot)
def rail(x,z,top,length,r):
    turn((x,top,z),[(-length+t*length,r*s) for t,s in [(0,.72),(.05,.81),(.09,.68),(.64,.86),(.68,1.08),(.78,1.12),(.81,.84),(.85,1.1),(1,1.)]],wal,n=12)
def end(name):
    bm.transform(Matrix.Rotation(pi/2,4,'X'))
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    mesh=bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for m in used: mesh.materials.append(mats[m])
    ob=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active=ob
    weighted=ob.modifiers.new("Face weighted","WEIGHTED_NORMAL")
    weighted.weight=72
    bpy.ops.object.modifier_apply(modifier=weighted.name)


# Local Y is up. Swept tubes, turned profiles and sewn surfaces share palette slots.
from math import sqrt, exp, atan2
from mathutils import Euler
import random
rng=random.Random(1226)
leaf1=color("Jade","447044")
leaf2=color("Sprout","82a845")
leaf3=color("Pine","234c3a")
clay=color("Clay","b95231")
lemon=color("Lemon","f6ba32")
tomato=color("Ruby","c0362b")
indigo=color("Denim","365583")
rose=color("Flannel","c0665b")
oat=color("Cotton","fff0ce")
aqua=color("Aqua","50b4ab")
bronze=color("Copper","b2773e")
suede=color("Suede","ab7650")
screen=color("Screen","222838")
shade=color("LampSilk","f2d296")

def sweep(points,r,m,n=8):
    # Los vivos de tapicería y alambres finos sólo necesitan seis lados.
    if n==8 and (max(r) if isinstance(r,list) else r)<=.011: n=6
    path=list(map(Vector,points))
    b=bmesh.new()
    rings=[]
    normal=None
    for i,p in enumerate(path):
        t=(path[min(len(path)-1,i+1)]-path[max(0,i-1)]).normalized()
        if normal is None: normal=t.orthogonal().normalized()
        tangent=t.cross(normal).normalized()
        normal=tangent.cross(t).normalized()
        radius=r[i] if isinstance(r,list) else r
        rings.append([b.verts.new(p+(normal*cos(j*2*pi/n)+tangent*sin(j*2*pi/n))*radius) for j in range(n)])
    for a,c in zip(rings,rings[1:]):
        for i in range(n): b.faces.new((a[i-1],a[i],c[i],c[i-1]))
    b.faces.new(rings[0][::-1])
    b.faces.new(rings[-1])
    part(b,(0,0,0),m)

def hoop(p,w,h,r,m,plane='xy'):
    sweep([Vector(p)+Vector((w*cos(i*pi/16),h*sin(i*pi/16),0) if plane=='xy' else (w*cos(i*pi/16),0,h*sin(i*pi/16))) for i in range(33)],r,m)

def cloth(fn,nu,nv,m,thickness=.006):
    b=bmesh.new()
    grid=[[b.verts.new(fn(i/nu,j/nv)) for i in range(nu+1)] for j in range(nv+1)]
    for a,c in zip(grid,grid[1:]):
        for i in range(nu): b.faces.new((a[i],a[i+1],c[i+1],c[i]))
    bmesh.ops.solidify(b,geom=list(b.faces),thickness=thickness)
    part(b,(0,0,0),m)

def leaf(p,angle,length,width,up,color,vein=True):
    a=Vector((cos(angle),0,sin(angle)))
    o=Vector((-sin(angle),0,cos(angle)))
    def surface(u,v):
        side=v*2-1
        k=sin(u*pi)**.75
        return Vector(p)+a*length*u+o*(width*side*(.014+k)+.07*length*sin(pi*u))+Vector((0,up*u+.36*length*sin(pi*u)+k*width*(.38*abs(side)+.24*side*cos(5*u)),0))
    cloth(surface,8,4,color,.004)
    if vein: sweep([surface(i/8,.5)+Vector((0,.005,0)) for i in range(8)],.0055,leaf2,5)

def pot(p,flower=False):
    x,y,z=p
    turn(p,[(0,.17),(.025,.21),(.064,.208),(.076,.171),(.35,.239),(.36,.262),(.422,.261),(.43,.234),(.405,.226)],clay,n=28)
    turn((x,y+.404,z),[(0,.223),(.008,.218)],dark)
    hoop((x,y+.315,z),.231,.231,.009,rim,'xz')
    for j in range(5):
        a=j*2.4
        h=.69+.147*j
        stem=Vector((x+.14*cos(a),y+h,z+.15*sin(a)))
        sweep([p0 for p0 in [(x,y+.405,z),(x+.088*cos(a),y+.51,z+.078*sin(a)),stem]],[.02,.018,.011],leaf3)
        for s in [0,1]:
            leaf(stem-Vector((0,s*.12,0)),a+s*2,.42-.024*j,.132,.14-s*.19,[leaf1,leaf3,leaf2][(j+s)%3])
        if flower: blossom(stem+Vector((0,.05,0)),rose)

def blossom(p,m):
    for j in range(5):
        a=j*2*pi/5
        oval(Vector(p)+Vector((.053*cos(a),0,.053*sin(a))),(.061,.032,.041),m,(0,-j*72,0))
    oval(Vector(p)+Vector((0,.026,0)),(.04,.032,.04),gold)
def book(p,w,d,h,c,a=0):
    x,y,z=p
    for k in [0,h]: box((x,y+k,z),(w,.014,d),c,.006,(0,a,0))
    box((x,y+h*.5,z),(w-.02,h-.01,d-.013),oat,.008,(0,a,0))
    box((x-w*.48*cos(radians(a)),y+h*.5,z+w*.48*sin(radians(a))),(.024,h+.012,d),c,.011,(0,a,0))
    box((x,y+h+.008,z),(.46*w,.004,.195*d),gold,.002,(0,a,0))
def cup(x,y,z,m):
    turn((x,y,z),[(0,.055),(.014,.059),(.026,.064),(.124,.073),(.129,.07),(.123,.062),(.112,.062)],m,n=24)
    turn((x,y+.111,z),[(0,.061),(.004,.061)],dark)
    hoop((x+.076,y+.066,z),.049,.042,.011,m)
    hoop((x,y+.096,z),.072,.072,.005,oat,'xz')
def plate(x,y,z,r):
    turn((x,y,z),[(0,r*.63),(.008,r*.72),(.032,r),(.041,r),(.044,r*.955),(.023,r*.688),(.016,r*.56)],white,n=32)
    hoop((x,y+.037,z),r*.878,r*.878,.004,blue,'xz')
def fruit(x,y,z,m):
    turn((x,y,z),[(-.068,.023),(-.065,.046),(-.035,.069),(.013,.081),(.051,.077),(.071,.053),(.074,.034),(.06,.012)],m)
    sweep([(x,y+.056,z),(x+.014,y+.104,z)],.007,wal)
    leaf((x+.011,y+.094,z),x*8+z*3,.068,.025,.012,leaf1,False)
def pleat(x,y,z,w,h,d,m):
    def fold(u,v):
        return (x+w*(u-.5)*(1-.31*sin(v*pi)),y-h*v+.018*cos(u*31)*v,z+d*sin(u*pi*10+.42*v)+.041*cos(v*4.6))
    cloth(fold,50,12,m)
    for j in [.94,.97]: sweep([fold(i/50,j) for i in range(51)],.009,bronze,5)
    for j in range(6): hoop((x+w*(j/5-.5),y+.05,z+.028),.031,.071,.011,gold)

# Secciones de superelipse. El canto de una mesa y el vivo cosido siguen
# la misma curva aun cuando cambia la profundidad del mueble.
def signed(v, power):
    return (1 if v>=0 else -1)*abs(v)**power

def contour(w,d,n=48,power=.52):
    return [(w*.5*signed(cos(t*2*pi/n),power),d*.5*signed(sin(t*2*pi/n),power)) for t in range(n)]

def moulding(p,w,d,h,m,power=.4):
    b=bmesh.new()
    rings=[]
    for a,border in [(0,.44),(.10,.23),(.28,.19),(.39,.27),(.54,.06),(.75,0),(.92,.09),(1,.24)]:
        rings.append([b.verts.new((x,(a-.5)*h,z)) for x,z in contour(w-2*border*h,d-2*border*h,48,power)])
    for lo,hi in zip(rings,rings[1:]):
        for i in range(len(lo)): b.faces.new((lo[i-1],hi[i-1],hi[i],lo[i]))
    b.faces.new(rings[0])
    b.faces.new(rings[-1][::-1])
    part(b,p,m)

def pillow(p,size,m,rot=(0,0,0),trim=cord,power=.51,dimple=.0):
    # Vientre redondeado, canal de la costura, costadillos irregulares
    # y depresión central de botón. El eje fino es Y antes de girar.
    w,h,d=size
    b=bmesh.new()
    rings=[]
    path=[]
    for side in (-1,1):
        profile=[(.001,.96),(.19,1),(.52,.92),(.79,.73),(.961,.42),(1,.14),(.975,0)]
        for r,lift in (profile if side<0 else profile[-2::-1]):
            coords=[]
            for i,(x,z) in enumerate(contour(w*r,d*r,40,power)):
                a=i*pi/20
                folds=.038*sin(a*11+.47)+.023*cos(7*a)
                height=lift*(.5*h)-dimple*exp(-18*r*r)+h*folds*r*r*lift
                coords.append(Vector((x,side*height,z)))
            if not lift: path=coords
            rings.append([b.verts.new(c) for c in coords])
    for lo,hi in zip(rings,rings[1:]):
        for i in range(len(lo)): b.faces.new((lo[i-1],hi[i-1],hi[i],lo[i]))
    b.faces.new(rings[0])
    b.faces.new(rings[-1][::-1])
    part(b,p,m,rot)
    mat=Euler(tuple(map(radians,rot))).to_matrix()
    sweep([Vector(p)+mat@(v*1.025) for v in path+[path[0]]],min(.011,h*.075),trim,6)

def quilt(width,center_y,z,m):
    # El reverso también queda a la vista desde el plano isométrico.
    count=8 if width>1.2 else 3
    def surface(u,v):
        arch=sin(pi*u)**.72
        y=center_y+.548*(v-.5)+(.09*arch+.023*cos(6*pi*u))*v*v
        a=u*count
        b=v*2.46
        diamonds=(cos(pi*(a+b))*cos(pi*(a-b)))**2
        pinch=exp(-5*(sin(pi*a)**2+sin(pi*b)**2))
        depth=.052+.037*diamonds-.036*pinch
        return (width*(u-.5)*(1-.06*(1-v)),y,z+depth*(max(0,sin(pi*u)*sin(pi*v))**.31)+v*.046)
    cloth(surface,count*10,24,m,.011)
    for v in [.02,.98]: sweep([surface(i/48,v) for i in range(49)],.012,cord)
    for i in range(1,count):
        for j in [1,2]:
            x,y,z0=surface(i/count,j/2.46)
            oval((x,y,z0+.003),(.021,.021,.017),suede)
            oval((x,y,z0+.015),(.012,.012,.008),gold)

def scroll_arm(x,side,m):
    # Voluta tapizada, desde el frente del brazo hasta el hombro.
    points=[(x+side*.016*sin(t*pi),.6+.134*t*t-.053*sin(pi*t),-.421+.84*t) for t in (i/18 for i in range(19))]
    sweep(points,[.143+.022*cos(i*pi/9) for i in range(19)],m,24)
    for z in [-.42,.418]:
        y=.6 if z<0 else .732
        oval((x,y,z),(.164,.164,.069),m)
        hoop((x,y,z+.018*(1 if z>0 else -1)),.157,.157,.011,cord)
        for i in range(10):
            t=i*.2*pi
            oval((x+.120*cos(t),y+.120*sin(t),z+.05*(1 if z>0 else -1)),(.01,.01,.01),gold)

def quilt_roll(x,y,z,c):
    # Rollo de toalla con un espiral visible en el extremo.
    turn((x,y,z),[(-.22,.098),(-.202,.124),(.203,.124),(.22,.112)],c,(90,0,0),24)
    sweep([(x+.0051*i*cos(i*.25),y+.0051*i*sin(i*.25),z+.223) for i in range(23)],.009,cream)
    for d in [-.167,.167]:
        hoop((x,y,z+d),.124,.124,.009,cream)

def lotion(x,y,z,c,height):
    turn((x,y,z),[(0,.068),(.015,.077),(.76*height,.073),(.89*height,.05),(.92*height,.029),(height,.028)],c)
    turn((x,y+.29*height,z),[(0,.078),(.29*height,.076)],cream)
    turn((x,y+height,z),[(0,.036),(.042,.035)],wal)
    sweep([(x,y+height+.043,z),(x,y+height+.076,z),(x+.07,y+height+.076,z)],.011,steel)

for name,w,count in [('Sofa',2.86,3),('Butaca',1.04,1)]:
    begin()
    fabric=ivory if count>1 else lake
    for x in (-w/2+.145,w/2-.145):
        for z in (-.37,.36):
            turn((x,0,z),[(0,.049),(.021,.064),(.052,.049),(.082,.073),(.136,.087),(.18,.067)],wal)
            turn((x,.033,z),[(0,.062),(.011,.062)],bronze)
    moulding((0,.166,0),w-.05,.984,.099,wal)
    pillow((0,.25,0),(w,.249,1.012),fabric,trim=suede,power=.32)
    pillow((0,.609,.382),(w-.10,.321,.82),fabric,(84,0,0),cord,.39)
    wide=(w-.492)/count
    for i in range(count):
        x=(i-(count-1)*.5)*wide
        pillow((x,.384,-.1),(wide+.044,.225,.807),fabric,trim=cream,power=.42)
        pillow((x,.719,.229),(wide+.068,.298,.647+.019*cos(i*pi)),cream if count>1 else sky,(77,i*2-2,0),cord,.47,.051)
        oval((x,.697,.129),(.028,.025,.018),suede)
    for side in (-1,1):
        x=side*(w*.5-.115)
        pillow((x,.415,-.01),(.251,.518,.988),fabric,power=.46)
        scroll_arm(x,side,fabric)
        if count>1 or side==-1:
            p=(side*(w*.5-.48),.641,-.02)
            pillow(p,(.432,.184,.429),lake if side<0 and count>1 else red,(66,side*16,side*14),oat,.51,.031)
            oval((p[0]-.021*side,p[1]-.031,p[2]-.063),(.025,.025,.019),gold)
    quilt(w-.23,.573,.499,fabric)
    if count>1:
        def blanket(u,v):
            fold=sin(u*19+v*.73)*.021+.008*cos(u*31+v*2)
            t=min(1.,v/.325)
            return (.431+u*.596+.057*v+.018*sin(v*5),1.1-.159*max(0,1.-t*3.)-.947*max(0,v-.275)+fold*.47+.013*sin(u*5+v*3),.305-.365*cos(pi*t)+fold*.78-.045*v*v)
        cloth(blanket,38,30,lake,.014)
        for k in [.768,.798,.897,.956]:
            sweep([Vector(blanket(j/38,k))+Vector((0,0,.009)) for j in range(39)],.009,oat)
        for i in range(18):
            p=Vector(blanket(i/17,1))
            sweep([p,p+Vector((.011*sin(i),-.043,.007)),p+Vector((.017*sin(i),-.083+.011*sin(i*7),.017))],[.012,.009,.006],cream)
    end(name)

# Silla de madera curvada. Conserva el pivote de agarre en el centro del asiento.
begin()
moulding((0,-.028,0),.508,.513,.076,oak,.58)
pillow((0,.031,0),(.483,.109,.466),ivory,trim=suede,power=.63)
for s in (-1,1):
    for q in [-1,1]:
        sweep([(s*x,y,q*z) for x,y,z in [(.212,-.425,.216),(.216,-.41,.214),(.195,-.351,.198),(.162,-.179,.153),(.171,-.108,.17),(.18,-.057,.178),(.172,-.026,.17)]],[.021,.027,.021,.018,.032,.036,.033],wal,12)
    sweep([(s*.185,-.283,-.187),(s*.173,-.256,-.09),(s*.166,-.25,0),(s*.173,-.256,.09),(s*.185,-.283,.187)],.015,oak)
# Respaldo en arco con medallón, radios en abanico y abrazaderas de latón.
for k in (0,1):
    arch=[(.209*cos(a),.092+.447*sin(a),-.197-.084*sin(a)) for a in (j*pi/32 for j in range(33))]
    if not k:
        sweep([(.18,-.025,-.176)]+arch+[(-.18,-.025,-.176)],.03,wal,12)
    else:
        sweep([(x,y,z-.028) for x,y,z in arch],.006,rim)
for i in range(-2,3):
    sweep([(i*.042,.052,-.19),(i*.029,.201,-.226),(i*.036,.348,-.236),(i*.06,.539-.021*i*i,-.281+.004*i*i)],[.017,.016,.013,.016],oak,10)
for s in [-1,1]:
    turn((s*.205,.091,-.199),[(0,.034),(.018,.033)],gold)
oval((0,.342,-.245),(.106,.103,.031),wal)
oval((0,.342,-.246),(.085,.084,.038),rim)
oval((0,.342,-.246),(.062,.062,.043),lake)
end("Silla")
for name,w,d,h in [("Comedor",2.44,1.44,.78),("Ratona",1.62,.92,.45)]:
    begin()
    power=.39 if name=="Comedor" else .65
    moulding((0,h-.047,0),w,d,.094,oak,power)
    for delta,wood in [(.065,rim),(.103,wal)]:
        loop=contour(w-2*delta,d-2*delta,64,power)
        sweep([(x,h,z) for x,z in loop+[loop[0]]],.008,wood,6)
    moulding((0,h-.111,0),w-.241,d-.253,.089,wal,power)
    for s in [-1,1]:
        for q in [-1,1]:
            x=w*.5-.217
            z=d*.5-.227
            sweep([(s*(x+a),t*(h-.097),q*(z+a)) for t,a in [(0,0),(.04,.017),(.104,.009),(.22,-.021),(.46,-.058),(.62,-.052),(.82,.002),(.902,.006),(1.,-.01)]],[.036,.049,.045,.035,.031,.044,.068,.074,.067],wal,14)
            turn((s*x,0,q*z),[(0,.045),(.012,.053),(.027,.049)],bronze)
    if name=="Ratona":
        moulding((0,.13,0),1.231,.565,.044,rim,.75)
        for i in range(2): book((.241,.171+.057*i,.031),.386,.247,.055,[red,indigo][i],7+i*13)
        # Ovillo del tejido de mamá, guardado en el revistero.
        oval((-.29,.257,-.02),(.128,.104,.128),rose)
        for i in range(-3,4):
            t=i*.203
            hoop((-.29,.257+.099*sin(t),-.02),.134*cos(t),.133*cos(t),.009,red,'xz')
        sweep([(-.315,.235,.094),(-.34,.155,.198),(-.382,.153,.295),(-.413,.07,.321),(-.465,.059,.309)],.007,rose)
    else:
        for i in [-1,1]:
            for s in [-1,1]:
                for j in range(4):
                    angle=(j+.5)*pi/2
                    oval((i*.978+.054*cos(angle),.781,s*.477+.054*sin(angle)),(.046,.005,.015),rim,(0,-45-90*j,0))
    end(name)
begin()
for s in [-1,1]:
    for z in [-.96,.96]: rail(.29*s,z,.22,.22,.051)
box((0,.49,0),(.765,.736,2.15),wal,.035)
moulding((0,.891,0),.874,2.29,.078,oak)
box((0,.834,0),(.807,.049,2.19),rim,.018)
for side in [-1,1]:
    for j in range(-1,2):
        z=j*.697
        if side==-1 and j==0:
            for y in [.319,.698]:
                box((-.407,y,0),(.067,.302 if y<.5 else .202,.664),oak,.018)
                box((-.446,y,0),(.021,.17 if y<.5 else .122,.58),wal,.01)
            continue
        for x,w,h,d,m in [(.381,.055,.64,.662,oak),(.412,.029,.531,.551,rim),(.428,.018,.472,.492,wal),(.44,.023,.432,.452,oak)]:
            box((side*x,.482,z),(w,h,d),m,.01)
        oval((side*.475,.61,z+.144),(.035,.033,.033),gold)
for z,h,m in [(.72,.35,blue),(.458,.226,white),(-.439,.28,lake)]:
    turn((.01,.93,z),[(h*y,h*r) for y,r in [(0,.25),(.09,.28),(.29,.36),(.53,.35),(.71,.19),(.84,.134),(.97,.135),(1,.19)]],m,n=24)
for z in [-.439,.458,.72]:
    for j in range(3):
        angle=j*2.4+z
        h=.93+(.35 if z==.72 else .226 if z==.458 else .28)
        tip=(.01+.114*cos(angle),h+.106+j*.047,z+.115*sin(angle))
        sweep([(.01,h-.014,z),tip],.006,leaf1,6)
        blossom(tip,[tomato,oat,rose][j])
end("Aparador")
begin()
box((0,1,0),(1.,2.,1.16),lake,.08)
for y,h in [(.717,1.326),(1.692,.549)]:
    box((0,y,.57),(.986,h,.128),sky,.056)
    sweep([(.34,y+q*h*.225,.635+.086*(1.-q**4)) for q in [i/8 for i in range(-8,9)]],.033,steel,12)
    for s in [-1,1]: oval((.34,y+s*h*.225,.637),(.05,.042,.023),gold)
    for s in [-1,1]: box((s*.473,y,.511),(.072,h*.67,.051),bronze,.025)
for i in range(3):
    x=-.362+i*.217
    y=1.176-.099*(i%2)
    box((x,y,.644),(.197,.246,.017),oat,.008,(0,0,-9+i*8))
    for j in range(3): box((x,y-j*.043,.656),(.125-.02*j,.011,.006),blue,.003)
    oval((x,y+.098,.666),(.041,.039,.023),[tomato,leaf2,lemon][i])
for j in range(3): sweep([(-.334,1.73-.043*j,.647),(-.187+.04*j,1.73-.043*j,.647)],.009,gold)
box((0,.104,.629),(.712,.079,.016),glass)
for i in range(7): box((-.278+i*.093,.106,.641),(.064,.017,.013),black)
end("Heladera")
begin()
for s in [-1,1]:
    for v in [-1,1]:
        turn((s*.257,0,v*.254),[(0,.047),(.024,.061),(.059,.058),(.082,.038),(.127,.057)],wal,n=12)
    sweep([(s*.297,.123,.303),(s*.308,.294,.31),(s*.297,.596,.303)],.026,rim)
box((0,.36,0),(.623,.493,.616),wal,.04)
moulding((0,.645,0),.739,.719,.081,oak)
moulding((0,.594,0),.684,.654,.035,rim)
moulding((0,.119,0),.678,.679,.067,oak)
for y in [.254]:
    box((0,y,.323),(.546,.202,.056),rim,.018)
    box((0,y,.35),(.494,.152,.028),oak,.013)
    oval((0,y,.37),(.088,.047,.014),bronze)
    sweep([(.062*cos(t*pi/12),y-.05*sin(t*pi/12),.396+.013*sin(t*pi/12)) for t in range(13)],.011,gold)
    for s in [-1,1]:
        oval((s*.062,y,.388),(.022,.023,.022),gold)
        for k in [-1,1]: oval((s*.178,y+.017*k,.364),(.039,.011,.008),rim,(0,0,s*k*24))
end("MesaLuz")
begin()
# Continuous curved roof, sloped windscreen and wheel arches.
def body_shell(profiles,m):
    b=bmesh.new()
    sections=[]
    for z,w,lo,hi in profiles:
        section=[]
        for i in range(32):
            t=i*pi/16
            a=cos(t)
            d=sin(t)
            x=w*abs(a)**.5*(1 if a>0 else -1)
            y=(hi+lo)/2+(hi-lo)*.5*abs(d)**.52*(1 if d>0 else -1)
            section.append(b.verts.new((x,y,z)))
        sections.append(section)
    for a,c in zip(sections,sections[1:]):
        for j in range(32): b.faces.new((a[j-1],a[j],c[j],c[j-1]))
    b.faces.new(sections[0])
    b.faces.new(sections[-1][::-1])
    part(b,(0,0,0),m)
body_shell([(-2.206,.743,.424,.838),(-2.133,.957,.25,1.042),(-1.8,1.036,.223,1.114),(-1.265,1.051,.217,1.126),(-.57,1.034,.214,1.044),(.24,1.026,.213,1.039),(1.036,1.051,.219,1.043),(1.53,1.049,.227,1.02),(2.051,.987,.244,.88),(2.211,.812,.398,.796)],wine)
body_shell([(-1.899,.756,.86,1.008),(-1.449,.861,.877,1.409),(-1.179,.879,.866,1.55),(-.962,.9,.88,1.596),(-.13,.919,.886,1.631),(.452,.921,.863,1.584),(.769,.907,.853,1.447),(1.389,.834,.822,1.006)],glass)
body_shell([(-1.46,.718,1.397,1.465),(-1.21,.803,1.511,1.604),(-.77,.862,1.566,1.677),(-.156,.868,1.589,1.688),(.388,.847,1.55,1.66),(.647,.742,1.49,1.542)],wine)
for s in [-1,1]:
    for z in [-1.406,-.194,.559]:
        sweep([(s*.932,1.,z+(.615 if z>0 else (-.283 if z<-1 else .01))),(s*.874,1.279,z+(.317 if z>0 else 0)),(s*.717,1.561 if z>-1 else 1.464,z)],.054,wine)
    sweep([(s*.996,.533,-1.626),(s*1.029,.543,0),(s*1.01,.526,1.771)],.027,bronze)
    for z in [-1.455,1.455]:
        sweep([(1.033*s,.398+.454*sin(k*pi/16),z+.464*cos(k*pi/16)) for k in range(17)],.047,wine)
    for z in [-1.031,.108]: box((s*1.019,.857,z),(.064,.059,.219),steel,.026)
    oval((s*1.045,1.168,.914),(.157,.087,.107),wine)
    for z in [-1.455,1.455]:
        turn((s*1.004,.396,z),[(-.145,.346),(-.112,.397),(.114,.397),(.145,.346)],black,(0,0,90),28)
        turn((s*1.143,.396,z),[(-.041,.194),(-.021,.251),(.022,.251),(.041,.194)],steel,(0,0,90),24)
        oval((s*1.187,.396,z),(.052,.139,.139),dark)
    for z in [-1,1]:
        box((s*.63,.718,z*2.204),(.467,.214,.1),cream if z>0 else red,.047)
        box((s*.46,.384,z*2.226),(.942,.179,.152),black,.067)
        box((0,.402,z*2.318),(.561,.141,.024),white)
for i in range(4): box((0,.59+i*.065,2.239),(.653,.034,.044),black,.013)
for s in [-1,1]:
    for x in [-.63,.63]:
        for j in range(-2,3): box((x+.076*j,.717,s*2.257),(.014,.149,.013),gold if s>0 else wine,.006)
    for z in [-1.455,1.455]:
        for k in range(6):
            oval((s*1.187,.396+.173*cos(k*pi/3),z+.173*sin(k*pi/3)),(.017,.029,.029),black)
    sweep([(s*.749,1.112,.928),(s*.065,1.154,1.043)],.019,black)
    sweep([(s*.609,1.617,-1.095),(s*.609,1.76,-.938),(s*.609,1.761,.305),(s*.609,1.532,.551)],.037,steel)
for z in [-.778,.178]: sweep([(-.613,1.761,z),(.613,1.761,z)],.043,black)
oval((0,.861,2.171),(.094,.051,.023),gold)
end("Auto")

# Beds are aligned to the same footprint used by the pathfinding grid.
for name,w,fabric,edge in [("CamaMaximo",1.48,lake,sky),("CamaConstantino",1.48,red,wine),("CamaDoble",2.85,sky,lake)]:
    begin()
    for s in [-1,1]:
        x=s*(w/2-.071)
        for z,h in [(-1.72,1.32),(1.645,.55)]:
            rail(x,z,h,h,.074)
            oval((x,h,z),(.092,.094,.092),rim)
        box((x,.274,0),(.117,.224,3.25),wal,.028)
    box((0,.704,-1.733),(w-.16,1.092,.124),wal,.049)
    box((0,.949,-1.647),(w-.355,.452,.112),oak,.049)
    sweep([(i*w/30,1.256+.15*cos(i*pi/30)**2,-1.731) for i in range(-15,16)],.068,rim,16)
    pillow((0,1.154,-1.649),(w-.238,.145,.437),fabric,(-90,0,0),cord,.49)
    box((0,.268,1.636),(w-.14,.251,.116),oak,.036)
    box((0,.416,.005),(w-.064,.313,3.32),cream,.141,puff=.026)
    for q in ([-1,1] if w>2 else [0]):
        pillow((q*.648,.704,-1.133),(1.186,.305,.767),cream,(9,2+q*4,0),oat,.54,.036)
    pillow((0,.576,.455),(w+.074,.366,2.497),fabric,trim=edge,power=.22,dimple=.006)
    # Cubrepié que cae a ambos lados del colchón.
    def fold(u,v):
        t=2*u-1
        side=max(0,abs(t)-.769)/.231
        x=(w*.5+.076)*sin(t*pi*.61)
        y=.777-.346*side**1.59+.021*cos(u*43+v*1.4)+.009*sin(u*18+3*v)
        return (x,y,1.002+.626*v+.024*sin(u*7))
    cloth(fold,52,14,edge,.015)
    for v in [.119,.203,.861]:
        sweep([fold(k/52,v) for k in range(53)],.011,cream)
    box((0,.748,-.522),(w+.07,.101,.375),edge,.048,puff=.008)
    for j in range(-3,4):
        sweep([(j*w*.119,.772,.858),(j*w*.119,.773,1.003)],.013,cream)
    for s in range(-1,2):
        x=s*(.238 if w<2 else .55)
        if name=="CamaMaximo":
            # Bordados de planetas, con anillos inclinados.
            oval((x,.771,.23),(.072,.009,.072),edge)
            sweep([(x+.097*cos(i*pi/12),.776,.23+.028*sin(i*pi/12)+.039*cos(i*pi/12)) for i in range(25)],.006,cream)
        elif name=="CamaConstantino":
            # Relámpagos cosidos a la colcha.
            sweep([(x+u,.775,.23+v) for u,v in [(.043,-.093),(-.046,.01),(.048,-.014),(-.054,.097)]],.018,lemon)
        else:
            for j in range(6):
                a=j*pi/3
                oval((x+.066*cos(a),.778,.23+.066*sin(a)),(.048,.012,.026),edge,(0,-j*60,0))
            oval((x,.778,.23),(.043,.013,.043),cream)
    end(name)
begin()
box((0,.444,0),(1.376,.884,1.567),blue,.085)
box((0,.925,0),(1.484,.115,1.662),white,.044)
box((0,.984,0),(1.296,.035,1.464),glass,.016)
for sx in [-1,1]:
    for sz in [-1,1]:
        x,z=sx*.319,sz*.373
        turn((x,1,z),[(0,.227),(.028,.222),(.034,.19)],steel)
        turn((x,1.03,z),[(0,.199),(.018,.167)],black)
        for a in [0,90]:
            box((x,1.05,z),(.499,.031,.031),black,.012,(0,a,0))
for k in range(5):
    turn((.697,.796,(k-2)*.28),[(0,.066),(.061,.059)],ivory,(0,0,-90))
box((.694,.404,0),(.087,.579,1.308),steel,.041)
box((.739,.397,0),(.045,.442,1.145),glass,.022)
box((.793,.647,0),(.079,.061,1.037),white,.03)
turn((.32,1.064,.38),[(0,.191),(.026,.239),(.205,.253),(.217,.26)],red,n=28)
turn((.32,1.28,.38),[(0,.272),(.03,.262),(.059,.147),(.061,.052)],steel,n=28)
oval((.32,1.362,.38),(.068,.046,.068),black)
for s in [-1,1]:
    box((.32+s*.289,1.201,.38),(.15,.052,.161),black,.024)
end("Cocina")
begin()
box((0,.443,0),(.84,.872,2.48),lake,.057)
box((0,.93,0),(.991,.116,2.548),ivory,.042)
for j in [-1,0,1]:
    for y in [.269,.651]:
        box((.423,y,.824*j),(.062,.362,.781),sky,.029)
        box((.465,y,.824*j),(.032,.286,.687),lake)
        box((.504,y+.051,.824*j),(.065,.048,.272),gold,.019)
turn((0,.987,0),[(0,.18),(.038,.239),(.101,.314),(.116,.313)],blue)
for i in range(6):
    fruit(.146*sin(i*2.4),1.083+.073*(i%2),.146*cos(i*2.4),[tomato,lemon,leaf2][i%3])
# A pizza with one slice missing on the family cutting board.
box((0,1.014,-.785),(.744,.052,.823),oak,.025,(0,7,0))
for j in range(7):
    angle=j*pi/4
    sl=bmesh.new()
    pts=[(.011,0,0)]+[(.331*cos(k*.18-.36),0,.331*sin(k*.18-.36)) for k in range(5)]
    lo=[sl.verts.new(v) for v in pts]
    hi=[sl.verts.new((x,.039,z)) for x,_,z in pts]
    sl.faces.new(lo)
    sl.faces.new(hi[::-1])
    for k in range(len(lo)): sl.faces.new((lo[k-1],lo[k],hi[k],hi[k-1]))
    part(sl,(0,1.041,-.785),gold,(0,j*45,0))
    turn((.227*cos(angle),1.08,-.785-.227*sin(angle)),[(0,.044),(.008,.044)],red,n=12)
    oval((.32*cos(angle),1.068,-.785-.32*sin(angle)),(.028,.034,.125),rim,(0,j*45,0))
end("Mesada")
begin()
box((0,.427,0),(.828,.851,.647),lake,.047)
for s in [-1,1]:
    box((s*.198,.332,.319),(.371,.45,.071),sky,.034)
    box((s*.198,.326,.357),(.292,.339,.015),lake,.007)
    for k in range(5): box((s*.198,.19+k*.049,.369),(.247,.031,.028),sky,.01,(-18,0,0))
    oval((s*.077,.505,.372),(.028,.028,.039),gold)
    for y in [.205,.438]: box((s*.372,y,.364),(.029,.049,.016),bronze,.006)
moulding((0,.872,0),.931,.711,.093,white)
moulding((0,.064,0),.85,.657,.109,wal)
for i in range(7): hoop((0,.926+.011*i,.048),.349-.004*i,.225-.005*i,.012,white,'xz')
oval((0,.926,.048),(.318,.027,.188),sky)
turn((0,.949,.048),[(0,.033),(.01,.033)],steel)
sweep([(0,.906,-.231),(0,1.108,-.231)]+[(0,1.108+.111*sin(j*pi/16),-.12-.111*cos(j*pi/16)) for j in range(1,17)]+[(0,1.079,-.009)],.024,steel,12)
for s in [-1,1]:
    turn((s*.168,.91,-.221),[(0,.024),(.048,.029),(.066,.041)],red if s<0 else lake)
end("Lavamanos")
begin()
box((0,.468,0),(.847,.924,.812),white,.045)
for z,r,m in [(.397,.335,steel),(.434,.304,black),(.469,.243,glass)]:
    turn((0,.419,z),[(0,r),(.045,r),(.063,r-.022)],m,(90,0,0),32)
box((-.199,.82,.412),(.305,.092,.018),steel)
for x in [.149,.305]: turn((x,.82,.413),[(0,.042),(.037,.042)],lake,(90,0,0))
for z,r,m in [(.533,.249,steel),(.537,.224,black),(.555,.213,sky)]: hoop((0,.419,z),r,r,.013,m)
sweep([(.275*cos(k*.058),.419+.275*sin(k*.058),.531) for k in range(-6,7)],.026,white)
box((-.177,.83,.431),(.241,.071,.018),glass)
for i in range(4): oval((-.256+.053*i,.83,.444),(.012,.012,.008),aqua if i<3 else tomato)
for x in [.149,.305]:
    hoop((x,.82,.449),.05,.05,.007,steel)
    box((x,.837,.454),(.009,.031,.008),white)
end("Lavarropas")


# Living room. The TV, radio and hi-fi face local +Z.
begin()
for s in [-1,1]:
    for z in [-.241,.241]: rail(s*.869,z,.158,.158,.054)
box((0,.127,0),(1.994,.093,.638),wal,.038)
box((0,.376,-.282),(1.94,.439,.06),dark)
for x in [-.957,-.36,.36,.957]:
    box((x,.372,0),(.061,.453,.628),oak,.025)
for y,d,m in [(.571,.659,rim),(.621,.699,wal),(.654,.719,oak)]: moulding((0,y,0),2.088,d+.034,.046,m)
for s in [-1,1]:
    x=s*.66
    for z,w,h,m in [(.296,.529,.379,oak),(.32,.467,.31,rim),(.34,.428,.275,wal),(.35,.38,.228,oak)]:
        box((x,.365,z),(w,h,.032),m,.015)
    oval((s*.492,.41,.382),(.025,.027,.033),gold)
box((0,.354,0),(.686,.029,.63),wal)
box((0,.226,.06),(.622,.096,.466),black,.034)
box((-.084,.235,.295),(.345,.011,.015),steel,.005)
for j in range(3): book((-.067+.02*j,.379+.049*j,.16),.411,.268,.039,[wine,blue,wal][j],-6+j*6)
box((0,.702,-.106),(.69,.051,.283),black,.024)
box((0,.805,-.147),(.215,.218,.076),black,.016)
box((0,1.281,-.131),(1.717,.987,.106),black,.048)
box((0,1.284,-.083),(1.657,.918,.038),screen,.017)
box((0,.814,-.054),(.126,.014,.015),steel,.007)
for s in [-1,1]:
    x=s*1.303
    box((x,.064,0),(.427,.101,.422),dark,.035)
    box((x,.65,0),(.392,1.13,.395),wal,.035)
    box((x,.651,.195),(.363,1.087,.052),black,.024)
    for y,r in [(.382,.149),(.784,.131),(1.046,.066)]:
        for z,rad,m in [(.214,r,bronze),(.224,r*.92,glass),(.232,r*.758,black)]:
            turn((x,y,z),[(0,rad),(.017,rad),(.025,rad*.897)],m,(90,0,0),24)
        oval((x,y,.25),(r*.44,r*.44,.037),screen)
    for h in [.117,1.157]:
        for a in [-1,1]:
            oval((x+a*.146,h,.224),(.011,.011,.008),bronze)
    # Pequeñas rejillas de agudos con moldura protectora.
    for d in range(-2,3):
        box((x,1.046+.021*d,.271),(.104,.008,.014),wal,.004)
# Retro radio with perforated grille, carry handle and tuning knob.
box((.646,.812,.157),(.454,.268,.204),tomato,.05)
box((.646,.813,.255),(.409,.206,.022),oat,.011)
for i in range(7): box((.71,.744+i*.021,.271),(.223,.011,.014),dark,.005)
turn((.511,.762,.269),[(0,.034),(.022,.035),(.035,.028)],gold,(90,0,0))
for i in range(9):
    ang=(.2+i*.33)
    oval((.511+.056*cos(ang),.851+.056*sin(ang),.271),(.005,.009,.006),wal,(0,0,i*19-77))
sweep([(.492,.93,.157),(.501,.995,.157),(.535,1.017,.157),(.77,1.017,.157),(.792,.999,.157),(.796,.93,.157)],.016,black)
sweep([(.841,.92,.125),(.95,1.32,.131)],.008,steel)
end('Televisor')
begin()
turn((0,0,0),[(0,.048),(.021,.047),(.036,.039),(.04,.033)],gold,(90,0,0),24)
for i in range(12):
    a=i*pi/6
    oval((.043*cos(a),.043*sin(a),.021),(.005,.005,.012),wal)
box((0,.019,.041),(.011,.037,.006),black,.003)
end("DialRadio")

def tall_books(p,cols,seed):
    x,y,z=p
    for i in range(cols):
        h=rng.uniform(.234,.347)
        c=[wine,indigo,leaf1,bronze,lake,clay][(seed+3*i+i//2)%6]
        a=0 if i<cols-1 else -12
        u=x+.101*i
        box((u+.037*(a!=0),y+h/2,z),(.092,h,.26),c,.016,(0,0,a))
        if not a:
            box((u,y+h-.005,z),(.074,.011,.231),oat,.005)
            for k in [.15,.8]: box((u,y+h*k,z+.132),(.082,.015,.007),gold,.003)
            if i%3: box((u,y+h*.585,z+.134),(.054,.051,.007),ivory,.003)
def chest(p,w,h,d,c,roundtop=False):
    x,y,z=p
    box((x,y+h*.44,z),(w,h*.844,d),c,.062)
    box((x,y+h*.784,z),(w+.013,.039,d+.012),dark)
    box((x,y+h*.9,z),(w+.022,.18*h,d+.026),c,.029)
    if roundtop: oval((x,y+h*.972,z),(w*.5,.137,d*.49),c)
    for s in [-1,1]:
        sx=x+s*w*.314
        box((sx,y+h*.51,z),(w*.078,h,d+.039),dark,.021)
        box((sx,y+h*.776,z+d*.5+.026),(w*.121,.141*h,.025),gold,.012)
    box((x,y+h*.506,z+d*.5),(.34*w,h*.215,.031),bronze)
    box((x,y+h*.506,z+d*.5+.016),(.298*w,h*.16,.012),cream,.006)
for kind in ["Biblioteca","Archivo"]:
    begin()
    box((0,.84,-.205),(2.,1.555,.069),dark,.032)
    for s in [-1,1]: box((s*.973,.837,0),(.085,1.585,.495),oak,.032)
    for j in range(4):
        y=.128+.472*j
        box((0,y,0),(2.059,.078,.523),wal,.035)
        box((0,y,.262),(2.036,.028,.021),rim,.01)
        if j==3: break
        if kind=="Archivo":
            for i in range(3): chest((-.604+i*.602,y+.039,.03),.556,.363,.391,[suede,blue,clay][(i+j)%3])
        else:
            tall_books((-.863,y+.04,.09),6,j*5)
            if j!=1:
                for i in range(4):
                    book((-.012,y+.047+i*.077,.057),.418,.321,.068,[lake,clay,wal,indigo][i],5*i-6)
            else:
                for side in [-1,1]:
                    box((side*.294,y+.227,.027),(.028,.375,.389),rim,.009)
                box((0,y+.405,.024),(.604,.042,.412),wal,.012)
            tall_books((.35,y+.04,.09),5,j+2)
    moulding((0,1.604,0),2.148,.599,.106,oak)
    end(kind)
begin()
turn((0,0,0),[(0,.282),(.041,.28),(.082,.223),(.126,.112),(.178,.073),(.24,.051),(.3,.087),(.376,.041),(1.434,.039),(1.53,.064),(1.595,.04),(1.693,.055)],wal)
for i in range(5):
    a=i*2*pi/5
    sweep([(cos(a)*r,y,sin(a)*r) for r,y in [(.024,1.423),(.144,1.42),(.209,1.45),(.258,1.591)]],.023,oak)
    oval((.258*cos(a),1.595,.258*sin(a)),(.041,.045,.041),gold)
oval((0,1.725,0),(.077,.086,.077),rim)
# Double-sided knitted scarf with sag and woven ends.
for s in [-1,1]:
    def scarf(u,v):
        return (.279+.155*(u-.5)+.034*sin(5*v),1.579-v*(.834+s*.114)+.028*sin(3*u),s*(.035+.04*sin(pi*v))+.017*sin(10*u+3*v))
    cloth(scarf,12,14,lake)
    for k in [.89,.94]: sweep([scarf(i/12,k) for i in range(13)],.01,ivory)
    for i in range(7):
        p=Vector(scarf(i/6,1))
        sweep([p,p+Vector((.007*sin(i),-.081,.02))],.009,lake)
oval((-.194,1.581,.12),(.26,.035,.212),suede,(0,0,14))
oval((-.191,1.64,.12),(.163,.133,.14),suede,(0,0,14))
hoop((-.194,1.602,.12),.169,.142,.02,dark,'xz')
end("Perchero")

begin()
pot((0,0,0))
end("Ficus")
begin()
sweep([(-1.988,2.58,.242),(1.988,2.58,.242)],.034,wal)
for side in [-1,1]:
    oval((side*1.97,2.58,.242),(.083,.062,.062),gold)
    pleat(side*1.466,2.53,.242,.767,1.917,.079,ivory)
    hoop((side*1.466,1.526,.242),.276,.128,.019,bronze,'xz')
end("Cortinas")
begin()
book((-.453,.011,.032),.422,.322,.05,indigo,17)
book((-.413,.078,.046),.372,.297,.041,lake,-7)
sweep([(-.25,.146,.118),(-.531,.146,.025)],.013,lemon)
sweep([(-.531,.146,.025),(-.577,.146,.009)],[.013,.001],wal)
plate(.458,.002,-.033,.141)
cup(.452,.022,-.027,blue)
end("Merienda")

begin()
box((0,.012,0),(2.213,.02,.438),ivory,.009)
for s in [-1,1]:
    for k in [0,1]: box((0,.023,s*(.184-.024*k)),(2.185,.007,.012),blue,.003)
    for i in range(17): sweep([(s*1.1,.011,-.193+i*.024),(s*1.169,.005,-.194+i*.024+.007*sin(i))],.006,ivory,5)
    for x in [-.684,.684]:
        z=.446*s
        plate(x,.002,z,.188)
        box((x+.237,.017,z),(.098,.033,.234),rose,.016,(0,5,0))
        box((x+.237,.037,z),(.105,.013,.044),gold,.005)
        sweep([(x-.227,.014,z-.105),(x-.227,.018,z+.1)],.01,steel)
        oval((x-.227,.017,z-.095),(.024,.012,.041),steel)
turn((.074,.023,0),[(0,.103),(.03,.117),(.077,.19),(.129,.226),(.141,.218),(.137,.201),(.059,.117)],blue)
for x in [-.853,.853]:
    for j in range(2):
        h=.142+j*.031
        turn((x+.095*j,.024,0),[(0,.036),(.022,.044),(h*.63,.035),(h*.82,.019),(h,.021)],white if j else clay)
        oval((x+.095*j,h+.024,0),(.027,.019,.027),steel)
hoop((.074,.147,0),.22,.22,.007,ivory,'xz')
for i in range(6): fruit(.074+.124*cos(i*1.25),.171+i*.007,.121*sin(i*1.25),[lemon,tomato,leaf2][i%3])
fruit(.08,.267,.023,lemon)
end("VajillaMesa")
begin()
plate(0,.003,0,.238)
for j in range(2): plate(0,.053+j*.048,0,.227)
cup(.027,.167,.043,blue)
cup(-.106,.156,-.054,clay)
end("Vajilla")
begin()
turn((0,0,0),[(0,.198),(.029,.212),(.104,.179),(.121,.178),(.122,.154),(.069,.14)],blue)
hoop((0,.115,0),.172,.172,.011,oat,'xz')
end("Comedero")
# El centro de cada pieza coincide con la pinza de la mano.
begin()
box((0,0,0),(.152,.031,.042),suede,.014)
for s in [-1,1]:
    for v in [-1,1]: oval((s*.067,0,v*.017),(.024,.019,.025),rim)
end("Galletita")
begin()
oval((0,.025,0),(.123,.025,.216),dark)
oval((0,.049,0),(.119,.025,.212),ivory)
oval((0,.074,-.067),(.119,.091,.148),suede)
oval((0,.083,.007),(.123,.084,.081),cream)
oval((0,.078,.046),(.099,.057,.065),wal)
for s in [-1,1]: oval((.071*s,.128,-.124),(.038,.038,.041),suede)
oval((0,.146,-.138),(.025,.02,.032),black)
end("Pantufla")
begin()
box((0,.021,0),(.091,.04,.247),black,.02)
for i in range(5):
    for j in range(3):
        turn((-.023+j*.023,.043,-.081+i*.041),[(0,.009),(.008,.008)],tomato if i==0 else steel,n=10)
end("Control")
begin()
turn((0,0,-.058),[(0,.019),(.095,.019)],black,(90,0,0))
turn((0,0,.024),[(0,.019),(.027,.019),(.03,.009),(.035,.008)],gold,(90,0,0))
end("PilaControl")

def rucksack(body,trim):
    box((0,0,0),(.367,.444,.222),body,.103,puff=.017)
    box((0,-.079,.124),(.318,.222,.116),trim,.051,puff=.016)
    box((0,-.028,.187),(.27,.018,.013),dark,.006)
    oval((.096,-.049,.201),(.014,.027,.01),gold)
    box((0,.121,.134),(.072,.069,.025),suede,.012,(0,0,45))
    for s in [-1,1]:
        sweep([(s*.112,.157,-.046),(s*.152,.08,-.16),(s*.15,-.111,-.157),(s*.12,-.165,-.058)],.022,trim)
        sweep([(s*.17,-.155,.061),(s*.17,.134,.061),(s*.139,.193,.061),(s*.09,.221,.061),(0,.222,.061)],.009,ivory)
    hoop((0,.217,0),.067,.062,.016,black)
begin()
rucksack(indigo,lake)
end("Mochila")
begin()
rucksack(leaf1,suede)
turn((-.248,.241,0),[(0,.086),(.511,.086)],rose,(0,0,-90))
for x in [-.136,.136]:
    turn((x,.241,0),[(0,.091),(.034,.091)],dark,(0,0,-90))
end("Camping")
begin()
box((0,.092,0),(.487,.184,.325),wine,.038)
box((0,.189,0),(.481,.022,.324),gold,.011)
box((0,.205,0),(.442,.022,.282),rose,.011)
box((0,.342,-.191),(.483,.309,.06),wine,.025,(-16,0,0))
oval((0,.347,-.149),(.163,.118,.012),gold,(-16,0,0))
oval((0,.348,-.14),(.15,.105,.011),sky,(-16,0,0))
for i in range(18): oval((.141*cos(i*pi/9),.242,.093*sin(i*pi/9)),(.023,.023,.023),oat)
oval((0,.253,.097),(.044,.031,.037),aqua)
end("Joyero")
begin()
chest((0,0,0),.766,.395,.433,tomato)
sweep([(-.161,.39,0),(-.139,.486,0),(.139,.486,0),(.161,.39,0)],.031,black)
end("Herramientas")
begin()
chest((0,0,0),.797,.856,.902,oak)
for s in [-1,1]:
    for x in [-.322,.322]:
        for y in [.106,.734]: box((x,y,s*.451),(.144,.122,.047),bronze,.021)
    for y in [.291,.544]: box((0,y,s*.452),(.799,.018,.014),wal,.007)
    sweep([(-.141,.814,s*.316),(-.102,.901,s*.327),(.112,.901,s*.327),(.147,.814,s*.316)],.016,wal)
    for x in [-.25,.25]:
        box((x,.853,0),(.066,.028,.944),dark,.012)
        for z in [-.402,.402]: oval((x,.871,z),(.019,.009,.019),gold)
end("Baul")
begin()
chest((0,0,0),.835,.716,.906,suede,True)
for i in [-1,1]:
    sweep([(i*.263,.687+.139*sin(j*pi/20),.423*cos(j*pi/20)) for j in range(21)],.032,dark)
    hoop((i*.22,.312,.47),.057,.081,.01,gold)
sweep([(-.16,.346,.45),(-.113,.351,.554),(.113,.351,.554),(.16,.346,.45)],.022,wal)
for x in [-.243,.243]:
    box((x,.525,.472),(.096,.083,.024),gold,.009)
    box((x,.534,.492),(.057,.064,.019),bronze,.009)
for j in range(3):
    x=-.11+.113*j
    box((x,.207+.057*(j%2),.462),(.103,.131,.017),[oat,sky,rose][j],.01,(0,0,j*29-16))
    oval((x,.212+.057*(j%2),.474),(.032,.029,.01),[lake,indigo,wine][j])
end("Valija")
begin()
book((0,.014,0),.641,.467,.092,wal,9)
book((0,.126,0),.598,.415,.094,wine,-4)
for s in [-1,1]:
    for k in [-1,1]: box((s*.259,.231,k*.168),(.052,.009,.049),gold,.004)
end("Album")
begin()
for i in range(7):
    y=.043+i*.05
    hoop((0,y,0),.273+i*.012,.177+i*.011,.026,suede if i%2 else rim,'xz')
for i in range(16):
    a=i*pi/8
    sweep([(.269*cos(a),.032,.177*sin(a)),(.354*cos(a),.359,.256*sin(a))],.015,wal)
for j in range(3): box((.024*sin(j),.373+j*.092,0),(.539,.1,.362),[cream,rose,sky][j],.049,(0,j*6,0),.015)
end("Canasto")
begin()
box((0,.041,0),(.391,.078,.425),black,.038)
box((0,.262,-.116),(.351,.467,.209),tomato,.069)
box((0,.442,.013),(.397,.184,.389),tomato,.067)
box((0,.443,.208),(.315,.089,.027),black,.013)
for i in [-1,0,1]: oval((i*.079,.444,.231),(.022,.022,.012),lemon if i==0 else white)
turn((0,.077,.072),[(0,.086),(.035,.125),(.127,.132),(.174,.096),(.211,.091)],glass)
turn((0,.281,.072),[(0,.119),(.031,.103),(.041,.056)],steel)
hoop((.134,.191,.081),.061,.084,.02,black)
end("Cafetera")
begin()
for s in [-1,1]:
    x=s*.46
    hoop((x,.298,0),.269,.269,.029,black)
    hoop((x,.298,0),.242,.242,.012,steel)
    for i in range(12):
        a=i*pi/6
        sweep([(x,.298,0),(x+.241*cos(a),.298+.241*sin(a),0)],.0045,steel,5)
    turn((x,.298,-.037),[(0,.031),(.078,.031)],bronze,(90,0,0))
for chain in [[(-.46,.298),(-.08,.261),(-.171,.681),(-.46,.298)],[(-.151,.605),(.309,.672),(.465,.298)], [(-.08,.261),(.359,.543)],[(.326,.611),(.256,.812),(.316,.849)]]:
    sweep([(x,y,0) for x,y in chain],.022,tomato)
sweep([(.316,.84,-.226),(.316,.812,0),(.316,.84,.226)],.019,steel)
for s in [-1,1]: sweep([(.316,.84,.156*s),(.286,.857,.249*s)],.022,black)
oval((-.176,.713,0),(.124,.037,.074),wal)
hoop((-.08,.261,.041),.075,.075,.014,bronze)
sweep([(-.08,.261,.046),(-.154,.198,.076),(-.154,.198,.151)],.012,steel)
end("Bici")
begin()
box((0,.124,0),(.333,.153,.626),tomato,.061)
box((0,.237,-.021),(.282,.157,.337),glass,.072)
box((0,.316,-.042),(.278,.035,.237),tomato,.017)
for x in [-.178,.178]:
    for z in [-.196,.196]:
        turn((x-.041,.103,z),[(0,.092),(.017,.105),(.068,.105),(.081,.092)],black,(0,0,-90))
        turn((x-.046,.103,z),[(0,.064),(.092,.064)],gold,(0,0,-90))
    oval((x*.61,.147,.303),(.041,.034,.011),white)
sweep([(0,.18,-.242),(.016,.425,-.28)],.007,black)
oval((.016,.434,-.28),(.02,.02,.02),lemon)
end("AutoRC")
begin()
for i in range(4):
    box((0,.04+.042*i,0),(.589,.034,.421),black if i==2 else glass,.013)
box((0,.197,0),(.62,.052,.449),black,.023)
box((-.111,.139,.217),(.282,.019,.016),steel,.005)
oval((.236,.147,.225),(.015,.015,.009),aqua)
for i in range(12):
    box((.297,.086,(i-6)*.028),(.014,.066,.01),black,.004)
for s in [-1,1]:
    x=.148*s
    m=tomato if s>0 else aqua
    box((x,.254,-.029),(.235,.066,.112),m,.032)
    sweep([(x,.249,-.046),(x,.244,-.124),(x*.54,.238,-.171),(x*.47,.194,-.215)],.007,black)
    for j in [-1,1]:
        oval((x+j*.093,.247,.017),(.053,.049,.105),m,(0,j*15,0))
        turn((x+.074*j,.293,-.025),[(0,.025),(.018,.024)],black,n=12)
    for j in range(4):
        oval((x+.075+.022*cos(j*pi/2),.316,-.034+.022*sin(j*pi/2)),(.008,.006,.008),[gold,oat,leaf1,sky][j])
    for angle in [0,90]:
        box((x-.073,.317,-.028),(.015,.009,.058),oat,.004,(0,angle,0))
end("Consola")
begin()
box((0,.024,0),(.585,.048,.402),black,.024)
box((0,.268,-.169),(.589,.437,.041),screen,.02,(-8,0,0))
box((0,.274,-.145),(.529,.38,.022),blue,.011,(-8,0,0))
for k in range(4):
    for j in range(10): box((-.217+j*.048,.055,-.086+k*.044),(.041,.012,.032),steel,.005)
end("Portatil")
begin()
box((0,.153,0),(.662,.306,.479),blue,.08)
box((0,.295,0),(.678,.041,.504),sky,.018)
box((0,.319,0),(.622,.015,.429),dark,.007)
for j in range(5): box((0,.059+j*.046,.238),(.512,.014,.011),lake,.005)
for i in [-1,0,1]:
    x=i*.185
    turn((x,.313,0),[(0,.078),(.097,.078),(.142,.057),(.153,.031),(.192,.031)],[aqua,lemon,red][i+1])
    turn((x,.486,0),[(0,.036),(.04,.036)],oat)
    turn((x,.345,0),[(0,.081),(.051,.081)],oat)
end("Repuestos")
begin()
for i in range(5):
    x=1.04+i*.64
    def towel(u,v):
        return (x+.51*(u-.5)+.032*v*sin(4*v+i),1.749-v*(.627+i*.027)+.012*sin(u*6),4.34+.041*sin(u*12+v+i)+.083*v*v)
    cloth(towel,18,9,[lake,ivory,rose,indigo,sky][i])
    for k in [.86,.91]: sweep([towel(j/18,k) for j in range(19)],.009,oat)
    for s in [-1,1]: box((x+s*.167,1.744,4.34),(.032,.126,.078),rim,.015,(0,0,s*7))
sweep([(.61,1.757,4.34),(4.12,1.757,4.34)],.012,dark)
for x in [.61,4.12]: sweep([(x,0,4.34),(x,1.8,4.34)],.023,steel)
end("Tendedero")

# Table, floor and pendant versions share the emissive cloth slot.
for name,height,r in [('Velador',.402,.218),('Lampara',1.633,.318),('Colgante',0,.346)]:
    begin()
    if height:
        turn((0,0,0),[(0,.189),(.018,.203),(.055,.175),(.068,.101),(.085,.077),(.117,.064),(.165,.047),(height,.026)],bronze)
        if height<1: oval((0,.153,0),(.136,.153,.136),blue)
    else:
        sweep([(0,.12,0),(0,1.29,0)],.013,wal)
        turn((0,.1,0),[(0,.12),(.068,.068),(.127,.047)],gold)
    h=.9*r
    if height:
        turn((0,height,0),[(-h*.64,r),(-h*.53,r*.99),(.38*h,r*.74),(.64*h,r*.634)],shade,n=40)
    else:
        turn((0,height,0),[(h*k,r*f) for k,f in [(-.64,.992),(-.57,1.),(-.31,.983),(-.05,.92),(.25,.765),(.46,.574),(.55,.447),(.64,.21)]],shade,n=48)
    for j in range(18):
        a=pi*j/9
        top=.63 if height else .21
        profile=[(-.64,1.),(-.49,.99),(.38,.74),(.64,top)] if height else [(-.64,.992),(-.57,1.),(-.31,.983),(-.05,.92),(.25,.765),(.46,.574),(.55,.447),(.64,.21)]
        sweep([(r*cos(a)*f,height+h*k,r*sin(a)*f) for k,f in profile],.005,bronze if not height else ivory,5)
    hoop((0,height-.64*h,0),r,r,.012,bronze,'xz')
    if height: hoop((0,height+.64*h,0),.636*r,.636*r,.009,bronze,'xz')
    if not height:
        hoop((0,-.487*h,0),r,r,.009,bronze,'xz')
        oval((0,-.55*h,0),(.114,.089,.114),shade)
    end(name)
begin()
turn((0,0,0),[(0,.21),(.025,.218),(.06,.148),(.095,.072),(.145,.084),(.197,.059),(.391,.042),(.467,.092),(.516,.14),(.532,.302),(.561,.351),(.582,.345)],oak,n=32)
end("Pedestal")
begin()
for i in range(7):
    x=(i-3)*.134
    box((x,.216,0),(.128,.397,.587),oak,.018,(0,0,-i*.89))
for z in [-.298,.298]:
    for y in [.105,.362]: box((0,y,z),(.991,.052,.033),wal,.014)
for j in range(17):
    a=2.4*j
    stem=(.347*cos(a),.429+.12*sin(3*a),.173*sin(a))
    leaf(stem,a,.361,.138,.113,[leaf1,leaf3,leaf2][j%3],False)
    if j%2: blossom(Vector(stem)+Vector((.13*cos(a),.204,.11*sin(a))),[oat,tomato,lemon][j%3])
end("Jardinera")
begin()
sweep([(0,0,0),(.092,.8,0),(-.055,1.53,.058),(0,2.2,0)],[.26,.17,.128,.09],wal)
for i in range(11):
    a=i*2.4
    center=Vector((.654*cos(a),1.85+.095*i,.645*sin(a)))
    sweep([(.045,.98+.05*i,0),center*.75,center],[.091,.068,.036],oak)
    oval(center,(.65,.568,.598),[leaf3,leaf1,leaf1][i%3])
    for j in range(11):
        theta=j*2.4
        p=center+Vector((.42*cos(theta),.346+.135*sin(j),.41*sin(theta)))
        oval(p,(.284,.211,.241),[leaf1,leaf2,leaf1][(j+i)%3],(0,j*43,0))
        if j%4==0: oval(p,(.114,.128,.114),lemon)
oval((0,2.776,0),(.824,.6,.839),leaf1)
end("Naranjo")
begin()
for s in [-1,1]:
    for z in [-.203,.203]:
        sweep([(s*.332,.036,z),(s*.185,.766,z)],.034,steel)
        if s<0: turn((-.371,.114,z),[(0,.105),(.066,.105)],black,(0,0,-90))
    hoop((s*.452,.834,0),.111,.14,.02,black,"xz")
turn((0,.49,0),[(0,.16),(.05,.265),(.143,.373),(.22,.434),(.367,.454),(.396,.448),(.399,.424),(.358,.412),(.297,.392)],tomato,n=32)
turn((0,.768,0),[(0,.411),(.041,.423)],black)
for i in range(-6,7):
    x=i*.064
    z=sqrt(.441**2-x*x)
    sweep([(x,.89,-z),(x,.89,z)],.012,steel)
hoop((0,.889,0),.449,.449,.021,black,"xz")
for i in range(5):
    x=.117*(i-2)
    sweep([(x,.936-.005*k,-.201+.038*k+.035*sin(i)) for k in range(10)],.044,clay,10)
    for z in [-.106,.014,.131]: sweep([(x-.039,.96,z-.031),(x+.039,.961,z)],.008,wal)
end("Parrilla")
begin()
for s in [-1,1]:
    oval((.14*s,.539,0),(.084,.085,.061),suede)
    oval((.14*s,.539,.043),(.056,.061,.038),ivory)
    oval((.163*s,.229,.053),(.077,.128,.081),suede,(0,0,s*22))
    oval((.104*s,.091,.113),(.096,.097,.124),suede)
    oval((.104*s,.101,.213),(.064,.067,.034),ivory)
oval((0,.212,0),(.17,.185,.137),suede)
oval((0,.204,.09),(.124,.124,.06),ivory)
oval((0,.427,0),(.199,.181,.167),suede)
oval((0,.373,.149),(.104,.085,.056),ivory)
oval((0,.409,.201),(.033,.023,.02),dark)
for s in [-1,1]:
    oval((s*.078,.448,.159),(.022,.023,.016),black)
    oval((s*.076,.455,.173),(.006,.006,.006),white)
    oval((s*.05,.292,.138),(.062,.039,.022),red,(0,0,-s*22))
end("Peluche")
begin()
for x in [-.209,.209]:
    for z in [-.28,.28]: oval((x,.11,z),(.071,.11,.048),gold)
turn((0,.14,0),[(0,.3),(.11,.42),(.39,.493),(.473,.527),(.514,.524),(.536,.482),(.47,.436),(.22,.392),(.134,.349)],white,n=40)
turn((0,.436,0),[(0,.405),(.038,.419)],aqua,n=40)
hoop((0,.651,0),.525,.525,.011,gold,"xz")
hoop((0,.301,0),.437,.437,.015,blue,"xz")
end("Tina")
begin()
sweep([(0,.591,-.785),(0,.871,-.785),(0,.928,-.759),(0,.953,-.67),(0,.926,-.576),(0,.856,-.567)],.028,steel)
for s in [-1,1]: turn((s*.117,.586,-.77),[(0,.025),(.118,.024),(.131,.052),(.162,.047)],bronze)
end("Griferia")
begin()
oval((0,.56,.35),(.111,.093,.143),lemon)
oval((.012,.651,.418),(.082,.08,.082),lemon)
oval((.012,.64,.488),(.073,.026,.061),clay)
for x in [-.039,.068]: oval((x,.668,.471),(.012,.012,.012),black)
end("Pato")
begin()
for i in range(33):
    a=i*2.4
    r=.067+.014*(i%5)
    oval((.291*cos(a),.49+.021*sin(3.7*i),.564*sin(a)-.06),(r,r*.57,r*.91),white if i%4 else sky)
for j in range(4):
    hoop((.074*sin(j),.477,.35),.141+.032*j,.17+.032*j,.004,white,'xz')
end("Espuma")
begin()
for x in [-.32,.32]:
    for z in [-.319,.319]: rail(x,z,.21,.21,.039)
box((0,.507,0),(.841,.747,.798),wal,.042)
box((0,.936,0),(.968,.111,.841),oak,.047)
for s in [-1,1]:
    for j in range(3):
        if j==1 and s==-1: continue
        y=.269+j*.242
        box((s*.425,y,0),(.051,.22,.724),oak,.024)
        box((s*.456,y,0),(.02,.159,.663),rim,.01)
        sweep([(s*.465,y,-.128),(s*.514,y,-.113),(s*.514,y,.113),(s*.465,y,.128)],.016,gold)
for s in [-1,1]:
    box((0,.501,s*.401),(.749,.643,.035),oak,.016)
    for j in range(5):
        box((-.284+.142*j,.509,.428*s),(.131,.526,.022),wal,.009)
end("Cajonera")
begin()
turn((0,.071,0),[(-.064,.291),(.006,.297),(.044,.239),(.085,.197)],blue)
turn((0,.136,0),[(0,.045),(.197,.045),(.259,.072)],steel)
hoop((0,.401,0),.26,.26,.021,glass)
for j in range(8):
    a=j*pi/4
    sweep([(.246*cos(a),.401+.246*sin(a),0),(.04*cos(a),.401+.04*sin(a),.083)],.007,steel,6)
oval((0,.401,.083),(.059,.059,.041),gold)
box((.34,.147,.126),(.218,.289,.179),cream,.038,puff=.013)
box((.34,.315,.126),(.233,.057,.096),ivory,.023)
box((.34,.164,.209),(.205,.127,.029),red)
oval((.34,.164,.226),(.042,.049,.012),oat)
end("Ventilador")
begin()
for j in range(4):
    a=j*pi/2
    oval((.123*cos(a),.123*sin(a),0),(.112,.061,.016),aqua,(0,0,15+j*90))
end("Aspas")
begin()
turn((0,.239,0),[(-.086,.19),(-.05,.206),(.058,.201),(.099,.181)],tomato,(90,0,0),28)
turn((0,.239,.089),[(0,.185),(.012,.185),(.018,.17)],oat,(90,0,0),28)
hoop((0,.239,.109),.185,.185,.014,gold)
for i in range(12):
    a=i*pi/6
    box((.145*cos(a),.239+.145*sin(a),.109),(.029,.013,.011),black,.005,(0,0,i*30))
for a in [.48,2.075]: sweep([(0,.239,.121),(.118*cos(a),.239+.118*sin(a),.121)],.009,black)
for s in [-1,1]:
    sweep([(s*.142,.008,0),(s*.083,.092,0)],.021,black)
    sweep([(s*.09,.4,0),(s*.133,.467,0)],.017,bronze)
    turn((s*.149,.43,0),[(0,.103),(.04,.099),(.073,.066),(.087,.017)],lemon,(0,0,-s*26))
    sweep([(s*.146,.432,.016),(s*.145,.501,.015)],.013,bronze)
    oval((s*.147,.52,.012),(.022,.018,.022),bronze)
    sweep([(s*.14,.018,0),(s*.162,.018,.049)],.022,bronze)
oval((0,.239,.126),(.019,.019,.013),tomato)
sweep([(0,.437,.027),(.028,.493,.026)],.01,steel)
oval((.028,.487,.026),(.038,.02,.021),steel)
hoop((0,.407,0),.097,.104,.015,bronze)
end("Reloj")
for i,m in enumerate([tomato,lemon,aqua,indigo]):
    begin()
    box((0,0,0),(.15,.078,.093),m,.012)
    for s in [-1,1]: turn((s*.036,.039,0),[(0,.024),(.016,.024),(.02,.019)],m,n=12)
    end("Bloque"+str(i))


# Cabriole-legged tables for valuables, wall joinery and worn travel gear.
begin()
for s in [-1,1]:
    for k in [-1,1]:
        sweep([(s*x,y,k*z) for x,y,z in [(.251,.014,.185),(.243,.076,.179),(.209,.264,.134),(.218,.342,.149),(.254,.414,.17),(.232,.494,.17)]],[.036,.031,.023,.032,.048,.042],wal,12)
box((0,.456,0),(.533,.088,.362),wal,.021)
for y,w,d,c in [(.506,.616,.434,rim),(.539,.655,.476,oak)]:
    moulding((0,y,0),w,d,.052,c,.68)
end("Banquito")
begin()
for s in [-1,1]:
    for x in [-.266,.266]:
        for y,h in [(-.528,.754),(.406,.926)]:
            for z,w,k,m in [(.064,.481,h,oak),(.079,.429,h-.051,rim),(.09,.383,h-.106,wal),(.101,.342,h-.145,oak)]:
                box((x,y,s*z),(w,k,.024),m,.011)
    box((.511,-.086,.079*s),(.106,.28,.044),bronze,.021)
    # Collar, cuello y pomo con espacio para las falanges de los gemelos.
    turn((.512,-.048,.099*s),[(0,.038),(.008,.039),(.013,.023),(.04,.021)],gold,(90*s,0,0))
    oval((.512,-.048,.151*s),(.043,.045,.04),gold)
    turn((.512,-.152,.104*s),[(0,.018),(.008,.019)],black,(90*s,0,0))
    turn((0,.416,.06*s),[(0,.035),(.024,.034),(.031,.019)],gold,(90*s,0,0))
    for y in [-.899,.0,.89]: turn((-.624,y,.059*s),[(-.091,.027),(.091,.027)],bronze)
end("Puerta")
begin()
for s in [-1,1]:
    for j in [-1,1]:
        box((.362*s,0,.06*j),(.061,1.243,.058),ivory,.017)
        for y in [-.59,.19,.59]:
            box((0,y,.061*j),(.761,.064,.069),ivory,.021)
    box((0,0,.056*s),(.034,1.237,.041),oak)
    sweep([(.23,-.127,.076*s),(.23,-.091,.133*s),(.23,.042,.133*s),(.23,.054,.076*s)],.016,gold)
end("Ventana")
begin()
for s in [-1,1]:
    for layer,m in enumerate([wal,rim,oak,gold,cream]):
        p=.494-layer*.019
        z=.017+layer*.009
        box((s*p,0,z),(.026,2*p+.024,.033),m)
        box((0,s*p,z),(2*p+.024,.026,.033),m)
end("Marco")
begin()
box((0,0,0),(.488,.153,.052),wal,.02)
for j in [-1,0,1]:
    x=j*.145
    oval((x,.008,.044),(.022,.025,.029),gold)
    hoop((x,-.047,.059),.053,.063,.008,steel)
    for s in [-1,1]:
        sweep([(x,-.096,.061),(x+.033*s,-.217,.061)],.012,gold)
        box((x+.049*s,-.208,.061),(.043,.019,.022),bronze)
end("Llaves")
begin()
box((0,.021,0),(.476,.036,.459),rim,.016)
for s in [-1,1]:
    box((s*.231,.048,0),(.015,.049,.449),suede,.007)
    box((0,.048,s*.218),(.456,.041,.012),suede,.006)
box((0,.204,-.323),(.471,.407,.016),suede,.008,(-31,0,0))
box((0,.211,-.316),(.433,.367,.012),cream,.006,(-31,0,0))
for j in range(6):
    box((-.182+j*.072,.069,-.221),(.038,.057,.011),[tomato,leaf1][j%2],.005,(-31,0,0))
oval((0,.231,-.309),(.092,.083,.021),tomato,(-31,0,0))
leaf((0,.296,-.346),.02,.088,.029,.05,leaf1,False)
end("CajaPizza")
begin()
# A removable quarter, with a rolled crust.
def wedge(u,v):
    a=.036+1.493*u
    return (.197*v*cos(a),.017+.002*sin(u*14)*v,.197*v*sin(a))
cloth(lambda u,v:wedge(u,.026+.974*v),12,4,lemon,.016)
sweep([wedge(j/16,1) for j in range(17)],.019,rim)
for x,z in [(.069,.045),(.042,.139),(.139,.069)]:
    turn((x,.021,z),[(0,.026),(.007,.026)],tomato)
    oval((x+.02,.029,z+.014),(.013,.005,.009),leaf1)
end("Porcion")
begin()
turn((0,0,0),[(0,.056),(.014,.064),(.054,.063),(.091,.055),(.182,.056),(.216,.066),(.262,.061),(.307,.027),(.366,.026)],aqua,n=24)
turn((0,.348,0),[(0,.031),(.041,.031)],tomato)
turn((0,.091,0),[(0,.057),(.091,.057)],tomato)
for y in [.094,.181]: hoop((0,y,0),.057,.057,.004,oat,'xz')
oval((0,.132,.054),(.029,.028,.006),oat)
end("Gaseosa")
begin()
turn((0,0,0),[(-.312,.125),(-.283,.208),(-.211,.277),(-.024,.291),(.127,.254),(.227,.167),(.279,.071),(.331,.078),(.393,.142)],suede,n=24)
for i in range(11):
    a=i*2*pi/11
    sweep([(cos(a)*r,y,sin(a)*r) for r,y in [(.222,.17),(.104,.265),(.054,.317),(.131,.391)]],[.021,.017,.014,.026],suede)
for y in [.269,.295,.314]: hoop((0,y,0),.102,.097,.015,wal,"xz")
hoop((.134,.279,.036),.064,.044,.011,wal)
sweep([(.066,.304,.033),(.17,.147,.14),(.193,.028,.241)],.014,wal)
box((.001,.037,.273),(.189,.126,.026),ivory,.013,(14,0,9))
end("Bolsa")
begin()
oval((0,.172,0),(.326,.073,.315),white)
turn((0,0,0),[(0,.223),(.043,.241),(.184,.163),(.261,.337),(.39,.362),(.416,.356),(.421,.274),(.309,.228)],white)
turn((0,.316,0),[(0,.219),(.016,.233)],blue)
box((0,.552,-.296),(.557,.589,.246),white,.098)
box((0,.838,-.296),(.569,.059,.259),cream,.023)
oval((0,.872,-.293),(.052,.017,.032),steel)
hoop((0,.426,.012),.323,.332,.038,oat,'xz')
for x in [-.18,.18]: box((x,.433,-.245),(.072,.067,.104),steel,.028)
end("Inodoro")
begin()
box((0,.218,0),(.794,.424,.465),wal,.05)
box((0,.469,0),(.911,.078,.543),oak,.035)
for x in [-.29,.29]:
    turn((x,.512,0),[(0,.067),(.018,.072),(.029,.059),(.042,.053),(.073,.038),(.203,.013)],gold)
    oval((x,.712,0),(.037,.033,.037),oat)
for i in range(3): book((.018*i,.51+.057*i,.004),.345,.252,.045,[lake,indigo,red][i],-7+i*12)
for s in [-1,1]:
    for z in [-.19,.19]:
        turn((s*.36,0,z),[(0,.05),(.075,.044),(.156,.026),(.203,.046),(.389,.035),(.446,.053)],oak,n=12)
    box((s*.205,.124,.238),(.36,.11,.02),oak,.009)
end("ConsolaPasillo")

# Carpintería completa en los cortes de pared y descansos de escalera.
# Un único tramo para ambos sentidos. Huella de 26 cm y alzada de 16 cm.
runner=color("Granate","9b3c36")
for recessed in (False, True):
    begin()
    for i in range(7):
        z=.13+i*.26
        y=(i+1)*.16
        box((0,(y-.054)/2,z),(1.462,y-.054,.261),wal,.018)
        box((0,y-.039,z-.014),(1.528,.063,.286),oak,.021)
        sweep([(-.74,y-.037,z-.151),(.74,y-.037,z-.151)],.022,rim,10)
        # La alfombra dobla alrededor de la nariz de cada peldaño.
        section=[(y-.164,z-.134),(y-.055,z-.134),(y-.041,z-.173),(y-.017,z-.177),(y+.005,z-.164),(y+.008,z-.142),(y+.008,z+.131)]
        def carpet(u,v):
            h,depth=section[round(v*6)]
            return ((u-.5)*.892,h,depth)
        cloth(carpet,2,6,runner,.009)
        for s in [-1,1]:
            for w,r,c in [(.435,.012,cream),(.38,.012,gold),(.348,.006,oat)]:
                sweep([(s*w,h+.007,d-.005) for h,d in section],r,c,6)
            x=s*.684
            if recessed:
                pass
            elif i in [0,6]:
                turn((x,y,z),[(0,.091),(.11,.092),(.136,.074),(.192,.048),(.324,.043),(.432,.061),(.583,.046),(.611,.073),(.752,.065)],wal)
                oval((x,y+.79,z),(.089,.093,.089),rim)
                hoop((x,y+.654,z),.073,.073,.012,gold,"xz")
            else:
                turn((x,y,z),[(0,.041),(.073,.045),(.104,.026),(.181,.027),(.26,.044),(.359,.03),(.65,.027)],rim,n=12)
            oval((s*.474,y-.113,z-.147),(.027,.025,.027),gold)
            for j in [-1,1]:
                box((s*.297,y+.021,z+.04*j),(.079,.008,.011),cream,.004,(0,s*j*36,0))
        sweep([(-.487,y-.123,z-.155),(.487,y-.123,z-.155)],.011,bronze,8)
    for s in ([] if recessed else [-1,1]):
        x=s*.684
        sweep([(x,.817,.074),(x,.833,.157),(x,1.76,1.656),(x,1.772,1.787)],.057,wal,14)
        sweep([(s*.737,.817,.074),(s*.737,1.76,1.656)],.009,bronze)
        sweep([(s*.733,.046,.015),(s*.733,1.016,1.606),(s*.733,1.033,1.801)],.049,rim,10)
        for i in range(3):
            box((s*.735,.246+.068*i,1.451+i*.13),(.033,.34+i*.128,.116),oak,.015)
    if not recessed:
        # Paneles de roble en la contrahuella posterior visible desde la cocina.
        for x in [-.347,.347]:
            box((x,.53,1.816),(.67,1.018,.043),oak,.019)
            box((x,.53,1.838),(.582,.91,.026),rim,.012)
            box((x,.53,1.855),(.54,.872,.019),wal,.009)
            box((x,.53,1.863),(.491,.809,.021),oak,.01)
        box((0,.081,1.843),(1.484,.126,.079),wal,.021)
    end("EscaleraBajada" if recessed else "Escalera")

# Brocal del hueco superior. El mismo tramo girado se ve por debajo del piso.
begin()
for s in [-1,1]:
    x=s*.821
    box((x,-.61,.91),(.084,1.26,1.885),dark,.009)
    box((x,.016,.924),(.13,.062,1.942),oak,.024)
    for j in range(6):
        z=.102+.342*j
        if j in [0,5]:
            turn((x,0,z),[(0,.082),(.13,.082),(.18,.056),(.48,.042),(.61,.072),(.71,.064)],wal)
            oval((x,.768,z),(.085,.083,.085),rim)
            hoop((x,.616,z),.072,.072,.009,gold,"xz")
        else:
            turn((x,.04,z),[(0,.04),(.064,.046),(.13,.023),(.34,.037),(.49,.025),(.6,.045)],rim,n=12)
    sweep([(x,.654,.079),(x,.654,1.846)],.057,wal,12)
    sweep([(s*.875,.654,.11),(s*.875,.654,1.77)],.009,bronze)
for j in range(-2,3):
    turn((j*.28,.02,1.812),[(0,.044),(.15,.024),(.29,.036),(.49,.024),(.625,.044)],rim,n=12)
sweep([(-.82,.654,1.812),(.82,.654,1.812)],.057,wal,12)
box((0,-.608,1.859),(1.641,1.29,.082),dark,.018)
box((0,.017,1.844),(1.642,.059,.124),oak,.016)
box((0,-.02,-.025),(1.61,.055,.084),rim,.014)
box((0,-1.29,.91),(1.61,.05,1.88),dark)
end("BarandaHueco")
for window in [True,False]:
    begin()
    for s in [-1,1]:
        for j in [-1,1]:
            box((s*.837,1.082,.122*j),(.128,2.164,.074),oak,.016)
            box((s*.908,1.082,.097*j),(.044,2.164,.08),rim,.016)
            box((s*.849,.19,.12*j),(.177,.38,.11),wal,.022)
            box((s*.85,2.097,.127*j),(.171,.176,.112),rim,.028)
            oval((s*.851,2.099,.188*j),(.051,.051,.017),gold)
        if window:
            for k in range(4):
                box((s*(.11+.192*k),.372,0),(.182,.71,.254),oak,.021)
    box((0,2.17,0),(1.94,.121,.369),wal,.024)
    box((0,2.255,0),(2.08,.078,.415),rim,.027)
    if window:
        box((0,.758,0),(1.866,.095,.413),rim,.027)
        for x in [-.707,.707]:
            pleat(x,2.128,.233,.367,1.324,.057,ivory)
            hoop((x,1.438,.236),.151,.094,.018,gold,'xz')
        sweep([(-.972,2.178,.244),(.972,2.178,.244)],.022,bronze)
    else:
        box((0,.029,0),(1.711,.059,.317),bronze,.02)
    end("MarcoVentana" if window else "MarcoPuerta")

# Mecanismos recuperables: eje con hilo, engranaje y muelle.
begin()
turn((-.065,.011,0),[(0,.082),(.026,.088),(.031,.054),(.148,.054),(.151,.088),(.18,.084)],rim)
for i in range(6): hoop((-.065,.05+i*.018,0),.055,.055,.012,sky,'xz')
sweep([(-.058,.05,.059),(-.09,.017,.136),(-.19,.017,.155),(-.213,.018,.071),(-.17,.017,.04)],.009,sky)
turn((.091,.026,.041),[(0,.076),(.022,.076),(.027,.048),(.05,.028)],gold)
for i in range(10):
    a=i*pi/5
    box((.091+.077*sin(a),.036,.041+.077*cos(a)),(.031,.023,.035),gold,.005,(0,i*36,0))
sweep([(.047+.027*sin(i*.5),.044+.027*cos(i*.5),-.026-.002*i) for i in range(72)],.007,steel,6)
end("Piezas")
begin()
for j in range(3): book((.018*j,.014+.058*j,0),.43,.317,.055,[lake,indigo,red][j],-7+j*13)
for j in range(3):
    sweep([(.31,.016,-.069+.05*j),(.54,.016,.053+.037*j)],.012,[gold,red,blue][j])
end("Cuadernos")
begin()
# Láminas, útiles y pequeños objetos propios de cada habitación.
box((0,.036,0),(2.15,.075,.51),wal,.033)
for x in [-.84,.84]:
    sweep([(x,.005,-.19),(x,-.323,-.19),(x,-.323,-.161),(x,.006,.163)],.024,bronze)
for j in range(5):
    x=-.88+j*.25
    turn((x,.077,0),[(0,.093),(.051,.109),(.247,.109),(.262,.096),(.285,.095)], [blue,white,lake,oat,red][j])
    turn((x,.352,0),[(0,.105),(.028,.107),(.047,.034),(.064,.027)],rim)
    box((x,.23,.105),(.126,.079,.014),cream,.006)
pot((.758,.076,.001),True)
sweep([(-.627,-.08,.126),(.631,-.08,.126)],.017,gold)
for j in range(4):
    x=-.487+j*.283
    sweep([(x,-.087,.115),(x,-.476,.136)],.017,steel)
    oval((x,-.489,.141),(.065,.093,.029),bronze if j%2==0 else steel)
end("Especiero")
begin()
box((0,.017,0),(1.87,.036,.45),oak,.016)
for j in range(5):
    x=-.744+.354*j
    m=[red,blue,lemon,lake,cream][j]
    turn((x,.037,.001),[(0,.141),(.014,.153),(.326,.153),(.342,.142)],steel)
    turn((x,.061,0),[(0,.155),(.285,.155)],m)
    box((x,.188,.159),(.145,.121,.017),ivory,.008)
    hoop((x,.37,.006),.142,.142,.013,black,'xz')
for x in [-.702,.702]:
    sweep([(x,-.21,-.161),(x,.01,.174)],.018,steel)
end("Pinturas")
begin()
box((0,.61,0),(.68,.078,.567),wal,.038)
for s in [-1,1]:
    x=s*.267
    rail(x,.225,.591,.578,.036)
    rail(x,-.196,.591,.578,.036)
    sweep([(x,.62,-.207),(x,.945,-.252),(x,1.254,-.316)],.032,wal)
pillow((0,.683,0),(.693,.201,.598),lake,trim=sky,power=.56)
pillow((0,1.074,-.261),(.741,.174,.46),lake,(-80,0,0),sky)
for x in [-.168,0,.168]: oval((x,1.078,-.183),(.021,.021,.016),gold)
for s in [-1,1]:
    x=.316*s
    sweep([(x,.644,.172),(x,.796,.201),(x,.88,.167),(x,.891,.058),(x,.911,-.201)],.033,wal,12)
    pillow((x,.917,-.023),(.105,.064,.318),lake,(4,0,0),sky)
    oval((x+s*.032,.841,.182),(.014,.022,.022),gold)
    for z in [-.196,.225]: hoop((s*.267,.076,z),.029,.029,.008,gold,"xz")
end("SillonEscritorio")

# Aparador de baño con respaldo, espejo de latón, jabón y cepillos.
begin()
for s in [-1,1]:
    sweep([(s*.337,.91,-.254),(s*.37,1.265,-.27),(s*.37,1.65,-.27)],.026,wal)
    oval((s*.37,1.615,-.248),(.057,.063,.05),gold)
turn((0,1.62,-.283),[(0,.403),(.042,.416),(.076,.405)],wal,(90,0,0),48)
turn((0,1.62,-.209),[(0,.377),(.027,.368)],steel,(90,0,0),48)
hoop((0,1.62,-.187),.39,.39,.024,gold)
for i in [0,1]:
    sweep([(-.288+.072*i,1.603,-.178),(-.079+.071*i,1.887,-.178)],.012 if i else .021,sky)
turn((-.359,.91,-.16),[(0,.045),(.137,.059)],oat)
for s in [-1,1]:
    sweep([(-.362,.952,-.16),(-.355+s*.046,1.182,-.14)],.01,tomato if s<0 else aqua)
    box((-.355+s*.046,1.173,-.118),(.022,.044,.026),white,.008)
lotion(.347,.914,-.134,aqua,.18)
end("Espejo")
begin()
# Barral, toallas colgantes y estante sobre la bañera.
box((0,1.887,.261),(1.74,.083,.389),wal,.028)
for x in [-.732,.732]:
    sweep([(x,1.747,.111),(x,1.747,.387),(x,1.77,.387),(x,1.844,.387)],.032,bronze)
sweep([(-.776,1.68,.28),(.776,1.68,.28)],.023,gold)
for x,h,c in [(-.286,.773,lake),(.262,.593,ivory)]:
    def hanging(u,v):
        return (x+.48*(u-.5)+.031*v*sin(v*3.2),1.712-h*v+.022*v*cos(13*u),.312+.032*sin(u*16)-.028*sin(3.42*v))
    cloth(hanging,22,8,c,.014)
    for v in [.84,.91]:
        sweep([hanging(i/22,v) for i in range(23)],.009,rim)
for j in range(3): lotion(-.644+.203*j,1.93,.221,[rose,blue,white][j],.255-.052*j)
for j in range(2): quilt_roll(.291+j*.25,2.048,.264,[lake,sky][j])
end("Toallero")

begin()
# Bacha esmaltada. Borde curvo y grifo de cuello alto.
box((0,.495,0),(.94,.958,1.58),lake,.052)
for side in [-1,1]:
    for i in [-1,1]:
        box((side*.474,.534,i*.383),(.048,.727,.715),sky,.022)
        box((side*.496,.534,i*.383),(.033,.61,.598),lake,.016)
        oval((side*.533,.758,i*.157),(.039,.042,.042),gold)
box((0,.971,0),(1.072,.099,1.68),cream,.041)
for x in [-.326,.326]: box((x,1.048,0),(.067,.093,.952),white,.032)
for z in [-.461,.461]: box((0,1.048,z),(.704,.093,.071),white,.032)
box((0,1.024,0),(.615,.018,.872),sky,.009)
turn((0,1.031,0),[(0,.056),(.004,.06)],steel)
for i in range(5): box((-.446,1.026,-.288+i*.144),(.134,.019,.021),steel,.009)
sweep([(-.427,1.021,.014),(-.427,1.25,.014)]+[(-.267-.16*cos(i*pi/15),1.25+.16*sin(i*pi/15),.014) for i in range(1,16)]+[(-.107,1.198,.014)],.027,steel,12)
for s in [-1,1]: turn((-.434,1.022,s*.181),[(0,.036),(.082,.033),(.107,.055),(.126,.051)],bronze)
lotion(.281,1.021,.632,aqua,.196)
for i in range(3): plate(.161,1.023+i*.029,-.627,.176)
end("Bacha")

begin()
# Cesto de madera, ropa limpia apilada y frascos para el lavadero.
for s in [-1,1]:
    box((0,.19,s*.206),(.65,.29,.047),oak,.023)
    box((s*.297,.183,0),(.047,.28,.397),oak,.02)
for i in range(7):
    y=.051+i*.043
    for s in [-1,1]: box((0,y,s*.233),(.657,.022,.02),rim,.01)
for j,c in enumerate([lake,cream,red,indigo]):
    box((0,.293+j*.067,.007*j),(.534,.075,.39),c,.037,(0,2*j-4,0),.013)
    sweep([(-.216,.316+j*.067,.209),(.175,.315+j*.067,.212)],.009,cord)
end("RopaLimpia")

begin()
# Zapatillas junto a la mochila, cordones y costura de suela.
for side in [-1,1]:
    x=.111*side
    for y,c in [(.036,cream),(.073,red)]:
        oval((x,y,0),(.099,.043,.198),c)
    oval((x,.113,-.061),(.094,.065,.128),wine)
    oval((x,.167,-.079),(.064,.02,.069),dark)
    oval((x,.086,.128),(.089,.036,.071),cream)
    for i in range(3):
        z=.019+.028*i
        sweep([(x-.054,.121,z),(x,.163-i*.011,z+.012),(x+.054,.123,z)],.007,oat)
end("Zapatillas")

begin()
# Maceta de barro con helecho colgante.
turn((0,.426,0),[(0,.119),(.036,.165),(.197,.235),(.221,.231),(.249,.258),(.287,.253)],clay,n=28)
turn((0,.684,0),[(0,.246),(.013,.245)],dark)
for j in range(3):
    a=j*2*pi/3
    sweep([(0,1.52,0),(.277*cos(a),.715,.277*sin(a)),(.159*cos(a),.411,.159*sin(a)),(0,.358,0)],.009,ivory)
for j in range(8):
    a=j*2.4
    d=Vector((cos(a),0,sin(a)))
    path=[Vector((0,.687,0))+d*(.34*sin(i/9*pi*.604))+Vector((0,.1*sin(i*.544)-.007*i*i,0)) for i in range(10)]
    sweep(path,.009,leaf3)
    for k in range(2,10):
        leaf(path[k],a+(-1 if k%2 else 1),.16-.006*k,.054,-.077,[leaf1,leaf2,leaf3][(j+k)%3],False)
end("ColganteVerde")

begin()
# Pelota cosida. Cada cara del icosaedro se trunca en un hexágono,
# las doce puntas se convierten en pentágonos.
b=bmesh.new()
bmesh.ops.create_icosphere(b,subdivisions=1,radius=.176)
part(b,(0,0,0),black)
base=bmesh.new()
bmesh.ops.create_icosphere(base,subdivisions=1,radius=1)
def patch(points,m):
    center=sum(points,Vector())/len(points)
    b=bmesh.new()
    c=b.verts.new(center.normalized()*.189)
    prev=None
    for radius in [.43,.77,.974]:
        ring=[]
        for i,p in enumerate(points):
            for k in range(4):
                u=center.lerp(p.lerp(points[(i+1)%len(points)],.25*k),radius)
                ring.append(b.verts.new(u.normalized()*(.189-.004*radius**5)))
        for k in range(len(ring)):
            if prev: b.faces.new([prev[k-1],prev[k],ring[k],ring[k-1]])
            else: b.faces.new([c,ring[k],ring[k-1]])
        prev=ring
    part(b,(0,0,0),m)
for face in base.faces:
    points=[]
    vertices=list(face.verts)
    for i,v in enumerate(vertices):
        points.extend([v.co.lerp(vertices[(i+1)%3].co,t) for t in [1/3,2/3]])
    patch(points,cream)
from math import atan2
for vertex in base.verts:
    tangent=vertex.co.orthogonal().normalized()
    second=vertex.co.cross(tangent)
    points=[vertex.co.lerp(edge.other_vert(vertex).co,1/3) for edge in vertex.link_edges]
    points.sort(key=lambda p:atan2(p.dot(second),p.dot(tangent)))
    patch(points,indigo)
base.free()
end("Pelota")

# Detalles de la vereda, a escala de la cámara de la ventana.
begin()
box((0,.45,0),(.11,.9,.12),wal,.018)
for y in [.08,.81]:
    box((0,y,0),(.137,.08,.155),rim,.014)
box((0,.87,0),(.44,.073,.59),oak,.022)
box((0,1.043,0),(.424,.367,.57),blue,.16)
box((0,.948,0),(.42,.13,.562),blue,.024)
box((0,1.04,.259),(.376,.314,.063),glass,.028)
box((0,1.036,.29),(.344,.285,.037),blue,.017)
box((0,1.064,.314),(.29,.046,.026),black,.012)
box((0,1.034,.34),(.22,.099,.009),oat,.003,(22,0,-6))
box((.074,1.015,.355),(.044,.038,.009),red,.004,(22,0,-6))
box((.221,1.19,0),(.039,.382,.051),wine,.018,(-9,0,0))
box((.221,1.343,.058),(.039,.128,.204),tomato,.018,(-9,0,0))
oval((.24,1.028,.022),(.019,.034,.034),gold)
end("Buzon")

begin()
turn((0,0,0),[(0,.207),(.085,.2),(.121,.159),(.23,.153),(.3,.132),(.46,.119),(.52,.079),(2.84,.054),(2.92,.094),(2.99,.12),(3.046,.141)],black)
for y,r in [(.136,.161),(.455,.129),(2.914,.10),(3.066,.189)]:
    turn((0,y,0),[(0,r),(.027,r),(.041,r*.96)],bronze)
turn((0,3.084,0),[(0,.165),(.439,.247)],shade,n=8)
for i in range(8):
    a=i*pi/4
    sweep([(.165*cos(a),3.078,.165*sin(a)),(.25*cos(a),3.53,.25*sin(a))],.013,black)
turn((0,3.503,0),[(0,.262),(.043,.303),(.072,.298),(.162,.142),(.226,.062),(.269,.048)],black,n=8)
oval((0,3.802,0),(.061,.074,.061),bronze)
end("Farol")

begin()
box((0,-.026,0),(.161,.948,.062),oak,.022)
box((0,.435,0),(.118,.118,.062),oak,.015,(0,0,45))
for y in [-.24,.24]:
    turn((0,y,0),[(-.033,.017),(.033,.017),(.039,.011)],dark,(90,0,0),n=8)
end("Piquete")


# Hogar. Aparatos con piezas móviles independientes y pivotes en su eje real.
begin()
for i,c in enumerate([rose,oat,indigo,lake,lemon]):
    a=i*2*pi/5
    oval((.108*cos(a),.108*sin(a),0),(.077,.112,.025),c,(0,0,i*72+18))
hoop((0,0,.011),.185,.185,.008,sky)
end("Tambor")

begin()
# Lavadero. Palangana, jabón, cepillo y tabla acanalada.
turn((0,.003,0),[(0,.236),(.021,.266),(.231,.331),(.253,.365),(.279,.354),(.278,.321),(.209,.305),(.083,.245)],blue,n=32)
hoop((0,.235,0),.347,.347,.012,white,'xz')
turn((0,.142,0),[(0,.287),(.012,.29)],aqua)
for s in [-1,1]:
    sweep([(s*.17,.149,.11),(s*.17,.637,-.163)],.027,rim)
for j in range(14):
    sweep([(-.17,.182+j*.03,.102-.017*j),(.17,.182+j*.03,.102-.017*j)],.018,steel)
box((0,.591,-.137),(.371,.106,.046),oak,.022,(-29,0,0))
for i in range(14):
    a=i*2.4
    oval((.22*cos(a),.167,.157*sin(a)),(.053,.042,.048),white)
box((.124,.225,.174),(.149,.063,.106),rose,.03,(5,12,0))
end("Palangana")

begin()
# Pava de esmalte sobre la hornalla.
turn((0,0,0),[(0,.138),(.031,.18),(.109,.191),(.167,.173),(.223,.113),(.226,.108)],aqua,n=28)
for y,r in [(.034,.18),(.192,.15)]: hoop((0,y,0),r,r,.008,white,"xz")
turn((0,.217,0),[(0,.133),(.019,.135),(.04,.076),(.046,.032)],steel)
oval((0,.278,0),(.05,.032,.05),wal)
sweep([(.116,.079,0),(.228,.128,0),(.271,.24,0),(.306,.266,0)],[.074,.061,.036,.044],aqua,14)
sweep([(.162*cos(i*pi/20),.175+.249*sin(i*pi/20),0) for i in range(21)],.023,wal,10)
end("Pava")

def panel(x,y,z,w,h,c,inside):
    box((x,y,z),(w,h,.072),c,.033)
    box((x,y,z+.034),(w-.118,h-.127,.034),inside,.016)
    for s in [-1,1]:
        box((x+s*(w*.5-.048),y,z+.042),(.022,h-.079,.028),rim,.011)
        box((x,y+s*(h*.5-.05),z+.043),(w-.077,.024,.026),rim,.011)

def sideboard(w,h,d,c,sliding=False):
    for x in [-1,1]:
        for z in [-1,1]:
            turn((x*(w/2-.112),0,z*(d/2-.118)),[(0,.076),(.036,.061),(.11,.091),(.187,.057)],wal)
    if sliding:
        box((0,.545,-.305),(w,.758,.067),wal,.022)
        box((0,.236,-.021),(w-.07,.073,.526),oak,.016)
        for y in [.209,.891]:
            box((0,y,.342),(1.952,.034,.152),wal,.013)
            sweep([(-.929,y,.418),(.929,y,.418)],.009,gold)
        for s in [-1,1]:
            box((s*.962,.55,-.007),(.091,.754,.64),oak,.025)
            panel(s*.709,.544,.267,.478,.634,oak,c)
            for k in range(2):
                turn((s*(.572+.226*k),.277,-.091),[(0,.081),(.034,.088),(.273,.088),(.302,.057)],oat if k else blue)
    else:
        box((0,h*.5+.048,0),(w,h-.17,d),c,.056)
    moulding((0,h-.046,0),w+.124,d+.10,.11,wal)
    moulding((0,.175,0),w+.057,d+.041,.093,rim)
    if sliding: return
    for s in [-1,1]:
        panel(s*w*.239,(h+.13)*.5,d*.5,w*.455,h-.345,oak,c)
        oval((s*.125,h*.55,d*.5+.09),(.051,.052,.058),gold)

begin()
sideboard(2.02,.955,.68,lake,sliding=True)
box((0,1.514,-.297),(1.996,1.127,.081),sky,.03)
for s in [-1,1]:
    box((s*.964,1.523,-.079),(.087,1.11,.476),wal,.035)
for j in range(3):
    y=1.012+.515*j
    moulding((0,y,-.055),2.091,.532,.072,oak)
    if j==2: break
    for i in range(3):
        x=-.693+.278*i
        turn((x,y+.037,-.062),[(0,.108),(.025,.118),(.23,.119),(.268,.097),(.274,.086)],[tomato,leaf1,blue,oat][i+j])
        turn((x,y+.302,-.062),[(0,.117),(.036,.116),(.059,.065),(.083,.031)],gold)
        oval((x,y+.187,.048),(.077,.051,.012),oat)
    for i in range(3):
        x=.137+i*.276
        if j:
            turn((x,y+.23,-.08),[(0,.202),(.027,.193),(.04,.147)],white,(90,0,0),24)
            hoop((x,y+.23,-.036),.149,.149,.009,blue)
            oval((x,y+.23,-.036),(.064,.064,.012),gold)
        else:
            for k in range(3): cup(x,y+.037+k*.117,.038,[white,lake,red][(i+k)%3])
sweep([(-1+.05*i,2.062+.096*cos((i-20)*pi/40)**2,.191) for i in range(41)],.045,rim)
# Cornisa con adorno central y barandillas para la vajilla.
for y in [1.09,1.606]:
    for x in [-.909,-.039,.901]:
        turn((x,y-.063,.179),[(0,.023),(.091,.016),(.122,.029),(.148,.011)],bronze,n=10)
    sweep([(-.91,y+.028,.18),(.9,y+.028,.18)],.014,gold,8)
for s in [-1,1]:
    for j in range(3):
        oval((s*(.21+j*.115),2.111-j*.014,.225),(.055,.017,.012),gold,(0,0,s*(25-j*24)))
oval((0,2.148,.208),(.14,.119,.041),wal)
hoop((0,2.148,.243),.103,.087,.012,gold)
oval((0,2.148,.248),(.074,.06,.014),lake)
end("Alacena")
begin()
panel(0,0,0,.456,.614,oak,lake)
for s in [-1,1]:
    oval((.141,s*.078,.066),(.028,.028,.014),bronze)
sweep([(.141,.078,.062),(.141,.065,.103),(.141,-.065,.103),(.141,-.078,.062)],.017,gold,10)
end("Corrediza")



# Estudio y planta alta
begin()
sideboard(2.18,2.14,.784,wal)
for i in range(3):
    x=.526*(i-1)
    sweep([(x+.476*cos(k*pi/20),1.79+.201*sin(k*pi/20),.461) for k in range(21)],.02,rim)
sweep([(1.124*cos(k*pi/32),2.147+.19*sin(k*pi/32)**3,.37) for k in range(33)],.049,oak)
for x in [-1.023,1.023]:
    turn((x,2.116,.289),[(0,.072),(.07,.097),(.093,.047),(.134,.072),(.21,.02)],rim)
for x in [-.53,.53]:
    for y in [.466,1.723]: oval((x,y,.456),(.064,.098,.018),bronze)
    hoop((x,1.09,.455),.312,.446,.021,rim)
    for k in range(6):
        a=k*pi/3
        oval((x+.122*cos(a),1.09+.122*sin(a),.463),(.115,.046,.017),oak,(0,0,k*60))
end("Ropero")

begin()
sideboard(.699,1.475,.479,wal)
box((0,.875,.299),(.517,1.078,.048),glass,.023)
for i in [-1,1]:
    sweep([(i*.18,1.32,.33),(i*.18,.879,.33)],.01,bronze)
    turn((i*.18,.66,.33),[(0,.032),(.018,.049),(.22,.049),(.239,.033)],gold)
turn((0,1.744,.022),[(-.221,.455),(.21,.459),(.257,.432)],wal,(90,0,0),40)
turn((0,1.744,.28),[(0,.387),(.027,.381)],oat,(90,0,0),40)
hoop((0,1.744,.31),.39,.39,.026,bronze)
for j in range(12):
    a=j*pi/6
    box((.321*cos(a),1.744+.321*sin(a),.318),(.063,.026,.018),wal,.009,(0,0,30*j))
for a in [2.26,.57]:
    sweep([(0,1.744,.338),(.265*cos(a),1.744+.265*sin(a),.338)],[.019,.01],black)
oval((0,1.744,.352),(.032,.032,.022),gold)
end("RelojPie")
begin()
sweep([(0,0,0),(0,-.692,0)],.021,bronze)
oval((0,-.703,0),(.12,.124,.03),gold)
hoop((0,-.703,.023),.099,.099,.012,bronze)
end("Pendulo")

begin()
turn((0,0,0),[(0,.241),(.04,.249),(.065,.162),(.141,.06),(.187,.098),(.221,.063)],wal)
sweep([(.381*cos(i*pi/28),.597+.381*sin(i*pi/28),0) for i in range(23,52)],.02,gold)
sweep([(.137,.24,0),(-.137,.954,0)],.014,bronze)
end("EjeGlobo")
begin()
oval((0,0,0),(.326,.326,.326),blue)
for i in range(7):
    a=i*2.4
    for j in range(5):
        b=1.76*sin(i*1.4)+.205*j-.441
        v=Vector((cos(a+.14*sin(j*3))*cos(b),sin(b),sin(a+.14*sin(j*3))*cos(b)))
        oval(v*.312,(.071+.012*(j%3),.071,.071),leaf2 if i%2 else rim)
for k in range(-2,3):
    h=.119*k
    r=sqrt(.328**2-h*h)
    hoop((0,h,0),r,r,.004,cream,"xz")
end("Globo")

begin()
# Cohete del cuarto, aletas curvas, escotilla y tobera.
turn((0,.088,0),[(0,.124),(.137,.096),(.175,.149),(.344,.22),(.633,.241),(.823,.219),(.996,.172)],oat,n=28)
turn((0,1.064,0),[(0,.181),(.112,.139),(.245,.064),(.312,.01)],tomato,n=28)
for y,r in [(.394,.221),(.973,.207),(1.019,.195)]: hoop((0,y,0),r,r,.019,red,"xz")
oval((0,.716,.225),(.11,.11,.035),glass)
hoop((0,.716,.251),.106,.106,.018,bronze)
for s in [-1,1]:
    sweep([(s*.147,.558,0),(s*.274,.347,0),(s*.317,.169,0),(s*.337,.016,0)],[.034,.112,.073,.021],tomato,12)
end("Cohete")

begin()
# Barra de banderines cosidos.
def string_height(x): return 1.94+.31*(x/1.5)**2
sweep([(.1*i,string_height(.1*i),.21) for i in range(-15,16)],.012,cord)
for i in range(9):
    x=.321*(i-4)
    def flag(u,v):
        dx=x+(u-.5)*.297*(1-.98*v)
        return (dx,string_height(dx)-v*(.323+.053*sin(i*3)),.21+.036*sin(v*4+i))
    cloth(flag,5,5,[ivory,lake,red,indigo,oat][i%5])
for s in [-1,1]: sweep([(s*1.5,2.25,.02),(s*1.5,2.25,.215)],.026,gold)
end("Banderas")

begin()
# Caballito de madera. Pivote de balanceo en el centro del patín.
for s in [-1,1]:
    sweep([(.77*cos(k*pi/26),.204-.156*sin(k*pi/26),s*.219) for k in range(27)],.046,wal,12)
    for j in [-1,1]:
        sweep([(j*.391,.101,s*.216),(j*.239,.486,s*.113)],[.042,.079],rim,12)
oval((0,.527,0),(.51,.203,.188),rim)
oval((-.074,.648,0),(.277,.099,.218),wine)
hoop((-.08,.675,0),.269,.217,.013,lemon,"xz")
sweep([(.259,.545,0),(.377,.779,0),(.446,.982,0)],[.157,.137,.11],oak,14)
oval((.516,.981,0),(.238,.149,.136),rim,(0,0,-23))
oval((.684,.897,0),(.109,.092,.114),ivory)
for s in [-1,1]:
    oval((.433,1.105,.076*s),(.053,.106,.045),oak,(0,0,21))
    oval((.529,1.004,.127*s),(.019,.022,.014),black)
    sweep([(.447,.901,0),(.447,.901,s*.29)],.029,red)
for i in range(6):
    oval((.184+.038*i,.742+.062*i,0),(.086,.08,.076),wal)
sweep([(-.437,.556,0),(-.648,.473,0),(-.706,.224,0)],[.044,.089,.032],wal)
end("Caballito")

begin()
# Prismático largo de latón con péndulo de enfoque.
for i in range(3):
    a=i*2*pi/3
    sweep([(.522*cos(a),.038,.522*sin(a)),(.053*cos(a),1.105,.053*sin(a))],[.026,.059],oak)
    oval((.522*cos(a),.043,.522*sin(a)),(.061,.043,.061),bronze)
turn((0,1.035,0),[(0,.143),(.074,.184),(.099,.124),(.246,.068)],gold)
end("Tripode")
begin()
turn((0,0,0),[(-.683,.055),(-.5,.056),(-.494,.09),(.21,.109),(.228,.134),(.524,.145),(.531,.153),(.597,.149)],indigo,(0,0,-90),28)
for x,r in [(-.681,.067),(-.501,.109),(.008,.123),(.205,.151),(.586,.171)]:
    turn((x,0,0),[(-.033,r),(.033,r)],gold,(0,0,-90),24)
oval((.619,0,0),(.019,.143,.143),glass)
end("Telescopio")



# Taller y garaje. Banco de trabajo con herramientas colgadas y cajones.
begin()
sideboard(2.47,.988,.707,indigo)
box((0,1.581,-.298),(2.435,1.237,.092),wal,.038)
for i in range(15):
    box(((i-7)*.155,1.581,-.238),(.149,1.158,.035),oak,.014)
moulding((0,2.182,-.167),2.558,.424,.097,wal)
for s in [-1,1]:
    sweep([(s*1.165,.934,-.191),(s*1.165,2.197,-.191)],.055,rim)
for i in range(5):
    x=-.978+.212*i
    y=1.357+i*.044
    sweep([(x,y,-.106),(x,1.903,-.106)],.027,steel)
    turn((x,y-.117,-.106),[(0,.033),(.027,.05),(.217,.048),(.257,.02)],[tomato,indigo][i%2])
    hoop((x,1.968,-.106),.062,.062,.017,steel)
    sweep([(x,2.002,-.239),(x,2.002,-.065)],.016,gold)
for i in range(2):
    x=.326+i*.442
    for j in range(4):
        hoop((x,1.71,-.168+.023*j),.16-.011*j,.239-.015*j,.022,black if i else bronze)
    sweep([(x,1.914,-.236),(x,1.914,-.054)],.018,steel)
for i in range(3):
    turn((.493+.239*i,1.001,.118),[(0,.103),(.18,.103),(.198,.109),(.206,.106)],[aqua,wine,lemon][i])
    hoop((.493+.239*i,1.198,.118),.104,.104,.009,steel,'xz')
box((-.691,1.079,.206),(.442,.141,.246),blue,.045)
for x in [-.847,-.562]:
    box((x,1.181,.207),(.118,.21,.241),indigo,.031)
    box((x,1.285,.207),(.127,.035,.246),steel)
sweep([(-1.033,1.15,.208),(-.449,1.15,.208)],.031,steel)
sweep([(-.959,1.151,.073),(-.959,1.151,.356)],.017,steel)
end("BancoTrabajo")

begin()
for i in range(3):
    y=.265*i
    turn((0,y,0),[(0,.333),(.027,.409),(.075,.428),(.201,.428),(.257,.394),(.27,.262),(.253,.215),(.007,.215)],black,n=36)
    for h in [.081,.174]: hoop((0,y+h,0),.428,.428,.009,glass,'xz')
    for k in range(22):
        a=k*pi/11
        sweep([(.426*cos(a+u*.055),y+.138+u*.084,.426*sin(a+u*.055)) for u in [-1,0,1]],.011,dark,5)
turn((0,.766,0),[(0,.225),(.044,.25),(.065,.251),(.036,.169)],steel,n=28)
for i in range(5): oval((.113*cos(i*1.257),.81,.113*sin(i*1.257)),(.035,.022,.035),glass)
end("Cubiertas")

begin()
turn((0,.019,0),[(0,.341),(.046,.36),(.343,.413),(.521,.421),(.796,.396),(.931,.352)],oak,n=28)
for i in range(16):
    a=i*pi/8
    sweep([(r*cos(a),y,r*sin(a)) for r,y in [(.354,.058),(.414,.375),(.422,.551),(.398,.805),(.358,.934)]],.01,wal,5)
for y,r in [(.068,.373),(.314,.421),(.694,.423),(.903,.382)]:
    turn((0,y,0),[(-.03,r),(.03,r)],glass,n=28)
for j in range(-2,3):
    box((0,.967,j*.121),(2*sqrt(.322**2-(j*.121)**2),.031,.118),rim,.013)
end("Barrica")

begin()
# Conducto de ropa de Constantino.
moulding((0,.039,0),1.,.7,.08,oak)
for s in [-1,1]:
    box((s*.449,.198,0),(.088,.309,.633),wal,.025)
    box((0,.204,s*.297),(.834,.289,.054),oak,.02)
    for x in [-.341,.341]:
        oval((x,.221,s*.327),(.021,.021,.014),gold)
box((0,.085,0),(.841,.036,.582),black)
end("Conducto")
begin()
moulding((0,0,.334),.984,.663,.068,wal)
for k in range(-3,4):
    box((k*.127,.034,.334),(.12,.028,.584),oak,.012)
sweep([(-.126,.033,.551),(-.098,.118,.551),(.098,.118,.551),(.126,.033,.551)],.016,gold)
end("TapaConducto")

begin()
# Cofre de suministros. Tapa y contenido se animan por separado.
for s in [-1,1]:
    box((s*.344,.219,0),(.054,.398,.486),wal,.021)
    for k in range(3): box((0,.108+k*.117,s*.234),(.702,.111,.047),oak,.021)
    for x in [-.276,.276]:
        box((x,.217,s*.259),(.048,.391,.016),bronze,.008)
        for h in [.093,.341]: oval((x,h,s*.273),(.014,.014,.01),gold)
moulding((0,.045,0),.754,.543,.069,wal)
moulding((0,.386,0),.748,.533,.046,rim)
box((0,.411,0),(.656,.022,.446),dark,.009)
box((0,.244,.267),(.218,.139,.023),leaf3,.01)
box((0,.242,.285),(.148,.048,.014),oat,.006)
box((0,.242,.288),(.048,.115,.014),oat,.006)
end("Provisiones")
begin()
moulding((0,0,.265),.761,.538,.091,lake)
for x in [-.271,.271]:
    box((x,.052,.261),(.058,.026,.514),bronze,.012)
    box((x,-.041,.526),(.059,.133,.022),gold,.009)
sweep([(-.121,.041,.266),(-.091,.117,.266),(.091,.117,.266),(.121,.041,.266)],.018,wal)
end("TapaCaja")

begin()
# Banco de jardín, listones curvados y brazos de hierro.
for s in [-1,1]:
    x=s*1.009
    for z in [-.312,.312]:
        sweep([(x,.036,z),(x,.286,z*.771),(x,.467,z*.878)],.046,leaf3)
    sweep([(x,.487,.254),(x,.683,.271),(x,.756,.231),(x,.79,-.256),(x,.526,-.282)],.032,leaf3)
    sweep([(x,.379,-.202),(x,.737,-.347),(x,1.136,-.437)],.047,leaf3)
for j in range(5):
    box((0,.51+.004*(j-2)**2,.142*(j-2)),(2.29,.08,.133),rim,.027)
    box((0,.634+.122*j,-.316-.034*j),(2.275,.114,.071),oak,.024,(-14,0,0))
    for s in [-1,1]: oval((s*.981,.634+.122*j,-.274-.034*j),(.017,.017,.012),bronze)
pillow((-.603,.688,-.106),(.591,.196,.534),lake,(-48,12,0),cream,.48,.016)
for x in [-1.009,1.009]:
    for j in range(3):
        y=.634+.122*j
        oval((x,y,-.26-.034*j),(.016,.016,.012),bronze)
    sweep([(x,.626+.114*sin(i*pi/16),-.022+.139*cos(i*pi/16)) for i in range(33)],.019,leaf3)
end("BancoJardin")
begin()
# Arco de rosales.
for s in [-1,1]:
    x=s*1.48
    for z in [-.285,.285]:
        box((x,1.271,z),(.134,2.539,.137),oak,.024)
        moulding((x,.175,z),.256,.268,.286,wal)
    for j in range(7): box((x,.343+j*.317,0),(.078,.087,.631),rim,.022)
    for j in range(23):
        a=j*1.609
        p=(x+.106*cos(a),.279+j*.098,.319*sin(a))
        leaf(p,a,.291,.103,.162,[leaf1,leaf2,leaf3][j%3],False)
        if j%4==0: blossom(Vector(p)+Vector((.161*cos(a),.174,.147*sin(a))),rose if j%8 else oat)
for z in [-.318,.318]:
    sweep([(-1.729+.1*j,2.422+.412*sin(j*pi/35),z) for j in range(36)],.078,wal)
for j in range(-8,9): box((j*.209,2.534+.4*cos(j*.187),0),(.11,.12,1.026),rim,.025)
end("Pergola")
begin()
for i in range(4):
    z=-.386+i*.253
    box((0,.847,z),(2.307,.091,.246),rim,.026)
for s in [-1,1]:
    for k in [-1,1]:
        sweep([(s*.829,.043,k*.657),(s*.829,.802,-k*.363)],.068,wal)
    sweep([(s*.838,.361,-.893),(s*.838,.361,.893)],.073,oak)
    for k in [0,1]: box((0,.474,s*(.732+k*.172)),(2.285,.082,.168),oak,.023)
    box((0,.426,s*.82),(2.239,.044,.298),wal,.018)
def picnic(u,v):
    t=u*2-1
    return (.461*t,.912+.014*cos(v*25)-.21*max(0,abs(v*2-1)-.8)*5,.632*sin((v-.5)*2.19))
cloth(picnic,12,32,red)
for i in [-1,1]: sweep([picnic(.5+i*.417,j/32) for j in range(33)],.011,cream)
for j in [-1,1]:
    plate(.769*j,.899,0,.195)
    cup(.716*j,.9,.342*j,blue)
turn((0,.926,0),[(0,.159),(.051,.199),(.102,.26)],oat)
for i in range(5): fruit(.138*cos(i*1.26),1.064,.138*sin(i*1.26),[tomato,lemon,leaf2][i%3])
end("Picnic")



# Guirnalda exterior de seis metros, con postes en las jardineras.
begin()
for s in [-1,1]:
    turn((s*2.97,0,0),[(0,.128),(.153,.134),(.217,.084),(.244,.049),(2.56,.046),(2.631,.077),(2.719,.022)],wal, n=12)
def cable(x):
    return 2.558-.499*cos(x*pi/6)
sweep([(.125*i,cable(.125*i),0) for i in range(-24,25)],.016,dark)
for i in range(-4,5):
    x=i*.637
    y=cable(x)
    turn((x,y,0),[(-.149,.073),(-.066,.041),(.011,.019)],bronze,n=10)
    oval((x,y-.213,0),(.097,.131,.097),shade)
    hoop((x,y-.168,0),.133,.133,.013,gold,'xz')
end("Guirnalda")

begin()
# Helechos y flores bajas del patio.
for j in range(14):
    a=j*2.41
    p=Vector((.368*cos(a),.016,.198*sin(a)))
    leaf(p,a,.192+.116*sin(7*a),.056,.122+.069*cos(a*3),[leaf1,leaf2,leaf3][j%3],False)
    if j%3==0: blossom(p+Vector((.083*cos(a),.133,.093*sin(a))),[lemon,oat,rose][j//3%3])
end("Matas")

begin()
# Carro rodante para las herramientas del garaje.
for s in [-1,1]:
    for k in [-1,1]:
        turn((s*.536,.098,k*.284),[(-.034,.095),(.033,.095)],black,(0,0,90),16)
        oval((s*.536,.099,k*.284),(.047,.047,.047),steel)
        sweep([(s*.521,.153,k*.267),(s*.521,.942,k*.267)],.031,steel)
box((0,.182,0),(1.113,.088,.616),wine,.031)
box((0,.622,0),(1.121,.638,.603),tomato,.059)
for i in range(4):
    if i==2: continue
    y=.417+i*.143
    box((0,y,.314),(1.044,.126,.059),wine,.023)
    box((0,y+.031,.353),(.866,.034,.034),steel,.012)
moulding((0,.959,0),1.198,.694,.084,glass)
sweep([(.498,.858,.212),(.741,.858,.212),(.801,.935,.212),(.801,.935,-.212),(.741,.858,-.212),(.498,.858,-.212)],.028,steel)
for x in [-.47,.47]:
    for y in [.472,.916]:
        oval((x,y,.347),(.027,.021,.016),gold)
for i in range(3):
    turn((.374-i*.199,1.002,.047),[(0,.079),(.026,.081),(.233,.071),(.252,.049),(.284,.046)],[lemon,aqua,red][i])
    turn((.374-i*.199,1.217,.047),[(0,.074),(.059,.074)],steel)
quilt_roll(-.318,1.126,0,lake)
end("CarroTaller")

begin()
# Cesto de ropa trenzado.
turn((0,.018,0),[(0,.257),(.114,.262),(.713,.313),(.735,.291)],suede,n=24)
for j in range(17):
    y=.064+j*.041
    r=.261+.074*y
    sweep([((r+.009*cos(i*pi/2+j*pi))*cos(i*pi/24),y,(r+.009*cos(i*pi/2+j*pi))*sin(i*pi/24)) for i in range(49)],.019,cord if j%2 else ivory,6)
for i in range(12):
    a=i*pi/6
    sweep([(.262*cos(a),.047,.262*sin(a)),(.317*cos(a),.75,.317*sin(a))],.011,oak,6)
for s in [-1,1]:
    sweep([(s*.305,.719+.104*sin(i*pi/14),.134*cos(i*pi/14)) for i in range(15)],.019,wal)
for i in range(3):
    oval((.113*cos(i*2.1),.758,.118*sin(i*2.1)),(.157,.12,.173),[lake,rose,oat][i])
end("Cesto")

begin()
# Pizarra de corcho con planos doblados, dibujos y chinches.
box((0,.957,-.14),(1.848,1.842,.12),wal,.044)
for i in range(8):
    box((-.774+.221*i,.493,-.063),(.207,.823,.05),oak,.025)
box((0,1.373,-.067),(1.678,.856,.049),suede,.024)
for i in range(5):
    x=-.626+.308*i
    y=1.496-.215*(i%2)
    box((x,y,-.029),(.294,.364,.022),[oat,sky,cream,ivory,oat][i],.009,(0,0,8*sin(i*4)))
    for k in range(3):
        box((x-.022,y-.03*k,-.015),(.208-.044*k,.009,.006),indigo,.003)
    oval((x,y+.131,.003),(.023,.023,.016),tomato)
moulding((0,1.907,-.137),1.961,.231,.109,rim)
end("Pizarra")



# Umbrales y remates para las aberturas recortadas en la vista desde arriba.
begin()
for s in [-1,1]:
    x=.817*s
    box((x,.338,0),(.168,.661,.256),wal,.031)
    moulding((x,.108,0),.21,.298,.172,oak)
    moulding((x,.68,0),.23,.317,.077,rim)
    for f in [-1,1]:
        box((x,.412,f*.125),(.094,.321,.021),oak,.009)
        oval((x,.502,f*.14),(.023,.023,.011),gold)
    sweep([(s*.845,.63,0),(s*.972,.583,0),(s*1.116,.572,0)],.042,oak)
    box((0,.022,s*.119),(1.539,.013,.013),gold,.006)
box((0,.011,0),(1.59,.023,.302),wal,.011)
for i in range(-3,4):
    box((i*.198,.026,0),(.127,.012,.127),rim,.005,(0,45,0))
    box((i*.198,.032,0),(.082,.009,.082),oak,.004,(0,45,0))
end("Umbral")
begin()
# Luminaria de pared con tulipa opal y brazo de latón.
oval((0,0,0),(.137,.209,.042),wal)
hoop((0,0,.04),.112,.177,.012,gold)
sweep([(0,.028,.032),(0,.069,.127),(0,.192,.224),(0,.186,.294),(0,.126,.321)],.023,bronze,10)
turn((0,.106,.32),[(-.049,.093),(.016,.074),(.031,.049)],bronze)
turn((0,0,.32),[(-.163,.143),(-.142,.149),(-.052,.116),(.078,.08)],shade,n=28)
hoop((0,-.151,.32),.149,.149,.011,gold,"xz")
oval((0,-.16,.32),(.059,.069,.059),shade)
end("Aplique")
begin()
# Dos botines y un paraguas de mango curvo en la entrada.
turn((0,0,0),[(0,.179),(.043,.193),(.101,.177),(.474,.212),(.526,.234),(.552,.224),(.552,.189),(.414,.169)],blue,n=28)
for y,r in [(.101,.18),(.462,.213),(.539,.23)]: hoop((0,y,0),r,r,.012,gold,"xz")
for side,col in [(-1,wine),(1,indigo)]:
    x=.107*side
    turn((x,.427,0),[(0,.038),(.251,.075),(.429,.117),(.441,.051)],col,(0,0,-side*5))
    sweep([(x,.557,0),(x*1.44,1.068,0)]+[(x*1.44+side*.086*(1.-cos(k*pi/13)),1.068+.09*sin(k*pi/13),0) for k in range(1,14)]+[(x*1.44+side*.172,1.021,0)],.021,oak)
    hoop((x*1.196,.684,0),.076,.076,.01,cream,"xz")
for s in [-1,1]:
    hoop((0,.349+s*.019,0),.201,.201,.009,gold,'xz')
    for j in range(3):
        oval((.182*s,.226+.054*j,.062),(.013,.024,.021),gold)
end("Paraguero")

begin()
# Lámpara articulada y organizador de lápices.
turn((0,0,0),[(0,.192),(.025,.19),(.059,.124),(.064,.063)],leaf3)
for z in [-.027,.027]:
    sweep([(0,.057,z),(-.241,.432,z),(.101,.752,z)],.016,steel)
for x,y in [(0,.085),(-.241,.432),(.101,.752)]:
    turn((x,y,0),[(-.063,.052),(.067,.052)],gold,(90,0,0))
turn((.149,.674,0),[(-.109,.164),(-.086,.164),(.051,.114),(.089,.064),(.17,.043)],leaf3,(0,0,32),24)
oval((.216,.565,0),(.081,.064,.084),shade,(0,0,32))
turn((-.205,0,.168),[(0,.071),(.183,.079)],bronze)
for i in range(6):
    a=i*2.4
    sweep([(-.205,.079,.168),(-.205+.068*cos(a),.29+i*.017,.168+.066*sin(a))],.012,[red,leaf2,indigo,lemon][i%4])
end("Flexo")

begin()
# Una acuarela de paisaje en azulejo sobre la mesada y el lavadero.
for i in range(-3,4):
    for j in range(2):
        x=i*.222
        y=j*.221
        box((x,y,0),(.218,.218,.032),white,.014)
        for s in [-1,1]:
            for q in [-1,1]:
                oval((x+.045*q,y+.045*s,.016),(.018,.049,.006),blue,(0,0,-q*s*43))
        oval((x,y,.021),(.028,.028,.007),gold)
for y in [-.129,.353]:
    box((0,y,0),(1.62,.042,.066),wal,.016)
end("Guarda")
begin()
# Barral con cortina de ducha recogida, anillas y banda de tejido.
for y in [1.981,2.04]: sweep([(-.14,y,0),(1.12,y,0)],.017,bronze)
for i in range(6):
    x=.021+.078*i
    hoop((x,1.946,0),.036,.073,.009,gold)
def shower(u,v):
    d=1.-.39*exp(-84*(v-.61)**2)
    return (.031+.446*u*d+.04*sin(v*6),1.916-1.107*v+.016*sin(u*15),.056*sin(31.42*u+.3*v))
cloth(shower,42,17,sky,.009)
for v in [.128,.173,.851,.896]:
    sweep([shower(j/42,v) for j in range(43)],.013,cream)
hoop((.14,1.235,0),.173,.083,.025,lake,"xz")
end("Ducha")
begin()
# Jaula de la bombilla del sótano con embudo de chapa.
sweep([(0,.111,0),(0,.862,0)],.014,black)
turn((0,.041,0),[(0,.28),(.031,.283),(.156,.083),(.213,.056)],leaf3,n=28)
hoop((0,.045,0),.276,.276,.013,bronze,'xz')
oval((0,-.034,0),(.099,.131,.099),shade)
for i in range(8):
    a=i*pi/4
    sweep([(.161*cos(a),.057,.161*sin(a)),(.144*cos(a),-.123,.144*sin(a)),(.081*cos(a),-.199,.081*sin(a)),(0,-.216,0)],.008,steel,5)
hoop((0,-.148,0),.126,.126,.01,steel,'xz')
end("LuzTaller")


# Los frentes miran hacia +Z. El origen coincide con la guía del cajón cerrado.
for name,w,h,c,trim in [
    ("CajonBano",.754,.221,lake,sky),("CajonComedor",.664,.204,oak,rim),("CajonTela",.521,.319,indigo,suede),
    ("CajonCarro",1.045,.127,wine,steel),("CajonPino",.714,.209,oak,rim),
    ("CajonNoche",.546,.202,oak,rim),("CajonCartas",.618,.158,wal,oak)]:
    begin()
    box((0,-.39*h,-.152),(w-.044,.019,.327),wal,.008)
    box((0,0,-.297),(w-.05,h*.81,.023),dark,.008)
    for s in [-1,1]:
        box((s*(w*.5-.035),0,-.152),(.025,h*.79,.302),trim,.011)
        box((s*(w*.5-.054),-.035*h,-.157),(.016,.014,.239),bronze,.005)
    box((0,0,0),(w,h,.052),trim,.017)
    box((0,0,.026),(w-.057,h-.041,.027),c,.011)
    if name=="CajonTela":
        for j in range(4):
            box((0,-.099+j*.063,.041),(w-.082,.009,.012),suede,.004)
        box((0,-.061,.05),(.18,.084,.016),gold,.007)
        box((0,-.061,.061),(.144,.06,.012),cream,.005)
        for j in range(2): box((0,-.05-.018*j,.07),(.081+.027*j,.008,.004),indigo,.002)
    if name=="CajonCarro":
        box((0,.014,.059),(.886,.034,.061),steel,.014)
        for s in [-1,1]: oval((s*.391,.017,.092),(.014,.01,.006),black)
    else:
        for s in [-1,1]:
            oval((s*.085,.025,.053),(.022,.022,.019),bronze)
            for j in [-1,1]:
                oval((s*w*.333,j*.013,.041),(.032,.009,.005),rim,(0,0,s*j*25))
        sweep([(.085*cos(t*pi/12),.025-.044*sin(t*pi/12),.059+.027*sin(t*pi/12)) for t in range(13)],.012,gold,8)
    end(name)

begin()
for s in [-1,1]:
    x=s*.049
    turn((x,0,0),[(0,.042),(.013,.047),(.145,.047),(.171,.041)],indigo,n=16)
    turn((x,.137,0),[(0,.048),(.036,.048),(.038,.022),(.052,.018)],gold,n=16)
    for j in range(2):
        box((x,.087,.046),(.05 if not j else .012,.012 if not j else .052,.007),cream,.003)
end("PilasRepuesto")

# Herrajes y contenido identifican las cajas incluso con poca luz.
for name,palette in [("Jardin",leaf1),("Ropas",indigo),("Viaje",suede)]:
    begin()
    moulding((0,0,.265),.765,.541,.093,palette)
    for x in [-.279,.279]:
        box((x,.049,.261),(.047,.027,.503),bronze,.009)
        box((x,-.042,.528),(.063,.141,.019),gold,.009)
        for z in [.075,.446]: oval((x,.066,z),(.013,.01,.013),gold)
    sweep([(-.102,.045,.276),(-.085,.121,.276),(.085,.121,.276),(.102,.045,.276)],.018,wal)
    if name=="Jardin":
        for k in range(5):
            a=k*2*pi/5
            oval((.165+.064*cos(a),.055,.256+.064*sin(a)),(.047,.011,.022),cream,(0,-k*72,0))
        oval((.165,.066,.256),(.032,.019,.032),lemon)
    elif name=="Ropas":
        for x in [-.176,.176]:
            for j in range(8): box((x,.051,.081+j*.052),(.047,.012,.014),oat,.005,(0,0,0))
    else:
        for s in [-1,1]: box((s*.161,.055,.314),(.113,.021,.156),oat,.009,(0,s*19,0))
    end("Tapa"+name)

# Baúl de mimbre para el jardín y el lateral.
begin()
moulding((0,.051,0),.747,.542,.085,leaf3)
for s in [-1,1]:
    box((0,.224,s*.237),(.712,.327,.034),suede,.016)
    box((s*.341,.224,0),(.036,.323,.47),oak,.017)
    for j in range(8):
        y=.091+.039*j
        sweep([(.681*(i/36-.5),y,s*(.254+.011*sin(i*pi/2+j*pi))) for i in range(37)],.017,ivory if j%2 else cord,6)
        sweep([(s*(.364+.008*cos(i*pi/2+j*pi)),y,.463*(i/24-.5)) for i in range(25)],.017,cord,6)
    for x in [-.316,.316]:
        box((x,.245,s*.262),(.047,.387,.047),leaf3,.016)
        for y in [.141,.28]: oval((x,y,s*.289),(.011,.011,.007),gold)
moulding((0,.41,0),.749,.547,.049,leaf3)
box((0,.399,0),(.671,.025,.457),dark,.008)
end("CestoJardin")

# Señuelos de cuerda. Los mandos, campanas, discos y agujas son submallas
# independientes. El origen de cada una coincide con su eje real.
def medallion(x,y,z,r,face):
    turn((x,y,z),[(0,r),(.018,r*1.024),(.031,r),(.038,r*.94)],bronze,(90,0,0),32)
    turn((x,y,z+.037),[(0,r*.938),(.006,r*.888)],face,(90,0,0),32)
    hoop((x,y,z+.042),r*.892,r*.892,.006,gold)
    for j in range(12):
        a=j*pi/6
        box((x+sin(a)*r*.726,y+cos(a)*r*.726,z+.044),(.012,.046 if j%3==0 else .021,.009),dark,.004,(0,0,-30*j))

begin()
turn((0,0,-.024),[(0,.031),(.05,.032),(.074,.047),(.092,.042)],bronze,(90,0,0))
for s in [-1,1]:
    hoop((s*.054,0,.062),.045,.035,.012,gold)
oval((0,.042,.064),(.012,.017,.013),tomato)
end("LlaveCuerda")

# Mueble de discos con patas oblicuas, cantoneras y fundas de vinilo.
begin()
for s in [-1,1]:
    for q in [-1,1]:
        sweep([(.402*s,.018,.251*q),(.397*s,.064,.247*q),(.358*s,.201,.206*q)],[.024,.031,.047],wal)
        oval((.401*s,.026,.251*q),(.028,.027,.029),gold)
    box((.411*s,.373,0),(.056,.406,.56),wal,.024)
box((0,.376,-.255),(.826,.406,.044),dark)
moulding((0,.186,0),.92,.62,.069,rim)
moulding((0,.579,0),.943,.625,.074,oak)
for i in range(10):
    x=-.332+i*.033
    box((x,.379,.052+.018*cos(i)),(.027,.302,.341),[lake,rose,cream,blue,suede][i%5],.008,(0,0,-6))
    box((x+.008,.433,.224+.018*cos(i)),(.019,.013,.009),oat,.003)
box((.017,.381,0),(.022,.326,.537),rim)
for j in range(2):
    panel(.204,.298+.157*j,.223,.342,.147,wal,oak)
    oval((.204,.298+.157*j,.306),(.033,.028,.019),gold)
end("Discoteca")

# Gramófono. La bocina de latón se abre en ocho pétalos sobre un codo curvo.
begin()
moulding((0,.043,0),.733,.56,.086,wal)
moulding((0,.138,0),.684,.514,.146,oak)
moulding((0,.219,0),.739,.56,.064,rim)
for x in [-.278,.278]:
    for z in [-.223,.223]:
        turn((x,.072,z),[(0,.037),(.023,.046),(.046,.03),(.105,.031),(.119,.043),(.149,.038)],gold)
for s in [-1,1]:
    oval((s*.171,.14,.261),(.081,.036,.013),wal)
    oval((s*.171,.14,.27),(.063,.022,.011),bronze)
sweep([(-.279,.241,-.188),(-.279,.474,-.196),(-.262,.551,-.211),(-.19,.603,-.227),(-.127,.608,-.222)],.044,bronze,12)
def horn(t,v):
    a=v*pi*2
    r=.045+.262*t**2.66*(.96+.04*cos(8*a))
    side=Vector((.72,0,-.694))
    up=Vector((-.333,.877,-.349))
    center=Vector((-.132,.61,-.223))+Vector((.351,.269,.378))*t
    return center+r*(side*cos(a)+up*sin(a))
cloth(horn,14,64,gold,.009)
sweep([horn(1,k/64) for k in range(65)],.012,bronze)
for i in range(8):
    sweep([horn(k/12,i/8) for k in range(13)],.006,bronze)
sweep([(.271,.23,-.189),(.274,.384,-.185),(.251,.408,-.164),(.157,.351,.064),(.153,.302,.082)],.016,steel)
oval((.151,.295,.085),(.033,.019,.038),black)
end("Gramofono")
begin()
turn((0,0,0),[(0,.228),(.007,.238),(.017,.232),(.024,.225)],black,n=48)
for r in [.096,.116,.141,.168,.208]: hoop((0,.024,0),r,r,.002,glass,'xz')
turn((0,.024,0),[(0,.078),(.004,.078)],tomato,n=26)
box((0,.028,.041),(.08,.006,.013),cream,.003)
turn((0,.028,0),[(0,.016),(.032,.012)],steel)
end("Vinilo")

# Caja musical con cisne en una laguna y espejo ovalado plegable.
begin()
for s in [-1,1]:
    for q in [-1,1]: oval((.206*s,.037,.155*q),(.035,.04,.035),gold)
moulding((0,.084,0),.527,.419,.088,wal)
moulding((0,.165,0),.501,.396,.163,rose)
moulding((0,.242,0),.531,.427,.034,gold)
turn((0,.258,0),[(0,.166),(.012,.163)],aqua,n=32)
for s in [-1,1]:
    for k in range(3): oval((s*(.102+.043*k),.155+.022*sin(k*1.6),.196),(.019,.039,.011),cream,(0,0,s*(25-20*k)))
    turn((s*.18,.25,-.186),[(-.049,.032),(.049,.032)],bronze,(0,0,90))
oval((0,.472,-.24),(.269,.264,.043),rose,(-12,0,0))
oval((0,.471,-.217),(.228,.223,.036),sky,(-12,0,0))
sweep([(.222*cos(k*pi/20),.471+.21*sin(k*pi/20),-.193-.044*sin(k*pi/20)) for k in range(41)],.016,gold)
for s in [-1,1]: oval((.035*s,.72,-.29),(.026,.044,.015),gold,(0,0,s*27))
end("CajitaMusical")
begin()
turn((0,0,0),[(0,.123),(.014,.132),(.018,.116)],blue,n=32)
oval((-.008,.071,0),(.118,.067,.064),oat)
sweep([(.065,.071,0),(.108,.107,0),(.112,.139,0),(.093,.194,0),(.098,.223,0),(.128,.235,0)],[.04,.029,.02,.016,.021,.021],cream,9)
oval((.129,.232,0),(.039,.036,.03),cream)
oval((.168,.223,0),(.033,.011,.017),clay,(0,0,-17))
for s in [-1,1]:
    oval((.141,.242,.028*s),(.007,.008,.007),black)
    for j in range(3):
        oval((-.039-j*.009,.084+j*.029,.052*s),(.11,.027,.024),white,(0,0,-22-j*9))
end("Cisne")

# Reloj despertador. Las dos campanas se balancean con el martillo.
begin()
for s in [-1,1]:
    sweep([(.171*s,.018,0),(.116*s,.136,0)],.026,bronze)
    oval((.171*s,.028,0),(.048,.027,.041),gold)
turn((0,.291,0),[(-.121,.161),(-.103,.219),(-.078,.248),(.092,.248),(.112,.233)],lake,(90,0,0),40)
medallion(0,.291,.111,.221,oat)
sweep([(0,.291,.159),(.105,.341,.159)],.011,wal)
sweep([(-.042,.401,.159),(0,.291,.159)],.009,wal)
hoop((0,.557,0),.117,.097,.012,bronze)
end("Despertador")
begin()
for s in [-1,1]:
    sweep([(.111*s,-.042,0),(.174*s,.056,0)],.018,bronze)
    turn((.169*s,.052,0),[(0,.112),(.013,.112),(.019,.101),(.056,.087),(.083,.052),(.096,.023)],gold,(0,0,-s*34),24)
    oval((.228*s,.136,0),(.021,.018,.023),wal)
sweep([(0,0,0),(0,.063,.051)],.013,steel)
oval((0,.081,.052),(.041,.026,.031),black)
end("Campanas")

# Minutero de cocina de los años sesenta con forma de tomate.
begin()
turn((0,.003,0),[(0,.121),(.016,.147),(.038,.14),(.047,.133),(.096,.183),(.151,.198),(.17,.197)],tomato,n=32)
turn((0,.173,0),[(0,.193),(.018,.193)],oat,n=32)
for i in range(28):
    a=i*pi/14
    box((.193*sin(a),.181,.193*cos(a)),(.008,.015,.006),dark,.002,(0,i*360/28,0))
for s in [-1,1]: oval((.101*s,.107,.141),(.014,.029,.014),dark)
end("Minutero")
begin()
turn((0,0,0),[(0,.198),(.06,.193),(.113,.158),(.134,.098),(.131,.03)],tomato,n=32)
for i in range(5):
    a=i*2*pi/5
    oval((.046*cos(a),.137,.046*sin(a)),(.076,.018,.025),leaf3,(0,-72*i,0))
sweep([(0,.124,0),(0,.166,.016),(.026,.206,.016)],[.019,.015,.012],leaf1)
oval((0,.043,.195),(.017,.041,.009),oat)
end("TapaTomate")

# Robot de hojalata y tambor de juguete, con baquetas pivotantes.
begin()
for s in [-1,1]:
    x=.114*s
    oval((x,.065,.016),(.091,.065,.133),wine)
    turn((x,.086,0),[(0,.063),(.051,.051),(.079,.066),(.172,.054)],steel)
    for y in [.121,.149,.177]: hoop((x,y,0),.058,.058,.008,glass,'xz')
    oval((x,.068,.105),(.058,.038,.043),tomato)
box((0,.394,0),(.359,.377,.249),indigo,.077)
turn((0,.555,0),[(0,.076),(.074,.092)],gold)
box((0,.732,0),(.397,.273,.264),tomato,.081)
box((0,.751,.124),(.331,.152,.062),glass,.031)
for s in [-1,1]:
    oval((s*.081,.757,.155),(.047,.046,.017),aqua)
    oval((s*.077,.764,.173),(.014,.014,.006),oat)
    turn((s*.195,.73,0),[(-.028,.077),(.028,.074)],gold,(0,0,90))
    turn((s*.18,.484,0),[(-.045,.071),(.045,.072)],steel,(0,0,90))
for j in range(-2,3): box((.026*j,.636,.126),(.017,.039,.011),oat,.005)
sweep([(0,.85,0),(.031,.942,0)],.011,steel)
oval((.031,.943,0),(.032,.032,.032),lemon)
turn((0,.244,.194),[(0,.142),(.142,.142)],red,n=24)
for y in [.244,.385]: hoop((0,y,.194),.144,.144,.013,gold,'xz')
turn((0,.381,.194),[(0,.139),(.006,.141)],oat,n=24)
for j in range(7):
    a=(j-3)*pi/6
    x=.146*sin(a)
    sweep([(x,.25 if j%2==0 else .377,.194+.146*cos(a)),(.146*sin(a+pi/6),.25 if j%2==1 else .377,.194+.146*cos(a+pi/6))],.007,oat)
end("RobotTambor")
for name,s in [("BrazoIzq",-1),("BrazoDer",1)]:
    begin()
    sweep([(0,0,0),(.036*s,-.076,.118),(-.035*s,-.081,.26)],.044,indigo)
    oval((-.036*s,-.083,.253),(.054,.051,.044),wine)
    sweep([(-.036*s,-.082,.256),(-.178*s,-.093,.226)],.012,rim)
    oval((-.178*s,-.093,.226),(.023,.024,.023),oat)
    end(name)

# Colector de cobre del subsuelo con manómetro y volante.
begin()
moulding((0,.047,0),.798,.524,.095,glass)
turn((0,.064,0),[(0,.197),(.041,.222),(.143,.243),(.734,.242),(.856,.219),(.889,.158),(.914,.081)],lake,n=28)
for y in [.244,.659]:
    turn((0,y,0),[(0,.25),(.049,.25)],bronze,n=28)
    for j in range(7): oval((.25*sin(j*.89),y+.024,.25*cos(j*.89)),(.012,.011,.013),gold)
for s in [-1,1]:
    sweep([(.17*s,.285,0),(.284*s,.285,0),(.333*s,.317,0),(.353*s,.368,0),(.353*s,.789,0),(.333*s,.849,0),(.295*s,.877,0),(.091*s,.877,0)],.039,bronze,12)
    for y in [.431,.731]: turn((.353*s,y,0),[(0,.058),(.056,.058)],gold,n=8)
turn((0,.923,0),[(0,.056),(.161,.056)],bronze)
medallion(0,1.168,-.051,.187,oat)
for j in range(3):
    a=.552+j*.25
    oval((.135*cos(a),1.168+.135*sin(a),0),(.016,.009,.006),wine)
turn((0,.739,.208),[(0,.064),(.086,.066),(.127,.049)],bronze,(90,0,0))
for j in range(6):
    box((0,.344+.046*j,.239),(.197,.019,.024),glass,.009)
end("Compresor")
begin()
sweep([(0,-.041,0),(0,.129,0)],[.013,.006],wine)
oval((0,0,0),(.024,.023,.011),wal)
end("AgujaPresion")
begin()
hoop((0,0,0),.148,.148,.024,tomato)
for j in range(5):
    a=j*pi*.4
    sweep([(0,0,0),(.148*cos(a),.148*sin(a),0)],.014,wine)
    oval((.149*cos(a),.149*sin(a),0),(.026,.026,.029),tomato)
turn((0,0,0),[(-.031,.041),(.029,.041)],steel,(90,0,0),6)
turn((0,.145,0),[(0,.018),(.083,.021),(.101,.016)],wal,(90,0,0))
end("Volante")

# Casita del patio. Las campanitas giran bajo el nido.
begin()
moulding((0,.036,0),.676,.576,.069,leaf3)
for j in range(10):
    a=j*pi/5
    leaf((0,.088,0),a,.391,.084,.096+.154*sin(j*3.7),leaf1 if j%2 else leaf2,False)
    if j%2: blossom((.266*cos(a),.218,.227*sin(a)),rose)
turn((0,.032,0),[(0,.134),(.281,.088),(.634,.047),(.731,.095),(.871,.099),(1.469,.057)],wal)
box((0,.76,.087),(.244,.207,.089),leaf3,.032)
moulding((0,1.409,0),.668,.539,.069,oak)
box((0,1.62,0),(.494,.394,.372),sky,.029)
for i in range(7):
    y=1.782+i*.035
    box((0,y,0),(.49-i*.07,.042,.372),sky,.014)
for s in [-1,1]:
    for j in range(5):
        box((s*.183,1.874,-.227+j*.114),(.489,.069,.113),wine if j%2 else clay,.022,(0,0,-s*39))
turn((0,1.681,.18),[(0,.103),(.027,.094)],wal,(90,0,0))
turn((0,1.681,.204),[(0,.078),(.009,.075)],dark,(90,0,0))
sweep([(-.2,1.466,.205),(.198,1.466,.205)],.019,rim)
oval((.114,1.565,.241),(.075,.072,.089),lemon)
oval((.092,1.62,.271),(.064,.067,.054),lemon)
oval((.028,1.607,.299),(.043,.019,.022),tomato)
oval((.081,1.637,.319),(.011,.012,.009),black)
oval((.152,1.561,.285),(.064,.032,.031),clay,(0,0,21))
end("Nido")
begin()
hoop((0,0,0),.221,.221,.017,gold,'xz')
for j in range(6):
    a=j*pi/3
    x,z=.217*cos(a),.217*sin(a)
    h=.164+.033*(j%3)
    sweep([(0,0,0),(x,0,z),(x,-.079,z)],.007,bronze)
    turn((x,-h-.083,z),[(0,.042),(.031,.041),(.053,.022),(h,.026),(h+.021,.011)],gold if j%2 else bronze,n=12)
    oval((x,-h-.082,z),(.017,.021,.016),steel)
end("Carillon")

# Remates de los descansos. El descansillo continúa despejado para la IA.
begin()
for s in [-1,1]:
    x=.573*s
    turn((x,0,0),[(0,.071),(.074,.071),(.097,.052),(.385,.051),(.422,.067),(.493,.064)],wal,n=10)
    oval((x,.491,0),(.053,.049,.053),rim)
for y in [.092,.426]:
    box((0,y,0),(1.146,.081,.113),oak,.034)
for i in range(-3,4):
    x=i*.142
    turn((x,.112,0),[(0,.023),(.054,.029),(.086,.021),(.163,.016),(.228,.037),(.245,.026),(.288,.027)],rim,n=8)
end("Balaustrada")

# Botiquín y repisa con frascos para los dos baños.
begin()
box((0,.41,0),(.82,.739,.218),lake,.049)
moulding((0,.753,0),.868,.253,.077,sky)
moulding((0,.076,0),.898,.31,.091,wal)
for s in [-1,1]:
    panel(s*.194,.461,.112,.369,.505,blue,sky)
    oval((s*.057,.348,.19),(.023,.022,.021),gold)
for j in range(2): box((-.194,.498,.206),(.164 if j else .063,.064 if j else .166,.016),cream,.008)
for j in range(4):
    x=.075+j*.093
    turn((x,.106,.12),[(0,.035),(.104,.035),(.119,.024)],[blue,wine,cream,leaf1][j])
    turn((x,.22,.12),[(0,.026),(.026,.025)],white)
end("Botiquin")

# Estante con colgadores de hierro y plantas aromáticas.
begin()
moulding((0,0,0),1.062,.349,.056,oak)
for s in [-1,1]:
    x=.365*s
    sweep([(x,-.013,.127),(x,-.033,.044),(x,-.089,-.044),(x,-.202,-.124)],.018,bronze)
    box((x,-.109,-.148),(.068,.224,.042),wal,.016)
for i,m in enumerate([blue,cream,clay]):
    x=.314*(i-1)
    turn((x,.028,0),[(0,.081),(.023,.09),(.15,.122),(.159,.136),(.186,.136),(.188,.122)],m)
    turn((x,.207,0),[(0,.123),(.008,.123)],dark)
    for k in range(6):
        leaf((x,.216,0),k*2.4,.105+.078*cos(k*2.46),.044,.119+.103*i+.089*sin(k*3.58),[leaf1,leaf3,leaf2][k%3],False)
    if i==1:
        for j in range(3):
            tip=(x+.082*cos(j*2.1),.554+.069*sin(j*2.1),.089*sin(j*2.1))
            sweep([(x,.211,0),tip],.006,leaf3)
            blossom(tip,rose if j else oat)
end("Aromaticas")

# Tumbona del patio. La lona forma una catenaria entre los travesaños.
begin()
for s in [-1,1]:
    x=.386*s
    for a,b in [((x,.039,.756),(x,.582,-.401)),((x,.034,-.766),(x,.496,.558)),((x,.314,-.09),(x,1.159,-.826))]:
        sweep([a,b],.037,rim)
    for y,z in [(.282,.061),(.412,-.182),(.462,-.491)]:
        turn((.391*s,y,z),[(-.044,.039),(.045,.039)],bronze,(0,0,90))
    sweep([(x,.311,.305),(x,.608,.305),(x,.631,.278),(x,.631,-.41)],.031,wal)
for y,z in [(.492,.552),(1.146,-.825)]: sweep([(-.386,y,z),(.386,y,z)],.037,oak)
def lona(u,v):
    return (.692*(u-.5),.528+.65*v-.464*sin(v*pi)-.042*sin(u*pi)*sin(v*pi),.552-1.377*v)
for j in range(9):
    cloth(lambda u,v:lona((u+j)/9,v),3,23,lake if j%2==0 else cream,.016)
pillow((0,.951,-.621),(.604,.134,.328),rose,(-55,0,0),ivory)
end("Reposera")

# Viga superior del altillo, con abrazaderas y remaches.
begin()
box((0,1.208,0),(.15,2.416,.132),oak,.023)
for y in [.165,.578,1.956,2.346]:
    box((0,y,0),(.186,.101,.151),wal,.012)
    for x in [-.05,.05]: oval((x,y,.078),(.014,.014,.01),gold)
for s in [-1,1]:
    sweep([(0,1.871,0),(.153*s,2.048,0),(.434*s,2.318,0)],[.057,.064,.075],wal)
    oval((.13*s,2.012,.057),(.021,.021,.016),steel)
end("Viga")

# Percha con sombrero de las vacaciones y pañuelos de seda.
begin()
box((0,.026,0),(.916,.182,.075),oak,.033)
for i in [-1,0,1]:
    x=i*.306
    sweep([(x,.042,.031),(x,-.043,.129),(x,-.031,.171),(x,.037,.18)],.016,bronze)
    oval((x,.039,.182),(.024,.021,.021),gold)
for x,m in [(-.312,indigo),(-.017,rose)]:
    def panuelo(u,v):
        return (x+(u-.5)*(.093+.22*v)+.029*sin(7*v),-.688*v+.03*cos(7*u)*v,.131+.025*sin(u*18+v*2))
    cloth(panuelo,14,14,m,.008)
    for v in [.846,.913]:
        sweep([panuelo(i/14,v) for i in range(15)],.007,cream)
turn((.314,-.128,.21),[(0,.241),(.022,.226),(.033,.151),(.149,.124),(.167,.081)],ivory,(78,14,-4),28)
turn((.319,-.119,.236),[(0,.155),(.043,.145)],wine,(78,14,-4),28)
end("Sombrero")

bpy.ops.export_scene.gltf(filepath=str(dest),export_format='GLB',export_yup=True,export_animations=False,export_cameras=False)
print("ASSETS", len(bpy.data.objects), "TRIS",sum(len(m.loop_triangles) for m in bpy.data.meshes))
