"""Sonidos originales de los nueve señuelos de cuerda de Acá no entran.

Los tiempos siguen clockwork_decoy._animate. La llave se suelta antes de
empezar la muestra y las pausas las controla el juego. Síntesis fuera de línea.
"""

import numpy as np


RATE = 32000
DURATION = 1.65
TAU = 2 * np.pi
TIME = np.arange(round(RATE * DURATION)) / RATE


def _time(length):
    return TIME[:round(RATE * length)]


def _rise(t, duration):
    x = np.clip(t / duration, 0, 1)
    return x * x * (3 - 2 * x)


def _put(out, at, sound, level=1.):
    start = round(at * RATE)
    end = min(start + len(sound), len(out))
    if start < end:
        out[start:end] += level * sound[:end - start]


def _band(rng, t, center, width):
    """Ruido de banda limitada. Atenuar los graves ajenos al material."""
    f = np.fft.rfftfreq(len(t), 1 / RATE)
    profile = np.exp(-.5 * ((f - center) / width) ** 2) * _rise(f, center * .5)
    y = np.fft.irfft(np.fft.rfft(rng.normal(size=len(t))) * profile, n=len(t))
    return y / np.std(y)


def _modes(t, pitch, modes, attack=.001):
    """Modos de resonancia (relación de frecuencias, amplitud, caída en s)."""
    phase = TAU * pitch * t
    y = sum(gain * np.sin(ratio * phase) * np.exp(-t / decay)
            for ratio, gain, decay in modes)
    return y * _rise(t, attack)


def _clack(rng, pitch, hard=.5):
    # Dos piezas se tocan. Un golpe breve excita la caja y rebota en el tope.
    t = _time(.13)
    y = _modes(t, pitch, [(1, .64, .018), (1.46, .46, .01), (3.1, hard, .006)])
    y += _band(rng, t, 1600 + 2300 * hard, 1900) * np.exp(-t / .005) * _rise(t, .0006)
    _put(y, rng.uniform(.007, .014), y.copy(), .31)
    return y


def _clock(y, rng):
    # Los dientes del escape se oyen en los extremos de la oscilación.
    half = np.pi * DURATION / 24
    for k in range(7):
        _put(y, (k + .5) * half, _clack(rng, 775 if k % 2 else 496), .17)
    # Tubos del reloj de pie. Una pareja de modos vecinos da el batimiento.
    for at, pitch in [(.051, 392), (.706, 261.63)]:
        t = _time(DURATION - at)
        bell = _modes(t, pitch, [
            (.502, .34, .54), (1, .39, .43), (1.009, .31, .42), (1.184, .11, .46),
            (1.498, .22, .47), (2.004, .25, .56), (2.535, .43, .32), (2.556, .19, .39),
            (3.17, .19, .25), (3.77, .21, .31), (5.31, .13, .23), (8.6, .11, .06)], .004)
        _put(y, at, bell)
        _put(y, at - .009, _clack(rng, pitch * .61), .56)


def _duck(y, rng):
    # Chillido al comprimir la goma y una respuesta más corta al entrar aire.
    # La lengüeta pierde presión y se desafina antes de dejar de vibrar.
    half = np.pi * DURATION / 14
    for i, (pitch, duration, gain) in enumerate([
            (585, .245, .97), (749, .126, .39), (652, .298, 1.), (493, .192, .61)]):
        at = .081 + half * i
        t = _time(duration)
        u = t / duration
        pressure = _rise(u, .17) * _rise(1 - u, .41)
        drift = .038 * _band(rng, t, 64, 84)
        f = pitch * (.71 + .41 * pressure - .14 * u + .029 * np.sin(83 * t) + drift)
        phase = TAU / RATE * np.cumsum(f)
        reed = np.tanh(1.48 * np.sin(phase) + .63 * np.sin(2 * phase + .39))
        reed += .33 * np.sin(3 * phase + .28) + .17 * np.sin(4 * phase + 1.56)
        breath = _band(rng, t, 2450, 1290) * (.24 - .14 * pressure)
        _put(y, at, (reed + breath) * pressure, gain)
        _put(y, at - .025, _clack(rng, 320, .09), .18 * gain)


