# Fabrique tous les sons du jeu :  python sons.py            (écrit dans assets/sons)
import sys, os, numpy as np
from outils import *
ICI = os.path.dirname(os.path.abspath(__file__)); DEST = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(ICI)
def j(x, p=.06): return x * R.uniform(1 - p, 1 + p)
# niveau de chaque son (dB, mesuré sur ses 50 ms les plus fortes) : c est le mixage du jeu
NIVEAU = dict(pistol=-10.5, smg=-11, ar=-8.5, mg=-9.5, pump=-6.5, sniper=-6.5, turret=-9, laser=-9, beam_charge=-8, beam_fire=-5, reload=-12.5,
    hit_metal=-12, hit_dirt=-12, hitmarker=-11, bounce=-13, shield_hit=-11, dome_hit=-11, dome_break=-8, death=-10, explosion=-5, meteor=-8,
    loin_leger=-14, loin_lourd=-11, loin_explosion=-8, step=-15, land=-10, jump=-12, build=-11, ecran=-9, ecran_fin=-13, choc=-7, reussite=-13, door=-9, alarm=-10,
    clic=-13, valide=-9, refus=-10, signal=-10, battement=-10, prise=-8.5, soin=-10, propulseur=-10, amarrage=-5,
    fire=-15, drone=-13, rover_sifflement=-13, rover_effort=-12, rover_roulement=-11, borne=-14, jet=-11, rocket=-7, wind=-12, lune=-12)
BOUCLES = ('fire', 'drone', 'rover_sifflement', 'rover_effort', 'rover_roulement', 'borne', 'jet', 'rocket', 'wind', 'lune')
def sortie(nom, x, mono=False):
    if mono: x = x.mean(1, keepdims=True)
    r = fort(x)
    g = 10 ** (NIVEAU[nom.rstrip('0123456789').rstrip('_')] / 20) / r
    x = x * g; m = np.abs(x).max()
    if m > .97: x = np.where(np.abs(x) > .6, np.sign(x) * (.6 + .37 * np.tanh((np.abs(x) - .6) / .37)), x)      # les crêtes sont arrondies, pas coupées
    ecrire(os.path.join(DEST, nom + '.wav'), x, nom in BOUCLES)
def poser(o, x, t):
    i = N(t); x = st(x)[:max(0, len(o) - i)]; o[i:i + len(x)] += x

# ------------------------------------------------------------ armes
def arme(s, grave, coup, souffle, clac, meca, queue, gras, ir=DEHORS, reel=None, fer=260, eq=TIR):
    """grave : (f0, f1, durée) du coup de poitrine ; souffle : durée ; clac : niveau de l aigu ; queue : écho"""
    n = N(s); k = j(souffle)
    o = couches(n, [(70, 220, 1.0, k * 1.25), (200, 650, 1.1, k), (600, 1900, .8, k * .55), (1800, 5500, .62 * clac, k * .28), (5000, 14000, .45 * clac, k * .14)])
    f0, f1, d = grave
    f0, f1, d = f0 * .85, f1 * .78, d * 1.35
    g = balaye(n, j(f0), j(f1), .032, j(d)) * coup * 1.15
    g += balaye(n, j(f0 * 2.1), j(f1 * 2.3), .02, d * .55) * coup * .55        # le même coup une octave plus haut : on le sent sur de petits haut-parleurs
    o += st(sat(g, 2.2)) * 2.2
    o += couches(n, [(1200, 7000, 1.5 * clac, .0035)], .2)                      # front d onde
    o += couches(n, [(34, 120, 1.0 * coup, d * 1.5, .012), (110, 330, .55 * coup, d * 1.2, .02)], .4)      # l air déplacé, juste derrière le coup
    m = metal(n, j(fer * 3), 8, .03, .001) * .5 + metal(n, j(fer), 9, .05, j(.045)) * .55 + metal(n, j(fer * 1.7), 7, .035, j(.082)) * .4
    o += st(m) * meca
    if reel is not None: o = o * .75 + allonge(reel, s) * 5.5
    o = sat(o / np.abs(o).max(), gras)
    return fini(echo(o, ir, queue), gras=1.5, eq=eq)

reel = lire(os.path.join(ICI, 'tir_ar.wav')); reel /= np.abs(reel).max()
for v in range(1, 4):
    sortie(f'pistol_{v}', arme(1.0, (210, 78, .085), 1.0, .05, 1.0, .8, .26, 2.6))
    sortie(f'smg_{v}', arme(.75, (230, 92, .06), .9, .038, 1.0, 1.0, .2, 2.6, fer=330))
    sortie(f'ar_{v}', arme(1.15, (190, 66, .095), 1.1, .055, .9, .7, .26, 2.6, reel=filtre(reel, 0, j(9000)), fer=280))
    sortie(f'mg_{v}', arme(.95, (170, 60, .11), 1.25, .06, .8, 1.2, .24, 3.0, fer=210))
    sortie(f'pump_{v}', arme(1.9, (160, 48, .19), 1.5, .12, .85, .35, .3, 3.4, VASTE, eq=(50, 33, 13, 3.5, 1)))
    sortie(f'sniper_{v}', arme(3.0, (185, 46, .21), 1.4, .10, 1.35, .5, .36, 3.4, VASTE, eq=(46, 32, 15, 5.5, 1.6)))
    sortie(f'turret_{v}', arme(1.3, (150, 52, .14), 1.4, .07, .7, 1.8, .28, 3.2, fer=170, eq=(46, 34, 16, 4, .8)))

