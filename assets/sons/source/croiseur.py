# Sons du croiseur ennemi, tous graves :  python croiseur.py      (écrit dans assets/sons, sans toucher aux autres sons)
import os, sys, numpy as np
from outils import *
DEST = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def ranger(nom, x, db, boucle=False):
    x = x * 10 ** (db / 20) / fort(x); m = np.abs(x).max()
    if m > .95: x = np.where(np.abs(x) > .55, np.sign(x) * (.55 + .40 * np.tanh((np.abs(x) - .55) / .40)), x)
    ecrire(os.path.join(DEST, nom + '.wav'), x, boucle)

def moteur():
    """grondement continu des quatre réacteurs : boucle parfaite de 6 s"""
    n = N(6); t = T(n); o = np.stack([bruit(n, 24, 95) * 1.3 + bruit(n, 90, 300) * .45 + bruit(n, 300, 900) * .08 for _ in (0, 1)], 1)
    for f, a in ((31, .8), (46.5, .55), (62, .4), (93.5, .22)):
        o += st(np.sin(2 * np.pi * round(f * 6) / 6 * t + R.random() * 6) * a * (1 + .25 * np.sin(2 * np.pi * R.integers(1, 5) / 6 * t)))
    return sat(o / np.abs(o).max(), 2.0) * .9

def eclate():
    """la grande explosion : un premier coup, un silence d air aspiré, puis la masse qui part et roule longtemps"""
    n = N(7.5); t = T(n); d = .32
    o = st(sat(balaye(n, 120, 34, .07, .22), 2.4)) * 1.8 + couches(n, [(30, 140, 1.2, .25), (140, 700, .9, .14)], .5)
    o += st(sat(balaye(n, 105, 21, .16, 1.25, .004, d), 2.8)) * 4.6 + st(sat(balaye(n, 190, 42, .12, .55, .002, d), 2.4)) * 2.0
    o += couches(n, [(22, 85, 2.6, 1.3, .01, d), (75, 260, 2.1, .75, .006, d), (240, 800, 1.1, .42, .003, d), (800, 2200, .35, .16, .002, d)], .8)
    roule = np.interp(t, np.linspace(0, 7.5, 75), R.uniform(.25, 1, 75))
    o += couches(n, [(24, 110, 1.5, 2.8, .25, d), (110, 420, .5, 1.8, .2, d)], .95) * roule[:, None]
    for k in range(5): o += st(sat(balaye(n, R.uniform(80, 120), R.uniform(26, 38), .09, .4, .003, d + .35 + k * .33 + R.uniform(0, .12)), 2.2)) * R.uniform(.5, 1.1)
    o += st(filtre(metal(n, 47, 8, 1.5, d + .1, .7), 0, 420)) * .8
    return fini(echo(sat(o / np.abs(o).max(), 2.6), VASTE, .32), gras=1.6, eq=(62, 28, 9, 1.4, .2))

def joint():
    """le vaisseau se sépare : verrous qui lâchent un à un, longue plainte du métal, courant qui gronde"""
    n = N(6.0); t = T(n); o = np.zeros((n, 2))
    for k, d in enumerate((0, .28, .52, .72, 1.05)):
        o += st(sat(balaye(n, 120 - 8 * k, 32, .05, .26, .001, d), 2.4)) * (1.6 + (k == 4) * 1.6) + st(filtre(metal(n, 72 + 9 * k, 7, .5, d, .65), 0, 600)) * .8
    f = 52 + 26 * np.exp(-((t - 2.4) / .9) ** 2) + 5 * np.sin(2 * np.pi * .7 * t); ph = np.cumsum(f) / SR
    g = filtre(sat(scie(ph) + .7 * scie(ph * 1.013) + np.sin(2 * np.pi * ph * .5), 1.6), 0, 420, 3) * np.clip((t - .9) / .6, 0, 1) * np.clip((5.4 - t) / 2.2, 0, 1)
    o += np.stack([g, np.roll(g, 160)], 1) * .8
    gr = np.interp(t, np.linspace(0, 6, 260), R.random(260) ** 4) * np.clip((4.6 - t) / 2, 0, 1)
    o += np.stack([bruit(n, 60, 520), bruit(n, 60, 520)], 1) * gr[:, None] * 1.1
    o += couches(n, [(25, 95, 1.0, 2.2, .3)], .7)
    return fini(echo(sat(o / np.abs(o).max(), 2.0), VASTE, .28), gras=1.5, eq=(56, 32, 10, 1.6, .2))

def charge():
    """la gueule se charge : un grondement qui monte pendant 1,5 s, sans jamais devenir aigu"""
    n = N(1.7); t = T(n); u = np.clip(t / 1.5, 0, 1); f = 34 + 74 * u ** 1.7; ph = np.cumsum(f) / SR
    x = filtre(sat(scie(ph) + scie(ph * 1.008) + 1.4 * np.sin(2 * np.pi * ph), 1.8), 0, 520, 2) * (1 + .5 * np.sin(2 * np.pi * np.cumsum(5 + 13 * u) / SR))
    o = np.stack([x, np.roll(x, 120)], 1) + np.stack([bruit(n, 30, 240), bruit(n, 30, 240)], 1) * .5
    o *= (u ** 1.4 * np.clip((1.62 - t) / .1, 0, 1))[:, None]
    return fini(o, gras=1.6, eq=(52, 38, 9, .8, .1))

ranger('croiseur_moteur', moteur(), -12, True); ranger('croiseur_eclate', eclate(), -4); ranger('croiseur_joint', joint(), -6); ranger('croiseur_charge', charge(), -8)
for nom in ('croiseur_moteur', 'croiseur_eclate', 'croiseur_joint', 'croiseur_charge'):
    x = lire(os.path.join(DEST, nom + '.wav'))[:, 0]; S = np.abs(np.fft.rfft(x)) ** 2; fr = np.fft.rfftfreq(len(x), 1 / SR); c = np.cumsum(S) / S.sum()
    print(nom, 'moitié sous', round(float(fr[np.searchsorted(c, .5)])), 'Hz, 90 % sous', round(float(fr[np.searchsorted(c, .9)])), 'Hz, crête', round(float(np.abs(x).max()), 2))
