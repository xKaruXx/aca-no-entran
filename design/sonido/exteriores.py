"""Foley original de la cuadra, a 32 kHz. No requiere archivos de entrada."""
import numpy as np


SR = 32_000
TAU = 2 * np.pi


def _time(seconds):
    return np.arange(round(seconds * SR)) / SR


def _band(rng, n, low, high):
    """Ruido de banda ancha con extremos periódicos y pendientes suaves."""
    f = np.fft.rfftfreq(n, 1 / SR)
    shape = (f**2 / (f**2 + low**2)) / np.sqrt(1 + (f / high)**6)
    x = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) * shape, n)
    return x / x.std()


def _ramp(x):
    x = np.clip(x, 0., 1.)
    return x * x * (3. - 2. * x)


def _envelope(t, start, rise, decay):
    age = np.maximum(t - start, 0.)
    return _ramp(age / rise) * np.exp(-age / decay)


def _insert(out, t0, x):
    start = round(t0 * SR)
    if start < len(out):
        out[start:start + len(x)] += x[:len(out) - start]


def _modes(t, freqs, levels, times):
    return sum(a * np.sin(TAU * f * t) * np.exp(-t / d)
               for f, a, d in zip(freqs, levels, times))


def _room(rng, x, decay, level):
    """Respuesta corta de la entrada. La pared de enfrente da el primer rebote."""
    t = _time(decay * 5)
    impulse = _band(rng, len(t), 180, 3100) * _envelope(t, .016, .012, decay)
    impulse *= .65 / np.linalg.norm(impulse)
    for delay, amplitude in [(.007, .59), (.012, -.38), (.023, .28), (.041, .21)]:
        impulse[round(delay * SR)] += amplitude
    n = len(x) + len(t)
    wet = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(impulse, n), n)
    return x + level * wet[:len(x)]


def _rain(rng):
    # El viento agita el techo y los canteros a ritmos distintos. Cada
    # envolvente completa un número entero de ciclos en la muestra.
    t = _time(10)
    phase = TAU * t / 10.
    gust = 1. + .14 * np.sin(phase) + .08 * np.sin(3 * phase + 1.9)
    roof = .076 * _band(rng, len(t), 105, 650) * gust
    bed = .062 * _band(rng, len(t), 420, 3300)
    out = np.empty((len(t), 2))
    for ear in range(2):
        leaves = .053 * _band(rng, len(t), 2500, 7600)
        yard = .073 * _band(rng, len(t), 640, 2900)
        out[:, ear] = roof + (bed + yard + leaves) * (gust + .082 * np.sin(5 * phase + 2 * ear))

    # El cuerpo de la gota depende del material. Impactos huecos sobre
    # chapa, dispersión sobre hojas, gotas grandes con una burbuja de agua.
    age = _time(.073)
    index = np.arange(len(age))
    for count, low, high, tail, volume in [
        (820, 320, 1850, .011, .106),
        (1840, 1750, 6700, .004, .093),
        (79, 660, 3600, .011, .223),
    ]:
        palette = [_band(rng, len(age), low, high * rng.uniform(.76, 1.22)) for _ in range(23)]
        for _ in range(count):
            pos = rng.integers(len(t))
            pan = rng.uniform(-.86, .86)
            gain = volume * rng.uniform(.24, 1.34) * gust[pos]
            drop = palette[rng.integers(len(palette))] * _envelope(
                age, 0., rng.uniform(.0003, .0022), tail * rng.uniform(.57, 1.36))
            if low == 320:
                drop += .83 * np.sin(TAU * rng.uniform(270, 830) * age) * np.exp(-88 * age)
            elif low == 660:
                bubble = TAU * rng.uniform(980, 3550) * age * (1. + 3.8 * age)
                drop += 1.36 * np.sin(bubble) * _envelope(age, .0018, .0006, .0062)
                drop += .65 * np.roll(drop, 473)
            # Envolver las colas sobre el comienzo del mismo bucle. Una
            # diferencia de llegada de hasta medio milisegundo da anchura.
            for ear, side in enumerate((-pan, pan)):
                out[(pos + index - round(side * 9)) % len(t), ear] += drop * gain * np.sqrt(1 + side)
    return out


