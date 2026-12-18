"""Constantino hace la voz de papá por el walkie. Acto 6."""

import numpy as np

SR = 32_000
TAU = 2 * np.pi


def _time(seconds):
    return np.arange(round(seconds * SR)) / SR


def _band(x, lo, hi):
    f = np.fft.rfftfreq(len(x), 1 / SR)
    eq = (1 - np.exp(-(f / lo)**3)) / (1 + (f / hi)**6)
    return np.fft.irfft(np.fft.rfft(x) * eq, n=len(x))


def _voice(rng, second):
    # Deja salir el aire, abre la boca y cierra los labios en el «ejem».
    # En el segundo gesto sube el tono de golpe y se le escapa su voz de nene.
    if second:
        at = [0., .095, .128, .206, .254, .39, .54, .61, .76]
        tone = [101, 121, 155, 142, 116, 104, 104, 177, 157]
        volume = [0., .03, .95, 1., .89, .68, .34, .24, 0.]
        first = [315, 402, 512, 620, 602, 559, 475, 397, 289]
        second_formant = [873, 935, 1110, 1230, 1200, 1037, 938, 901, 836]
        breath = [0., 1., .21, .11, .13, .21, .22, .5, 0.]
    else:
        at = [0., .063, .108, .187, .246, .345, .384, .452, .596, .73, .91]
        tone = [108, 116, 124, 116, 95, 126, 149, 133, 110, 93, 87]
        volume = [0., .34, .72, .56, .1, .15, .92, 1., .81, .52, 0.]
        first = [300, 404, 476, 426, 378, 412, 557, 492, 292, 235, 248]
        second_formant = [1320, 1350, 1500, 1436, 1062, 1248, 1640, 1610, 1211, 984, 927]
        breath = [0., .16, .28, .39, .87, 1., .45, .14, .09, .08, 0.]

    t = _time(at[-1])
    pitch, env, f1, f2, air = (np.interp(t, at, a)
                              for a in (tone, volume, first, second_formant, breath))
    # Vibración irregular de la garganta. Los armónicos siguen el tono,
    # las resonancias de las vocales se desplazan con la apertura de la boca.
    jitter = np.interp(t, t[::224], rng.normal(0., .026, len(t[::224])))
    pitch *= 1 + jitter + .013 * np.sin(TAU * 5.2 * t)
    phase = TAU * np.cumsum(pitch) / SR
    voice = np.zeros_like(t)
    for h in range(1, 34):
        freq = pitch * h
        gain = (.19 / h + np.exp(-.5 * ((freq-f1)/87)**2)
                + .46 * np.exp(-.5 * ((freq-f2)/125)**2)
                + .18 * np.exp(-.5 * ((freq-2570)/188)**2))
        voice += np.sin(h * phase) * gain / h**.58
    flutter = 1 + .18*np.cos(.5*phase) + .08*np.sin(TAU*27*t)
    rasp = _band(rng.standard_normal(t.size), 360, 2350)
    return env * voice * flutter + .44 * air * rasp * (1 + .33*np.sin(phase))


def _put(track, onset, sound, gain, rate=1.):
    start = round(onset * SR)
    count = min(len(track) - start, int(len(sound) / rate))
    layer = np.interp(np.arange(count)*rate, np.arange(len(sound)), sound)
    fade = min(count, round(.025 * SR))
    layer[-fade:] *= np.linspace(1., 0., fade)
    track[start:start+count] += gain * layer


def build(source) -> dict[str, np.ndarray]:
    rng = np.random.default_rng(23847)
    # El abrigo cae sobre el perchero y el gancho de metal traba en la madera.
    coat = np.zeros_like(_time(.85))
    for at, name, level, rate in [
            (.002, 'cloth4', .6, .89), (.083, 'cloth1', .39, 1.07),
            (.16, 'impactWood_medium_001', .34, .83), (.232, 'clothBelt2', .51, .81),
            (.374, 'cloth2', .42, 1.17), (.477, 'impactWood_light_001', .49, .76),
            (.525, 'metalLatch', .36, 1.19), (.593, 'impactPlank_medium_000', .71, .93)]:
        _put(coat, at, source(name), level, rate)

    t = _time(3.6)
    radio = np.zeros_like(t)
    _put(radio, .47, _voice(rng, False), .87)
    _put(radio, 1.56, _voice(rng, True), 1.)
    # Portadora, apertura del canal y compresión de un parlante pequeño.
    hiss = np.interp(t, [0., .063, .08, .21, .27, 2.29, 2.363, 2.452, 2.48],
                     [0., 0., .091, .039, .008, .008, .108, .073, 0.])
    radio += hiss * _band(rng.standard_normal(t.size), 710, 5110)
    speaker = _band(np.tanh(1.86 * radio), 229, 3230)
    room = speaker.copy()
    for ms, gain in [(14, .22), (27, -.12), (56, .14), (84, .1), (131, .086), (175, .04)]:
        _put(room, ms/1000, speaker, gain)
    _put(room, .002, source('metalClick'), .59)
    _put(room, 2.435, source('metalClick'), .53, .83)

    # La bota golpea primero de talón y después de punta.
    for at, rate, level in [(.276, .89, .72), (2.755, .75, 1.)]:
        _put(room, at-.087, source('cloth3'), .26*level, rate)
        _put(room, at, source('footstep_wood_001'), .94*level, rate)
        _put(room, at+.022, source('impactSoft_heavy_001'), .78*level, rate)
        _put(room, at+.073, source('footstep01'), .56*level, rate)
        u = np.maximum(0., t-at)
        room += level*.44*np.sin(TAU*87*(u+.008*(1-np.exp(-u/.012))))*np.exp(-u/.078)
    return {key: (.89*x / np.max(np.abs(x))).astype(np.float32)
            for key, x in [('perchero', coat), ('papa', room)]}
