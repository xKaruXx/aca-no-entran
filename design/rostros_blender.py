"""Regenerar los rostros de todos los humanos con Blender 5.2 y su NumPy.
blender -b --factory-startup --python-exit-code 1 -P design/rostros_blender.py
Para obtener además los bustos editables, agregar -- RUTA/Rostros.blend.
Las medidas están en milímetros sobre el modelo importado en reposo.
"""
from pathlib import Path
import bpy
import numpy as np
import sys, math
from math import sin, cos, pi, exp

ROOT = Path(__file__).resolve().parents[1]
MODELS = ROOT / "game/assets/models/characters"
OUT = ROOT / "game/assets/models/faces"
CENTERS = {"maximo":[0,800],"constantino":[20,780],"mama":[0,875],"papa":[0,862],"ladron_novato_1":[0,840],"ladron_novato_2":[0,840],"ladron_fuerte_1":[0,875],"ladron_salame_1":[0,850],"ladron_acrobata":[0,875],"ladron_cerebro":[0,855],"ladron_jefe":[0,790]}
class Surface:
    """Proyectar los triángulos de la piel en reposo sin alterar los GLB de Tripo.
    Para cada punto de la cara recuperamos profundidad y color sRGB del UV real."""
    def __init__(self, name):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=str(MODELS/(name+'.glb')))
        obj=max((o for o in bpy.context.scene.objects if o.type=='MESH'),key=lambda o:len(o.data.vertices))
        mesh = obj.data
        tex = next(n.image for n in mesh.materials[0].node_tree.nodes if n.type=='TEX_IMAGE' and n.image.colorspace_settings.name=='sRGB')
        tw,th = tex.size
        pixels=np.empty(tw*th*4,dtype='f')
        tex.pixels.foreach_get(pixels)
        pixels=pixels.reshape(th,tw,4)
        self.cx,self.cy = CENTERS[name]
        self.name=name
        # El GLB de Constantino y el primer novato multiplican la textura
        # por 0.8 en espacio lineal. Respetar el multiplicador en las uniones.
        bsdf=next(n for n in mesh.materials[0].node_tree.nodes if n.type=='BSDF_PRINCIPLED')
        tint_node=bsdf.inputs['Base Color'].links[0].from_node
        self.factor=1.
        if tint_node.type=="MIX":
            self.factor=tint_node.inputs[7].default_value[0]**(1/2.2)
        print("MODEL",name,round(self.factor,3))
        nx,ny=512,416
        self.x0, self.y0 = self.cx-nx/4, self.cy-ny/4
        xyz=np.array([tuple(obj.matrix_world@v.co) for v in mesh.vertices])[:,[0,2,1]] * [1000,1000,-1000]
        xy = (xyz[:,:2]-[self.x0,self.y0])*2.
        uv=mesh.uv_layers.active.data
        self.depth=z=np.full((ny,nx),-500.,dtype='f')
        self.color=c=np.zeros((ny,nx,3),dtype='f')
        for face in mesh.loop_triangles:
            ids = list(face.vertices)
            a,b,d=xy[ids]
            heights=xyz[ids,2]
            if max(heights)<-10: continue
            x,y = a
            x1,x2=max(0,math.ceil(min(x,b[0],d[0]))),min(nx,int(max(x,b[0],d[0]))+1)
            y1,y2=max(0,math.ceil(min(y,b[1],d[1]))),min(ny,int(max(y,b[1],d[1]))+1)
            if x1>=x2 or y1>=y2: continue
            u,v=b-a,d-a
            det=u[0]*v[1]-u[1]*v[0]
            if abs(det)<.00001:continue
            gy,gx=np.mgrid[y1:y2,x1:x2]
            p=((gx-x)*v[1]-(gy-y)*v[0])/det
            q=((gy-y)*u[0]-(gx-x)*u[1])/det
            h=(1-p-q)*heights[0]+p*heights[1]+q*heights[2]
            keep=(p>=-1e-5)&(q>=-1e-5)&(p+q<=1.00001)&(h>z[gy,gx])
            if not keep.any(): continue
            j,i=gy[keep],gx[keep]
            z[j,i]=h[keep]
            st=np.array([tuple(uv[k].uv) for k in face.loops])
            uv_at=st[0]+p[keep,None]*(st[1]-st[0])+q[keep,None]*(st[2]-st[0])
            c[j,i]=pixels[(uv_at[:,1]*th).astype(int)%th,(uv_at[:,0]*tw).astype(int)%tw,:3]
    def tint(self,x,y):
        i=min(511,max(0,round((x-self.x0)*2)))
        j=min(415,max(0,round((y-self.y0)*2)))
        return self.color[j,i,:]*255.

    def sample(self,x,y):
        i=min(510,max(0,(x-self.x0)*2))
        j=min(414,max(0,(y-self.y0)*2))
        a,b=int(i),int(j)
        s,t=i-a,j-b
        v=self.depth
        return float((v[b,a]*(1-s)+v[b,a+1]*s)*(1-t)+(v[b+1,a]*(1-s)+v[b+1,a+1]*s)*t)


