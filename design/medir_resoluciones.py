"""Medir cuatro encuadres de juego por resolución sobre un paquete exportado."""
import argparse
import csv
import json
from pathlib import Path
import subprocess
import tempfile

from medir_campana import GAME, RESOLUTIONS, isolated

SCRIPT = Path(__file__).with_name('medir_vistas.gd').resolve()
VIEWS = ['solo', 'juntos', 'separados', 'con_luz']


def gallery(folder):
    """Relacionar cada captura local con la medición tomada antes de guardarla."""
    with (folder / 'vistas.csv').open(encoding='utf-8') as result:
        rows = list(csv.DictReader(result))
    for row in rows:
        size, view = row['resolucion'], row['vista']
        if size not in RESOLUTIONS or view not in VIEWS:
            raise ValueError('Vista desconocida')
        with (folder / size / f'{view}.png').open('rb') as image:
            head = image.read(24)
        if head[:8] != b'\x89PNG\r\n\x1a\n' or tuple(map(int, size.split('x'))) != (
                int.from_bytes(head[16:20], 'big'), int.from_bytes(head[20:24], 'big')):
            raise ValueError(f'Tamaño de imagen incorrecto en {size}/{view}')
    source = SCRIPT.with_name('comparar_resoluciones.html').read_text(encoding='utf-8')
    (folder / 'comparar.html').write_text(source.replace('/*datos*/[]', json.dumps(rows).replace('<', r'\u003c')),
                                         encoding='utf-8')


def measure(args, resolution):
    log = args.folder / f'{resolution}.log'
    with tempfile.TemporaryDirectory(dir=args.folder) as profile:
        env = dict(isolated(profile), ANE_RESOLUTION=resolution, ANE_VISTAS='')
        if args.captures:
            shots = args.folder / resolution
            shots.mkdir()
            env['ANE_VISTAS'] = str(shots)
        command = [args.godot, '--main-pack', str(args.pack.resolve()), '--script', str(SCRIPT),
                   '--windowed', '--resolution', resolution, '--position', '0,0', '--disable-vsync',
                   '--audio-driver', 'Dummy', '--log-file', str(log), '--', '--comparar']
        subprocess.run(command, env=env, check=True, timeout=150)
    rows = []
    for line in log.read_text(encoding='utf-8-sig').splitlines():
        if line.startswith(('ERROR:', 'SCRIPT ERROR:', 'SHADER ERROR:')):
            raise RuntimeError(f'{log} — {line}')
        if line.startswith('VISTA '):
            row = json.loads(line[6:])
            if row['resolucion'] != resolution or row['frames'] < 1:
                raise RuntimeError(f'Muestra inválida en {log}')
            rows.append(row)
    if [r['vista'] for r in rows] != VIEWS:
        raise RuntimeError(f'Faltan vistas en {log}')
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('pack', type=Path)
    parser.add_argument('folder', type=Path, help='Nueva carpeta para CSV y registros por tamaño')
    parser.add_argument('--godot', default='godot')
    parser.add_argument('--resolutions', nargs='+', choices=RESOLUTIONS, default=RESOLUTIONS)
    parser.add_argument('--captures', action='store_true', help='Conservar los PNG fuera del intervalo medido')
    args = parser.parse_args()
    args.folder = args.folder.resolve()
    if not args.pack.is_file() or args.folder.is_relative_to(GAME):
        parser.error('Indicá un paquete real y una carpeta de resultados fuera de game/')
    args.folder.mkdir(parents=True)
    with (args.folder / 'vistas.csv').open('x', newline='', encoding='utf-8') as result:
        columns = ['resolucion', 'vista', 'fps', 'p99_ms', 'max_ms', 'mas_50_ms', 'frames', 'draws', 'primitives']
        writer = csv.DictWriter(result, fieldnames=columns)
        writer.writeheader()
        for resolution in dict.fromkeys(args.resolutions):
            rows = measure(args, resolution)
            writer.writerows(rows)
            result.flush()
            print('MEDIDA', resolution, *(f"{r['vista']} {r['fps']:.1f}" for r in rows), flush=True)
    if args.captures:
        gallery(args.folder)


if __name__ == '__main__':
    main()