def _record(y, rng):
    # Fragmento de swing original, en mono. Contrabajo, piano a contratiempo
    # y un clarinete corto con un pequeño arrastre en la nota de llegada.
    beat = .375
    for k, root in enumerate([130.81, 98., 116.54, 130.81]):
        at = .052 + beat * k
        t = _time(.48)
        bass = _modes(t, root, [(1, 1., .136), (2.01, .6, .084), (3, .38, .06)], .007)
        _put(y, at, bass, .88)
        _put(y, at, _clack(rng, 250), .22)
        for i, pitch in enumerate([311.13, 392., 523.25]):
            piano = _modes(t, pitch, [(1, .52, .059), (2, .27, .036), (3.04, .18, .024)])
            _put(y, at + .218 + .007 * i, piano, .41)
        brushes = _band(rng, t, 3200, 2000) * np.exp(-t / .076) * _rise(t, .005)
        _put(y, at + (.23 if k % 2 == 0 else 0.), brushes, .097)
    for start, hz, duration in [(.0, 392., .205), (.66, 466., .116), (1, 523., .26),
                                (1.67, 622., .106), (2, 587., .29), (3, 392., .39)]:
        t = _time(duration)
        f = hz * (1. + .008 * np.sin(TAU * 6 * t) - .095 * np.exp(-t / .019))
        p = TAU / RATE * np.cumsum(f)
        note = np.sin(p) + .22 * np.sin(2 * p) + .58 * np.sin(3 * p) + .11 * np.sin(5 * p)
        note += .074 * _band(rng, t, 1870, 1340)
        _put(y, .052 + start * beat, note * _rise(t, .024) * _rise(duration - t, .071), .63)
    # Leve oscilación de la velocidad del disco, crujidos de aguja y bocina.
    wow = .00098 * np.sin(2 * TAU * TIME / DURATION) + .00006 * np.sin(88 * TIME)
    y[:] = np.interp(TIME + wow, TIME, y) + .033 * _band(rng, TIME, 1850, 1720)
    for _ in range(38):
        _put(y, rng.uniform(0, 1.61), _clack(rng, 763), rng.uniform(.022, .155))
    f = np.fft.rfftfreq(len(y), 1 / RATE)
    horn = (.26 + .74 * _rise(f, 310)) / (1 + (f / 2500) ** 6)
    y[:] = np.fft.irfft(np.fft.rfft(np.tanh(1.05 * y)) * horn)


def _music_box(y, rng):
    # Peine de láminas de acero pulsadas por el cilindro del cisne.
    for at, pitch, level in [(.017, 659.25, .55), (.15, 987.77, .72), (.346, 1318.51, 1.),
                             (.578, 1234.71, .66), (.826, 987.77, .72), (1.032, 783.99, .65),
                             (1.28, 880., .89), (1.316, 1318.51, .45)]:
        t = _time(DURATION - at)
        tine = _modes(t, pitch * rng.uniform(.998, 1.002),
                      [(1, 1, .242), (1.004, .26, .193), (2.004, .16, .068),
                       (3.97, .067, .037), (6.26, .17, .024)], .002)
        _put(y, at, tine, level)
        _put(y, at - .006, _clack(rng, pitch * .48, .65), .41 * level)
        _put(y, at, _modes(t, 254, [(1., .2, .048), (1.47, .17, .031)]), level)


def _alarm(y, rng):
    # Martillito entre dos campanas. Cada una sigue vibrando después del golpe.
    half = np.pi * DURATION / 82
    for k in range(23):
        at = half * (k + .48) + rng.uniform(-.002, .002)
        pitch = 1093 if k % 2 else 874
        t = _time(.65)
        bell = _modes(t, pitch, [(1, .39, .071), (1.018, .3, .095), (1.82, .21, .054),
                                 (2.63, .25, .056), (2.73, .17, .041), (4.18, .13, .036),
                                 (5.66, .11, .025), (6.48, .097, .039)])
        level = rng.uniform(.58, 1.) * (1. if k < 18 else (23 - k) / 6)
        bell += _band(rng, t, 3840, 2380) * np.exp(-t / .019) * _rise(t, .001) * .14
        _put(y, at, bell, level)
        _put(y, at - .005, _clack(rng, 342, .84), level * .58)
        _put(y, at + .022, _clack(rng, 673), level * .19)