# (x, y, semiancho, semialto) por ojo, (x, y, semiancho, comisura) para la boca.
# Colores sobre el albedo original, antes de la iluminación. El iris y el
# tamaño de los incisivos siguen la hoja de modelo de cada personaje.
PROFILES = {
    "maximo": ([-45,819,22.5,16.6,43,819,23.5,17,-1,750,27,0], "f3b28e", "96512c", 0.83),
    "constantino": ([-11,799,23,19,63,799,20,19,28,729,36,12], "ffbc8e", "a45a28", 0.83),
    "mama": ([-21,890,12,5.9,27,890,11.5,5.9,1,844,20,3], "e8b695", "804624", 0.91),
    "papa": ([-24,877,11.5,6,24,877,11.5,6,1,827,23,5], "e0b597", "77512d", 0.9),
    "ladron_novato_1": ([-30,858,14.4,10.1,30,858,14.4,10.1,0,800,23,-3], "cea98e", "375657", 0.54),
    "ladron_novato_2": ([-30,858,14,12.2,30,858,14,12.2,0,806,26,5], "e9b28c", "41514f", 0.36),
    "ladron_fuerte_1": ([-24,891,12.5,5,24,891,12.5,5,0,846,34,-6], "b98974", "54382c", 0.85),
    "ladron_salame_1": ([-33,864,13.5,9.2,29,864,13.5,9.2,-2,806,28,5], "e4a580", "6c462d", 0.42),
    "ladron_acrobata": ([-23,893,11.5,5.9,23,893,11.5,5.9,0,851,20,0], "c8a991", "604029", 0.9),
    "ladron_cerebro": ([-29,870,12.7,7.5,27,870,12.7,7.5,0,819,20,-1], "deae8f", "63412c", 0.78),
    "ladron_jefe": ([-26,802,13,5,26,802,13,5,0,758,32,-8], "b67b68", "512e26", 0.92),
}
MOUTH = ["Abre","Redondea","Estira","Pronuncia","Susto","Burla","Enojo","Impacto","Sonrisa"]
EYES = ["Parpadeo","Entrecierra","Asombro","Guino","Mira","MiraArriba"]


def rgb(code):
    return np.array(list(bytes.fromhex(code)),float)


def mix(a,b,f):
    return a+(b-a)*f