def laser(v):
    n = N(1.0); t = T(n)
    f = 54 + 430 * np.exp(-t * j(19)) + 90 * np.exp(-t * 5); ph = np.cumsum(f) / SR
    x = scie(ph) * .5 + scie(ph * 1.013) * .5 + np.sin(2 * np.pi * ph + 2.5 * np.exp(-t * 9) * np.sin(4 * np.pi * ph * 1.41))
    o = st(filtre(x, 0, 2200) * env(n, .17)); o[:, 1] = np.roll(o[:, 1], 60)
    o += st(balaye(n, 170, 42, .035, .20)) * 2.0 + couches(n, [(45, 190, .9, .16, .006), (190, 1400, .6, .06), (1400, 6000, .3, .014)])
    return fini(echo(sat(o, 1.5), DEHORS, .30), gras=1.8, eq=(38, 36, 20, 5, 1))
for v in (1, 2, 3): sortie(f'laser_{v}', laser(v))

def charge():
    n = N(.78); t = T(n); u = t / .75
    f = 42 + 130 * u ** 2.2; ph = np.cumsum(f) / SR
    x = scie(ph) + scie(ph * 1.009) + scie(ph * .5) * .9 + np.sin(2 * np.pi * ph * 8.03) * .35 * u + np.sin(2 * np.pi * ph * 12.1) * .2 * u * u
    o = st(x) * .5; o[:, 1] = np.roll(o[:, 1], 90)
    o += couches(n, [(60, 260, .7, 9), (800, 6000, .25, 9)]) * (u ** 1.5)[:, None]
    o *= (np.clip(u, 0, 1) ** 1.6 * (1 - np.clip((t - .72) / .05, 0, 1)) * (1 + .25 * np.sin(2 * np.pi * np.cumsum(6 + 34 * u) / SR)))[:, None]
    return fini(sat(o, 1.8), gras=1.6, p=0, eq=(42, 36, 18, 3.5, .5))
sortie('beam_charge', charge())

def rayon():
    n = N(2.6); t = T(n)
    tient = np.where(t < .95, 1, np.exp(-(t - .95) / .09))
    ph = np.cumsum(58 + 3 * np.sin(2 * np.pi * 6.5 * t) + 60 * np.exp(-t * 14)) / SR
    x = sum(scie(ph * k) for k in (1, 1.007, .993, 2.004)) * .42 + np.sin(np.pi * ph * 2 * .5) * .7
    o = np.stack([filtre(x, 0, 1800), filtre(np.roll(x, 200), 0, 1800)], 1) * (tient * np.minimum(1, t / .015) * (.8 + .2 * np.sin(2 * np.pi * 29 * t)))[:, None]
    o += couches(n, [(50, 200, 1.0, 9), (900, 5000, .22, 9)]) * tient[:, None]
    o += st(balaye(n, 260, 34, .06, .42)) * 2.6 + couches(n, [(100, 600, 1.6, .16), (600, 3500, 1.2, .07), (3000, 13000, 1.1, .02)])
    return fini(echo(sat(o, 1.5), VASTE, .35), gras=2, eq=(48, 32, 16, 3.5, .8))
sortie('beam_fire', rayon())

def piece(t, f, a, d=.05, lourd=.6):          # une pièce d arme qui claque : métal + petit choc grave
    n = N(.35)
    return (metal(n, f, 9, d) + balaye(n, f * .75, f * .4, .01, .03) * lourd * 2) * a + bruit(n, 700, 4000) * env(n, .004) * a * .4
def recharge():
    o = np.zeros((N(1.05), 2))
    poser(o, piece(0, 230, .8, .06, 1.2), .03); poser(o, piece(0, 150, .6, .07, 1.2), .06)
    n = N(.2); poser(o, bruit(n, 220, 1700) * np.sin(np.pi * T(n) / .2) ** 2 * .16, .1)
    poser(o, piece(0, 118, 1.5, .09, 1.8), .30); poser(o, piece(0, 210, .6, .06), .325)
    n = N(.09); poser(o, bruit(n, 300, 2200) * np.linspace(0, 1, n) * .22, .41)
    poser(o, piece(0, 150, 1.3, .08, 1.7), .50); poser(o, piece(0, 260, .5, .05), .515)
    return fini(echo(o, SALLE, .22), gras=1.8, eq=(26, 42, 25, 6, 1))
sortie('reload', recharge())

# ------------------------------------------------------------ impacts
for v in range(1, 5):
    n = N(.75); o = st(metal(n, j(150, .25), 12, j(.15, .3), 0, .82)) * .9
    o += st(balaye(n, 210, 62, .018, .09)) * 1.7 + couches(n, [(1200, 6000, .6, .005), (140, 800, .8, .035)])
    sortie(f'hit_metal_{v}', fini(echo(sat(o, 1.6), DEHORS, .12), gras=1.6, eq=(27, 40, 25, 7, 1.2)), mono=True)
    n = N(.7); o = st(balaye(n, j(150), j(46), .025, .11)) * 2.0 + couches(n, [(50, 260, 1.2, .10), (260, 1200, .7, .04), (1200, 4500, .25, .012)])
    for _ in range(26):                       # terre et cailloux qui retombent
        m = N(.03); poser(o, bruit(m, R.uniform(300, 1200), R.uniform(1800, 6000)) * env(m, R.uniform(.002, .008)) * R.uniform(.03, .22), R.exponential(.11) + .03)
    sortie(f'hit_dirt_{v}', fini(echo(sat(o, 1.5), DEHORS, .1), gras=1.6, eq=(40, 38, 17, 4, .8)), mono=True)
