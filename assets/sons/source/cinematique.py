# Musique et jets de gaz de la cinématique de fin :  python cinematique.py      (écrit dans assets/sons, sans toucher aux autres sons)
# La musique suit les instants de scripts/endgame.gd et scripts/arrimage.gd : si on les change, changer aussi T_* ici.
import os, sys, numpy as np
from outils import *
DEST = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
T_ALLUMAGE, T_DECOLLE, T_ESPACE, T_STATION, T_CONTACT, T_TITRE, T_FIN = 3.0, 5.0, 17.5, 23.0, 55.0, 62.6, 68.0

def ranger(nom, x, db, boucle=False):
    x = x * 10 ** (db / 20) / fort(x, .4); m = np.abs(x).max()
    if m > .95: x = np.where(np.abs(x) > .6, np.sign(x) * (.6 + .35 * np.tanh((np.abs(x) - .6) / .35)), x)
    ecrire(os.path.join(DEST, nom + '.wav'), x, boucle)
def poser(o, x, t, a=1.):
    i = N(t); x = st(x)[:max(0, len(o) - i)]; o[i:i + len(x)] += x * a

# ------------------------------------------------------------ jets de gaz
def bande(n, l):
    o = np.zeros((n, 2))
    for f1, f2, a in l:
        m, s = bruit(n, f1, f2), bruit(n, f1, f2); w = .5 * min(1, f2 / 900); o += a * np.stack([m + w * s, m - w * s], 1)
    return o
# le souffle continu (boucle) : le jeu règle son volume sur la force du jet affiché
n = N(4); t = T(n)
trem = 1 + .10 * np.sin(2 * np.pi * 17 * t) + .07 * np.sin(2 * np.pi * 27.5 * t + 1)
o = bande(n, [(50, 170, .9), (170, 520, 1.0), (520, 1500, .50), (1500, 3200, .10)]) * trem[:, None]
ranger('jet_gaz', sat(o / np.abs(o).max(), 1.8), -15, True)
# l ouverture de la vanne : un coup sourd dans la coque, puis la pression qui part
def ouverture():
    n = N(1.3); o = np.zeros((n, 2)); j = lambda x: x * R.uniform(.93, 1.07)
    o += st(balaye(n, j(120), j(40), .02, .10, .002)) * 1.8 + st(metal(n, j(82), 6, .16, 0, .6)) * .5
    o += couches(n, [(60, 260, 1.1, .20, .012), (260, 900, .9, .15, .015), (900, 2200, .22, .08, .02)], .4)
    return fini(echo(sat(o, 1.4), SALLE, .3), gras=1.6, eq=(40, 40, 17, 2.6, .2))
for v in (1, 2, 3): ranger(f'jet_vanne_{v}', ouverture().mean(1, keepdims=True), -14)

# ------------------------------------------------------------ musique (ré mineur, éclaircie en ré majeur au contact)
n = N(T_FIN); M = np.zeros((n, 2))
def hz(note):      # 'A2', 'Bb3', 'F#3'
    d = dict(C=0, D=2, E=4, F=5, G=7, A=9, B=11)[note[0]] + (1 if '#' in note else -1 if 'b' in note[1:] else 0)
    return 440 * 2 ** ((d + 12 * (int(note[-1]) + 1) - 69) / 12)
def cordes(f, s, clair, att, rel):        # un pupitre : six archets jamais tout à fait d accord
    m = N(s + rel); t = T(m); o = np.zeros((m, 2))
    for k in range(6):
        v = 1 + R.uniform(-.0035, .0035); p = R.random()
        ph = np.cumsum(f * v * (1 + .0018 * np.sin(2 * np.pi * R.uniform(4.2, 5.4) * t + p * 6) * np.clip(t / 1.5, 0, 1))) / SR + p
        x = scie(ph); g = R.uniform(.25, .75); o += x[:, None] * [np.sqrt(1 - g), np.sqrt(g)]
    o = filtre(o, 0, clair, 3)
    e = np.sin(np.pi / 2 * np.clip(t / att, 0, 1)) ** 2 * np.cos(np.pi / 2 * np.clip((t - s) / rel, 0, 1)) ** 2
    return o * e[:, None] / 6
def basse(f, s, att, rel):
    m = N(s + rel); t = T(m); e = np.clip(t / att, 0, 1) * np.cos(np.pi / 2 * np.clip((t - s) / rel, 0, 1)) ** 2
    return sat(np.sin(2 * np.pi * f * t) + .45 * np.sin(4 * np.pi * f * t + .5) + .2 * np.sin(6 * np.pi * f * t), 1.2) * e
def tambour(a=1.):                        # grosse peau grave, dans une salle immense
    m = N(2.2); return (st(sat(balaye(m, 105, 41, .05, .38, .002), 1.5)) * 1.5 + couches(m, [(50, 200, .8, .16, .003), (200, 800, .35, .05, .002)])) * a
def cor(f, s):                            # voix chaude et lointaine pour la mélodie
    m = N(s + .9); t = T(m); ph = np.cumsum(f * (1 + .0025 * np.sin(2 * np.pi * 4.6 * t) * np.clip((t - .5) / 1, 0, 1))) / SR
    x = sum(np.sin(2 * np.pi * h * ph) * a for h, a in ((1, 1), (2, .55), (3, .30), (4, .12), (5, .05)))
    return x * np.sin(np.pi / 2 * np.clip(t / .35, 0, 1)) ** 2 * np.cos(np.pi / 2 * np.clip((t - s) / .9, 0, 1)) ** 2