def _timer(y, rng):
    # Resorte de cocina. El trinquete corre hasta liberar el timbre.
    at = .005
    for k in range(11):
        _put(y, at, _clack(rng, rng.uniform(442, 721), .29), .36 + .027 * k)
        at += .021 + .003 * k + rng.uniform(-.003, .003)
    for at, strength in [(.411, 1.), (.457, .35), (.549, .17)]:
        t = _time(DURATION - at)
        ring = _modes(t, 1385., [(.38, .43, .052), (1, .75, .24), (1.005, .42, .31),
                                 (1.547, .22, .15), (2.785, .39, .18), (2.806, .29, .13),
                                 (4.464, .23, .079), (5.97, .1, .041)])
        _put(y, at - .012, _clack(rng, 612), strength * .94)
        _put(y, at, ring, strength)


def _drummer(y, rng):
    for i, gain in enumerate([1., .47, .37, .69, .93, .32, .86, .41, 1., .6, .42, .22]):
        # A cada semiciclo golpea la otra baqueta. Un lado toca más cerca del aro.
        at = DURATION * i / 12 + .014
        t = _time(.285)
        pitch = (217 if i % 2 else 187) * rng.uniform(.97, 1.03)
        membrane = _modes(t + .0019 * (1 - np.exp(-t / .009)), pitch,
                          [(1, 1., .053), (1.593, .5, .044), (2.13, .27, .028), (2.3, .31, .032)])
        wires = _band(rng, t, 3370, 2220) * _rise(t, .003) * np.exp(-t / .039)
        _put(y, at, membrane + wires * .61, gain)
        _put(y, at - .002, _clack(rng, 902, .32), gain * .71)
        _put(y, at + .037, _clack(rng, 683), gain * .15)
        if i in (3, 7):
            _put(y, at + .097, membrane + wires, gain * .33)


def _compressor(y, rng):
    _put(y, .008, _clack(rng, 340, .79), 1.)
    _put(y, .045, _clack(rng, 627), .57)
    t = TIME
    pressure = _rise(t - .027, .055) * _rise(1.29 - t, .59)
    jitter = .102 * _band(rng, t, 26, 18)
    air = _band(rng, t, 960, 735) * .35 + _band(rng, t, 4600, 2070) * .21
    air += _band(rng, t, 2900, 585) * .21 * pressure
    pulse = .88 + .12 * np.sin(t * 75 / DURATION) + jitter
    y += air * pressure * pulse * (1. - t * .38)
    motor = TAU / RATE * np.cumsum(93 * (.62 + .38 * pressure + .02 * jitter))
    y += (.38 * np.sin(motor) + .13 * np.sin(2 * motor) + .09 * np.sin(5 * motor)) * pressure
    _put(y, 1.2, _clack(rng, 283), .7)
    _put(y, 1.28, _clack(rng, 409), .31)
    _put(y, 1.30, _modes(_time(.31), 293, [(1, .12, .08), (2.2, .08, .053), (3.6, .06, .04)]))


def _chimes(y, rng):
    # Carillón de tubos libres. La oscilación hace chocar grupos diferentes.
    for tick, tubes in enumerate([(1108, 1661), (988,), (1319, 830), (1661,), (1108,),
                                  (830, 988), (740,), (1319, 1108), (988,)]):
        at = (tick + .35) * np.pi * DURATION / 32
        for pitch in tubes:
            at += rng.uniform(.002, .044)
            t = _time(DURATION - at)
            note = _modes(t, pitch, [(1, .9, .221), (1.004, .45, .28), (2.756, .29, .086),
                                     (5.4, .09, .043), (8.93, .032, .021)], .002)
            gain = rng.uniform(.54, .95) * (1 - at * .43)
            _put(y, at, note, gain)
            _put(y, at - .002, _clack(rng, pitch * .82, .95), .26 * gain)


def build() -> dict[str, np.ndarray]:
    voices = {
        'relojpie': _clock, 'pato': _duck, 'gramofono': _record,
        'cajitamusical': _music_box, 'despertador': _alarm, 'minutero': _timer,
        'robottambor': _drummer, 'compresor': _compressor, 'nido': _chimes,
    }
    result = {}
    for name, instrument in voices.items():
        y = np.zeros_like(TIME)
        instrument(y, np.random.default_rng(int.from_bytes(name.encode(), 'little')))
        window = _rise(TIME, .005) * _rise(TIME[::-1], .147)
        y = (y - np.mean(y * window) / np.mean(window)) * window
        result[name] = (.9 * y / np.max(np.abs(y))).astype(np.float32)
    return result
