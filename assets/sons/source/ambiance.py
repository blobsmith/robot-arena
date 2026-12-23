# Musique des parties :  python ambiance.py      (écrit dans assets/sons, sans toucher aux autres sons)
# Deux couches de même durée, jouées ensemble et en boucle (voir scripts/musique.gd) :
#   musique_calme  : nappes graves très lentes, quelques notes lointaines ; toujours là
#   musique_combat : pouls sourd et archets graves ; monte seulement quand le joueur se bat
import os, sys, numpy as np
import outils
from outils import *
DEST = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MES = 4.0; NB = 32; n = N(MES * NB)            # 60 à la noire, 32 mesures : 128 s avant de se répéter
def hz(note):
    d = dict(C=0, D=2, E=4, F=5, G=7, A=9, B=11)[note[0]] + (-1 if 'b' in note[1:] else 0)
    return 440 * 2 ** ((d + 12 * (int(note[-1]) + 1) - 69) / 12)
def poser(o, x, t, a=1.):                      # ce qui dépasse la fin revient au début : la boucle n a pas de raccord
    x = st(x); k = (N(t) + np.arange(len(x))) % len(o); np.add.at(o, k, x * a)
def nappe(f, s, clair, att, rel):
    m = N(s + rel); t = T(m); o = np.zeros((m, 2))
    for k in range(4):
        ph = f * (1 + R.uniform(-.003, .003)) * t + .15 * np.sin(2 * np.pi * R.uniform(.08, .2) * t + k) + R.random()
        g = R.uniform(.2, .8); o += scie(ph)[:, None] * [np.sqrt(1 - g), np.sqrt(g)]
    e = np.sin(np.pi / 2 * np.clip(t / att, 0, 1)) ** 2 * np.cos(np.pi / 2 * np.clip((t - s) / rel, 0, 1)) ** 2
    return filtre(o, 0, clair, 3) * e[:, None] / 4
def lointain(f, s):                            # une note ronde, comme une cloche étouffée derrière une colline
    m = N(s); t = T(m); x = np.sin(2 * np.pi * f * t) + .35 * np.sin(4 * np.pi * f * t) * np.exp(-t / 1.0) + .12 * np.sin(6 * np.pi * f * t) * np.exp(-t / .5)
    return x * np.clip(t / .12, 0, 1) * np.exp(-t / (s / 4.5)) * np.clip((s - t) / .3, 0, 1)
def coeur(a=1.):
    m = N(1.2); return (st(balaye(m, 98, 42, .045, .22, .004)) * 1.4 + couches(m, [(55, 190, .5, .11, .006), (190, 600, .16, .04, .005)])) * a
def boucler(x, ir, a):                         # écho circulaire
    h = np.zeros((len(x), 2)); h[:len(ir)] = ir
    e = np.fft.irfft(np.fft.rfft(x, axis=0) * np.fft.rfft(h, axis=0), len(x), axis=0); return x + e * a * x.std() / e.std()
def egal(x, cible):                            # équilibre des registres, en gardant la boucle (filtre périodique)
    S = (np.abs(np.fft.rfft(x, axis=0)) ** 2).sum(1); f = np.fft.rfftfreq(len(x), 1 / SR) + 1e-3; c = np.array(cible, float) / sum(cible)
    p = np.array([S[(f >= a) & (f < b)].sum() for a, b in ((0, 120), (120, 400), (400, 2000), (2000, 3e4))]); g = np.clip(10 * np.log10(c / (p / p.sum() + 1e-9)), -12, 12)
    return np.fft.irfft(np.fft.rfft(x, axis=0) * (10 ** (np.interp(np.log2(f), np.log2([75, 220, 900, 4000]), g) / 20) / (1 + (28 / f) ** 4))[:, None], len(x), axis=0)
def ranger(nom, x, db):
    x = np.tanh(x / x.std() * .22) ; x = x * 10 ** (db / 20) / x.std()
    # rien au-dessus de 2 kHz : écrit en 14,7 kHz, le fichier est trois fois plus petit
    outils.SR = SR // 3; m = len(x) // 3; ecrire(os.path.join(DEST, nom + '.wav'), np.fft.irfft(np.fft.rfft(x, axis=0)[:m // 2 + 1], m, axis=0) / 3, True); outils.SR = SR
    S = np.abs(np.fft.rfft(x.mean(1))) ** 2; f = np.fft.rfftfreq(len(x), 1 / SR); S /= S.sum(); r = [round(20 * np.log10(x[N(k):N(k + 8)].std())) for k in range(0, int(MES * NB), 8)]
    print(nom, 'crete', round(np.abs(x).max(), 2), 'raccord', np.abs(x[0] - x[-1]).max().round(4), '| par 8 s', r, '| registres', [round(float(S[(f >= a) & (f < b)].sum()), 2) for a, b in ((0, 120), (120, 400), (400, 2000), (2000, 3e4))])

# (mesures, basse, accord) : ré mineur, sans jamais conclure
ACC = [(4, 'D2', 'A2 D3 F3'), (4, 'Bb1', 'F2 D3 A3'), (4, 'G1', 'G2 D3 Bb3'), (4, 'A1', 'E2 A2 E3'), (4, 'D2', 'A2 E3 F3'), (4, 'F1', 'F2 C3 A3'), (4, 'G1', 'D3 G3 A3'), (4, 'Bb1', 'F2 C3 D3')]
calme = np.zeros((n, 2)); combat = np.zeros((n, 2)); t0 = 0.
for d, b, acc in ACC:
    s = d * MES
    poser(calme, nappe(hz(b), s - 2, 260, 4.0, 6.0), t0, 1.0)
    for i, x in enumerate(acc.split()): poser(calme, nappe(hz(x), s - 3 - i, 520, 4.5, 6.0), t0 + i * .7, .62)
    t0 += s
for t0, x, a in ((10, 'A3', .8), (13, 'F3', .6), (27, 'D4', .6), (30, 'A3', .7), (43, 'Bb3', .7), (59, 'E3', .7), (74, 'F3', .7), (77, 'A3', .6), (90, 'C4', .7), (93, 'A3', .6), (107, 'G3', .7), (122, 'F3', .6)):
    poser(calme, lointain(hz(x), 6.0), t0, .13 * a)
t0 = 0.
for d, b, acc in ACC:
    f = hz(b); f = f * 2 if f < 70 else f
    for k in range(int(d * MES * 2)):          # huit croches par mesure : l archet insiste, le coeur bat dessous
        t1 = t0 + k * .5; p = k % 8
        if p in (0, 3, 6): poser(combat, coeur(), t1, (1.0, 0, 0, .55, 0, 0, .7)[p])
        poser(combat, nappe(f * (1.5 if p == 5 else 1), .16, 640, .02, .22), t1, (1.0, .5, .6, .8, .6, .7, .85, .5)[p] * .95)
    t0 += d * MES
ranger('musique_calme', egal(boucler(calme, VASTE, .5), (36, 45, 18, .3)), -24)
ranger('musique_combat', egal(boucler(combat, VASTE, .22), (40, 42, 17, .5)), -23)