def _thunder(rng):
    t = _time(3.6)
    # Varios tramos del rayo llegan en instantes diferentes. Las descargas
    # cortas y los ecos lejanos pierden agudos con la distancia.
    crack = np.zeros_like(t)
    for i, start in enumerate((.022, .038, .087, .12, .24, .42, .69, 1.18, 1.64)):
        sound = _band(rng, len(t), 180 - 14 * i, 3400 / (1 + i * .88))
        crack += sound * _envelope(t, start, .0018 + .001 * i, .033 + .019 * i) / (2 + i)
    boom = _band(rng, len(t), 34, 109)
    snap = _band(rng, len(t), 72, 312)
    direct = .55 * np.tanh(1.4 * (.94 * snap * _envelope(t, .047, .022, .28)))
    direct += .94 * crack
    direct += .69 * boom * _envelope(t, .073, .076, .61)
    far = sum(a * _envelope(t, start, attack, decay) for a, start, attack, decay in (
        (.56, .27, .19, .44), (.36, .66, .12, .47), (.26, .91, .22, .39),
        (.21, 1.39, .24, .46), (.11, 1.96, .12, .51), (.07, 2.21, .31, .37)))
    street = _band(rng, len(t), 27, 83) * far
    ears = []
    for ear in range(2):
        reflection = .51 * _band(rng, len(t), 40, 198) * far
        reflection += .29 * _band(rng, len(t), 125, 900) * _envelope(t, .091, .074, .41)
        for start, amp, high in ((.38, .29, 520), (1.12, .19, 305)):
            reflection += amp * _band(rng, len(t), 110, high) * _envelope(
                t, start + ear * .009, .037, .193)
        ears.append(np.roll(direct, ear * 8) + street + reflection)
    return np.column_stack(ears)


def _neighbor(rng):
    t = _time(.94)
    x = np.zeros_like(t)
    u = _time(.36)
    for start, strength, weight in ((.06, .91, 1.), (.245, .76, 1.017), (.58, 1., .985)):
        sound = _modes(u * weight, [92, 146, 231, 452, 646, 973, 1332],
                       [.44, .46, .32, .19, .21, .128, .084], [.054, .024, .027, .019, .013, .015, .014])
        sound += .49 * _band(rng, len(u), 203, 1500) * np.exp(-103 * u)
        sound += .23 * _band(rng, len(u), 1140, 4400) * np.exp(-238 * u)
        sound += .19 * _band(rng, len(u), 78, 345) * _envelope(u, .003, .008, .055)
        sound += .078 * _band(rng, len(u), 640, 2720) * _envelope(u, .018, .001, .021)
        _insert(x, start, strength * sound * _ramp(u / .0006))
    return _room(rng, x, .096, .37)


def _delivery(rng):
    x = np.zeros(round(1.53 * SR))
    u = _time(1.29)
    for start, f, strength in ((.04, 698.46, .86), (.47, 523.25, 1.)):
        # Dos láminas de latón, ligeramente desdobladas y con distintas
        # constantes de amortiguación. El percutor golpea antes del timbre.
        bell = _modes(u * f, [1., 1.003, 2.718, 5.282, 8.72, 11.2],
                      [.56, .21, .193, .14, .057, .032],
                      np.array([.28, .23, .23, .106, .07, .043]) * f)
        clack = .31 * _band(rng, len(u), 250, 2260) * np.exp(-183 * u)
        _insert(x, start - .007, clack * _ramp(u / .0008))
        _insert(x, start, strength * bell * _ramp(u / .0026))
    return _room(rng, x, .136, .113)