n = N(.26); sortie('hitmarker', fini(st(balaye(n, 250, 92, .012, .045) * 1.6 + metal(n, 290, 5, .03, 0, .6) * .5 + bruit(n, 500, 2200) * env(n, .006) * .35), gras=1.8, eq=(22, 48, 27, 3, .3)), mono=True)
n = N(.6); sortie('bounce', fini(echo(st(metal(n, 235, 9, .09, 0, .7) + balaye(n, 170, 62, .015, .07) * 1.7 + bruit(n, 500, 3000) * env(n, .005) * .6), DEHORS, .1), gras=1.6, eq=(24, 42, 27, 6, 1)), mono=True)

def energie(s, f, dec, choc, ir, e):           # bouclier : choc sourd + champ électrique qui vibre
    n = N(s); t = T(n); ph = np.cumsum(f * (1 + .5 * np.exp(-t * 18))) / SR
    x = sum(np.sin(2 * np.pi * ph * r + 1.8 * np.exp(-t / dec) * np.sin(2 * np.pi * ph * r * .51)) / (1 + i * .5) for i, r in enumerate((1, 1.5, 2.02, 3.01, 4.53)))
    g = np.stack([x, np.roll(x, 170)], 1) * (env(n, dec, .002) * (.7 + .3 * np.sin(2 * np.pi * 43 * t)))[:, None] * .5
    g += st(balaye(n, f * .75, f * .22, .025, dec * .8)) * choc + couches(n, [(150, 700, .5 * choc, dec * .4), (1400, 6000, .22, .016), (40, 160, .7 * choc, dec * .8, .008)])
    return fini(echo(sat(g, 1.4), ir, e), gras=1.7, eq=(40, 36, 20, 3.5, .6))
for v in (1, 2, 3):
    sortie(f'shield_hit_{v}', energie(1.0, j(165), .15, 1.6, DEHORS, .18), mono=True)
    sortie(f'dome_hit_{v}', energie(1.9, j(108), .32, 2.1, DEHORS, .36))

def brise():
    n = N(3.0); o = allonge(energie(1.9, 92, .4, 2.6, DEHORS, .25), 3.0) * 1.2 + st(balaye(n, 170, 36, .08, .45)) * 1.4
    for _ in range(85):                       # éclats, des gros (graves) aux petits
        f = R.uniform(140, 420) if R.random() < .5 else R.uniform(420, 1900); m = N(.4)
        x = metal(m, f, 4, R.uniform(.03, .14)) * R.uniform(.05, .3); p = R.uniform(.2, .8)
        poser(o, np.stack([x * p, x * (1 - p)], 1), R.exponential(.28))
    return fini(echo(o, VASTE, .3), gras=1.7, eq=(44, 30, 19, 6, 1))
sortie('dome_break', brise())

def masse(f0, f1, dec, mou=.012):              # une lourde masse qui se pose : grave et mate, aucun claquement
    n = N(1.0); o = st(balaye(n, f0, f1, .05, dec, mou)) * 2.2 + st(balaye(n, f0 * 1.9, f1 * 2, .04, dec * .6, mou)) * .7
    return o + couches(n, [(45, 220, 1.3, dec * .9, mou), (220, 700, .5, dec * .45, mou), (700, 2200, .12, dec * .5, mou * 1.5)])
def mat(x, f=900): return filtre(x, 0, f, 4)           # plus rien de sec : une chute ne doit pas craquer
def mort():
    """le robot s éteint (ses moteurs ralentissent), puis la carcasse s affaisse en deux masses sourdes"""
    n = N(2.4); t = T(n)
    ph = np.cumsum(34 + 210 * np.exp(-t * 2.2)) / SR
    x = filtre(scie(ph) + scie(ph * 1.007) + .8 * np.sin(np.pi * ph), 0, 750) * env(n, .5, .012) * .7
    o = np.stack([x, np.roll(x, 130)], 1) + couches(n, [(90, 500, .8, .16, .006), (500, 1800, .25, .22, .02)])
    for d, f, a in ((.36, 120, 1.0), (.60, 88, 1.25)): poser(o, masse(f, 38, .15) * a, d)
    return mat(fini(echo(sat(o, 1.3), DEHORS, .22), gras=1.8, eq=(18, 50, 28, 3, 1)), 1500)
sortie('death', mort())

