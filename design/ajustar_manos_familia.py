"""Calibración de dedos sobre los modelos originales de la familia.

Con Blender en segundo plano, ejecutar desde la raíz:
blender -b --factory-startup --python-exit-code 1 -P design/ajustar_manos_familia.py -- ORIGINALES SALIDA
Los dos directorios deben ser diferentes. El ajuste opera en la malla de reposo,
sin cambiar los índices, pesos, esqueletos, materiales, UV o texturas.
"""
import hashlib
import json
import struct
import sys
from pathlib import Path

import bpy
import numpy as np


# Se conservan los originales en el historial. Rechazar mallas desconocidas o
# ya calibradas para no acumular una segunda modificación sobre los dedos.
SOURCES = {
    "constantino": "12b597b54b606db3a268ff54ef44dce0102e8e258e1df3d8d503f0c6bf7ad16a",
    "mama": "9262a518b5a810c4e6c906e3a46c52cf3ea52c9186773c769a7d0e751531c007",
    "maximo": "8f93d8243490f70becf299fdb292ebec6df590dd78b2f16da75c7f9b704802bc",
    "papa": "15b20662b44c49f3ff6f3c11e77973d68c35e573a7159fc4016938ca92e4ac0d",
}

# Por mano, ancho de la zona de influencia y puntos de control en milímetros
# (x, y, z de reposo, dx, dy, dz). Pendientes calibradas con poses de Godot,
# minimizando la distancia a los sólidos de agarre a lo largo del movimiento.
# Cada centro corresponde a una falange que tiene vértices con peso en la malla.
PROFILES = {
    "constantino": {
        "Left": (16, [
            (-71.786, -254.633, -65.078, 0.153, -0.114, 0.148),
            (-80.554, -258.477, -74.147, 1.052, -0.663, 0.933),
            (-94.361, -260.056, -90.17, 4.627, -2.529, 3.801),
            (-83.527, -293.476, -77.206, 0.101, 0.066, 0.068),
            (-88.359, -303.6, -95.634, -0.265, 0.699, -0.142),
            (-92.128, -312.067, -107.775, -0.53, 1.041, -0.289),
            (-68.671, -304.727, -85.274, -0.159, 0.504, -0.058),
            (-71.413, -309.191, -104.324, -0.493, 1.394, -0.044),
            (-72.902, -315.271, -119.406, -0.424, 1.092, 0.197),
            (-50.319, -301.112, -91.229, -0.162, 0.722, 0.067),
            (-53.4, -304.304, -108.521, -0.389, 1.651, 0.488),
            (-55.165, -306.728, -124.162, -0.281, 1.022, 1.095),
            (-34.29, -293.131, -91.731, -0.092, 0.476, 0.034),
            (-36.222, -300.03, -106.056, -0.345, 1.748, 0.219),
            (-36.241, -304.546, -119.382, -0.45, 2.233, 0.492),
        ]),
        "Right": (16, [
            (2.377, 259.359, -57.04, -0.47, -1.604, 3.878),
            (-4.022, 260.722, -67.054, 2.194, -0.951, 4.324),
            (-15.246, 266.39, -79.384, 5.409, -0.124, 3.599),
            (3.529, 296.636, -67.671, -0.964, -0.531, 3.022),
            (3.683, 304.879, -82.269, -1.314, 1.365, 1.542),
            (2.944, 310.427, -95.264, -1.157, 1.929, 1.262),
            (21.558, 305.587, -68.942, -0.985, -0.539, 1.487),
            (21.304, 308.568, -86.789, -0.831, -1.459, 0.977),
            (22.891, 314.902, -101.071, -0.242, -1.158, 0.73),
            (39.839, 300.722, -73.445, -0.057, -0.743, 0.815),
            (39.787, 306.707, -89.796, 0.828, -1.686, 1.285),
            (41.478, 308.504, -102.566, 1.295, -1.23, 1.556),
            (55.966, 291.92, -70.165, -0.108, -0.428, 0.148),
            (56.812, 301.032, -82.993, 0.208, -1.439, 0.651),
            (58.634, 306.232, -95.533, 0.804, -1.974, 1.436),
        ]),
    },
    "maximo": {
        "Left": (16, [
            (-11.523, 253.392, -88.879, -0.0, -0.029, -0.016),
            (-3.007, 258.323, -107.655, 0.001, -0.003, -0.002),
            (3.661, 261.529, -122.711, 0.002, 0.009, 0.004),
            (-9.66, 293.252, -102.535, 0.111, -0.256, -0.203),
            (-9.004, 308.619, -122.93, 1.069, 0.793, -1.272),
            (-8.452, 315.845, -133.794, 1.026, 0.651, -3.297),
            (-29.12, 301.784, -99.837, 0.068, -3.995, -2.445),
            (-30.232, 313.314, -120.464, 0.192, 0.929, -1.735),
            (-30.059, 316.132, -140.112, -0.558, 1.758, -4.242),
            (-50.316, 294.475, -100.269, -0.002, -1.725, -1.161),
            (-50.825, 306.124, -121.349, -0.314, 0.985, -0.683),
            (-49.61, 307.723, -139.702, -0.698, 1.727, -1.314),
            (-65.748, 287.622, -102.121, -0.003, -0.215, -0.17),
            (-68.515, 294.948, -122.06, -0.067, 0.238, -0.057),
            (-66.515, 295.966, -132.998, -0.141, 0.473, -0.038),
        ]),
        "Right": (16, [
            (-12.937, -249.238, -84.569, -0.196, -0.055, -0.028),
            (-4.727, -257.78, -106.696, 1.203, 0.188, -1.131),
            (3.682, -261.575, -122.71, 5.181, 0.019, -1.845),
            (-9.97, -292.993, -102.616, 0.158, -0.481, 0.367),
            (-8.672, -308.459, -122.439, 0.223, -1.437, 0.441),
            (-8.466, -315.882, -133.784, 0.472, -0.689, -2.119),
            (-28.975, -302.704, -100.342, 0.105, 0.153, 0.153),
            (-30.526, -313.041, -123.003, -0.893, -0.553, -1.923),
            (-30.066, -316.844, -141.527, -0.059, -2.44, -4.929),
            (-50.734, -296.718, -103.6, 0.284, 0.802, -0.04),
            (-50.925, -307.397, -125.969, 0.743, 1.549, -0.847),
            (-49.522, -307.969, -140.322, 0.78, -0.999, -2.553),
            (-65.88, -287.912, -102.571, 0.115, 0.248, -0.003),
            (-68.246, -294.982, -122.594, 0.501, 0.9, -0.022),
            (-66.525, -295.959, -133.001, 0.572, 0.755, -0.108),
        ]),
    },
    "mama": {
        "Right": (13, [
            (-336.948, 744.25, 37.292, -0.041, -0.058, -0.046),
            (-347.013, 741.501, 42.42, -0.048, -0.075, -0.083),
            (-363.664, 734.628, 55.805, -0.005, -0.007, -0.01),
            (-367.179, 758.95, 35.134, -0.841, -1.076, -1.864),
            (-401.33, 757.529, 39.394, -0.002, 0.081, -0.079),
            (-374.955, 760.678, 19.276, -1.055, -0.001, -1.977),
            (-386.166, 759.607, 23.744, -0.16, 0.971, -1.33),
            (-411.878, 756.729, 23.569, 0.004, 0.069, -0.048),
            (-374.134, 754.139, 11.767, -1.551, -0.556, -0.567),
            (-385.812, 758.992, 8.739, -0.312, 0.888, -0.863),
            (-401.448, 753.447, 9.005, 0.009, 0.284, -0.201),
            (-364.98, 755.07, -0.522, -4.04, -3.345, 1.655),
            (-379.173, 747.562, -4.067, -0.856, -0.522, 0.227),
            (-392.174, 749.133, -6.27, -0.078, 0.059, -0.051),
        ]),
    },
    "papa": {
        "Left": (19, [
            (10.681, 681.862, -341.556, 0.253, -0.571, 0.285),
            (21.476, 676.198, -352.381, -0.001, -0.146, 0.537),
            (35.844, 666.37, -369.634, -0.013, -0.005, 0.127),
            (7.0, 694.792, -373.232, 0.803, -2.276, 0.916),
            (8.965, 694.771, -396.56, 0.148, -0.657, 0.171),
            (13.455, 688.779, -414.63, 0.003, -0.059, 0.021),
            (-9.176, 699.48, -380.434, 2.36, -3.441, -0.242),
            (-8.292, 694.579, -400.963, 0.214, -0.392, 0.244),
            (-6.398, 688.284, -420.617, -0.028, 0.013, 0.047),
            (-22.817, 693.573, -380.634, 3.507, -3.488, -0.117),
            (-25.484, 690.822, -399.611, 0.297, 0.081, 0.899),
            (-24.215, 682.718, -412.879, -0.073, 0.155, 0.256),
            (-37.664, 687.781, -369.863, 3.107, -3.903, -2.313),
            (-38.612, 684.77, -385.61, 1.857, -1.714, -0.141),
            (-40.271, 679.145, -399.798, 0.158, 0.018, 0.351),
        ]),
        "Right": (17, [
            (11.422, 682.713, 340.231, -0.021, -0.146, -0.125),
            (21.126, 674.311, 355.12, -0.039, -0.203, -0.214),
            (37.362, 665.957, 369.669, -0.012, -0.029, -0.058),
            (6.591, 697.116, 372.981, -0.773, -2.23, -3.831),
            (9.501, 694.283, 394.492, -1.053, 0.794, -4.296),
            (13.316, 689.945, 414.148, -0.325, 0.939, -1.158),
            (-8.606, 699.797, 378.055, -0.92, -0.099, -3.946),
            (-8.372, 693.717, 397.638, -0.818, 3.271, -2.701),
            (-5.769, 687.573, 420.176, -0.169, 1.043, -0.469),
            (-24.512, 694.025, 377.653, -0.333, 1.549, -1.048),
            (-24.8, 692.914, 399.157, -0.35, 3.116, -0.743),
            (-24.918, 683.236, 412.867, -0.109, 1.158, -0.186),
            (-37.408, 688.077, 374.645, -0.075, 0.645, -0.162),
            (-38.145, 682.005, 393.272, -0.076, 0.899, -0.106),
            (-41.426, 679.627, 401.978, -0.039, 0.514, -0.043),
        ]),
    },
}


