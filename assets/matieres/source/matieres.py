# Fabrique les textures fines du jeu (raccordables), sans image extérieure : python matieres.py
# grain : R béton (taches fines), G métal (rayures et frottements), B pores, A inutilisé
# *_n : reliefs (convention OpenGL) ; crateres : R hauteur, G clarté du sol remué
import numpy as np, zlib, struct, os
ICI = os.path.dirname(os.path.abspath(__file__)); SORTIE = os.path.dirname(ICI)
rng = np.random.default_rng(7)

def png(nom, a):
    a = np.clip(a * 255 + .5, 0, 255).astype(np.uint8); h, w, c = a.shape
    brut = np.concatenate([np.zeros((h, 1), np.uint8), a.reshape(h, -1)], 1).tobytes()
    bloc = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    open(os.path.join(SORTIE, nom), 'wb').write(b'\x89PNG\r\n\x1a\n' + bloc(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, {3: 2, 4: 6}[c], 0, 0, 0)) + bloc(b'IDAT', zlib.compress(brut, 6)) + bloc(b'IEND', b''))

def freqs(n): f = np.fft.fftfreq(n) * n; return np.meshgrid(f, f)
def norme(x): x = x - x.mean(); return x / x.std()
def bruit(n, bas, haut, pente=1.0, ax=1.0, ay=1.0):
    """bruit raccordable entre deux tailles (en nombre de motifs par image) ; ax, ay étirent"""
    fx, fy = freqs(n); r = np.hypot(fx * ax, fy * ay) + 1e-6
    e = r ** -pente * np.exp(-(r / haut) ** 4) * (1 - np.exp(-(r / bas) ** 4)); e[0, 0] = 0
    return norme(np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * e).real)
def flou(x, s):
    fx, fy = freqs(len(x)); return np.fft.ifft2(np.fft.fft2(x) * np.exp(-2 * (np.pi * s / len(x)) ** 2 * (fx ** 2 + fy ** 2))).real
def relief(h, m):
    """h en mètres, m = mètres couverts par l image ; pente jusqu à 1 gardée sans saturer"""
    p = len(h) / m
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * .5 * p; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * .5 * p
    k = 1 / np.sqrt(gx ** 2 + gy ** 2 + 1)
    return np.stack([-gx * k, gy * k, k], 2) * .5 + .5      # ligne 0 en haut : y vers le haut = -lignes
def tampons(n, m, liste, forme):
    """pose des formes rondes raccordables ; liste de (x, y, rayon) en mètres"""
    h = np.zeros((n, n)); p = n / m
    for x, y, r, *o in liste:
        R = int(np.ceil(r * p * forme.portee)) + 1
        cx, cy = x * p, y * p; ix = np.arange(int(cx) - R, int(cx) + R + 1); iy = np.arange(int(cy) - R, int(cy) + R + 1)
        X, Y = np.meshgrid((ix - cx) / p, (iy - cy) / p)
        forme(h, np.ix_(iy % n, ix % n), X, Y, r, *o)
    return h

s = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))

# ------------------------------------------------ béton : 2,5 m par image
n, m = 2048, 2.5
def trou(h, ou, X, Y, r):
    d = np.hypot(X, Y) / r; h[ou] = np.minimum(h[ou], -r * .7 * np.clip(1 - d * d, 0, 1) ** .7)
trou.portee = 1.0
pores = tampons(n, m, [(rng.random() * m, rng.random() * m, .0015 + .008 * rng.random() ** 5) for _ in range(5200)], trou)
grain = bruit(n, 60, 700, .6); doux = bruit(n, 4, 60, 1.4)
fiss = np.abs(bruit(n, 3, 220, 1.5)); fiss = (1 - s(fiss, .0, .012)) * s(bruit(n, 1, 5, 1.0), .9, 1.5)
hb = grain * .00022 + doux * .0009 + pores - fiss * .003
png('beton_n.png', relief(hb, m))
beton = .5 + .10 * doux + .07 * grain + .09 * bruit(n, 1, 14, 1.2) - .25 * fiss

# ------------------------------------------------ métal : 1,2 m par image ; brossage léger, rayures, petits coups
mm = 1.2
brosse = bruit(n, 30, 900, .4, .06, 1.0)
ray = np.zeros((n, n)); 
for _ in range(900):
    L = int(n * (.01 + .16 * rng.random() ** 3)); a = rng.normal(0, .5) if rng.random() < .6 else rng.random() * np.pi
    x, y = rng.random(2) * n; k = np.arange(L); c = rng.normal(0, .0009)
    t = a + c * k; xs = np.round(x + np.cumsum(np.cos(t))).astype(int) % n; ys = np.round(y + np.cumsum(np.sin(t))).astype(int) % n
    f = np.sin(np.pi * (k + .5) / L) ** .5 * (.25 + .75 * rng.random() ** 2); ray[ys, xs] = np.maximum(ray[ys, xs], f)