# ------------------------------------------------------------ explosions
def explosion():
    n = N(5.0); t = T(n)
    o = couches(n, [(28, 90, 1.7, .5, .004), (80, 260, 1.9, .30, .002), (240, 800, 1.3, .22), (800, 2600, .8, .10), (2500, 12000, .8, .035)], .7)
    o += st(sat(balaye(n, j(135), j(27), .085, .50), 2.5)) * 3.6 + st(sat(balaye(n, 74, 31, .2, .75, .10, .13), 2)) * 1.5 + st(sat(balaye(n, 320, 75, .05, .22), 2)) * 1.4
    o += couches(n, [(900, 8000, 2.0, .004)], .2)
    roule = np.interp(t, np.linspace(0, 5, 60), R.uniform(.35, 1, 60))          # grondement irrégulier
    o += couches(n, [(30, 160, .95, 1.5, .12), (160, 600, .34, .9, .1)], .9) * roule[:, None]
    for _ in range(120):                      # débris qui retombent
        m = N(.09); f = R.uniform(70, 700); p = R.uniform(.15, .85)
        x = (balaye(m, f, f * .5, .01, .012) + bruit(m, f, f * 5) * env(m, .008)) * R.uniform(.03, .26)
        poser(o, np.stack([x * p, x * (1 - p)], 1), .25 + R.exponential(.6))
    o = sat(o / np.abs(o).max(), 2.4)
    return fini(echo(o, VASTE, .3), gras=1.4, p=0, eq=(56, 29, 11, 3, .8))
for v in (1, 2, 3): sortie(f'explosion_{v}', explosion())

def meteore():
    n = N(1.6); t = T(n); u = np.clip(t / 1.42, 0, 1)
    o = couches(n, [(40, 160, 1.5, 9), (160, 600, 1.1, 9)], .6) * (u ** 1.6)[:, None] + couches(n, [(600, 3500, .9, 9), (3000, 9000, .3, 9)], .6) * (u ** 3)[:, None]
    ph = np.cumsum(190 - 140 * u) / SR
    o += st(filtre(scie(ph) + scie(ph * 1.02), 0, 900) * u ** 2 * .7)
    o *= ((1 + .35 * np.sin(2 * np.pi * 19 * t)) * (1 - np.clip((t - 1.42) / .16, 0, 1)))[:, None]
    return fini(sat(o, 1.3), gras=1.9, p=0, eq=None)
sortie('meteor', meteore())

# échos lointains : on n entend plus que le roulement
def loin(s, f, e, coup):
    n = N(s); o = st(balaye(n, coup, coup * .4, .05, .12, .006)) + couches(n, [(60, f, 1.2, .1, .006), (f, f * 2.5, .3, .04, .004)])
    return fini(filtre(echo(o, VASTE, e), 0, f * 2.2), gras=1.8, p=.1, eq=(45, 45, 10, 0, 0), )
for v in (1, 2, 3):
    sortie(f'loin_leger_{v}', loin(1.6, 480, .55, j(170)), mono=True)
    sortie(f'loin_lourd_{v}', loin(2.8, 330, .85, j(130)), mono=True)
sortie('loin_explosion', loin(5.0, 190, 1.3, 85))

# ------------------------------------------------------------ personnage
def gravier(o, nb, dur, a, t0=0.):
    for _ in range(nb):
        m = N(.02); f = R.uniform(500, 3500); poser(o, bruit(m, f, f * 2.5) * env(m, R.uniform(.0015, .005)) * R.uniform(.2, 1) * a, t0 + R.beta(1.3, 3) * dur)
def servo(n, f0, f1, dur, a):                  # petit moteur d articulation
    t = T(n); u = np.clip(t / dur, 0, 1); ph = np.cumsum(f0 + (f1 - f0) * u) / SR
    return (np.sin(2 * np.pi * ph) + .5 * np.sin(4 * np.pi * ph) + .3 * np.sin(2 * np.pi * ph * 3.02)) * np.sin(np.pi * u) ** 1.5 * a
for v in range(1, 7):
    n = N(.42); o = st(balaye(n, j(135, .1), j(46, .1), .026, .085)) * 2.1 + couches(n, [(55, 280, 1.1, .05), (280, 1000, .35, .018)])
    o += st(metal(n, j(125, .15), 7, .05, .004, .7)) * .30 + st(servo(n, j(120, .1), j(175, .1), .2, .07))
    gravier(o, 22, .13, .2, .006)
    sortie(f'step_{v}', fini(echo(sat(o, 1.5), SALLE, .06), gras=1.7, eq=(42, 40, 14, 3, .4)), mono=True)
# réception : les deux pieds se posent l un après l autre, les jambes amortissent (vérins), la poussière s étale
for v in (1, 2, 3):
    n = N(1.1); o = np.zeros((n, 2)); poser(o, masse(j(125), 42, .11), 0); poser(o, masse(j(100), 38, .13) * .7, j(.05, .2))
    u = np.clip(T(n) / .38, 0, 1); o += couches(n, [(350, 1600, .30, .13, .05), (1600, 4200, .09, .12, .06)]) + st(servo(n, j(210), j(95), .38, .16)) * (1 - u)[:, None]
    sortie(f'land_{v}', mat(fini(echo(sat(o, 1.4), DEHORS, .12), gras=1.7, eq=(40, 40, 16, 3.4, .6))), mono=True)
def saut():
    n = N(.8); o = couches(n, [(70, 300, 1.1, .16, .02), (300, 1600, .8, .13, .025), (1600, 7000, .35, .10, .03)]) + st(balaye(n, 52, 105, .12, .17, .012)) * 1.6
    return fini(echo(sat(o + st(servo(n, 95, 190, .28, .24)), 1.3), DEHORS, .1), gras=1.7, eq=(36, 40, 19, 4, .6))
