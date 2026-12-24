# Rayon porteur de la navette : une masse d énergie grave qui gonfle (rayon), et son bourdonnement continu (rayon_fond, en boucle).
import os, sys, numpy as np
from outils import *
DEST = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def ranger(nom, x, db, boucle=False):
    x = x * 10 ** (db / 20) / fort(x); m = np.abs(x).max()
    if m > .95: x = x * .95 / m
    ecrire(os.path.join(DEST, nom + '.wav'), x, boucle)

def accord(n, base, t):      # accord grave et ouvert, chaque note double bat lentement ; périodique sur 8 s
    g = d = 0
    for k, a in ((1, 1.0), (1.5, .62), (2, .55), (3, .26), (4, .13)):
        f = round(base * k * 8) / 8
        g = g + a * (np.sin(2 * np.pi * f * t) + .8 * np.sin(2 * np.pi * (f + .25) * t))
        d = d + a * (np.sin(2 * np.pi * f * t + .7) + .8 * np.sin(2 * np.pi * (f + .375) * t + 1.9))
    return np.stack([g, d], 1)

n = N(8.0); t = T(n)
o = accord(n, 49, t) * (.82 + .18 * np.sin(2 * np.pi * t / 4))[:, None]
o /= fort(o)
souffle = np.stack([bruit(n, 90, 420), bruit(n, 90, 420)], 1) * (.6 + .4 * np.sin(2 * np.pi * t / 8 + 1))[:, None]
ranger('rayon_fond', fini(o + .30 * souffle, .8, 1.5, boucle=True), -13, True)

n = N(6.2); t = T(n)
mont = np.minimum(1, t / 1.1) ** 1.6 * np.exp(-np.maximum(t - 3.2, 0) / 1.0)
o = accord(n, 49, t); o = o / fort(o) * mont[:, None]
f = 41 + 58 * (1 - np.exp(-t / 2.6)); x = np.sin(2 * np.pi * np.cumsum(f) / SR)      # la charge monte, tout en restant dans le grave
o += st(sat(x, 2.2)) * (mont * .8)[:, None]
o += couches(n, [(60, 260, .9, 1.6, .9), (260, 900, .28, 1.2, .8)], .9)
o += st(sat(balaye(n, 95, 32, .09, .45, .01), 2.0)) * 1.4                                   # la prise
ranger('rayon', fini(echo(o, VASTE, .30), gras=1.4, eq=None), -8)
for nom in ('rayon', 'rayon_fond'):
    x = lire(os.path.join(DEST, nom + '.wav'))[:, 0]; S = np.abs(np.fft.rfft(x)) ** 2; fr = np.fft.rfftfreq(len(x), 1 / SR); c = np.cumsum(S) / S.sum()
    print(nom, '90 % sous', round(float(fr[np.searchsorted(c, .9)])), 'Hz')
