"""Repetir las campañas normales con mandos virtuales y render real, una a la vez."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

from exportar_ligero import GAME, prepare, run

RESOLUTIONS = ('1920x1080', '960x540', '1024x768', '1280x720', '1280x800', '1366x768',
               '1600x900', '1680x1050', '1920x1200', '2560x1080', '2560x1440',
               '2560x1600', '3440x1440', '3840x2160')


def add_pilot(stage):
    # Sólo se incorporan el piloto, el tutorial y la medición a esta copia local.
    for folder in ('scripts/tests', 'scenes/tests'):
        (stage / folder).mkdir(parents=True, exist_ok=True)
        for src in (GAME / folder).glob('live_*'):
            shutil.copy2(src, stage / folder)


def isolated(folder):
    return dict(os.environ, APPDATA=str(folder), LOCALAPPDATA=str(folder),
                XDG_DATA_HOME=str(folder), XDG_CONFIG_HOME=str(folder), XDG_CACHE_HOME=str(folder))


def play(godot, stage, log, players, seed, retries, resolution=RESOLUTIONS[0], last_act=6):
    with tempfile.TemporaryDirectory(dir=stage.parent) as profile:
        env = dict(isolated(profile), ANE_PLAYERS=str(players), ANE_FPS='1', ANE_SEED=str(seed),
                   ANE_ACT='1', ANE_END=str(last_act), ANE_GUIDE='1', ANE_DIFF='banda_del_barrio',
                   ANE_POLICY='player', ANE_RETRIES=str(retries), ANE_RESOLUTION=resolution)
        cmd = [godot, '--path', str(stage), '--windowed', '--resolution', resolution, '--audio-driver', 'Dummy',
               '--disable-vsync', '--log-file', str(log), 'res://scenes/tests/live_run.tscn']
        subprocess.run(cmd, env=env, check=True)
    return read_log(log, players, resolution, last_act)


def read_log(log, players=None, resolution=None, last_act=6):
    attempts = []
    for line in log.read_text(encoding='utf-8-sig').splitlines():
        if line.startswith(('ERROR:', 'SCRIPT ERROR:', 'ABORT ')):
            raise RuntimeError(f'{log} — {line}')
        if line.startswith('SUMMARY '):
            row = json.loads(line[8:])
            if players is not None and row['players'] != players:
                raise RuntimeError(f'Modo inesperado en {log}. Se pidió {players}P.')
            if resolution and row.get('resolution') != resolution:
                raise RuntimeError(f'Resolución sin confirmar en {log}. Se pidió {resolution}.')
            if resolution and 'split' in row['render']:
                width, height = map(int, resolution.split('x'))
                half = f'{width//2}x{height}'
                if row['render']['split'].get('views') != [half, half]:
                    raise RuntimeError(f'Cámaras sin confirmar en {log}. Se esperaba {half} por jugador.')
            total = row['render']['total']
            siege = row['render']['SIEGE']
            print(f"{row['players']}P acto {row['act']} intento {row['attempt']} {row['end']}  "
                  f"{total['fps']:.1f} FPS  asedio {siege['fps']:.1f} FPS  P99 {total['p99_ms']:.2f} ms")
            attempts.append(row)
    wins = [a['act'] for a in attempts if a['end'] == 'VICTORY']
    if wins != list(range(1, last_act + 1)) or len({a['players'] for a in attempts}) != 1:
        raise RuntimeError(f'Se requieren {last_act} victorias en el mismo modo. Revisar {log}.')
    return attempts


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('folder', type=Path, help='Directorio nuevo para los dos registros')
    parser.add_argument('--godot', default='godot')
    parser.add_argument('--resolution', choices=RESOLUTIONS, default=RESOLUTIONS[0],
                        help='Resolución de render verificada en Godot (predeterminada: %(default)s)')
    parser.add_argument('--seed', type=int, default=7615)
    parser.add_argument('--last-act', type=int, choices=range(1, 7), default=6,
                        help='Último acto de cada recorrido. Usar 1 para repetir sólo el tutorial y su defensa.')
    parser.add_argument('--retries', type=int, choices=range(4), default=2)
    args = parser.parse_args()
    dest = args.folder.resolve()
    if dest.is_relative_to(GAME):
        parser.error('Elegí una carpeta fuera de game/')
    dest.mkdir(parents=True)
    with tempfile.TemporaryDirectory(dir=dest) as temp:
        stage = Path(temp) / 'game'
        prepare(stage)
        add_pilot(stage)
        run([args.godot, '--headless', '--path', str(stage), '--import'], isolated(temp))
        for players in (1, 2):
            play(args.godot, stage, dest / f'Campana{players}.log', players, args.seed,
                 args.retries, args.resolution, args.last_act)