sortie('jump', saut(), mono=True)
for v in (1, 2):
    n = N(1.0); o = st(balaye(n, 180, 46, .03, .14)) * 2.0 + st(metal(n, j(92), 11, .2, 0, .75)) * 1.1 + couches(n, [(90, 700, .9, .04), (700, 4000, .3, .01)])
    poser(o, piece(0, 140, .9, .08, 1.5), .085); sortie(f'build_{v}', fini(echo(sat(o, 1.6), DEHORS, .16), gras=1.8, eq=(42, 38, 16, 3.5, .5)), mono=True)

# bouclier projeté : une bourrasque se lève d un coup, puis un vent grave tourne 3 s et retombe ; à la fin, un dernier souffle
def vent(n, l, hurle=0.):              # l : (f1, f2, enveloppe) ; hurle : le vent qui siffle un peu, grave et mouvant
    o = np.zeros((n, 2)); t = T(n)
    for f1, f2, e in l:
        m = bruit(n, f1, f2, 2); c = bruit(n, f1, f2, 2); o += np.stack([m + .5 * c, m - .5 * c], 1) * e[:, None]
    if hurle: 
        for f in (290, 430): o += st(bruit(n, f * .94, f * 1.06, 6) * (.5 + .5 * np.sin(2 * np.pi * .7 * t + f)) ** 2 * l[1][2]) * hurle
    return o
def rafales(n, v, a):                  # la force du vent varie lentement, jamais pareil
    x = bruit(n, .2, v, 3); return np.clip(1 + a * x, .25, 2)
def monte(t, a, d): return np.where(t < a, np.sin(np.minimum(t / a, 1) * np.pi / 2) ** 2, np.exp(-np.maximum(t - a, 0) / d))
def champ_leve():
    n = N(3.4); t = T(n); fond = np.clip(t / .35, 0, 1) * np.clip((3.3 - t) / 1.3, 0, 1) ** 1.5
    o = vent(n, [(45, 190, 1.3 * monte(t, .16, .40) + .55 * fond * rafales(n, 2, .35)), (190, 650, 1.2 * monte(t, .20, .34) + .42 * fond * rafales(n, 3, .45)),
                 (650, 1900, .75 * monte(t, .24, .24) + .13 * fond * rafales(n, 4, .5)), (1900, 5200, .26 * monte(t, .26, .16) + .025 * fond)], .35)
    return fini(echo(sat(o * .5, 1.2), DEHORS, .15), gras=1.4, eq=(20, 36, 30, 12, 3))
sortie('ecran', champ_leve(), mono=True)
def champ_fini():
    n = N(1.3); t = T(n)
    o = vent(n, [(50, 220, 1.0 * monte(t, .22, .26)), (220, 700, 1.0 * monte(t, .15, .20)), (700, 2000, .55 * monte(t, .09, .13)), (2000, 5000, .15 * monte(t, .06, .08))])
    return fini(echo(sat(o * .5, 1.2), DEHORS, .15), gras=1.4, eq=(18, 34, 32, 13, 3))
sortie('ecran_fin', champ_fini(), mono=True)

# choc du rover contre un mur ou un robot : une masse qui s écrase, sourde, presque sans aigu ; le châssis gémit juste après
def choc_lourd():
    n = N(1.25)
    o = st(sat(balaye(n, j(118), j(37), .045, j(.21)), 2.4)) * 2.3 + st(balaye(n, j(205), j(70), .03, .10)) * 1.0
    o += couches(n, [(35, 140, 1.5, .17), (110, 420, 1.35, .085), (380, 1100, .5, .038)], .25)
    o += st(filtre(metal(n, j(74), 6, .20, .012, .62), 0, 520)) * .75                      # tôle épaisse qui plie
    for t0, a in ((.085, .5), (.17, .28)):                                                # la caisse retombe sur ses roues
        o += st(balaye(n, j(92), j(42), .03, .09, .002, j(t0))) * a + couches(n, [(45, 260, .7 * a, .06, .003, t0)], .2)
    return fini(echo(sat(o / np.abs(o).max(), 1.9), DEHORS, .16), gras=1.8, eq=(50, 38, 10, 1.6, .2))
for v in (1, 2, 3): sortie(f'choc_{v}', choc_lourd(), mono=True)

# mission réussie : un accord grave et ample qui se lève puis s éteint, posé sur un seul coup profond (ni sirène ni bip)
def reussite():
    n = N(6.0); t = T(n); o = np.zeros((n, 2))
    voix = [(55.0, 1.0, 0.), (82.41, .8, .1), (110.0, .75, .2), (164.81, .55, .5), (220.0, .42, .8), (277.18, .34, 1.1), (329.63, .22, 1.4)]
    for f, a, d in voix:
        e = np.clip((t - d) / 1.1, 0, 1) ** 1.6 * np.exp(-np.maximum(t - 2.7, 0) / 1.15)
        for c, k in ((0, .9975), (1, 1.0025)):
            ph = np.cumsum(f * k * (1 + .0012 * np.sin(2 * np.pi * (.21 + .03 * d) * t + c * 2 + f))) / SR
            x = sum(np.sin(2 * np.pi * h * ph + h) / h ** 1.9 for h in range(1, 6))
            o[:, c] += x * a * e
    o /= np.abs(o).max()
    o += st(sat(balaye(n, 92, 36, .07, .55), 1.6)) * .75 + couches(n, [(40, 170, .22, .5, .004), (170, 700, .07, .3, .01)])
    return fini(echo(o, VASTE, .55), gras=1.15, eq=(26, 36, 28, 8, 2))
sortie('reussite', reussite())