# Correcciones locales sobre la malla de reposo. El pulgar de Constantino
# se hundía en el asa y en la galletita. Los meñiques de los dos adultos
# cruzaban el tirador exterior al empezar el recorrido de la puerta.
FINE_TUNING = {
    "constantino": {
        "Right": (14, [
            (-22.50, 272.99, -75.34, 1.978, -3.261, -1.178),
            (-16.63, 257.34, -87.08, -0.789, 1.944, 0.862),
            (-14.68, 255.38, -85.13, -1.066, 2.366, 1.299),
            (-10.76, 253.42, -79.26, -1.443, 2.320, 2.109),
        ]),
    },
    "mama": {"Right": (12, [(-354.95, 762.21, -1.27, -2.219, -1.065, 0.686)])},
    "papa": {"Left": (14, [(-35.20, 702.03, -355.10, 2.848, -3.251, -1.635)])},
}


def accessor(meta, data, index):
    acc = meta["accessors"][index]
    view = meta["bufferViews"][acc["bufferView"]]
    typ = np.dtype({5126:"<f4", 5123:"<u2", 5125:"<u4", 5121:"u1"}[acc["componentType"]])
    dims = {"SCALAR":1, "VEC3":3, "VEC4":4}[acc["type"]]
    return np.ndarray((acc["count"],dims), dtype=typ, buffer=data,
        offset=view.get("byteOffset",0)+acc.get("byteOffset",0),
        strides=(view.get("byteStride",dims*typ.itemsize),typ.itemsize))


