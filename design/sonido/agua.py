"""Foley original de poleas, agua, jabón, chapa y la descarga de caricatura."""

import numpy as np


RATE = 32000
TAU = 2 * np.pi


def _time(length):
    return np.arange(round(RATE * length)) / RATE


def _fade(x):
    x = np.clip(x, 0., 1.)
    return x*x*(3. - 2.*x)


def _band(rng, t, low, high):
    """Ruido de banda ancha con bordes suaves y potencia unitaria."""
    f = np.fft.rfftfreq(t.size, 1 / RATE)
    shape = (f / np.hypot(f, low))**4 / (1. + (f / high)**4)
    out = np.fft.irfft(np.fft.rfft(rng.standard_normal(t.size)) * shape, n=t.size)
    return out / out.std()


def _strike(rng, t, start, modes, decay, bite=.2):
    # Dos componentes del golpe. La superficie responde de inmediato,
    # mientras que los modos graves del cuerpo tardan más en apagarse.
    age = np.maximum(0., t - start)
    x = bite * _band(rng, t, 510, 7500) * np.exp(-age/.008)
    for f, amp in modes:
        ring = decay * (modes[0][0] / f)**.38
        phase = TAU * f * (age + .00054 * (1. - np.exp(-age / .011)))
        x += amp * np.sin(phase + rng.uniform(-2., 2.)) * np.exp(-age / ring)
    return x * _fade(age / .00055)


def _bubbles(rng, t, start, span, count, low, high, sparse=False):
    # Cada bolsa de aire tiene su propio ataque, frecuencia, subida y
    # amortiguación. Las grandes resuenan más abajo y durante más tiempo.
    x = np.zeros_like(t)
    for _ in range(count):
        when = rng.random()
        offset = round(RATE * (start + span * when))
        f = np.exp(rng.uniform(np.log(low), np.log(high)))
        decay = rng.uniform(4., 9.) / (f + 320)
        if sparse:
            decay *= 1.6
        tail = x[offset:offset + round(7 * decay * RATE)]
        age = t[:tail.size]
        sweep = rng.uniform(.08, .58)
        phase = TAU * f * (age + sweep * (age - decay * (1 - np.exp(-age/decay))))
        amp = rng.uniform(.22, 1.) * (low/f)**.27
        if sparse:
            amp *= 1. - .65 * when
        tone = np.sin(phase) + .18*np.sin(1.98*phase)
        tail += amp * tone * np.exp(-age/decay) * _fade(age / .00054)
    return x


def _tug(rng):
    t = _time(.29)
    # Las fibras rozan a una velocidad que sube y baja en cada tirón.
    w = np.sin(np.pi * t/.29)
    twist = TAU * np.cumsum(24 + 73*w) / RATE
    friction = .072*_band(rng, t, 550, 4350) + .092*_band(rng, t, 154, 760)
    x = friction * w * (.69 + .46*np.sin(twist) + .20*np.sin(twist*2.03))
    # Crujido breve de madera, con pequeñas irregularidades del eje.
    phase = TAU * np.cumsum(255 + 146*w + 18*_band(rng, t, 9, 73)) / RATE
    x += .105 * np.tanh(1.7*np.sin(phase)) * w**3
    for start, weight in [(.009, .7), (.077, .48), (.127, .39), (.17, .37), (.224, .84)]:
        x += weight*_strike(rng, t, start, [(272, .50), (651, .31), (1395, .19)], .014)
    return x


def _latch(rng):
    t = _time(.39)
    # Lengüeta, cierre más pesado y rebote de la arandela.
    x = _strike(rng, t, .001, [(551, .3), (1220, .17), (2113, .1)], .024)
    x += .084 * _band(rng, t, 450, 3700) * _fade(t/.028) * _fade((.077-t)/.013)
    x += _strike(rng, t, .072, [(156, .56), (369, .30), (715, .21), (1925, .17)], .032, .39)
    x += _strike(rng, t, .093, [(785, .14), (1682, .11), (3127, .09)], .042, .13)
    x += _strike(rng, t, .142, [(837, .08), (1701, .04)], .036, .061)
    x += _strike(rng, t, .158, [(402, .12), (1318, .07)], .033, .082)
    return x


def _splash(rng):
    t = _time(1.39)
    x = _strike(rng, t, .001, [(182, .22), (427, .15), (1052, .08)], .047, .09)
    # El agua se vacía, golpea el sombrero y termina en el piso.
    x += .15 * _bubbles(rng, t, .035, .22, 43, 128, 750)
    x += .08 * _band(rng, t, 95, 810) * _fade((t-.08)/.21) * _fade((.49-t)/.13)
    for start, gain in [(.384, 1.), (.595, .61)]:
        age = np.maximum(0., t-start)
        sheet = .20*_band(rng, t, 95, 625) + .11*_band(rng, t, 710, 5500)
        x += gain * sheet * _fade(age/.012) * np.exp(-age/.156)
        x += gain * _strike(rng, t, start, [(116, .38), (194, .21)], .043, .18)
        x += gain * .31 * _bubbles(rng, t, start, .269, 370, 240, 3800)
        x += gain * .15 * _bubbles(rng, t, start+.021, .351, 470, 950, 6500)
    x += .12 * _bubbles(rng, t, .72, .39, 107, 370, 5100, sparse=True)
    x += .15 * _bubbles(rng, t, .93, .40, 18, 525, 2200, sparse=True)
    return x