# porte pneumatique : l air fuse pendant la course (0,9 s), puis la masse de la porte frappe la butée
def porte():
    n = N(1.9); t = T(n); u = np.clip(t / .9, 0, 1); va = t < .9
    e = np.where(va, (.18 * np.minimum(1, t / .04) + .82 * u ** 1.5) * (1 - np.clip((t - .885) / .015, 0, 1)), 0)
    o = (couches(n, [(90, 420, .9, 99), (420, 1700, .5, 99)], .5) + couches(n, [(1700, 4200, .12, 99)], .5) * u[:, None]) * e[:, None]
    ph = np.cumsum(34 + 42 * u) / SR; o += st(filtre(scie(ph) + scie(ph * 1.01), 0, 700) * e * .7)                  # moteur et rail
    poser(o, piece(0, 130, 1.0, .08, 1.6), .0)
    c = np.zeros((N(1.0), 2)); m = len(c); c += st(balaye(m, 130, 36, .04, .2)) * 3.0 + st(metal(m, 78, 10, .2, 0, .72)) * 1.0 + couches(m, [(45, 420, 1.3, .08), (420, 2600, .4, .012)])
    poser(o, c, .9); m = N(.35); poser(o, bruit(m, 700, 2600) * env(m, .10, .02) * .16, 1.0)                             # purge d air
    return fini(echo(sat(o, 1.3), SALLE, .3), gras=1.7, p=.03, eq=(36, 38, 20, 4.5, .6))
sortie('door', porte(), mono=True)

# ------------------------------------------------------------ interface et événements : jamais de bip, que des masses, des verrous et des nappes graves
MENU = (32, 47, 18, 2.4, .2)
def coup(s, f0, f1, dec, fer, a=.4):          # un choc sourd sur une grosse tôle ; l octave au-dessus le rend audible sur de petits haut-parleurs
    n = N(s); return st(balaye(n, f0, f1, .02, dec, .002)) * 1.8 + st(balaye(n, f0 * 2, f1 * 2.1, .016, dec * .6, .002)) * .7 + st(metal(n, fer, 6, dec * 1.3, 0, .6)) * a + couches(n, [(60, 420, .6, dec * .5, .002), (420, 1500, .18, .012, .001)])
def nappe(n, notes, e):                        # accord grave, deux voix légèrement désaccordées par côté
    t = T(n); o = np.zeros((n, 2))
    for f, a in notes:
        for c in (0, 1): o[:, c] += a * filtre(scie(f * (1 + (c - .5) * .006) * t) + scie(f * (1 - (c - .5) * .004) * t), 0, 420) * .5
    return o * e[:, None]
sortie('clic', fini(echo(coup(.35, 150, 62, .035, 175, .35), SALLE, .10), gras=1.7, eq=MENU), mono=True)
def valide():
    n = N(1.7); o = np.zeros((n, 2)); t = T(n); poser(o, coup(1.2, 135, 38, .17, 88), 0); poser(o, coup(.6, 120, 50, .06, 130) * .5, .075)
    return fini(echo(sat(o, 1.3) + nappe(n, ((55, 1), (82.4, .7), (110, .5)), monte(t, .05, .30)) * .55, VASTE, .28), gras=1.6, eq=(38, 42, 17, 2.4, .2))
def refus():
    n = N(1.0); o = np.zeros((n, 2)); t = T(n)
    for d, a in ((0, 1.), (.15, 1.15)): poser(o, coup(.6, 98, 42, .08, 74, .5) * a, d); o += nappe(n, ((49, 1), (52, .9)), env(n, .07, .004, d)) * .9 * a
    return fini(echo(sat(o, 1.6), SALLE, .16), gras=1.8, eq=(36, 45, 17, 1.8, .1))
def signal():                                  # quelque chose change dans la partie : une vague grave qui enfle, avec un coup au fond
    n = N(2.2); t = T(n); o = nappe(n, ((55, 1), (73.4, .8), (110, .6), (146.8, .35)), monte(t, .16, .42)); poser(o, coup(1.2, 105, 36, .22, 70, .3) * .9, .03)
    return fini(echo(sat(o, 1.2), VASTE, .4), gras=1.5, eq=(36, 43, 19, 1.8, .1))
def battement():                               # compte à rebours : un coeur mécanique
    n = N(.9); o = np.zeros((n, 2)); poser(o, coup(.6, 112, 40, .10, 82, .3), 0); poser(o, coup(.6, 92, 37, .12, 70, .3) * .65, .17)
    return fini(echo(sat(o, 1.4), DEHORS, .14), gras=1.7, eq=(42, 42, 14, 1.8, .1))
def prise():
    """ramasser une arme : le poids de l arme tombe dans la main, le moteur du bras serre, un gros verrou se ferme"""
    n = N(1.5); o = np.zeros((n, 2)); poser(o, coup(.9, 150, 44, .13, 118, .7), 0); poser(o, piece(0, 150, .6, .08, 1.4), .018)
    m = N(.17); poser(o, st(servo(m, 62, 118, .17, .5)) + couches(m, [(120, 700, .16, 9)]) * np.hanning(m)[:, None], .10)
    poser(o, coup(1.0, 120, 38, .17, 84, .8) * 1.25, .25); poser(o, piece(0, 105, 1.0, .10, 1.7), .255)
    return fini(echo(sat(o, 1.5), DEHORS, .20), gras=1.8, eq=(40, 40, 16, 3.4, .4))
