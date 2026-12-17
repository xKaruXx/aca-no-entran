"""Exportar un paquete Windows de Godot 4 en una copia aislada del proyecto."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import tempfile

GAME = Path(__file__).resolve().parents[1] / 'game'
PRESET = '''[preset.0]
name="Windows"
platform="Windows Desktop"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter="config/*.json,localization/translations.csv"
exclude_filter="scripts/tests/*,scenes/tests/*,addons/*,assets/models/characters/tiimo.glb,assets/models/props/maximo_pencil_*.jpg"
export_path=""
script_export_mode=2

[preset.0.options]
binary_format/embed_pck=false
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
'''


def shared_color(model, image):
    """Referenciar el atlas externo solo si coincide byte a byte con el del GLB."""
    raw = model.read_bytes()
    n, kind = struct.unpack_from('<I4s', raw, 12)
    if kind != b'JSON':
        raise ValueError(model)
    gltf = json.loads(raw[20:20+n])
    tex, = gltf["images"]
    view = gltf["bufferViews"][tex["bufferView"]]
    offset = view.get("byteOffset", 0)
    data = raw[28+n:]
    if image.read_bytes() != data[offset:offset+view['byteLength']]:
        raise ValueError(f'Cambió el atlas de {model.name}. Revisar antes de compartirlo.')
    # Los búferes quedan intactos. Godot empaqueta las mallas importadas, no el GLB.
    tex.clear()
    tex['uri'] = os.path.relpath(image, model.parent).replace('\\', '/')
    buf = json.dumps(gltf, separators=(',', ':')).encode()
    buf += b' ' * (-len(buf) % 4)
    model.write_bytes(struct.pack('<4sIII4s', b'glTF', 2, 28+len(buf)+len(data), len(buf), b'JSON')
                      + buf + raw[20+n:])


def prepare(dest):
    for folder in ['assets','config','localization','scenes','scripts','shaders']:
        shutil.copytree(GAME/folder, dest/folder, ignore=shutil.ignore_patterns('*.translation', 'tests'))
    project = (GAME/'project.godot').read_text(encoding='utf-8')
    lines = [s for s in project.splitlines() if 'res://addons/godot_ai/' not in s]
    (dest/'project.godot').write_text('\n'.join(lines)+'\n', encoding='utf-8')
    (dest/'export_presets.cfg').write_text(PRESET, encoding='utf-8')
    base = dest/'assets/models'
    shared_color(base/'props/maximo_pencil.glb', base/'characters/maximo_Maximo_1_basecolor.jpg')
    shared_color(base/'faces/tiimo.glb', next((base/'characters').glob('tiimo_*_basecolor.jpg')))
    # Al recalcular los mipmaps, conservar la referencia al atlas ya importado.
    meta = base/'faces/tiimo.glb.import'
    meta.write_text(meta.read_text(encoding='utf-8').replace('gltf/embedded_image_handling=2',
                    'gltf/embedded_image_handling=1'), encoding='utf-8')
    # LocalizationManager lee el CSV directamente en los seis idiomas.
    (dest/'localization/translations.csv.import').write_text('[remap]\nimporter="keep"\n', encoding='utf-8')
    # La malla original de Tiimo sigue en el repositorio como referencia para Blender.
    # El juego usa la versión con gestos, que comparte exactamente el mismo atlas.
    for f in base.glob('*/*.import'):
        name = f.name.lower()
        if not name.endswith(('.jpg.import','.png.import')):
            continue
        size = 2048
        if '_rm.' in name:
            size = 512
        elif '_normal.' in name or name.startswith(('barrio_', 'ladron_acrobata_', 'ladron_jefe_',
                'ladron_cerebro_', 'ladron_salame_', 'ladron_fuerte_')):
            size = 1024
        cfg = f.read_text(encoding='utf-8')
        params = {'process/size_limit':size, 'compress/mode':2, 'detect_3d/compress_to':0}
        if '_normal.' in name:
            params['compress/normal_map'] = 1
        for key, val in params.items():
            cfg = re.sub('^'+key+r'=.*$', f'{key}={val}', cfg, flags=re.M)
        f.write_text(cfg, encoding='utf-8')


def export(exe, target, stage):
    prepare(stage)
    verifier = Path(__file__).with_name('verificar_paquete.gd').resolve()
    with tempfile.TemporaryDirectory(dir=target.parent, prefix='ane-build-') as temp:
        temp = Path(temp)
        pack = temp/'Juego.pck'
        # El control de arranque opera con una partida vacía y aislada.
        env = dict(os.environ, APPDATA=str(temp), LOCALAPPDATA=str(temp),
                   XDG_DATA_HOME=str(temp), XDG_CONFIG_HOME=str(temp),
                   XDG_CACHE_HOME=str(temp), VISTA_LIGERA='0')
        common = [str(exe), '--headless', '--path', str(stage)]
        run(common + ['--import'], env)
        run(common + ['--export-pack', 'Windows', str(pack)], env)
        output = run([str(exe), '--headless', '--main-pack', str(pack),
                      '--fixed-fps', '60', '--quit-after', '600', '--script', str(verifier)], env)
        if not re.search(r'^CHECKS \d+ ERRORS 0$', output, re.M):
            raise RuntimeError('La verificación del paquete quedó incompleta.')
        os.replace(pack, target)
    print(f'{target}   {target.stat().st_size/1048576:.2f} MiB')


def run(command, env):
    result = subprocess.run(command, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            encoding='utf-8', errors='replace')
    # Godot puede salir con código cero después de fallar la importación.
    errors = re.search(r'^(SCRIPT )?ERROR:', result.stdout, re.M)
    if result.returncode or errors:
        print(result.stdout)
        raise RuntimeError(f'Falló Godot al ejecutar {command}')
    for line in result.stdout.splitlines():
        if line.startswith(('CHECKS', 'ATLAS ', 'INICIO ', 'WARNING:')):
            print(line)
    return result.stdout


if __name__=='__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path)
    parser.add_argument('--godot', default='godot')
    parser.add_argument('--stage', type=Path, help='Conservar una copia nueva para inspección')
    args = parser.parse_args()
    target = args.output.resolve()
    if target.suffix.lower()!='.pck' or target.is_relative_to(GAME):
        parser.error('Elegí una ruta .pck fuera de game/')
    target.parent.mkdir(exist_ok=True, parents=True)
    if args.stage:
        directory = args.stage.resolve()
        if directory.is_relative_to(GAME):
            parser.error('La copia de exportación debe estar fuera de game/')
        directory.mkdir(parents=True)
        export(args.godot, target, directory)
    else:
        with tempfile.TemporaryDirectory(prefix='ane-') as folder:
            export(args.godot, target, Path(folder))