def _spray(rng):
    t = _time(1.50)
    # El pico se abre, el frente tarda 85 ms en llegar al ladrón.
    x = _strike(rng, t, .002, [(205, .27), (397, .15), (974, .19)], .027)
    pressure = _fade(t/.045) * _fade((1.1-t)/.36)
    surges = .87 + .09*_band(rng, t, 4, 21) + .06*np.sin(42*t)
    x += pressure * surges * (.077*_band(rng, t, 930, 6800) + .086*_band(rng, t, 184, 920))
    x += _strike(rng, t, .085, [(137, .31), (273, .16)], .046, .18)
    hit = _fade((t-.085)/.01) * _fade((1.15-t)/.31)
    # Al ceder la presión se oyen menos salpicaduras y más borbotones.
    sheet = .061*_band(rng, t, 350, 2450) + .09*_band(rng, t, 92, 431)
    x += hit * sheet * (1. + .33*_band(rng, t, 4, 35))
    x += .27 * hit * _bubbles(rng, t, .083, 1.04, 1450, 336, 4890)
    x += .17 * pressure * _bubbles(rng, t, .012, .96, 350, 183, 740)
    x += .16 * _bubbles(rng, t, .92, .23, 45, 171, 821)
    x += .14 * _bubbles(rng, t, 1.065, .39, 42, 480, 2800, sparse=True)
    return x


def _skid(rng):
    t = _time(1.02)
    # Suela que pierde adherencia dos veces y acaba chapoteando.
    x = _strike(rng, t, .001, [(105, .36), (263, .17)], .052, .24)
    fric = .09*_band(rng, t, 245, 2100) + .07*_band(rng, t, 1230, 6730)
    pitch = np.interp(t, [0., .08, .22, .34, .42, .52, .71], [310, 420, 681, 534, 327, 412, 163])
    phase = TAU * np.cumsum(pitch * (1. + .028*_band(rng, t, 11, 102))) / RATE
    rubber = np.sin(phase) + .3*np.sin(2.013*phase) + .15*np.sin(3.01*phase)
    contact = np.interp(t, [0., .06, .18, .28, .37, .45, .52, .71], [0., .46, 1., .7, .06, .53, .71, 0.])
    x += contact * (.13*rubber + fric) * (1. + .16*_band(rng, t, 10, 45))
    x += .22 * _bubbles(rng, t, .01, .21, 108, 217, 4100)
    x += _strike(rng, t, .633, [(93, .32), (189, .2)], .043, .13)
    x += .19 * _bubbles(rng, t, .62, .16, 92, 263, 2800)
    x += .155 * _bubbles(rng, t, .756, .23, 14, 420, 2105, sparse=True)
    return x


def _zap(rng):
    t = _time(.94)
    # Chispa inicial, corriente interrumpida y pequeños arcos irregulares.
    x = _strike(rng, t, .001, [(132, .58), (423, .27), (1542, .23)], .028, .34)
    phase = TAU*np.cumsum(88 + 34*np.sin(28*t) + 16*_band(rng, t, 9, 88)) / RATE
    current = np.tanh(3.4*np.sin(phase + .55*np.sin(phase*3.)))
    x += .21 * current * (.81 + .31*np.cos(28*t)) * _fade(t/.009) * _fade((.84-t)/.16)
    arcs = .28*_band(rng, t, 535, 5930) + .13*_band(rng, t, 150, 740)
    for start in rng.uniform(.001, .792, 69):
        age = np.maximum(0., t-start)
        x += arcs * rng.uniform(.32, .87) * _fade(age/.00027) * np.exp(-age/.004)
    # Resorte de caricatura al aparecer el esqueleto y rebote de la pila.
    age = np.maximum(0., t-.085)
    bend = TAU*(164*age + 37*(1.-np.exp(-age/.061)))
    x += .32*np.sin(bend + .6*np.sin(3*bend)) * _fade(age/.002) * np.exp(-age/.091)
    for at in [.408, .691]:
        age = np.maximum(0.,t-at)
        x += .24 * _fade(age/.001) * np.exp(-age/.047) * (np.sin(1.16*bend)+1.4*arcs)
    x += _strike(rng, t, .782, [(378, .26), (843, .17), (2156, .08)], .026, .12)
    x += _strike(rng, t, .853, [(105, .34), (148, .18)], .035, .13)
    return x


def _bin(rng):
    t = _time(.52)
    # Chapa hueca. Dos familias de modos cercanos producen batidos
    # al deformarse el costado. El asa tintinea al volver a su tope.
    modes = [(124, .37), (141, .19), (271, .23), (289, .17), (453, .18),
             (493, .17), (707, .18), (1044, .22), (1561, .15), (2239, .13), (3667, .09)]
    x = _strike(rng, t, .001, modes, .104, .38)
    x += .253*_band(rng, t, 173, 3100) * _fade(t/.002) * np.exp(-t/.064)
    x += _strike(rng, t, .014, [(410, .18), (519, .19), (794, .17), (2201, .085)], .098, .15)
    handle = [(689, .18), (1483, .19), (1895, .13), (3655, .093)]
    for start, weight in [(.026, 1.), (.044, .57), (.082, .43), (.113, .28)]:
        x += weight * _strike(rng, t, start, handle, .077, .18)
    return x


def build() -> dict[str, np.ndarray]:
    clips = {}
    generators = dict(tug=_tug, latch=_latch, splash=_splash, spray=_spray,
                      zap=_zap, bin=_bin, detergente=_skid)
    for seed, (name, generate) in enumerate(generators.items(), 741):
        x = generate(np.random.default_rng(seed))
        x = np.tanh(x * .90 / np.quantile(abs(x), .998))
        n = np.arange(x.size)
        fade = _fade(n / (.0007*RATE)) * _fade(n[::-1] / (.025*RATE))
        # El offset tras la saturación se retira sin crear saltos en los bordes.
        x = fade * (x - (x*fade).sum()/fade.sum())
        clips[name] = (.91 * x / np.max(abs(x))).astype(np.float32)
    return clips
