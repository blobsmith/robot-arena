# Sons du combat spatial (canons des chasseurs, coups au but) :  python vol.py      (écrit dans assets/sons, sans toucher aux autres sons)
import os, sys, numpy as np
from outils import *
DEST = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def j(x, p=.05): return x * R.uniform(1 - p, 1 + p)

def ranger(nom, x, db):
    x = x * 10 ** (db / 20) / fort(x); m = np.abs(x).max()
    if m > .95: x = np.where(np.abs(x) > .55, np.sign(x) * (.55 + .40 * np.tanh((np.abs(x) - .55) / .40)), x)
    ecrire(os.path.join(DEST, nom + '.wav'), x)

def canon(s, f0, f1, dec, rauque, eq):
    """gros canon à énergie : la masse d air qui part (grave), la décharge qui descend, puis un roulement"""
    n = N(s); t = T(n)
    o = st(sat(balaye(n, j(f0), j(f1), .045, j(dec), .0015), 2.6)) * 3.0                    # le coup dans la poitrine
    o += st(sat(balaye(n, j(f0 * 2.2), j(f1 * 2.1), .035, dec * .55), 2.0)) * 1.3           # une octave plus haut, pour les petits haut-parleurs
    f = f1 * 1.5 + j(520) * np.exp(-t / .038) + 90 * np.exp(-t / .16); ph = np.cumsum(f) / SR      # la décharge : un cri qui tombe très vite dans le grave
    x = scie(ph) + scie(ph * 1.011) + .8 * scie(ph * .502) + rauque * np.sin(2 * np.pi * ph + 3 * np.exp(-t * 9) * np.sin(2 * np.pi * ph * 1.41))
    z = filtre(x, 0, 1500, 3) * env(n, dec * .62, .002) * .75
    o += np.stack([z, np.roll(z, 90)], 1)
    o += couches(n, [(30, 110, 1.6, dec * 1.7, .010), (100, 340, 1.3, dec * 1.0, .004), (340, 1100, .75, dec * .42, .001), (1100, 4200, .40, .030)], .5)
    o += couches(n, [(900, 5000, 1.0, .004)], .2)                                           # l attaque, brève
    o += couches(n, [(32, 150, .55, dec * 3.4, .09), (150, 480, .20, dec * 2.4, .07)], .9)   # le roulement qui reste
    o = sat(o / np.abs(o).max(), 2.6)
    return fini(echo(o, VASTE, .26), gras=1.7, p=.06, eq=eq)
for v in (1, 2, 3):
    ranger(f'canon_vol_{v}', canon(2.0, 150, 34, .20, .8, (54, 32, 11, 2.4, .5)), -5.5)
    ranger(f'canon_rouge_{v}', canon(1.5, 175, 44, .13, 1.6, (44, 36, 16, 3.2, .5)), -8)

def coup(v):
    """un coup au but : la coque encaisse, sourde, puis la tôle gémit"""
    n = N(1.5)
    o = st(sat(balaye(n, j(125), j(33), .05, j(.20)), 2.4)) * 2.6 + couches(n, [(35, 150, 1.5, .24), (140, 520, 1.2, .11), (500, 1700, .5, .045)], .4)
    o += st(filtre(metal(n, j(88), 7, .24, .010, .65), 0, 700)) * .8
    return fini(echo(sat(o / np.abs(o).max(), 2.0), VASTE, .22), gras=1.8, eq=(52, 34, 12, 2, .3))
for v in (1, 2, 3): ranger(f'coup_vol_{v}', coup(v), -8)

def missile():
    """départ de missile : le verrou lâche, puis le moteur prend, un souffle grave qui s éloigne"""
    n = N(2.4); t = T(n)
    o = st(sat(balaye(n, 110, 38, .05, .16), 2.2)) * 1.6
    e = np.clip((t - .24) / .05, 0, 1) * np.exp(-np.clip(t - .30, 0, 9) / .62)
    b = sum(filtre(R.normal(0, 1, (n, 2)).T[i], lo, hi, 2) * g for lo, hi, g, i in ((35, 140, 5.0, 0), (120, 520, 3.2, 1), (450, 1500, 1.0, 0)))
    o += np.stack([b, np.roll(b, 130)], 1) * e[:, None] * .9
    k = np.zeros((n, 2)); d = N(.24); k[d:] = st(sat(balaye(n, 140, 30, .06, .30), 2.6))[:n - d]; o += k * 2.8
    return fini(echo(sat(o / np.abs(o).max(), 2.2), VASTE, .28), gras=1.7, eq=(54, 34, 11, 2, .4))
ranger('missile', missile(), -7)

if __name__ == '__main__':
    for nom in ('canon_vol_1', 'canon_rouge_1', 'missile', 'coup_vol_1', 'turret_1'):
        x = lire(os.path.join(DEST, nom + '.wav'))[:, 0]; S = np.abs(np.fft.rfft(x)) ** 2; fr = np.fft.rfftfreq(len(x), 1 / SR); c = np.cumsum(S) / S.sum()
        print(nom, 'moitié de l énergie sous', round(float(fr[np.searchsorted(c, .5)])), 'Hz, 90 % sous', round(float(fr[np.searchsorted(c, .9)])), 'Hz, crête', round(float(np.abs(x).max()), 2))