class Sculpt:
    def __init__(self, surface):
        self.s = surface
        self.id = surface.name
        self.p,skin,iris,self.radius = PROFILES[self.id]
        self.skin = rgb(skin)*surface.factor
        self.iris = rgb(iris)
        self.twin = self.id in ("constantino","maximo")
        self.gruff = self.id in ("ladron_fuerte_1","ladron_jefe")
        self.scale = 1.34 if self.twin else 1.
        self.tris,self.colors,self.xyz = [],[],[]
        self.keys = {k: [] for k in MOUTH+EYES}

    def panel(self,n,m,fn,states=()):
        """Una superficie continua con topología común a todas las poses.
        u de izquierda a derecha, t desde el borde inferior al superior."""
        first=len(self.xyz)
        for j in range(m):
            for i in range(n):
                a=first+j*(n+1)+i
                self.tris.append((a,a+1,a+n+2,a+n+1))
        for j in range(m+1):
            for i in range(n+1):
                u,t=2*i/n-1,j/m
                x,y,z,c=fn(u,t,"")
                self.colors.append(c)
                base=(x,y,z)
                self.xyz.append(base)
                for k,points in self.keys.items():
                    points.append(fn(u,t,k)[:3] if k in states else base)

    def eye(self,side):
        cx,cy,w,h=self.p[0:4] if side<0 else self.p[4:8]
        w*=1.04
        h*=1.03
        ink=rgb("341f23") if not self.gruff else rgb("28191a")
        shadow=rgb("a99ca0")
        bias=side * (.19 if self.id=="mama" else (.29 if self.gruff else .035))
        # Esclerótica y dos párpados independientes que deslizan sobre la córnea.
        # El borde del párpado sobrepasa la pupila incluso con la mirada lateral.
        def arc(u):
            return max(.0001,1-u*u)**(.62 if self.twin or self.gruff else .545)

        # El borde coloreado cubre el ojo horneado en el albedo de Tripo.
        def orbital(u,t,k):
            x=cx+1.22*w*u
            a=max(.0001,1-u*u)**.56
            y=cy+(1.5 if self.twin else 1.35)*h*a*(2*t-1)
            c=self.s.tint(x,y)*self.s.factor
            z=self.s.sample(x,y)+.51-.65*(u**6+(2*t-1)**6)
            return x,y,z,mix(self.skin,c,max(abs(u),abs(2*t-1))**10)
        if not self.twin:
            self.panel(26,14,orbital)
        else:
            # La córnea de los gemelos está encajada en una órbita continua.
            # Los centros y las pendientes son distintos a cada lado de la nariz.
            center=self.s.sample(cx,cy)+1.2
            slope=(self.s.sample(cx+w,cy)-self.s.sample(cx-w,cy))*.5
            rise=2. if self.id=="maximo" else 3.9

        def surface(x,y):
            dx=(x-cx)/w
            dy=(y-cy)/h
            if self.twin:
                return center+slope*dx+rise*dy-5.4*dx*dx-3.55*dy*dy
            return self.s.sample(x,y)+self.scale*(1.05+.61*max(0,1-dx*dx-dy*dy)-.53*(dx*dx+dy*dy))

        def white(u,t,k):
            x=cx+w*u
            y=cy+h*(bias*u+(2*t-1)*arc(u))
            c=mix(rgb("fff7e9"),shadow,min(1,.28*u*u+.48*t**6))
            return x,y,surface(x,y),c
        self.panel(30,14,white)

        r=h*self.radius
        # Anillos concéntricos, reflejos en el mismo cuadrante en los dos ojos.
        # El color miel queda del lado opuesto al sombreado del párpado superior.
        def disc(dx,dy,size,depth,palette,n):
            def point(u,t,k):
                angle=pi*(u+1)
                rad=.001+t*.999
                x=cx+r*(dx+size*rad*cos(angle))-.065*w*side
                if k=="Mira": x+=w*.17
                y=cy+r*(dy-size*rad*sin(angle))+(-.1 if self.gruff else .05)*h
                if k=="MiraArriba": y+=h*.185
                color=palette[round(t*(len(palette)-1))]
                if len(palette)>2 and dy==0:
                    color=color*(1.-.36*max(0,sin(angle))+.18*max(0,-sin(angle)))
                # Durante el parpadeo la pupila queda sobre el blanco.
                # El párpado la tapa al bajar, sin esconderla antes de tiempo.
                return x,y,surface(x,y)+self.scale*(depth+.18*(1-rad*rad)),color
            self.panel(n,len(palette)-1,point,("Mira","MiraArriba"))
        deep=rgb("211819")
        disc(0,0,1,.42,[deep,deep,deep,deep,deep,deep,deep,self.iris,self.iris,self.iris,deep,deep],28)
        disc(-.32,.43,.204,.87,[rgb("fffdfa"),rgb("fffdf6"),rgb("fff7e7")],14)
        disc(.37,-.39,.084,.87,[rgb("ffda99"),rgb("fff4cd")],10)

        def lid(u,t,k):
            x=cx+w*u
            a=arc(u)
            # La línea de cierre recorre el globo hacia abajo, no aplasta el iris.
            close=-.18*a+bias*u
            lift=1.
            if k=="Parpadeo": lift=0
            if k=="Entrecierra": lift=.39
            if k=="Guino": lift=0. if side==(1 if self.id=="constantino" else -1) else .74
            if k=="Asombro": lift=1.1
            opened=(.87 if upper else -.94)*a+bias*u
            if self.gruff and upper: opened-=.2*a
            rim=mix(close,opened,lift)
            edge=(1.50 if upper else -1.46)*a+bias*u*.7
            # Un delineado más grueso arriba, con terminación fina en las sienes.
            line=(.21 if upper else .062)*a**.75
            if self.id=="mama" and upper: line*=1.55
            f=t if upper else 1-t
            offset=mix(rim,edge,max(0,(f-.25)/.75))
            offset+=(1 if upper else -1)*line*(min(1,f*4)-.25)*(1-f)
            y=cy+h*offset
            raised=(1.47 if upper else 1.39)+.55*sin(pi*f)
            # Canto interno, después la piel exterior de cada párpado.
            # Sostener la curva del párpado medio cerrado sobre la córnea.
            z=surface(x,y)+self.scale*mix(raised,-.45,f**5)
            if k in ("Parpadeo","Guino","Entrecierra"):
                z+=self.scale*.83*(1.-lift)*a*(1-f)**2
            if f==0:
                z-=self.scale*1.33
            if self.twin:
                # El borde del párpado termina en la misma superficie que
                # la mejilla. No hay un segundo óvalo detrás de las pestañas.
                g=max(0,(f-.25)/.75)
                x+=w*.29*g*u
                socket=self.s.sample(x,y)
                z=mix(z,socket+.53-.87*g**4,g*g*(3.-2.*g))
                # Mientras el párpado cubre la córnea, seguir la curvatura
                # completa del ojo, incluso en las posiciones intermedias.
                radius=math.hypot((x-cx)/w,(y-cy)/h)
                edge_weight=min(1.,max(0.,(radius-1.04)/.23))
                cushion=self.scale*(1.27+.94*(1-lift))
                z=max(z,surface(x,y)+cushion-14.*edge_weight**2)
                if f==0: z=surface(x,y)+.09
            c=mix(self.skin*([.87,.76,.72] if upper else [.94,.87,.85]),self.skin,f)
            if f>.8: c=mix(c,self.s.tint(x,y)*self.s.factor,f**14)
            if f<.25: c=ink if upper else mix(ink,self.skin,.51)
            return x,y,z,c
        for upper in (True,False):
            self.panel(30,12,lid,EYES[:4])


    def mouth(self):
        cx,cy,w,bend=self.p[8:12]
        buck=self.id=="ladron_novato_2"
        moustache=self.id=="ladron_salame_1"
        mask=self.id=="ladron_acrobata"
        lips=self.id=="mama"
        scale=self.scale
        color=rgb("3c3d46") if mask else self.skin
        line=rgb("27151d") if not mask else rgb("171725")
        flush=rgb("a53847") if lips else mix(color,rgb("812938"),.52)
        if mask: flush=rgb("24252a")
        # ancho, apertura en mm, arco de sonrisa, inclinación, dientes, lengua
        forms={
            "":(1,8 if buck else 9 if moustache else .12,bend,0,.92 if buck else .39,.27),
            "Abre":(.89,16,1,0,.22,.31),
            "Redondea":(.56,11,0,0,.1,.13),
            "Estira":(1.01,6.5,4,0,.58,.16),
            "Pronuncia":(.84,8,1,0,.32,.77),
            "Susto":(.69,21,-1,-1,.18,.25),
            "Burla":(1.04,16,8,3 if self.id!="ladron_salame_1" else -3,.28,1.),
            "Enojo":(1.,8,-6,-1,.55,.02),
            "Impacto":(.73,15,-1,-4,.4,.22),
            "Sonrisa":(1.,7,7,0,.65,.24)
        }
        def outline(u,k):
            width,height,curve,tilt,_,_=forms[k]
            arc=max(.0001,1-u*u)**(.65 if k not in ("Enojo","Estira") else .41)
            top=.13 if moustache else .28
            centre=cy+curve*u*u+tilt*u
            if k=="Sonrisa" and self.id=="constantino": centre+=3*u*u
            if k=="Enojo": centre+=2.
            aperture=height*scale*arc
            return cx+w*width*u,centre-(1-top)*aperture,centre+top*aperture

        def depth(x,y,k):
            # Profundidad del paladar. En cada visema hacemos que las arcadas
            # sigan la mandíbula como una unidad y no el relieve de la piel.
            xb=(x-cx)/w
            yb=(y-cy)/scale
            mid=self.s.sample(x,cy+min(4,max(-9,(y-cy)*.72)))
            return mid-3.05*scale+.2*yb+.45*xb*xb

        def recess(u,t,k):
            x,b,a=outline(u,k)
            y=mix(b,a,t)
            c=mix(rgb("692333"),rgb("240f1b"),min(1.,t*1.3+u*u*.58))
            return x,y,depth(x,y,k)+scale*.65*u*u,c
        self.panel(36,10,recess,MOUTH)

        # La pared interior une el fondo de la boca con el canto del labio.
        # Desde el perfil ya no se ve a través de la comisura o del mentón.
        def inner_lip(u,t,k):
            x,b,a=outline(u,k)
            f=t if upper else 1-t
            tip=(a if upper else b)
            y=tip+(.12 if not upper else -.12)*scale*f*max(.0001,1-u*u)**.48
            z0=depth(x,tip,k)+scale*.65*u*u
            z1=depth(x,y,k)+scale*2.45
            if k=="Burla" and not upper: z1-=min(2.,(1-u*u)*3)
            return x,y,mix(z0,z1,f),mix(rgb("491324"),line,f)
        for upper in (True,False):
            self.panel(36,2,inner_lip,MOUTH)

        def tooth(u,t,k):
            # Dos arcadas con incisivos más anchos y caninos ligeramente más largos.
            centre=(edges[i]+edges[i+1])/2
            width=(edges[i+1]-edges[i])*.493
            f=1-t if upper else t
            v=centre+u*width*(1-.16*f**5)
            x,b,a=outline(v,k)
            amount=forms[k][4]
            if buck and upper and i not in (3,4): amount*=.42
            if not upper: amount=.42 if k=="Enojo" else .06 if k in ("Abre","Estira","Impacto") else .002
            if not k and not buck and not moustache: amount=0
            length=amount*(1-.15*u**4)*(1.06 if i in (1,6) else .96)
            y=mix(a,b,f*length) if upper else mix(b,a,f*length)
            raised=1.59+.25*sin(pi*f)-.3*u*u
            c=mix(rgb("ddaea0"),rgb("fff8e4"),.73+.27*f-.18*u**4)
            if not upper: c*=.85
            return x,y,depth(x,y,k)+scale*raised,c
        edges=[-.91,-.73,-.53,-.3,0,.3,.53,.73,.91]
        if buck: edges=[-.93,-.81,-.68,-.53,0,.53,.68,.81,.93]
        for upper in (True,False):
            for i in range(8): self.panel(4,4,tooth,MOUTH)

        def tongue(u,t,k):
            extension=k=="Burla"
            v=u*(.49 if extension else .66)
            x,b,a=outline(v,k)
            oval=max(0,1-u*u)**.54
            protrude=(8 if self.twin else 5) if extension else 0
            top=forms[k][5]*(.72 if extension else 1.)
            y=mix(b-scale*protrude*oval,b+(a-b)*top*oval,t)
            groove=exp(-100*u*u)*sin(pi*t)
            bulge=oval*(1.12-.7*t-.48*groove)
            z=depth(x,y,k)+scale*(.6+bulge+protrude*oval*(1-t*t))
            c=mix(rgb("9f2643"),rgb("ff8a91"),(.94-.52*t-.30*groove)*oval)
            return x,y,z,c
        self.panel(20,8,tongue,MOUTH)

        # Labio y piel de alrededor comparten contorno hasta el extremo de
        # cada comisura. Sólo el borde externo está fijo durante el habla.
        def lip(u,t,k):
            x,b,a=outline(u,k)
            f=t if upper else 1-t
            sign=1 if upper else -1
            taper=max(.0001,1-u*u)**.48
            width=(3.3 if lips else 2.54)*scale
            if upper and lips: width+=1.5*exp(-32*(abs(u)-.29)**2)
            if upper and moustache: width=1.
            frac=min(1,f*3)
            y=(a if upper else b)+sign*taper*(width*frac-.12*scale)
            z=depth(x,y,k)+scale*(2.45+.31*sin(pi*frac))
            if k=="Burla" and not upper: z-=min(2.,(1-u*u)*3)
            c=mix(flush,color,frac**(2.6 if lips else .79))
            if f<.125: c=line
            if f>=1/3:
                g=(f-1/3)*1.5
                sx=cx+1.36*w*u
                sy=cy+bend*u*u+sign*taper*scale*((9 if moustache else 13) if upper else 25.)
                shade=self.s.tint(sx,sy)*self.s.factor
                if moustache and upper: c=mix(rgb("442922"),shade,g)
                x,y=mix(x,sx,g),mix(y,sy,g)
                z=mix(z,self.s.sample(x,y)+.32-.51*g**3,min(1,3*g))
                if abs(y-cy-bend*((x-cx)/w)**2)> (9 if lips or buck else 4):
                    shade=mix(shade,self.s.tint(x,y)*self.s.factor,.67)
                c=mix(c,shade,g**.81)
            return x,y,z,c
        for upper in (True,False):
            self.panel(36,15,lip,MOUTH)


    def build(self,mat):
        self.eye(-1)
        self.eye(1)
        self.mouth()
        def coords(points):
            return (np.asarray(points)[:,[0,2,1]]*[.001,-.001,.001]).astype('f')
        mesh=bpy.data.meshes.new(self.id)
        mesh.from_pydata(coords(self.xyz).tolist(),[],self.tris)
        mesh.update()
        mesh.polygons.foreach_set('use_smooth',np.ones(len(self.tris),dtype=bool))
        ca=mesh.color_attributes.new(name="Color",type='FLOAT_COLOR',domain='POINT')
        col=np.clip(np.asarray(self.colors)/255.,0.,1.)
        col=np.where(col<.04045,col/12.92,((col+.055)/1.055)**2.4)
        ca.data.foreach_set('color',np.column_stack([col,np.ones(len(col))]).astype('f').ravel())
        mesh.materials.append(mat)
        ob=bpy.data.objects.new(self.id,mesh)
        bpy.context.collection.objects.link(ob)
        x,y=self.p[8:10]
        ob["boca"]=[float(x),float(y),float(self.s.sample(x,y)+.8),float(self.p[10]),float(self.scale)]
        ob.shape_key_add(name="Basis")
        for name,pts in self.keys.items():
            key=ob.shape_key_add(name=name,from_mix=False)
            key.value=0.
            key.data.foreach_set("co",coords(pts).ravel())
            if name in ("Mira","MiraArriba"): key.slider_min=-1
        print("BUILD",self.id,len(self.xyz),len(self.tris))
        return ob