def _engine(rng):
    t = _time(4.2)
    # Cuatro cilindros, dos encendidos por vuelta. Ligera corrección de gas
    # y desigualdad de encendido, sin convertir el motor en una nota fija.
    rpm = 2010 - 51 * np.tanh((t - 2.34) * 2.7) + 18 * np.sin(3.82 * t)
    phase = np.cumsum((rpm / 120. + .17 * _band(rng, len(t), 3, 13)) * TAU / SR)
    motor = np.zeros_like(t)
    for k in range(1, 53):
        power = (.39, .062, .107, .086)[k % 4]
        body = .49 + np.exp(-((k - 8) / 2.9)**2) + .72 * np.exp(-((k - 22) / 4.9)**2)
        motor += power * body * np.cos(k * phase + rng.uniform(0, TAU)) * np.exp(-k / 17.)
    motor += .264 * _band(rng, len(t), 71, 367) * (1 + .42 * np.cos(phase * 4.))
    tires = .42 * _band(rng, len(t), 270, 1810) + .127 * _band(rng, len(t), 1200, 5800)
    # Las ruedas pisan la misma junta con una separación de 2,58 metros.
    rear = np.roll(tires, 13720) * .79
    u = _time(.25)
    for axle, at in ((tires, 1.86), (rear, 1.86 + 2.58 * 4.2 / 28.)):
        bump = .77 * _band(rng, len(u), 58, 191) + .24 * _band(rng, len(u), 650, 2600)
        _insert(axle, at, bump * _envelope(u, 0., .007, .058))
    # La posición del auto sigue el recorrido de 28 metros de la escena.
    # Retardo variable de propagación por oído, motor y los dos ejes.
    out = np.zeros((len(t), 2))
    for axle, sound in ((1.16, motor), (1.29, tires), (-1.29, rear)):
        x = (t - 2.1) * (28 / 4.2) + axle
        d = np.hypot(4.24, x)
        pan = .79 * x / d
        gain = (4.24 / d)**1.32
        for ear, side in enumerate((-1, 1)):
            delay = np.hypot(4.24, x - .088 * side) / 343.
            field = np.interp(t - delay, t, sound)
            out[:, ear] += field * gain * np.sqrt(1. + side * pan)
    for ear in range(2):
        out[:, ear] += .14 * _band(rng, len(t), 165, 1590) * np.exp(-((t - 2.23) / .74)**2)
    return out * (_ramp(t / .89) * _ramp((4.2 - t) / .92))[:, None]


def _relay(rng):
    t = _time(.32)
    x = np.zeros_like(t)
    u = _time(.18)
    for start, weight in ((.009, .68), (.051, 1.), (.068, .47)):
        spring = _modes(u, [261, 509, 1113, 2091, 3638],
                        [.23, .145, .221, .19, .14], [.015, .013, .014, .021, .016])
        hit = _band(rng, len(u), 410, 4860) * np.exp(-178 * u)
        _insert(x, start, weight * (spring + .71 * hit) * _ramp(u / .0003))
    arc = _band(rng, len(t), 2110, 9300)
    for start in (.033, .038, .043, .061):
        x += .26 * arc * _envelope(t, start, .00032, .0018)
    hum = np.sin(TAU * t * 100) + .3 * np.sin(TAU * t * 200)
    return x + .24 * hum * _envelope(t, .051, .009, .097)


def build() -> dict[str, np.ndarray]:
    """Canales de barrio, con semilla propia para que se puedan editar por separado."""
    result = {}
    for seed, render in enumerate((_rain, _thunder, _neighbor, _delivery, _engine, _relay), 5791):
        x = render(np.random.default_rng(seed))
        x -= x.mean(axis=0)
        if render is not _rain:
            t = np.arange(len(x)) / SR
            window = _ramp(t / .004) * _ramp(t[::-1] / min(.084, t[-1] * .13))
            x *= window[:, None] if x.ndim == 2 else window
        result[render.__name__[1:]] = (.9 * x / np.max(np.abs(x))).astype(np.float32)
    return result
