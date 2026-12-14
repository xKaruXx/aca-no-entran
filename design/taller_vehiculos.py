"""Genera los dos GLB del juego y deja copias editables en un directorio de salida.
blender -b --factory-startup --python-exit-code 1 -P design/taller_vehiculos.py -- salida
"""
from math import radians
from pathlib import Path
from runpy import run_path
import sys

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parent
OUT = Path(sys.argv[sys.argv.index('--') + 1]).resolve()
OUT.mkdir(parents=True, exist_ok=True)
VISTAS = {
    'Familiar': [
        ('Frente', (-5.75,3.34,-6.33), (0,1.11,-.24), 25),
        ('Tablero', (.258,1.425,.32), (-.18,1.,-1.07), 66),
        ('Equipaje', (0,1.52,.434), (0,.933,1.652), 63),
        ('Luneta', (-4.68,3.05,7.68), (0,1.18,.18), 23.8),
        ('Acceso', (4.92,2.1,2.97), (.66,1.04,0), 31),
    ],
    'Furgon': [
        ('Frente', (5.95,3.57,6.84), (0,1.25,.24), 25.9),
        ('Tablero', (-.353,1.835,.598), (.349,1.45,1.4), 61),
        ('Carga', (0,1.74,.212), (.18,1.42,-1.481), 61),
        ('Portones', (-6.56,3.71,-6.39), (0,1.245,-.22), 25.9),
        ('Acceso', (-5.18,2.48,-2.32), (-.6,1.31,.36), 34),
    ],
}


def colocar(coleccion, data, punto, destino):
    def xyz(p):
        return Vector((p[0],-p[2],p[1]))
    obj = bpy.data.objects.new(data.name,data)
    coleccion.objects.link(obj)
    obj.location = xyz(punto)
    obj.rotation_euler = (xyz(destino)-obj.location).to_track_quat('-Z','Y').to_euler()
    return obj


def guardar(nombre):
    escena = bpy.context.scene
    estudio = bpy.data.collections.new('Estudio')
    escena.collection.children.link(estudio)
    escena.render.resolution_x, escena.render.resolution_y = 1600,900
    escena.render.resolution_percentage = 100
    escena.render.engine = 'CYCLES'
    escena.cycles.samples = 24
    escena.cycles.use_denoising = True
    escena.world = bpy.data.worlds.new('Taller')
    escena.world.color = (.095,.14,.21)
    luces = [
        ((4,6,4),700,5,(1.,.84,.69)),
        ((-3,5,-4),900,5,(.73,.86,1.)),
        ((1,6,-1),400,3,(1.,1.,1.)),
    ]
    if nombre == 'Furgon':
        luces.extend([
            ((0,1.985,.73),16,.38,(1.,.86,.74)),
            ((0,1.942,-.83),9,.45,(.88,.94,1.)),
        ])
    else:
        luces.append(((0,1.625,.15),6,.52,(1.,.85,.68)))
    for num,(punto,energia,tamano,color) in enumerate(luces):
        luz = bpy.data.lights.new('Luz %d'%num,'AREA')
        luz.energy, luz.shape, luz.size, luz.color = energia,'DISK',tamano,color
        colocar(estudio,luz,punto,(0,1,punto[2] if num>=3 else 0))
    for frame,(titulo,origen,destino,fov) in enumerate(VISTAS[nombre],1):
        data = bpy.data.cameras.new(titulo)
        data.sensor_fit = 'VERTICAL'
        data.angle_y = radians(fov)
        data.clip_start = .012
        cam = colocar(estudio,data,origen,destino)
        escena.timeline_markers.new(titulo,frame=frame).camera = cam
        if frame == 1:
            escena.camera = cam
    # Muestra editable del giro. Godot usa su propio reloj y los mismos pivotes.
    for lado,signo in [('NegX',-1),('PosX',1)]:
        puerta = bpy.data.objects['Puerta'+lado]
        angulo = radians(64 if nombre=='Familiar' else -73)*signo
        retraso = 5 if angulo<0 else 0
        for frame,fraccion in [(5,0),(24,1),(42,1),(61,0)]:
            puerta.rotation_euler.z = angulo*fraccion
            puerta.keyframe_insert(data_path='rotation_euler',index=2,frame=frame+retraso)
    escena.frame_end = 68
    escena.frame_set(1)
    bpy.ops.object.select_all(action='DESELECT')
    for area in bpy.context.screen.areas:
        if area.type == 'VIEW_3D':
            view = area.spaces.active
            view.shading.type = 'MATERIAL'
            view.overlay.show_overlays = False
            view.region_3d.view_perspective = 'CAMERA'
            view.region_3d.view_camera_zoom = 5
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT/(nombre+'.blend')))


for nombre in VISTAS:
    # Las luces y las cámaras se añaden después de la exportación del juego.
    run_path(str(ROOT/('vestir_' + nombre.lower() + '.py')))
    guardar(nombre)