def unit(v):
    return v / np.maximum(np.linalg.norm(v,axis=1,keepdims=True),1.e-12)


def normals(verts, faces):
    a,b,c = verts[faces].transpose(1,0,2)
    cross = np.cross(b-a,c-a)
    n = np.zeros_like(verts)
    for i in faces.T:
        np.add.at(n,i,cross)
    return unit(n), unit(cross)


def offset(points, controls):
    delta = np.zeros_like(points)
    for sigma, hand in controls.values():
        centers, shift = np.split(np.asarray(hand), 2, axis=1)
        local = np.all((points >= centers.min(0)-4*sigma)&(points <= centers.max(0)+4*sigma),axis=1)
        dist2 = np.sum((points[local,None]-centers)**2,axis=-1)
        field = np.exp(-dist2/(2*sigma**2))
        mag = field.sum(1,keepdims=True)
        u = np.minimum(1.,mag)
        delta[local] = (field @ shift)/(mag+.035) * u*u*(3-2*u)
    return delta


def adjust(source, target, controls):
    buf = source.read_bytes()
    if hashlib.sha256(buf).hexdigest() != SOURCES[source.stem]:
        raise ValueError(f"Se necesita el GLB original sin ajustar de {source.stem}")
    length = struct.unpack_from("<I",buf,12)[0]
    meta = json.loads(buf[20:20+length])
    data = bytearray(buf[28+length:])
    prim = meta["meshes"][0]["primitives"][0]
    pos = prim["attributes"]["POSITION"]
    xyz = accessor(meta,data,pos)
    vn = accessor(meta,data,prim["attributes"]["NORMAL"])
    triangles = accessor(meta,data,prim["indices"]).reshape(-1,3)
    original = xyz.astype(float)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source))
    obj = next(o for o in bpy.context.scene.objects if o.type=="MESH")
    vertices = obj.data.vertices
    points = np.empty((len(vertices),3),dtype=np.float32)
    vertices.foreach_get("co",points.ravel())
    # Blender conserva el orden de los vértices al importar estos GLB. Comprobar
    # la base de cada personaje antes de llevar los desplazamientos al objeto.
    mapped = np.column_stack([original,np.ones(len(original))])
    indices = np.unique(triangles) if len(original)!=len(vertices) else np.arange(len(original))
    mapped = mapped[indices]
    basis = np.linalg.lstsq(mapped,points,rcond=None)[0]
    if np.max(np.abs(mapped@basis-points)) > .00001:
        raise ValueError("Importación con índices diferentes al original")
    rest_mm = original * 1000.
    fine = FINE_TUNING.get(source.stem, {})
    delta = (offset(rest_mm, controls) + offset(rest_mm, fine)) * .001
    delta = delta[indices]
    changed = np.linalg.norm(delta,axis=1)>5.e-6
    points[changed] += delta[changed]@basis[:3]
    vertices.foreach_set("co",points.ravel())
    obj.data.update()
    vertices.foreach_get("co",points.ravel())
    xyz[indices[changed]] = ((points[changed]-basis[3])@np.linalg.inv(basis[:3])).astype(np.float32)
    n0, f0 = normals(original,triangles)
    n1, f1 = normals(xyz.astype(float),triangles)
    diff = n1-n0
    region = np.max(np.abs(diff),axis=1)>1.e-6
    vn[region] = unit(vn[region]+diff[region])
    meaningful = np.linalg.norm(f0,axis=1)>.99
    cosine = np.sum(f0[meaningful]*f1[meaningful],axis=-1)
    edges = np.concatenate([triangles[:,[0,1]],triangles[:,[1,2]],triangles[:,[2,0]]])
    def lengths(v):
        return np.linalg.norm(v[edges[:,0]]-v[edges[:,1]],axis=1)
    old = lengths(original)
    ratio = lengths(xyz)[old>1.e-5]/old[old>1.e-5]
    print("AJUSTE",source.name,"vertices",int(changed.sum()),"max_mm",np.max(np.linalg.norm(delta,axis=1))*1000,"aristas",ratio.min(),ratio.max(),"normal",cosine.min())
    if cosine.min()<.8 or ratio.min()<.65 or ratio.max()>1.35:
        raise ValueError("Cambio excesivo de la superficie")
    meta["accessors"][pos]["min"] = xyz.min(0).tolist()
    meta["accessors"][pos]["max"] = xyz.max(0).tolist()
    js = json.dumps(meta,ensure_ascii=False,separators=(",",":")).encode()
    js += b' '*(-len(js)%4)
    target.write_bytes(struct.pack("<4sIIII",b"glTF",2,28+len(js)+len(data),len(js),0x4e4f534a)
        +js+buf[20+length:28+length]+data)


def main():
    src,out = [Path(v).resolve() for v in sys.argv[sys.argv.index("--")+1:]]
    if src==out:
        raise ValueError("Mantener los originales en un directorio separado")
    out.mkdir(parents=True,exist_ok=True)
    for key, control in PROFILES.items():
        source = src/(key+".glb")
        adjust(source,out/source.name,control)


if __name__=="__main__":
    main()
