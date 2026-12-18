"""Montaje de objetos, pisadas y animaciones con tomas CC0 y resonadores."""
import numpy as np

SR = 32000


def rc_car():
    """Bocina de pera, lata de espuma y transmisión eléctrica del autito."""
    rng = np.random.default_rng(5332)

    def hiss(t, lo, hi):
        f = np.fft.rfftfreq(len(t), 1/SR)
        spectrum = np.fft.rfft(rng.standard_normal(len(t)))
        y = np.fft.irfft(spectrum*(1-np.exp(-(f/lo)**2))/(1+(f/hi)**4))
        return y / y.std()

    # Dos apretones. La lengüeta se tensa con la presión y desafina al soltar.
    t = np.arange(round(.52*SR)) / SR
    horn = np.zeros_like(t)
    breath = hiss(t, 850, 4100)
    for start, length, pitch, gain in [(.008,.149,567,.96),(.196,.255,445,1.)]:
        u = np.maximum(t-start, 0.)
        pressure = np.interp(u/length, [0,.044,.135,.42,.71,.89,1], [0,.63,1,.93,.86,.48,0])
        p = 2*np.pi*pitch*np.cumsum(.76+.24*pressure+.012*np.sin(64*u))/SR
        reed = np.tanh(1.6*np.sin(p+.21*np.sin(p)))
        horn += gain*pressure*(reed+.32*np.sin(2*p)+.15*np.sin(3*p)+.064*breath)
        horn += .15*breath*(1-np.exp(-u/.001))*np.exp(-u/.012)

    # Clic del pulsador, aire a presión y burbujas de distintos tamaños.
    t = np.arange(round(.67*SR)) / SR
    jet = np.interp(t, [0,.013,.026,.05,.19,.275,.303,.41], [0,.1,.89,1,.88,.52,.12,0])
    jet *= np.interp(t, np.arange(70)*.01, rng.uniform(.72,1.,70))
    foam = jet*(.28*hiss(t,620,1800)+.32*hiss(t,2450,7800))
    foam += .48*np.exp(-t/.009)*(np.sin(2*np.pi*1413*t)+.52*hiss(t,1500,6500))
    foam += .63*np.sin(2*np.pi*(148*t+4*(1-np.exp(-t/.014))))*np.exp(-t/.055)
    for at in sorted(rng.uniform(.037,.56,84)):
        u = np.maximum(t-at,0.)
        size = rng.uniform(.22,1.)
        p = 2*np.pi*(423/size)*(u+12*u*u)
        foam += .54*size*(1-np.exp(-u/.001))*np.exp(-u/(.017*size))*np.sin(p)

    # Un segundo periódico de rodadura y engranajes. Los 100 ms a cada
    # lado dejan los reflejos de sala y los fundidos fuera del empalme.
    t = np.arange(SR) / SR
    p = 2*np.pi*t
    axle = 143*p + .23*np.sin(5*p) + .05*np.sin(27*p)
    gear = 4*axle + .14*np.sin(21*p)
    roll = (.44*hiss(t,91,477)+.19*hiss(t,670,3450))*(1+.19*np.sin(18*p))
    motor = roll + .31*np.sin(axle) + .18*np.sin(2*axle+.6) + .32*np.sin(gear)
    motor += .13*np.sin(gear*2+.4) + .044*np.sin(gear*4+np.sin(axle))
    return {'rc_horn': horn, 'rc_foam': foam, 'rc_motor': np.pad(motor, SR//10, mode='wrap')}


def loot():
    """Apertura de la bolsa. Síntesis independiente de las grabaciones."""
    rng = np.random.default_rng(6143)
    t = np.arange(round(.78 * SR)) / SR
    f = np.fft.rfftfreq(len(t), 1/SR)

    def rub(lo, hi):
        spectrum = np.fft.rfft(rng.standard_normal(len(t)))
        y = np.fft.irfft(spectrum*(1-np.exp(-(f/lo)**2))/(1+(f/hi)**4))
        return y/y.std()

    # La mano agarra la tela, tira del cierre y suelta la boca de la bolsa.
    folds = np.interp(t, [0,.03,.068,.106,.16,.25,.37,.43,.513,.64],
                        [0,.62,.34,.81,.14,.3,.34,.44,.11,0])
    folds *= np.interp(t, np.arange(85)*.01, rng.uniform(.44,1.,85))
    sound = folds*(.26*rub(190,990) + .11*rub(1060,4200))
    # Cada diente excita la corredera. La mano acelera y frena al llegar al tope.
    rate = np.interp(t, [.12,.19,.29,.35,.417], [48,124,202,164,66])
    phase = np.cumsum(rate)/SR
    tooth = (phase + np.interp(t, np.arange(85)*.01, rng.uniform(-.09,.09,85))) % 1.
    pull = np.interp(t, [.12,.158,.24,.34,.406,.428],[0,.51,1,.83,.67,0])
    pressure = np.exp(-4*tooth)*(1-np.exp(-38*tooth))
    sound += pull*(.34*pressure*rub(940,5200) + .28*pressure + .052*rub(310,1780))
    # El tirador golpea dos veces el aro de latón y se apaga contra la tela.
    for start, pitch, gain in [(.121,1052,.12),(.421,1342,.27),(.493,1120,.19)]:
        u = np.maximum(t-start,0.)
        hit = .19*rub(1030,5300)*np.exp(-u/.006)
        for ratio, level, tail in [(1,1,.053),(1.013,.43,.045),(1.71,.44,.027),(2.86,.17,.014)]:
            hit += level*np.sin(2*np.pi*pitch*ratio*u)*np.exp(-u/tail)
        sound += gain*hit*(1-np.exp(-u/.0006))
    return sound


def build(source):
    rng = np.random.default_rng(12341)
    bank = {}

    def put(name, length, *layers):
        clip = np.zeros(round(SR * length))
        for start, sound, level, *rate in layers:
            data = source(sound) if isinstance(sound, str) else sound
            speed = rate[0] if rate else 1.
            offset = round(start * SR)
            take = min(int(len(data) / speed), len(clip) - offset)
            part = np.interp(np.arange(take) * speed, np.arange(len(data)), data)
            fade = min(take // 4, int(.035 * SR))
            if fade:
                part[-fade:] *= np.linspace(1., 0., fade) ** 2
            clip[offset:offset+take] += part * level
        bank[name] = clip
        return clip

    def body(f, tail=.18, sweep=1.4, pitch=0.):
        t = np.arange(int(tail * SR)) / SR
        phase = 2 * np.pi * f * (t + sweep * .009 * (1 - np.exp(-t / .009)) + pitch * t*t)
        return (np.sin(phase) + .23*np.sin(2.033*phase)) * np.exp(-5.2*t/tail) * np.minimum(1., t/.0015)

    def friction(lo, hi, length, decay, attack=.015):
        n = int(length * SR)
        f = np.fft.rfftfreq(n, 1/SR)
        y = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) *
                         (1 - np.exp(-(f/lo)**2)) / (1 + (f/hi)**4), n=n)
        t = np.arange(n) / SR
        y *= (1.-np.exp(-t/attack)) * np.exp(-decay*t) * np.interp(t, np.linspace(0, length, 13), rng.uniform(.5,1.,13))
        return y / np.abs(y).max()

    # Dos apoyos distintos con roce de la suela, talón y puntera.
    for surface, base, f in [('wood', 'wood', 110), ('tile', 'concrete', 147),
                             ('grass', 'grass', 95), ('soft', 'carpet', 86)]:
        for i in range(2):
            raw = f'footstep_{base}_00{i}'
            toe = 'footstep01' if i == 0 else 'footstep03'
            soft = surface in ['soft', 'grass']
            put(f'{surface}{i}', .34,
                (0, friction(950, 3900, .13, 17), .16 if soft else .09),
                (.009, raw, .78, .88+.13*i),
                (.011, body(f*(1-.08*i), .17), .13 if soft else .21),
                (.048+.009*i, toe, .10 if soft else .23, .91+.06*i),
                (.062, raw, .16, 1.08-.06*i),
                (.063, friction(920, 3800 if surface=='grass' else 1900, .21, 16), .25 if soft else .11))
    put('paso', .71, (0, 'impactSoft_heavy_000', .59), (.006, bank['wood0'], .95, .84),
        (.054, bank['wood1'], .8, .91), (.078, 'cloth2', .19), (.06, body(73, .32), .42))
    put('paso_suave', .71, (0, bank['soft0'], .75), (.049, bank['soft1'], .68),
        (.056, 'cloth3', .17), (.074, body(93, .18), .21))
    put('china', .56, (0,'impactPlate_light_001', .59), (.045,'impactGlass_light_001', .37, .94),
        (.112,'impactPlate_light_000', .36, 1.08), (.207,'impactPlate_light_001', .17, .97))
    put('scrape', 1.04, (0,'impactPlank_medium_000', .4), (.044, 'creak2', .23, .58),
        (.034, friction(124, 800, .8, 2.4, .14), .61), (.39, 'cloth2', .29,.81),
        (.67, 'impactWood_medium_001', .54, .78), (.697,body(81),.32))
    put('bark', .43, (0, '813120_71257', .98, .94), (.012,'277058_4486188',.15,1.24))
    put('warning', .63, (0, '813120_71257', .84, 1.07),
        (.225,'277058_4486188',.32,1.38), (.216,'813120_71257',.91,.915))
    put('howl', 1.63, (0,source('518566')[:int(SR*1.94)], .93, 1.16))

    # Trampas. Cada gesto coloca sus contactos en el intervalo que conserva el VFX.
    # Colisiones secas y pequeñas. Separar algunos golpes dobles del rodar
    # de fondo para que no se convierta en una sola nota descendente.
    beads = []
    for i, delay in enumerate([.004,.023,.067,.086,.132,.164,.215,.251,.316,.354,.412,.493,.551]):
        speed = rng.uniform(1.07,1.61)
        gain = (.83 if i%3 == 0 else .42)*(1.-delay*1.29)
        click = source('impactGlass_light_00'+str(i%2))[:int(.046*SR)] * np.exp(-np.arange(int(.046*SR))/(.012*SR))
        beads += [(delay,click,gain,speed),
                  (delay+.002,friction(1330,6200,.044,125,.0004),gain*.65),
                  (delay+.013,click,.41*gain,speed*.95)]
    put('bolitas', .63, *beads, (0,friction(410,2600,.59,5),.19),
        (.011, 'impactWood_light_000',.39,1.44), (.153, 'impactGlass_medium_000',.13,1.44),
        (.295,'impactPlank_medium_000',.19,1.57), (.356, body(135),.18))
    put('harina', 1.61, (0, 'cloth1',.41,1.08), (.024,body(70,.35),.5),
        (.03,friction(100,1280,1.2,4.3,.045),.78), (.135,friction(700,4600,1.4,3.8,.055),.31),
        (.231,'cloth4',.28,.68), (.46,'dropLeather',.22,.75))
    put('alarma', 1.07, (0,'metalLatch', .4, 1.29), (.038,'impactBell_heavy_000',.48,1.31),
        (.165,'impactTin_medium_001', .39, 1.2), (.266,'impactBell_heavy_001',.54,1.38),
        (.421,'metalPot3',.28,1.25), (.49,'impactBell_heavy_000',.37,1.37),
        (.595,'impactTin_medium_000',.2,1.53))
    put('red', .77, (0,'metalClick',.47), (.028,'cloth1',.5),
        (.016,friction(640,3650,.33,8,.035),.48), (.12,'cloth3',.38,.89),
        (.169,'impactSoft_medium_001',.58), (.182,body(164,.52,1.45,-.45),.35),
        (.206,'creak3',.15,.66), (.283,'clothBelt2',.32,1.33))
    put('bloques', .63, (0,'impactWood_medium_001',.8), (.012,body(157,.21),.39),
        (.055, 'impactWood_light_001',.76,1.41), (.122,'impactGeneric_light_000',.56),
        (.193,'impactWood_light_000',.51,.89), (.266,'impactGeneric_light_001',.38,1.38),
        (.382,'impactWood_light_001',.22,1.15))
    put('silla', .67, (0,'impactWood_heavy_000',.89,.85), (.014,'impactPlank_medium_000',.52),
        (.021,body(81,.32),.53), (.066,'creak3',.22,.61), (.17,'impactWood_medium_001',.54),
        (.267,'impactWood_light_001',.31,.73))
    put('alfombra', .9, (0,'cloth4',.9,.89), (.07,friction(120,1330,.51,4.5,.09),.51),
        (.196,'cloth1',.46, .91), (.352,'impactSoft_heavy_000',.64), (.38, body(88,.37),.38))
    put('pelota', .37, (0,'impactPunch_medium_001',.55,1.22), (.002,body(142,.24,.92,-.14),.66),
        (.025,body(374,.16,.34),.24), (.102, 'impactSoft_medium_000',.35,1.52))

    # Accesos, mecanismos de interior, páginas del cuaderno y cabina del coche.
    put('open', .86,(0,'doorOpen_1', .78),(.115,'creak1',.17,.65),(.36,'impactWood_light_000',.25))
    put('close', .57,(0,'doorClose_1',.79),(.042,body(94,.21),.47))
    put('window', .52,(0,'metalClick',.49),(.04,'impactWood_light_001',.7),(.066,'impactGlass_medium_001',.32,.8))
    put('shutter', .85,(0,'metalLatch',.49),(.025,friction(380,2400,.68,2,.06),.6),
        (.038,'creak2',.22,.69),(.523,'impactMetal_medium_000',.48,.72))
    put('knock', .53,(0,'impactWood_heavy_001',.86),(.008,body(117),.57),
        (.177,'impactWood_heavy_000',.71),(.182,body(109),.48))
    put('crack', .61,(0,'impactPlank_medium_001',.72),(.041,'clothBelt2',.61,1.4),
        (.073, 'impactWood_light_001',.67), (.092,body(85,.28),.5),(.233,'impactWood_medium_000',.49))
    put('bag', .64,(0,'cloth2',.57),(.101,'clothBelt',.58),(.29,'beltHandle1',.38,1.3))
    put('wind', .46,(0,'metalClick',.7,1.29),(.048,'metalClick',.56,1.35),
        (.105,'metalClick',.45,1.43),(.194,'metalLatch',.46,1.37))
    put('switch', .28,(0,'metalClick',.61,.86),(.038,'impactGeneric_light_000',.55,1.23))
    put('phone', .47,(0,body(739,.204,.014),.43),(.016,body(1484,.108,.015),.09),
        (.216,body(551,.237,.012),.36),(.226,body(1098,.111,.025),.09))
    put('car_open', .46,(0,'metalLatch',.5),(.04,'doorOpen_2',.53,1.12),
        (.054,body(81,.19),.29),(.119,'impactMetal_light_001',.17,.69))
    put('car_shut', .59,(0,'impactSoft_heavy_001',.58),(.021,'impactMetal_heavy_001',.26,.67),
        (.039,'doorClose_3',.6,.94),(.04,body(71,.34),.7),(.139,'impactTin_medium_001',.17,.71))
    put('ui_tap', .105,(0,'impactWood_light_000',.52,2.5),(.007,'metalClick',.24,1.73))
    put('page', .41,(0,'bookFlip1',.67,1.21),(.025,'bookOpen',.29))
    put('book', .51,(0,'bookFlip2',.47),(.134,'bookClose',.57,.84))
    put('pickup', .25,(0,'clothBelt2',.48,1.82),(.043,'impactWood_light_001',.63,1.64))
    # El trazo del lápiz invierte el sentido. La presión cae en cada giro.
    strokes = []
    for i, onset in enumerate([0.,.115,.193,.296,.47,.557,.662,.773]):
        stroke = friction(1200,5200,.125,10,.013)
        phase = np.linspace(0.,1.,len(stroke))
        stroke *= np.sin(phase*np.pi) * (1.+.23*np.sin(phase*(57+5*i)))
        strokes.append((onset, stroke, rng.uniform(.51,.91),rng.uniform(.92,1.35)))
    put('sketch', .9,*strokes,(.428,'impactWood_light_001',.16,2.15))
    put('sniff',.52, *[(at,friction(760,3400,.15,17,.052),level)
                        for at,level in [(0.,.6),(.131,.93),(.31,.71)]])
    put('cells', .42, (0,'metalClick',.53),(.057,body(584,.14,0),.26),
        (.181,body(437,.18,0),.22),(.211,'metalClick',.22,.93))
    put('team',.78,(0,'bookFlip2',.26,1.64),(.028,body(392,.41,0),.39),
        (.128,body(587,.42,0),.34),(.224,body(784,.52,0),.33),(.223,'impactGlass_light_000',.16,.89))
    put('grab',.55,(0,'clothBelt2',.59),(.048,'cloth2',.53,.84),
        (.109,'impactSoft_heavy_001',.72),(.11,body(89,.24),.62),(.166,'cloth3',.44))
    # Silbido juguetón de Tino, con respiración y un quiebre al final.
    t = np.arange(round(.64*SR))/SR
    pitch = np.interp(t,[0,.055,.123,.192,.244,.29,.38,.48,.53],[1050,1180,1540,1570,1390,1410,1190,936,900])
    pulse = np.interp(t,[0,.042,.13,.223,.258,.291,.46,.56],[0,1,.91,0,.04,.89,.59,0])
    whistle = np.sin(2*np.pi*np.cumsum(pitch)/SR + .24*np.sin(42*t))
    put('tease',.64,(0,pulse*(whistle*.38+.21*friction(800,4200,.64,1.2)),1.),(.05,'cloth2',.07))
    # Vibración de goma con soplo en tres gestos distintos.
    for name, dur, base, rate in [('puff',.36,149,34), ('rasp',.66,92,21), ('cloud',.78,74,17)]:
        t = np.arange(int(dur*SR))/SR
        flutter = np.sin(rate*t+.93*np.sin(18*t))
        pitch = base*(1.27-.67*t/dur+.19*flutter+.08*np.sin(67*t))
        p = 2*np.pi*np.cumsum(pitch)/SR
        reed = np.tanh(2.3*np.sin(p+.49*np.sin(3*p)))*(.58+.31*flutter)
        air = friction(186,1830,dur,1.4,.014)
        level = np.interp(t/dur,[0,.054,.33,.68,.84,.93,1],[0,1,.86,.56,.72,.16,0])
        put(name,dur,(0,level*(.49*reed+.54*air),1.),(.019,'cloth2',.18))
    bank['loot'] = loot()
    bank.update(rc_car())
    return bank