# (début, basse, accord, force, clarté)
ACC = [(0.0, 'D1', 'D2 A2', .35, 300), (3.0, 'D1', 'D2 A2 D3', .55, 420),
    (5.0, 'D1', 'D2 A2 D3 F3', .80, 700), (8.1, 'Bb1', 'Bb2 D3 F3', .90, 800), (11.2, 'G1', 'G2 D3 G3 Bb3', 1.0, 900), (14.3, 'A1', 'A2 E3 A3 C#4', 1.1, 1000),
    (17.5, 'D1', 'D2 A2 F3 A3 D4', .95, 800), (20.4, 'Bb1', 'Bb2 F3 A3 D4', .75, 700),
    (23.0, 'F1', 'F2 C3 F3 A3 C4', 1.0, 950), (26.0, 'C2', 'C3 G3 E3 C4', .95, 900), (29.0, 'G1', 'G2 D3 Bb3 D4', .90, 850), (32.0, 'Bb1', 'Bb2 F3 A3 C4', .75, 750),
    (35.0, 'D1', 'D2 A2 E3 F3', .55, 520), (39.0, 'Bb1', 'Bb2 F3 A3', .55, 520), (43.0, 'G1', 'G2 D3 A3 Bb3', .60, 580), (47.0, 'Bb1', 'Bb2 F3 C4 D4', .72, 680), (51.0, 'A1', 'A2 E3 A3 D4', .85, 780), (53.2, 'A1', 'A2 E3 A3 C#4', .95, 860),
    (T_CONTACT, 'D1', 'D2 A2 D3 F#3 A3', 1.15, 950), (58.6, 'G1', 'G2 D3 G3 B3 D4', 1.0, 900), (T_TITRE, 'D1', 'D2 A2 D3 F#3 A3 D4', 1.1, 900)]
for i, (t0, b, acc, a, clair) in enumerate(ACC):
    s = (ACC[i + 1][0] if i + 1 < len(ACC) else T_FIN - 3.6) - t0; att = .9 if t0 not in (T_CONTACT, T_TITRE) else .35
    if i == 0: att = 2.0
    rel = 1.6 if i + 1 < len(ACC) else 3.4
    poser(M, basse(hz(b) * (2 if hz(b) < 40 else 1), s, .4, rel), t0, .55 * a)
    for note in acc.split(): poser(M, cordes(hz(note), s, clair, att, rel), t0, .95 * a)
# compte à rebours : un coeur, une fois par seconde
for k in range(5): poser(M, tambour(), k, .28 + .10 * k)
# décollage : archets graves qui martèlent, tambours de plus en plus serrés
pas = 3.1 / 8
for k in range(int((T_ESPACE - T_DECOLLE) / pas)):
    t0 = T_DECOLLE + k * pas; g = (t0 - T_DECOLLE) / (T_ESPACE - T_DECOLLE); c = [x for x in ACC if x[0] <= t0 + .01][-1][1]
    f = hz(c); f = f * 2 if f < 70 else f
    m = N(.34); poser(M, cordes(f * (1.5 if k % 8 in (3, 6) else 1), .12, 620 + 500 * g, .012, .2), t0, (.7 + .7 * g) * (1.25 if k % 4 == 0 else .85))
    if k % 4 == 0 or (g > .5 and k % 4 == 3): poser(M, tambour(), t0, (.55 + .45 * g) * (1 if k % 4 == 0 else .55))
for t0, a in ((T_ESPACE, 1.0), (T_STATION, .8), (T_CONTACT, 1.15), (T_TITRE, .9)): poser(M, tambour(), t0, a)
# approche du quai : le pouls revient, lent, puis se rapproche
t0 = 35.0
while t0 < T_CONTACT - 1.0: poser(M, tambour(), t0, .16 + .22 * (t0 - 35) / 20); t0 += 2.0 if t0 < 47 else 1.0
# mélodie
for t0, note, s, a in ((23.4, 'A3', 1.9, .8), (25.3, 'C4', .7, .8), (26.0, 'G3', 2.8, .85), (29.0, 'Bb3', 1.9, .8), (30.9, 'A3', 1.0, .75), (32.0, 'F3', 2.8, .75),
        (39.2, 'D3', 1.8, .5), (41.0, 'F3', 1.8, .5), (43.0, 'G3', 1.8, .55), (45.0, 'A3', 1.8, .55), (47.0, 'Bb3', 2.0, .6), (49.0, 'C4', 1.9, .65), (51.0, 'D4', 2.1, .7), (53.2, 'C#4', 1.7, .75),
        (T_CONTACT, 'D4', 2.4, .95), (57.5, 'A3', 1.0, .85), (58.6, 'B3', 2.0, .9), (60.7, 'G3', 1.8, .85), (T_TITRE, 'A3', 3.0, .8)):
    poser(M, cor(hz(note), s), t0, .24 * a)
M = M / np.abs(M).max()
M = echo(M, VASTE, .38)
M = filtre(M, 28, 5200, 2)
for _ in range(2): M = equilibre(M, (40, 37, 20, 2.6, .2))       # assez de corps pour s entendre sur un petit haut-parleur
M = sat(M / np.abs(M).max(), 1.35)
M[-N(3.0):] *= np.cos(np.pi / 2 * np.linspace(0, 1, N(3.0)))[:, None] ** 2
ranger('musique_fin', M, -14)

if __name__ == '__main__':
    e = [round(20 * np.log10(np.sqrt((M[N(k):N(k + 4)] ** 2).mean()) + 1e-6)) for k in range(0, 68, 4)]
    S = np.abs(np.fft.rfft(M.mean(1))) ** 2; fr = np.fft.rfftfreq(len(M), 1 / SR); S /= S.sum()
    print('musique, niveau par 4 s', e, '| parts <120, 120-400, 400-2000, >2000 :', [round(float(S[(fr >= a) & (fr < b)].sum()), 3) for a, b in ((0, 120), (120, 400), (400, 2000), (2000, 3e4))])
