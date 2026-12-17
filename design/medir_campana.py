"""Repetir las campañas normales con mandos virtuales y render real, una a la vez."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

from exportar_ligero import GAME, prepare, run


def add_pilot(stage):
    # Sólo se incorporan el piloto, el tutorial y la medición a esta copia local.
    for folder in ('scripts/tests', 'scenes/tests'):
        (stage / folder).mkdir(parents=True, exist_ok=True)
        for src in (GAME / folder).glob('live_*'):
            shutil.copy2(src, stage / folder)


def isolated(folder):
    return dict(os.environ, APPDATA=str(folder), LOCALAPPDATA=str(folder),
                XDG_DATA_HOME=str(folder), XDG_CONFIG_HOME=str(folder), XDG_CACHE_HOME=str(folder))


def play(godot, stage, log, players, seed, retries):
    with tempfile.TemporaryDirectory(dir=stage.parent) as profile:
        env = dict(isolated(profile), ANE_PLAYERS=str(players), ANE_FPS='1', ANE_SEED=str(seed),
                   ANE_ACT='1', ANE_END='6', ANE_GUIDE='1', ANE_DIFF='banda_del_barrio',
                   ANE_POLICY='player', ANE_RETRIES=str(retries))
        cmd = [godot, '--path', str(stage), '--resolution', '1280x720', '--audio-driver', 'Dummy',
               '--disable-vsync', '--log-file', str(log), 'res://scenes/tests/live_run.tscn']
        subprocess.run(cmd, env=env, check=True)
    return read_log(log)


def read_log(log):
    attempts = []
    for line in log.read_text(encoding='utf-8-sig').splitlines():
        if line.startswith(('ERROR:', 'SCRIPT ERROR:', 'ABORT ')):
            raise RuntimeError(f'{log} — {line}')
        if line.startswith('SUMMARY '):
            row = json.loads(line[8:])
            total = row['render']['total']
            siege = row['render']['SIEGE']
            print(f"{row['players']}P acto {row['act']} intento {row['attempt']} {row['end']}  "
                  f"{total['fps']:.1f} FPS  asedio {siege['fps']:.1f} FPS  P99 {total['p99_ms']:.2f} ms")
            attempts.append(row)
    if {a['act'] for a in attempts} != set(range(1, 7)):
        raise RuntimeError(f'No se completaron los seis actos. Revisar {log}.')
    return attempts


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('folder', type=Path, help='Directorio nuevo para los dos registros')
    parser.add_argument('--godot', default='godot')
    parser.add_argument('--seed', type=int, default=7615)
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
            play(args.godot, stage, dest / f'Campana{players}.log', players, args.seed, args.retries)