ray = np.clip(flou(ray, .7) * 1.7, 0, 1)
coups = tampons(n, mm, [(rng.random() * mm, rng.random() * mm, .004 + .016 * rng.random() ** 3) for _ in range(70)], trou) * .10
tole = bruit(n, 2, 9, 1.2)
png('metal_n.png', relief(brosse * .000008 - ray * .00035 + coups + tole * .00025, mm))
use = np.clip(.45 + .18 * bruit(n, 2, 60, 1.1) + .10 * brosse, 0, 1)
png('grain.png', np.stack([np.clip(beton, 0, 1), np.clip(use * .75 + ray * .6, 0, 1), np.clip(-pores / .004, 0, 1)], 2))

# ------------------------------------------------ poussière lunaire : 3 m par image ; grains, mottes, gravier
m = 3.0
def motte(h, ou, X, Y, r, a, e):
    c, q = np.cos(a), np.sin(a); d = np.hypot((X * c + Y * q), (Y * c - X * q) * e) / r
    h[ou] = np.maximum(h[ou], r * .62 * np.clip(1 - d ** 2.6, 0, 1) ** .6)
motte.portee = 1.0
grav = tampons(n, m, [(rng.random() * m, rng.random() * m, .003 + .024 * rng.random() ** 6, rng.random() * 6.3, 1 + .7 * rng.random()) for _ in range(9000)], motte)
sable = bruit(n, 150, 900, .3) * .0006 + bruit(n, 14, 150, 1.0) * .0035 + bruit(n, 2, 14, 1.2) * .008
def mini(h, ou, X, Y, r):
    d = np.hypot(X, Y) / r; h[ou] += r * (.22 * np.exp(-((d - 1) / .22) ** 2) - .34 * np.clip(1 - d * d, 0, 1))
mini.portee = 1.8
trous = tampons(n, m, [(rng.random() * m, rng.random() * m, .015 + .10 * rng.random() ** 3) for _ in range(150)], mini)
hr = flou(sable + trous, 1.0) + grav
A = relief(hr, m); clair = np.clip(.5 + .09 * bruit(n, 100, 800, .3) + .12 * norme(grav) * .5 + .10 * bruit(n, 3, 60, 1.0) + trous * 3, 0, 1)
png('poussiere_n.png', A)

# ------------------------------------------------ petits cratères : 48 m par image, de 40 cm à 5 m de large
m = 48.0
def crat(h, ou, X, Y, r, age, fo):
    d = np.hypot(X, Y) / r; a = np.arctan2(Y, X)
    d = d * (1 + .05 * np.sin(3 * a + age * 9) + .035 * np.sin(5 * a + age * 31) + .02 * np.sin(11 * a + age * 5))
    fond = np.clip(d, 0, 1) ** 2 - 1
    h[ou] += r * fo * (.30 * fond * (d < 1) + .10 * np.exp(-((d - 1.04) / .16) ** 2) * (1 + .35 * np.sin(9 * a + age * 17)) + .035 * np.clip(2.1 - d, 0, 1) * (d > 1))
crat.portee = 2.1
liste = [(rng.random() * m, rng.random() * m, .2 + 2.3 * rng.random() ** 7, rng.random(), .25 + .75 * rng.random() ** 1.5) for _ in range(1500)]
hc = tampons(n, m, liste, crat)
hc = flou(hc, .8) + bruit(n, 6, 60, 1.3) * .010 + bruit(n, 60, 700, .9) * .0025
png('crateres_n.png', relief(hc, m))
def halo(h, ou, X, Y, r, age, fo):
    d = np.hypot(X, Y) / r; h[ou] += np.exp(-(d / 1.3) ** 2) * (fo > .75) * (r > .5)
halo.portee = 3.0
frais = tampons(n, m, liste, halo)
bas = flou(hc, 6) - flou(hc, 40)
png('sol.png', np.stack([clair, np.clip(.5 + frais * .22 + bruit(n, 2, 40, 1.2) * .08, 0, 1), np.clip(.5 + bas * 3.5, 0, 1)], 2))
