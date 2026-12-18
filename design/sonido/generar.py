"""Construye el banco local. No hay descargas ni síntesis en el juego."""
import argparse
import hashlib
import io
import json
import subprocess
import urllib.request
import wave
from functools import lru_cache
from pathlib import Path

import numpy as np

import agua
import exteriores
import foley
import papa
import senuelos

SR = foley.SR
HERE = Path(__file__).resolve().parent
GAME = HERE.parents[1] / "game"


def radio():
    """Sintonía breve con trío de jazz de juguete y pérdida de señal."""
    rng = np.random.default_rng(76)
    t = np.arange(round(SR * 5.5)) / SR
    band = np.zeros_like(t)
    for bar, (bass, chord, tune) in enumerate([
        (43, (58, 62, 65), (74, 77, 81)), (48, (58, 64, 69), (79, 76, 74)),
        (41, (57, 60, 64), (72, 69, 72)), (50, (57, 60, 66), (74, 78, 81)),
        (43, (58, 62, 65), (79, 74, 77)), (48, (58, 64, 67), (76, 72, 70)),
        (41, (57, 60, 64), (69, 72, 77)), (41, (55, 57, 62), (81, 79, 77))]):
        for tick, notes, gain, sustain in [
                (0, [bass, bass+12], .65, .21), (.32, [bass+7], .55, .16),
                (.19, chord, .21, .083), (.51, chord, .15, .067),
                (0, [tune[0]], .45, .148), (.325, [tune[1]], .32, .089), (.52, [tune[2]], .3, .1)]:
            onset = .27 + bar*.638 + tick + rng.uniform(-.009, .009)
            u = np.maximum(0., t-onset)
            for note in notes:
                f = 440 * 2**((note-69)/12)
                p = 2*np.pi*f*u + .038*np.sin(32*u)
                band += gain * np.exp(-u/sustain) * (1-np.exp(-u/.006)) * (
                    np.sin(p + .65*np.exp(-u/.048)*np.sin(p*2)) + .28*np.sin(p*2.002))
        for tick in [0., .32, .53]:
            u = np.maximum(0., t-.27-bar*.638-tick)
            band += rng.normal(0,.22,len(t)) * np.exp(-u/.039)*(1-np.exp(-u/.002))
    lock = np.interp(t,[0,.135,.25,.48,4.91,5.29,5.5],[0,0,.1,1,1,.4,0])
    dial = np.sin(2*np.pi*(487*t+1400*t*t))*np.exp(-t*7)
    signal = lock*band + (1.-.94*lock)*rng.normal(0,.22,len(t)) + .23*dial
    freq = np.fft.rfftfreq(len(t), 1/SR)
    return np.tanh(np.fft.irfft(np.fft.rfft(signal)*(1-np.exp(-(freq/290)**2))/(1+(freq/3300)**4)))


def master(x, room):
    x = x.astype(float) - x.mean(axis=0)
    if room:
        # Primeros reflejos en las paredes de la casa.
        dry = x.copy()
        for ms, gain in [(13,.083), (23,-.052), (41,.038), (64,.019)]:
            n = SR*ms//1000
            x[n:] += dry[:-n]*gain
    f = np.fft.rfftfreq(len(x), 1/SR)
    eq = (1-np.exp(-(f/48)**2)) / (1+(f/12700)**4)
    x = np.fft.irfft(np.fft.rfft(x.T) * eq, n=len(x)).T
    length = SR//25
    frames = x[:len(x)//length*length].reshape(-1, length, *x.shape[1:])
    power = np.mean(frames.reshape(len(frames), -1)**2, axis=1)
    active = np.sqrt(np.mean(np.sort(power)[-max(1,len(power)//5):]))
    peak = np.max(np.abs(x))
    assert 0 < active <= peak and np.isfinite(peak)
    x = .79*np.tanh(x*min(.19/active, 1.8/peak))
    n = np.arange(len(x))
    return (x.T * np.minimum(1,n/(.0009*SR)) * np.minimum(1,n[::-1]/(.018*SR))).T


def wav(x):
    data = io.BytesIO()
    with wave.open(data, 'wb') as w:
        w.setparams((1 if x.ndim == 1 else x.shape[1], 2, SR, 0, 'NONE', ''))
        w.writeframes(np.rint(32767*x).astype('<i2').tobytes())
    return data.getvalue()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("fuentes", type=Path)
    parser.add_argument("--ffmpeg", default="ffmpeg")
    parser.add_argument("--descargar", action="store_true")
    parser.add_argument("--audicion", type=Path)
    args = parser.parse_args()
    args.fuentes.mkdir(parents=True, exist_ok=True)
    if args.audicion:
        args.audicion.mkdir(parents=True, exist_ok=True)
    manifest = json.loads((HERE/'fuentes.json').read_text(encoding='utf8'))

    @lru_cache(None)
    def source(name):
        ref = manifest[name]
        path = args.fuentes / (name+Path(ref["url"]).suffix)
        if not path.exists() and args.descargar:
            with urllib.request.urlopen(ref["url"], timeout=35) as r:
                data = r.read()
        else:
            data = path.read_bytes()
        if hashlib.sha256(data).hexdigest() != ref["sha256"]:
            raise ValueError(f"Muestra distinta a la aprobada: {name}")
        if not path.exists():
            path.write_bytes(data)
        raw = subprocess.check_output([args.ffmpeg, "-v", "error", "-i", str(path),
            "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"])
        x = np.frombuffer(raw, dtype='<f4').astype(float)
        x /= np.abs(x).max()
        start = np.argmax(np.abs(x) > (.08 if name == '518566' else .017))
        return x[max(0,start-SR//400):]

    folder = GAME / 'assets' / 'sfx'
    folder.mkdir(parents=True, exist_ok=True)
    indoor = foley.build(source)
    bank = indoor | papa.build(source) | exteriores.build() | agua.build() | senuelos.build() | {'radio': radio()}
    lines = ['extends RefCounted', '## Generado por design/sonido/generar.py.', 'const CLIPS := {']
    for name, clip in sorted(bank.items()):
        x = clip * .72 if name == 'rain' else master(clip, name in indoor)
        pcm = wav(x)
        if args.audicion:
            (args.audicion / (name+'.wav')).write_bytes(pcm)
        if len(x) > SR*1.2 and name != 'harina':
            path = folder / (name+'.ogg')
            subprocess.run([args.ffmpeg, '-v','error','-y','-i','-', '-map_metadata','-1',
                '-fflags','+bitexact','-flags:a','+bitexact','-c:a','libvorbis','-q:a','5',str(path)],
                input=pcm, check=True)
        else:
            path = folder / (name+'.wav')
            path.write_bytes(pcm)
        lines.append(f'\t"{name}": preload("res://assets/sfx/{path.name}"),')
    lines.append('}')
    (GAME/'scripts/core/sfx_bank.gd').write_text('\n'.join(lines)+'\n',encoding='utf8',newline='\n')
    print(f"{len(bank)} efectos a {SR} Hz, {len(manifest)} tomas CC0 verificadas.")


if __name__ == "__main__":
    main()