def soin():                                    # réparation : les vérins se remettent en pression, puis tout se verrouille
    n = N(1.8); t = T(n); u = np.clip(t / .75, 0, 1); ph = np.cumsum(40 + 48 * u ** 1.4) / SR; e = np.sin(np.pi * np.clip(t / .85, 0, 1)) ** 1.3
    o = st(filtre(scie(ph) + scie(ph * 1.008) + .8 * np.sin(4 * np.pi * ph), 0, 600) * e * .7) + couches(n, [(70, 400, .5, 99), (400, 1300, .10, 99)]) * e[:, None]
    poser(o, coup(1.0, 118, 38, .18, 90, .6) * 1.1, .70)
    return fini(echo(sat(o, 1.3), DEHORS, .22), gras=1.7, eq=(36, 43, 18, 2.6, .3))
for nom, g in dict(valide=valide, refus=refus, signal=signal, battement=battement, soin=soin).items(): sortie(nom, g(), mono=nom != 'valide')
for v in (1, 2, 3): sortie(f'prise_{v}', prise(), mono=True)
# station : petits propulseurs de la navette (une bouffée de gaz, sourde, entendue à travers la coque) et verrouillage au quai
def propulseur():
    n = N(1.1); t = T(n); e = np.clip(t / .03, 0, 1) * np.where(t < .24, 1, np.exp(-(t - .24) / .11))
    o = couches(n, [(45, 180, 1.2, 99), (180, 620, .9, 99), (620, 1700, .28, 99)], .4) * (e * (.8 + .2 * np.sin(2 * np.pi * 23 * t)))[:, None]
    poser(o, coup(.6, 95, 42, .06, 88, .3) * .7, 0)
    return fini(echo(sat(o, 1.3), SALLE, .3), gras=1.6, eq=(36, 42, 19, 2.4, .2))
for v in (1, 2, 3): sortie(f'propulseur_{v}', propulseur(), mono=True)
def amarrage():
    n = N(5.0); o = np.zeros((n, 2))
    for d, a, f in ((0, 1.0, 64), (.34, .8, 80), (1.15, 1.25, 52), (1.33, .7, 74)): poser(o, coup(2.6, 104, 30, .42, f, .7) * a, d); poser(o, st(metal(N(2.2), f * 1.6, 8, .5, 0, .6)) * .35 * a, d + .01)
    m = N(.8); poser(o, couches(m, [(60, 300, .6, 9), (300, 1100, .22, 9)]) * np.hanning(m)[:, None], .5)
    return fini(echo(sat(o, 1.5), VASTE, .4), gras=1.6, eq=(48, 36, 14, 1.8, .2))
sortie('amarrage', amarrage())

def sirene():
    n = N(2.4); t = T(n); o = np.zeros(n)
    for k in range(6):
        f = 98 if k % 2 == 0 else 73.4; e = np.clip((t - k * .22) / .012, 0, 1) * (1 - np.clip((t - k * .22 - .17) / .03, 0, 1))
        o += filtre(sum(scie(f * r * t) for r in (1, 1.007, .5, 1.5)), 35, 900) * e
    return fini(echo(sat(st(o), 1.4), DEHORS, .4), gras=1.8, p=.0, eq=(34, 46, 18, 2, .1))
sortie('alarm', sirene())

# ------------------------------------------------------------ boucles (périodiques : pas de raccord audible)
def lent(n, nb, a, b):                         # variation lente qui boucle
    v = R.uniform(a, b, nb); x = np.arange(n) * nb / n; i = x.astype(int); u = (1 - np.cos(np.pi * (x - i))) / 2
    return v[i % nb] * (1 - u) + v[(i + 1) % nb] * u
def fond(n, l, large=.8):
    o = np.zeros((n, 2))
    for f1, f2, a in l:
        w = large * min(1, f2 / 500); m, s = bruit(n, f1, f2), bruit(n, f1, f2); o += a * np.stack([m + w * s, m - w * s], 1)
    return o
def grains(n, nb, f, g):
    o = np.zeros((n, 2))
    for _ in range(nb):
        x, i = g(), R.integers(n); p = R.uniform(.2, .8); k = (i + np.arange(len(x))) % n; o[k, 0] += x * p; o[k, 1] += x * (1 - p)
    return o
n = N(7); o = fond(n, [(34, 140, 1.3), (140, 500, .6), (500, 1700, .13)]) * lent(n, 46, .45, 1)[:, None]
def crepite(): m = N(.03); f = R.uniform(180, 1300); return bruit(m, f, f * 2.5) * env(m, R.uniform(.003, .010), .001) * min(R.pareto(2.2), 3) * .5
sortie('fire', fini(o + grains(n, 420, 0, crepite), .8, 1.8, boucle=True))

n = N(4); t = T(n); x = sum(a * np.sin(2 * np.pi * f * t + p) for f, a, p in ((55, .8, 0), (110, 1, 1), (110.5, .7, 2), (165, .6, 3), (220, .5, 0), (330.25, .3, 1), (441, .2, 2), (662, .08, 0)))
o = np.stack([x, np.roll(x, 300)], 1) * (.75 + .25 * np.sin(2 * np.pi * 13 * t))[:, None] + fond(n, [(150, 900, .5), (900, 4000, .16)]) * (.7 + .3 * np.sin(2 * np.pi * 26 * t))[:, None]
sortie('drone', fini(o, .6, 1.7, boucle=True))

