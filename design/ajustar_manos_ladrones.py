"""Reproducir la calibración de los dedos de los siete ladrones en Blender 5.2.

    blender -b --factory-startup --python-exit-code 1 -P design/ajustar_manos_ladrones.py -- originales salida

La entrada debe contener los GLB anteriores a la corrección. La huella de cada
modelo evita aplicar dos veces los desplazamientos o usar una piel distinta.

Los vectores de manos_ladrones.json están en coordenadas locales de la malla
glTF y en metros. Se ajustaron por mínimos cuadrados robustos sobre poses de
Godot. Primero se ajusta el eje de las falanges. Luego se corrige el contorno
de las yemas con desplazamientos locales de influencia gaussiana. El último
ajuste compensa diferencias de contacto al levantar la bolsa y el joyero.
Los pesos originales interpolan la corrección en la postura de reposo. Blender
recalcula las normales de las superficies afectadas. Se preservan los enlaces,
las texturas y los demás datos del GLB, incluida la jerarquía de nodos.
"""
import argparse
import hashlib
import json
import struct
import sys
import tempfile
from pathlib import Path

import bpy
import numpy as np


def read_glb(path):
    raw = bytearray(path.read_bytes())
    magic, version, length, size, kind = struct.unpack_from("<4sIII4s", raw)
    assert magic == b"glTF" and version == 2 and length == len(raw) and kind == b"JSON"
    doc = json.loads(raw[20:20 + size])
    prim = doc["meshes"][0]["primitives"][0]
    assert len(doc["meshes"]) == len(doc["skins"]) == len(doc["meshes"][0]["primitives"]) == 1
    assert prim.get("mode", 4) == 4 and not prim.get("targets")
    arrays = {}
    for name, idx in {**prim["attributes"], "INDEX": prim["indices"]}.items():
        part = doc["accessors"][idx]
        view = doc["bufferViews"][part["bufferView"]]
        dtype = np.dtype({5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[part["componentType"]])
        width = {"VEC2": 2, "VEC3": 3, "VEC4": 4, "SCALAR": 1}[part["type"]]
        offset = 28 + size + view.get("byteOffset", 0) + part.get("byteOffset", 0)
        assert not part.get("normalized") and not view.get("extensions")
        arrays[name] = np.ndarray((part["count"], width), dtype, raw, offset,
                                  strides=(view.get("byteStride", dtype.itemsize * width), dtype.itemsize))
    pos = doc["accessors"][prim["attributes"]["POSITION"]]
    names = [doc["nodes"][i]["name"] for i in doc["skins"][0]["joints"]]
    return raw, arrays, pos, names


def safe_delta(pos, delta, tri, affected):
    # Moderar el desplazamiento sólo si una cara se da vuelta, se aplasta
    # o se estira de manera excesiva respecto de su área original.
    tri = tri[affected[tri].any(1)]

    def faces(points):
        a, b, c = points[tri].transpose(1, 0, 2)
        return np.cross(b - a, c - a)

    before = faces(pos)
    base = np.linalg.norm(before, axis=1)
    for attempt in range(25):
        after = faces(pos + delta)
        n = np.linalg.norm(after, axis=1)
        bad = (base > 1.e-10) & (((before * after).sum(1) < .60 * base * n) |
                                (n < .44 * base) | (n > 2.15 * base))
        if not bad.any():
            print("Caras verificadas", len(tri), "correcciones", attempt)
            return delta
        delta *= .9
    raise RuntimeError("El ajuste no conserva la forma de las caras")


def pads(points, influence, patch):
    """Desplazamientos locales sobre las falanges, con transición suave a la palma."""
    result = np.zeros_like(points)
    if not patch:
        return result
    use = influence > 0.
    centers = np.asarray(patch["centros"])
    vectors = np.asarray(patch["controles"])
    delta = points[use, None] - centers[None, :]
    basis = np.exp(-.5 * np.sum(delta ** 2, axis=2) / patch["radio"] ** 2)
    taper = np.clip(influence[use] * 2., 0., 1.)
    taper = taper * taper * (3. - 2. * taper)
    result[use] = taper[:, None] * (basis @ vectors)
    return result


def adjust(path, recipe, target, *, stage):
    if path.resolve() == target.resolve():
        raise ValueError("La salida debe estar en otra carpeta")
    raw, arrays, descriptor, names = read_glb(path)
    if stage == "huesos" and hashlib.sha256(raw).hexdigest() != recipe["sha256"]:
        raise ValueError(f"{path.name} no coincide con el GLB original de la calibración")
    position = arrays["POSITION"]
    p = position.astype(np.float64)
    weights = np.zeros((len(p), len(names)), np.float32)
    np.add.at(weights, (np.arange(len(p))[:, None], arrays["JOINTS_0"]), arrays["WEIGHTS_0"])
    weights /= weights.sum(1, keepdims=True)
    offset = np.zeros_like(p)
    for side in ("Left", "Right"):
        corrections = [(names.index("mixamorig:" + key), xyz)
                       for key, xyz in recipe["huesos"].items() if key.startswith(side + "Hand")]
        if len(corrections) != 15:
            raise ValueError(f"Se esperaban quince falanges de {side} en {path.name}")
        indices, vectors = zip(*corrections)
        if stage == "huesos":
            offset += weights[:, indices] @ np.asarray(vectors)
        else:
            offset += pads(p, weights[:, indices].sum(1), recipe[stage].get(side))
    changed = np.linalg.norm(offset, axis=1) > 1.e-8
    # Mantener los extremos originales para no invalidar las cajas de glTF ni los LOD.
    for edge in ("min", "max"):
        margin = (p - descriptor[edge]) if edge == "min" else (descriptor[edge] - p)
        # Reducir sólo la componente normal al plano de la caja para no
        # formar un borde plano en las yemas que definen la envergadura.
        offset = np.clip(offset, -np.maximum(0., margin) * .45,
                         np.maximum(0., margin) * .45)
    offset = safe_delta(p, offset, arrays["INDEX"].reshape(-1, 3), changed)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path), bone_heuristic="BLENDER")
    mesh = max((o.data for o in bpy.context.scene.objects if o.type == "MESH"), key=lambda m: len(m.vertices))
    assert len(mesh.vertices) == len(p)

    def read(field):
        result = np.empty((len(p), 3), np.float32)
        mesh.vertices.foreach_get(field, result.ravel())
        return result

    original = read("co")
    homogeneous = np.column_stack((p, np.ones(len(p))))
    fit = np.linalg.lstsq(homogeneous, original, rcond=None)[0]
    assert abs(homogeneous @ fit - original).max() < .00002
    # Conservar las normales personalizadas del GLB y añadir sólo la diferencia
    # geométrica calculada por Blender en los vértices de los dedos.
    before = read("normal")
    modified = original + offset @ fit[:3]
    mesh.vertices.foreach_set("co", modified.astype(np.float32).ravel())
    mesh.update()
    normal_diff = (read("normal") - before) @ np.linalg.inv(fit[:3])
    normals = arrays["NORMAL"][changed] + normal_diff[changed]
    arrays["NORMAL"][changed] = normals / np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1.e-10)
    position[changed] = (p + offset)[changed]
    assert np.isfinite(position).all() and np.isfinite(arrays["NORMAL"]).all()
    assert np.allclose(position.min(0), descriptor["min"], atol=1.e-7)
    assert np.allclose(position.max(0), descriptor["max"], atol=1.e-7)
    assert not np.any(np.abs(position[~changed] - p[~changed]))
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(raw)
    print(path.name, "vértices ajustados", int(changed.sum()), flush=True)


def main():
    if not bpy.app.background:
        raise RuntimeError("Ejecutar en segundo plano con Blender -b")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("originales", type=Path)
    parser.add_argument("salida", type=Path)
    parser.add_argument("--modelo", help="Procesar sólo este modelo, p. ej. ladron_novato_2")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    source = Path(__file__).with_name("manos_ladrones.json")
    models = json.loads(source.read_text(encoding="utf8"))
    if args.modelo:
        if args.modelo not in models:
            parser.error("No hay ajustes para ese modelo")
        models = {args.modelo: models[args.modelo]}
    if args.originales.resolve() == args.salida.resolve():
        parser.error("Los directorios de origen y salida deben ser diferentes")
    # Reimportar la postura intermedia para recalcular las normales en cada etapa.
    with tempfile.TemporaryDirectory(prefix="manos_ladrones_") as work:
        for name, recipe in models.items():
            filename = name + ".glb"
            source = args.originales / filename
            stages = ["huesos", "yemas"]
            if recipe.get("contactos"):
                stages.append("contactos")
            for stage in stages:
                dest = args.salida if stage == stages[-1] else Path(work) / stage
                target = dest / filename
                adjust(source, recipe, target, stage=stage)
                source = target


if __name__ == "__main__":
    main()