def save_demo(cast, path):
    """Bustos de referencia y claves editables. Se guardan sólo en el .blend."""
    import bmesh
    from mathutils import Matrix, Vector
    scene=bpy.context.scene
    for i,ob in enumerate(cast):
        name=ob.name
        before=set(scene.objects)
        bpy.ops.import_scene.gltf(filepath=str(MODELS/(name+'.glb')))
        imported=set(scene.objects)-before
        body=max((o for o in imported if o.type=='MESH'),key=lambda o:len(o.data.vertices))
        matrix=body.matrix_world.copy()
        body.parent=None
        body.modifiers.clear()
        body.animation_data_clear()
        body.matrix_world=Matrix.Identity(4)
        body.data.transform(matrix)
        for o in imported-{body}:
            bpy.data.objects.remove(o,do_unlink=True)
        body.name="Referencia_"+name
        bm=bmesh.new()
        bm.from_mesh(body.data)
        x,y,z,w,scale=ob["boca"]
        height=(.35 if i<2 else .32 if i==10 else .265)
        cx,cy=CENTERS[name]
        cut=(cy*.001)-height*.48
        # Recortar también brazos y manos que alcanzan la altura del
        # mentón en la pose de reposo y se cruzarían con el busto vecino.
        remove=[v for v in bm.verts if v.co.z<cut or abs(v.co.x-.001*cx)>.516*height]
        bmesh.ops.delete(bm,geom=remove,context="VERTS")
        for v in bm.verts:
            a,d,b=v.co*1000.
            if -d<z*.48: continue
            dy=(b-y)/scale
            radius=math.hypot((a-x)/w,dy/(11 if dy>0 else 23))
            u=min(1.,max(0.,(radius-.66)/.48))
            v.co.y+=.009*scale*(1-u*u*(3-2*u))
        bm.to_mesh(body.data)
        bm.free()
        body.parent=ob
        ob.scale=(.3/height,)*3
        ob.location=((i%4-1.5)*.32-cx*.001*ob.scale.x,0.,
                     .34-.34*(i//4)-cy*.001*ob.scale.z)
        for j,name in enumerate(MOUTH+EYES):
            key=ob.data.shape_keys.key_blocks[name]
            if i==0: scene.timeline_markers.new(name,frame=9+j*16)
            for d,v in ((0,0.),(8,1.),(16,0.)):
                key.value=v
                key.keyframe_insert("value",frame=1+j*16+d)
    scene.frame_end=1+16*len(MOUTH+EYES)
    scene.frame_set(1)
    for area in bpy.context.screen.areas:
        if area.type=="VIEW_3D":
            view=area.spaces.active
            view.overlay.show_overlays=False
            view.shading.type="MATERIAL"
            view.region_3d.view_location=(0,0,0)
            view.region_3d.view_rotation=Vector((0.,-1.,0.)).to_track_quat("Z","Y")
            view.region_3d.view_distance=1.62
            view.region_3d.view_perspective="ORTHO"
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active=cast[0]
    cast[0].select_set(True)
    bpy.ops.file.pack_all()
    bpy.context.preferences.filepaths.file_preview_type="NONE"
    bpy.ops.wm.save_as_mainfile(filepath=str(path.resolve()),compress=True)


def run():
    surfaces=[Surface(name) for name in PROFILES]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat=bpy.data.materials.new("Retrato")
    mat.use_nodes=True
    nt=mat.node_tree
    rgb_node=nt.nodes.new("ShaderNodeVertexColor")
    rgb_node.layer_name="Color"
    bsdf=nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value=.76
    bsdf.inputs["Specular IOR Level"].default_value=.19
    nt.links.new(rgb_node.outputs['Color'],bsdf.inputs['Base Color'])
    cast=[Sculpt(s).build(mat) for s in surfaces]
    OUT.mkdir(exist_ok=True,parents=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/"humanos.glb"),export_format="GLB",
        export_morph=True,export_morph_normal=True,export_try_sparse_sk=True,export_animations=False,
        export_extras=True,export_yup=True,export_all_vertex_colors=True)
    if "--" in sys.argv and sys.argv.index("--")+1<len(sys.argv):
        save_demo(cast,Path(sys.argv[sys.argv.index("--")+1]))


if __name__=="__main__":
    run()