# rover électrique, trois couches (la hauteur suit la vitesse dans le jeu, voir buggy.gd)
# 1. sifflement des moteurs : à vitesse 1, 1,8 kHz ; ses sous-harmoniques lui donnent du corps, huit moteurs jamais tout à fait d accord
n = N(4); t = T(n); vib = 2 * np.pi * np.cumsum(1 + .0022 * np.sin(2 * np.pi * 5.5 * t) + .0016 * np.sin(2 * np.pi * 2.25 * t)) / SR
def chant(l, d=0): return sum(a * np.sin(f * vib + p + d * k) for k, (f, a, p) in enumerate(l))
l = ((50, .55, 0), (100, .70, 0), (100.5, .40, 2), (200, .60, 1), (300, .45, 2), (600, .55, 0), (601.25, .30, 1), (900, .20, 2), (1200, .60, 0), (1203, .35, 1), (1194, .25, 2), (1800, .10, 1), (2400, .09, 0), (2406, .05, 2))
o = np.stack([chant(l), chant(l, .7)], 1) * (.86 + .14 * np.sin(2 * np.pi * 18.75 * t))[:, None] + fond(n, [(60, 220, .20), (800, 1800, .08)])
sortie('rover_sifflement', fini(o, .7, 1.5, boucle=True))
# 2. effort : l onduleur découpe le courant, les engrenages hurlent ; on l entend surtout à l accélération et au freinage
x = sum(a * np.sin(2 * np.pi * f * t + 1.4 * np.sin(2 * np.pi * 75 * t) + p) for f, a, p in ((225, .7, 0), (450, .6, 1), (675, .5, 2), (1125, .55, 0), (1131, .35, 1), (2250, .30, 2), (2400, .22, 0), (4500, .10, 1)))
g = filtre(np.tile(scie(75 * t) + .8 * scie(75.5 * t), 2), 0, 700)[n:]
o = np.stack([x, np.roll(x, 210)], 1) * .8 + st(g) * .8 + fond(n, [(300, 1500, .22)]) * (.7 + .3 * np.sin(2 * np.pi * 37.5 * t))[:, None]
sortie('rover_effort', fini(o, .75, 1.9, boucle=True))
# 3. roulement : huit pneus dans le régolithe, la caisse gronde
def caillou(): m = N(.05); f = R.uniform(180, 1500); return bruit(m, f, f * 2.4) * env(m, R.uniform(.003, .012), .001) * R.pareto(2.4) * .5
o = fond(n, [(38, 150, 1.2), (150, 520, .7), (520, 2200, .28)]) * lent(n, 90, .55, 1)[:, None] + grains(n, 520, 0, caillou)
sortie('rover_roulement', fini(o, .8, 1.9, boucle=True))

n = N(4); t = T(n); x = sum(a * np.sin(2 * np.pi * f * t) for f, a in ((98, 1), (98.5, .8), (196, .6), (294, .35), (392.5, .25), (784, .1)))
sortie('borne', fini(np.stack([x, np.roll(x, 400)], 1) * (.7 + .3 * np.sin(2 * np.pi * 2 * t))[:, None] + fond(n, [(2000, 6000, .05)]), .5, 1.4, boucle=True))

n = N(5); o = fond(n, [(32, 130, 1.8), (130, 480, 1.1), (480, 1700, .40), (1700, 4500, .08)]) * (lent(n, 160, .65, 1) * lent(n, 22, .8, 1))[:, None]
sortie('jet', fini(o, .8, 2.0, boucle=True))

# réacteurs : grondement énorme + « crépitement » des ondes de choc (montée raide, descente lente)
n = N(9); o = fond(n, [(22, 70, 2.0), (65, 200, 1.7), (200, 700, .9), (700, 3000, .3)], .9) * (lent(n, 75, .6, 1) * lent(n, 14, .8, 1))[:, None]
def choc(): m = N(.05); t = T(m); d = R.uniform(.002, .009); return np.minimum(1, t / .0002) * np.exp(-t / d) * (1 - t / (2.2 * d)) * min(R.pareto(1.9) + .3, 5) * 1.6
sortie('rocket', fini(sat(o / 3 + grains(n, 900, 0, choc) / 3, 1.6), .92, 2.2, boucle=True))

n = N(18); o = fond(n, [(35, 120, 1.2), (110, 320, .9)]) * lent(n, 11, .35, 1)[:, None] + fond(n, [(320, 900, .35), (900, 2600, .08)]) * (lent(n, 14, .1, 1) ** 2)[:, None]
sortie('wind', fini(o, .7, 1.4, boucle=True))
# Lune : pas d air, donc pas de vent ; une nappe très grave et lointaine, presque immobile
n = N(20); t = T(n); o = np.zeros((n, 2))
for f, a in ((41.2, 1), (61.7, .8), (82.4, .6), (123.5, .4), (164.8, .22), (247, .1)):
    for c in (0, 1): q = round((f + (c - .5) * .3) * 20) / 20; o[:, c] += a * np.sin(2 * np.pi * q * t + R.random() * 6) * lent(n, 9, .3, 1)
o += fond(n, [(40, 160, .35), (160, 500, .10)]) * lent(n, 12, .3, 1)[:, None]
sortie('lune', fini(o, .7, 1.5, boucle=True))
