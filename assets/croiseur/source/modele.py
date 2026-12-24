# Le croiseur RAVAGER, 250 m, en deux modules qui s emboîtent. Tout est relevé sur la planche agrandie 3,4 fois :
#   u = abscisse des vues de profil et de dessus (le joint est à 1027), h = demi-largeur en points, 1 point = E mètres.
# Repère du jeu : nez vers -Z, dessus +Y, joint des modules en Z = 0. On ne dessine que le côté droit (x > 0), l autre est reflété.
import numpy as np
from outils import *
E = 250 / 1905.0
Z = lambda u: (u - 1027) * E
X = lambda h: h * E
COQUE, MECA, LAMPE, ACIER, NOIR, FENETRE, SOL, ROUGE, FEU = range(9)
NOMS = ['coque', 'meca', 'lampe', 'acier', 'noir', 'fenetre', 'sol', 'rouge', 'feu']
rg = np.random.default_rng(5)
pieces = []
groupe = 'avant'
def ajoute(p, sym=True, g=None):
    p.groupe = g or groupe; p.sym = sym; pieces.append(p); return p
def I(u, l): return float(np.interp(u, [a for a, _ in l], [b for _, b in l]))
def boite(x0, x1, y0, y1, z0, z1, mat=COQUE, bis=.12, sym=True, g=None, eff=0, ax='y'):      # eff : le côté « haut » est rétréci d autant
    e = eff; V = []
    for z in (z0, z1):
        for (x, y) in ((x0, y0), (x1, y0), (x1, y1), (x0, y1)): V.append([x, y, z])
    V = A(V, float); c = V.mean(0)
    if e:
        k = {'y': V[:, 1] == max(y0, y1), '-y': V[:, 1] == min(y0, y1), 'x': V[:, 0] == max(x0, x1)}[ax]
        for i in range(3):
            if i == {'y': 1, '-y': 1, 'x': 0}[ax]: continue
            V[k, i] -= np.sign(V[k, i] - c[i]) * e
    return ajoute(Piece(list(V), [[0, 1, 2, 3], [7, 6, 5, 4], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]], mat=mat, bis=bis), sym, g)
def pose(p, o, n, avant=(0, 0, -1)):      # pièce dessinée debout sur le plan y = 0 -> posée en o, dessus vers n
    n = unit(A(n, float)); f = A(avant, float); f = unit(f - n * (f @ n)); s = np.cross(f, n)
    p.V = [A(o, float) + s * v[0] + n * v[1] - f * v[2] for v in p.V]
    if hasattr(p, 'axe'): p.axe = tuple(A(o, float) * w + s * q[0] + n * q[1] - f * q[2] for q, w in zip(p.axe, (1, 0)))
    return p
_tour = tour
def tour(a, b, prof, n=24, **k):
    p = _tour(a, b, prof, n, **k); p.axe = (A(a, float), unit(A(b, float) - A(a, float))); p.ray = max(r for r, _ in prof); return p
def cyl(a, b, r, n=14, **k): return tour(a, b, [(r * .9, 0), (r, .03), (r, .97), (r * .9, 1)], n, **k)

# ---------------- lignes relevées
XO = [(15, 36), (60, 48), (290, 100), (490, 130), (504, 112), (604, 132), (618, 147), (835, 183), (1027, 181), (1080, 183), (1100, 167), (1330, 167)]
XR = [(15, 33.5), (290, 52), (500, 62), (640, 80), (835, 86), (1330, 86)]
XI = [(15, 31), (500, 31), (512, 50), (640, 52), (662, 66), (1330, 66)]
HR = [(15, 6.1), (60, 7.0), (290, 10.0), (500, 11.4), (680, 12.0), (835, 12.4), (1330, 12.8)]
HI = [(15, 5.9), (290, 7.2), (500, 8.4), (650, 10.8), (1330, 11.4)]
LI = [(15, 5.4), (290, 4.4), (490, 3.7), (504, 5.9), (604, 5.9), (618, 3.5), (1058, 3.5), (1084, 5.8), (1330, 5.8)]      # dessous de la lèvre
TR = [(15, 4.1), (300, 4.3), (500, 6.0), (620, 10.6), (1400, 11.0)]                       # demi-largeur du couloir sous le ventre
BR = [(15, 6.0), (60, 6.8), (290, 9.8), (500, 11.8), (680, 14.0), (1330, 14.4)]           # bas de la coque
PLAF = -4.6

def coque_haute(us):
    R = []
    for u in us:
        z = Z(u); xo, xr, xi = X(I(u, XO)), X(I(u, XR)), X(I(u, XI)); l = I(u, LI); hr = I(u, HR); hi = I(u, HI); g = min(1.3, .16 * (xo - xi)); m = .55 if u > 100 else .2
        R.append([(xi, l, z), (xi, hi, z), (xr, hr, z), (xo - g, l + m + g * .55 + .25, z), (xo, l + m, z), (xo, l, z), (xo - g, l - (.25 if u > 100 else 0), z)])
    return loft([[A(p) for p in r] for r in R], mat=COQUE, bis=.16)
def coque_basse(us):
    R = []
    for u in us:
        z = Z(u); xo = X(I(u, XO)); xi = I(u, TR); l = -I(u, LI) - (.7 if u > 1070 else 0); b = -I(u, BR); w = xo - xi; g = min(1.3, .16 * w); m = .55 if u > 100 else .2
        R.append([(xi, l, z), (xi, b + min(1.6, .3 * (l - b)), z), (xi + min(2.4, w * .22), b, z), (xo - g, l - m - g * .55 - .25, z), (xo, l - m, z), (xo, l, z), (xo - g, l + (.25 if u > 100 else 0), z)])
    return loft([[A(p) for p in r] for r in R], mat=COQUE, bis=.16)
def pente_haute(u, k):      # point et normale sur le grand pan supérieur, k = 0 à l arête, 1 à la lèvre
    a = A([X(I(u, XR)), I(u, HR), Z(u)]); b = A([X(I(u, XO)) - 1.3, I(u, LI) + 1.4, Z(u)]); d = unit(b - a); return a + (b - a) * k, unit(A([-d[1], d[0], 0]))
def pente_basse(u, k):
    xo = X(I(u, XO)); xi = I(u, TR); w = xo - xi; a = A([xi + min(2.4, w * .22), -I(u, BR), Z(u)]); b = A([xo - 1.3, -I(u, LI) - 1.4 - (.7 if u > 1070 else 0), Z(u)]); d = unit(b - a); return a + (b - a) * k, unit(A([d[1], -d[0], 0]))

# ---------------- petites pièces techniques
def fouillis(o, a, b, n, dens, haut=(.25, 1.1), t=(.6, 2.6), sym=True, lampes=0., g=None, mats=(MECA, MECA, MECA, ACIER, COQUE)):
    """boîtiers, capots et tuyaux posés au hasard sur le rectangle o + a*s + b*t, vers n"""
    o, a, b, n = (A(v, float) for v in (o, a, b, n)); la, lb = np.linalg.norm(a), np.linalg.norm(b); ua, ub = a / la, b / lb; pris = []
    for _ in range(int(la * lb * dens)):
        w, h = rg.uniform(*t), rg.uniform(t[0], t[1] * .7)
        if rg.random() < .35: w *= 2.0
        w = min(w, la * .9); h = min(h, lb * .8); s, q = rg.uniform(w / 2, la - w / 2), rg.uniform(h / 2, lb - h / 2)
        if any(abs(s - s2) < (w + w2) / 2 + .10 and abs(q - q2) < (h + h2) / 2 + .10 for s2, q2, w2, h2 in pris): continue
        pris.append((s, q, w, h)); e = rg.uniform(*haut); c = o + ua * s + ub * q; k = min(w, h) * rg.uniform(0, .22)
        V = [c + ua * sa * w / 2 + ub * sb * h / 2 - n * .1 for sa, sb in ((-1, -1), (1, -1), (1, 1), (-1, 1))] + [c + ua * sa * (w / 2 - k) + ub * sb * (h / 2 - k) + n * e for sa, sb in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        p = ajoute(Piece(V, [[3, 2, 1, 0], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], mat=int(rg.choice(mats)), bis=.05), sym, g); j = p.face(c + n * e, n)
        if min(w, h) > .9 and rg.random() < .75: p.creuse(j, .16, .10 if rg.random() < .7 else -.10, FENETRE if rg.random() < lampes else (NOIR if rg.random() < .4 else None))
def tuyaux(o, a, b, n, nb, r=(.10, .24), sym=True, g=None):      # nappes de tuyaux qui courent dans le sens de a
    o, a, b, n = (A(v, float) for v in (o, a, b, n))
    for _ in range(nb):
        q = rg.uniform(.05, .95); r_ = rg.uniform(*r); s0 = rg.uniform(0, .5); s1 = min(1, s0 + rg.uniform(.25, .7)); c = o + b * q + n * (r_ + .15); saut = b * rg.uniform(-.12, .12); m = (s0 + s1) / 2; d = .6 / np.linalg.norm(a)
        P_ = [c + a * s0 - n * .4, c + a * s0, c + a * (m - d), c + a * (m + d) + saut, c + a * s1 + saut, c + a * s1 + saut - n * .4]
        ajoute(tuyau(P_, r_, 7, mat=ACIER if rg.random() < .5 else MECA), sym, g)
def barres(o, a, b, n, nb, ep=.35, prof=.5, mat=MECA, sym=True, g=None):      # lames parallèles (ouïes), réparties le long de b
    o, a, b, n = (A(v, float) for v in (o, a, b, n)); ub = unit(b)
    for i in range(nb):
        c = o + b * (i + .5) / nb; V = [c - ub * ep / 2, c + a - ub * ep / 2, c + a + ub * ep / 2, c + ub * ep / 2]
        ajoute(Piece(V + [v + n * prof for v in V], [[3, 2, 1, 0], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], mat=mat, bis=.05), sym, g)
def lampes(o, a, n, nb, l=.5, h=.3, mat=FENETRE, sym=True, g=None, up=None):      # rangée de petites fenêtres
    o, a, n = (A(v, float) for v in (o, a, n)); ua = unit(a); ub = np.cross(n, ua)
    for i in range(nb):
        if rg.random() < .15 and nb > 3: continue
        c = o + a * (i + .5) / nb; V = [c + ua * s * l / 2 + ub * t * h / 2 - n * .1 for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        ajoute(Piece(V + [v + n * .2 for v in V], [[3, 2, 1, 0], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], mat=mat, bis=.02), sym, g)
def dalle(P_, n, ep, mat=COQUE, bis=.08, sym=True, g=None):      # plaque polygonale posée, bords biseautés
    P_ = [A(p, float) for p in P_]; n = A(n, float); m = len(P_); c = sum(P_) / m; Q = [p + n * ep - unit(p - c) * ep * .7 for p in P_]; B_ = [p - n * .15 for p in P_]
    return ajoute(Piece(B_ + Q, [list(range(m))[::-1], list(range(m, 2 * m))] + [[i, (i + 1) % m, (i + 1) % m + m, i + m] for i in range(m)], mat=mat, bis=bis), sym, g)

# =====================================================================  MODULE AVANT
groupe = 'avant'
fin_av = 1025.6
ajoute(coque_haute([15, 60, 290, 490, 504, 604, 618, 640, 662, 835, fin_av]))
ajoute(coque_basse([15, 60, 290, 490, 504, 604, 618, 680, 835, fin_av]))
# crocs de la mâchoire
for i in range(8):
    u = 118 + i * 15.5; xi = X(I(u, XI)); t = 1.0 - .05 * abs(i - 4)
    for s, y, x in ((-1, I(u, LI) + .2, xi + .5), (1, -I(u, LI) - .2, I(u, TR) + .4)):
        ajoute(pointe([(x, y, Z(u)), (x - .5, y + s * 1.1 * t, Z(u) - .1), (x - 1.0, y + s * 2.3 * t, Z(u) - .75)], .42, .30, 6, (0, 0, 1), mat=ACIER, bis=.03))
# cœur : la poutre centrale (pont de tourelles dessus, plafond du couloir dessous)
def coeur(us, pont, larg, plaf=PLAF):
    R = []
    for u in us:
        z = Z(u); w = I(u, larg); y = I(u, pont); p = plaf if np.isscalar(plaf) else I(u, plaf)
        R.append([A(q) for q in ((-w, p, z), (w, p, z), (w, y - .6, z), (w - .6, y, z), (-w + .6, y, z), (-w, y - .6, z))])
    return loft(R, mat=COQUE, bis=.12)
PONT = [(236, 3.4), (292, 5.8), (500, 6.6), (510, 7.8), (640, 8.2), (662, 11.2), (1330, 11.6)]
LARG = [(236, 4.2), (500, 5.0), (512, 7.0), (662, 9.2), (1330, 9.6)]
ajoute(coeur([244, 292, 500, 510, 640, 662, 1025], PONT, LARG), False)
# la bouche : un fond creusé, avec des lames verticales et un œil sombre
boite(0, 3.9, -4.4, 3.2, Z(236), Z(250), COQUE, .2, False).V = [A(v) for v in [[-3.9, -4.4, Z(236)], [3.9, -4.4, Z(236)], [3.6, 3.2, Z(240)], [-3.6, 3.2, Z(240)], [-3.9, -4.4, Z(252)], [3.9, -4.4, Z(252)], [3.6, 3.2, Z(252)], [-3.6, 3.2, Z(252)]]]
pieces[-1].creuse(pieces[-1].face(A([0, 0, Z(236)]), (0, 0, -1)), .8, .9, NOIR); barres((-2.9, -3.4, Z(238)), (5.8, 0, 0), (0, 6, 0), (0, 0, -1), 6, .3, .5, ACIER, False)
# flancs : entre les deux lèvres, une paroi en retrait couverte de mécanique
def flanc(us, ret, prof=2.6):
    R = []
    for u in us:
        z = Z(u); xo = X(I(u, XO)) - ret; l = I(u, LI) + .3; xi = max(I(u, TR) + .3, 1.) if xo - I(u, TR) > 1.5 else xo - 1.2
        R.append([A(q) for q in ((xi, -l, z), (xo, -l, z), (xo, l, z), (xi, l, z))])
    return loft(R, mat=MECA, bis=.08)
ajoute(flanc([238, 300, 490, 504, 604, 618, 835, 1019], 2.0))
for u0, u1, d, nl in ((250, 330, .5, 0), (335, 495, .55, .03), (506, 602, .6, .10), (622, 700, .6, .03), (705, 780, .55, .05), (785, 850, .5, .04)):
    x0, x1 = X(I(u0, XO)) - 2.0, X(I(u1, XO)) - 2.0; l = min(I(u0 + 3, LI), I(u1 - 3, LI)) - .15; n = unit(A([Z(u1) - Z(u0), 0, x0 - x1])); o = A([x0, -l, Z(u0)]); a = A([x1 - x0, 0, Z(u1) - Z(u0)]); b = A([0, 2 * l, 0])
    fouillis(o, a, b, n, d, (.25, 1.25), (.6, 2.4), lampes=nl); tuyaux(o, a, b, n, 6, (.12, .30))
    for k in (.02, .98): c = o + a * k; boite(c[0] - .8, c[0] + 1.35, -l - .1, l + .1, c[2] - .55, c[2] + .55, COQUE, .12)
for y in (-4.6, 4.6): lampes((X(I(512, XO)) - 1.6, y, Z(512)), (X(I(596, XO)) - X(I(512, XO)), 0, Z(596) - Z(512)), (1, 0, 0), 11, .55, .55)
lampes((X(I(512, XO)) - 1.5, 3.6, Z(512)), (X(I(596, XO)) - X(I(512, XO)), 0, Z(596) - Z(512)), (1, 0, 0), 9, .4, .3)
c_ = A([X(I(558, XO)) - 1.2, 0, Z(558)]); ajoute(cyl(c_ - A([1, 0, 0]), c_ + A([.5, 0, 0]), .95, 18, mat=ACIER)); ajoute(cyl(c_, c_ + A([.65, 0, 0]), .60, 18, mat=FENETRE))
for u in (672, 806): lampes((X(I(u, XO)) - .75, 0, Z(u) - .9), (0, 0, 1.8), (1, 0, 0), 2, .55, 1.1)
# pont : trappes, conduits, rebords entre les deux coques
fouillis((-3.4, 6.0, Z(300)), (6.8, 0, 0), (0, .6, Z(495) - Z(300)), (0, 1, 0), .20, (.2, .8), (1.0, 3.2), False)
fouillis((-6.4, 8.0, Z(515)), (12.8, 0, 0), (0, .2, Z(640) - Z(515)), (0, 1, 0), .16, (.2, .8), (1.0, 3.4), False)
dalle([(-1.5, 6.1, Z(350)), (1.5, 6.1, Z(350)), (1.5, 6.4, Z(400)), (-1.5, 6.4, Z(400))], (0, 1, 0), .6, COQUE, sym=False); pieces[-1].creuse(1, .5, .25, NOIR)
for u0, u1 in ((800, 880), (1000, 1019)): fouillis((-8.4, 11.3, Z(u0)), (16.8, 0, 0), (0, .05, Z(u1) - Z(u0)), (0, 1, 0), .13, (.2, .7), (1.0, 3.0), False)
fouillis((8.9 * .35, 11.3, Z(664)), (5.4, 0, 0), (0, .05, Z(676) - Z(664)), (0, 1, 0), .2, (.2, .5), (.6, 1.4))
# couloir sous le ventre : nervures, tuyaux et lampes rouges qui guident le pilote
def couloir(us, sym=True):
    for a_, b_ in zip(us, us[1:]):
        w = min(I(a_, TR), I(b_, TR)); boite(-w - .3, w + .3, PLAF - .9, PLAF + .2, Z(a_) - .45, Z(a_) + .45, COQUE, .12, False)
        for s in (1,): boite(w - .75, w + .4, -11.5 if a_ > 640 else PLAF - 3, PLAF, Z(a_) - .45, Z(a_) + .45, COQUE, .12)
        fouillis((-w + .8, PLAF, Z(a_) + .7), (2 * w - 1.6, 0, 0), (0, 0, Z(b_) - Z(a_) - 1.4), (0, -1, 0), .16, (.2, .75), (.8, 2.6), False)
        o = A([I(a_ + 6, TR), -11.0 if a_ > 640 else PLAF - 3.0, Z(a_) + .7]); fouillis(o, (I(b_, TR) - I(a_ + 6, TR), 0, Z(b_) - Z(a_) - 1.4), (0, 5.8 if a_ > 640 else 2.6, 0), (-1, 0, 0), .28, (.15, .55), (.6, 2.2)); tuyaux((I(a_, TR), -10.5 if a_ > 640 else PLAF - 2.8, Z(a_)), (0, 0, Z(b_) - Z(a_)), (0, 5 if a_ > 640 else 2, 0), (-1, 0, 0), 2)
        if a_ > 600: lampes((w - .72, -7.6, Z(a_) - .35), (0, 0, .7), (-1, 0, 0), 1, .45, 2.6, LAMPE)
couloir([300, 365, 430, 495, 560, 625, 690, 755, 820, 885, 950, 1015])
# lignes de détail sur les grands pans : dalles, capots, petites tourelles anti-missiles
def garnit(us, pente, dens, kk=(.15, .88)):
    for u in us:
        for _ in range(dens):
            k = rg.uniform(*kk); uu = u + rg.uniform(-14, 14); p, n = pente(uu, k); f = unit(pente(uu + 5, k)[0] - p); s = np.cross(n, f); w, l = rg.uniform(.6, 1.6), rg.uniform(.9, 3.0)
            if abs(f[2]) < .97: continue      # à cheval sur un décrochement de la coque : la plaque serait de travers
            dalle([p + s * a_ * w + f * b_ * l for a_, b_ in ((-1, -1), (1, -1), (1, 1), (-1, 1))], n, rg.uniform(.12, .28), COQUE if rg.random() < .7 else MECA, .05)
            if rg.random() < .5: pieces[-1].creuse(1, .3, .12, NOIR if rg.random() < .35 else None)
garnit([330, 420, 545, 600, 660, 720, 780, 820], pente_haute, 2); garnit([330, 420, 560, 640, 820, 1000], pente_basse, 2)
def lisse_(us, pente, k, w=.28, ep=.35, mat=MECA):      # longue baguette rapportée
    q = [pente(u, k) for u in us]; ajoute(loft([[p + n * (-.1) + A([0, 0, 0]) - np.cross(n, (0, 0, 1)) * w, p - .1 * n + np.cross(n, (0, 0, 1)) * w, p + n * ep + np.cross(n, (0, 0, 1)) * w * .6, p + n * ep - np.cross(n, (0, 0, 1)) * w * .6] for p, n in q], mat=mat, bis=.04))
lisse_([640, 835], pente_haute, .06); lisse_([300, 480], pente_haute, .05)
for u in (322, 505, 520, 535, 550, 565, 580, 595, 690):      # nœuds techniques sur l arête des lèvres
    for s in (1, -1):
        x, y = X(I(u, XO)), s * (I(u, LI) + .45); boite(x - .9, x + .45, y - .35, y + .45, Z(u) - rg.uniform(.6, 1.3), Z(u) + rg.uniform(.6, 1.2), MECA if u > 330 else COQUE, .07); boite(x - .6, x + .8, y - .15, y + .2, Z(u) - .3, Z(u) + .3, ACIER, .04)
# --- face arrière du module avant : tampon d accouplement, verrous, petits propulseurs
JY = 2.75
zf = Z(fin_av)
def anneau(c, r0, r1, z0, z1, mat, g=None, sym=False, n=40): return ajoute(tour(c + A([0, 0, z0]), c + A([0, 0, z1]), [(r0, 0), (r0, .5), (r0, 1), (r1, 1), (r1, .5), (r1, 0)], n, mat=mat), sym, g)
def bague(c, ri, re, z0, z1, mat=ACIER, n=40, sym=False, ch=.12):      # bague pleine percée d un trou, chanfreinée
    q = np.arange(n) / n * 2 * np.pi; o = np.stack([np.cos(q), np.sin(q)], 1); R = []
    for r, z in ((ri, z0 + ch), (ri + ch, z0), (re - ch, z0), (re, z0 + ch), (re, z1 - ch), (re - ch, z1), (ri + ch, z1), (ri, z1 - ch)): R.append([A([c[0] + a * r, c[1] + b * r, z]) for a, b in o])
    m = len(R); V = [v for r in R for v in r]; F = [[i * n + j, i * n + (j + 1) % n, ((i + 1) % m) * n + (j + 1) % n, ((i + 1) % m) * n + j] for i in range(m) for j in range(n)]
    p = Piece(V, F, mat=mat, bis=0, lisse=True); p.axe = (A([c[0], c[1], 0.]), A([0, 0, 1.])); p.ray = re; return ajoute(p, sym)
cj = (0, JY)
bague(cj, 4.9, 6.1, zf - 1.2, zf + 3.2); bague(cj, 5.0, 6.7, zf - 1.2, zf + .35, COQUE); bague(cj, 3.0, 4.4, zf - .8, zf + 2.2, MECA)
ajoute(tour((0, JY, zf - 1), (0, JY, zf + 1.6), [(4.9, 0), (4.6, .55), (3.2, .75), (2.6, 1.0)], 36, mat=FEU), False)
ajoute(tour((0, JY, zf - 1), (0, JY, zf + 2.4), [(2.4, 0), (2.4, .7), (1.6, .9), (.4, 1.0)], 24, mat=ACIER), False)
for q in np.arange(12) / 12 * 2 * np.pi + .26:
    c = A([np.cos(q), np.sin(q), 0]); p = Piece([], [], mat=MECA) if False else boite(-.45, .45, 0, .75, -1.3, 1.3, MECA, .08, False); pose(p, A([0, JY, zf + 1.8]) + c * 6.0, c)
dalle([(-9.0, -4.2, zf - .5), (9.0, -4.2, zf - .5), (9.0, 10.6, zf - .5), (-9.0, 10.6, zf - .5)], (0, 0, 1), .35, MECA, sym=False)
for p_, r in (((15.2, 6.1), 1.9), ((16.8, -8.2), 2.3)):      # propulseurs du module avant, cachés tant que le vaisseau est entier
    c = A([p_[0], p_[1], zf]); bague((c[0], c[1]), r * .78, r, zf - .5, zf + 1.1, ACIER, 28, True); bague((c[0], c[1]), r * 1.0, r * 1.25, zf - .5, zf + .35, COQUE, 28, True); ajoute(tour(c - A([0, 0, .5]), c + A([0, 0, .55]), [(r * .82, 0), (r * .82, .3), (r * .5, .7), (r * .1, .75)], 24, mat=FEU))
for x, y in ((9.9, 9.4), (20.0, 5.2), (13.5, -12.0), (20.5, -5.6), (10.0, 5.0), (12.2, -5.6)): ajoute(cyl((x, y, zf - .5), (x, y, zf + .55), .65, 12, mat=ACIER)); ajoute(cyl((x, y, zf - .5), (x, y, zf + .3), 1.0, 6, mat=MECA))
boite(18.6, 20.0, -2.4, 2.4, zf - 2.2, zf + .1, COQUE, .12); lampes((20.05 - .1, -1.8, zf - 1.1), (0, 3.6, 0), (1, 0, 0), 3, .7, .8)
fouillis((11.2, -3.2, Z(1019)), (7.0, 0, 0), (0, 6.2, 0), (0, 0, 1), .5, (.2, .7), (.6, 1.8)); 

# =====================================================================  GÉNÉRATEURS DE BOUCLIER (un nœud à part : ils se détruisent)
groupe = 'generateur'
RG = 11.4; cg = A([19.0, 0, Z(930)])
q = np.linspace(.10, np.pi * .80, 26); prof = [(RG * np.sin(a), .5 - .5 * np.cos(a)) for a in q]      # sphère ouverte côté lentille
_t = prof[-1][1]; prof += [(5.95, _t), (5.75, _t - .11), (5.0, _t - .115)]
ajoute(tour(cg - A([RG, 0, 0]), cg + A([RG, 0, 0]), prof, 48, mat=COQUE))
xl = cg[0] + RG * np.cos(np.pi - q[-1])
def bx(ri, re, x0, x1, mat, n=48):      # bague d axe x
    b = bague((0, 0), ri, re, x0, x1, mat, n, True); b.V = [A([v[2], v[1], -v[0]]) + A([0, 0, cg[2]]) for v in b.V]; b.axe = (A([0, 0, cg[2]]), A([1., 0, 0])); return b
bx(5.9, 7.1, xl - .8, xl + .9, ACIER); bx(5.2, 6.0, xl - 1.6, xl + .45, MECA); bx(4.3, 4.75, xl - 1.8, xl - .1, ACIER)
ajoute(tour((xl - 2.0, 0, cg[2]), (xl - .3, 0, cg[2]), [(5.6, 0), (5.3, .25), (4.2, .62), (2.6, .88), (.2, 1.0)], 40, mat=FEU))
for a_ in np.arange(16) / 16 * 2 * np.pi: c = A([0, np.cos(a_), np.sin(a_)]); p = boite(-.28, .28, 0, .55, -.75, .75, ACIER, .05); pose(p, A([xl + .1, 0, cg[2]]) + c * 5.0, (1, 0, 0), tuple(c))
def sur_sphere(th, ph, w, l, ep, mat=COQUE, creux=None):      # capot épousant la sphère ; th : depuis l axe x, ph : autour
    N_ = []
    for i in range(4):
        for j in range(4):
            t = th + (i / 3 - .5) * l; f = ph + (j / 3 - .5) * w; N_.append(A([np.cos(t), np.sin(t) * np.cos(f), np.sin(t) * np.sin(f)]))
    p = ajoute(coque([cg + n * (RG - .1) for n in N_], [[i * 4 + j, i * 4 + j + 1, i * 4 + j + 5, i * 4 + j + 4] for i in range(3) for j in range(3)], A([n * (ep + .1) for n in N_]), mat=mat, bis=.05)); return p
for ph in (0, np.pi): sur_sphere(1.55, ph, .55, .55, .30); sur_sphere(1.55, ph, .34, .34, .5, MECA); sur_sphere(1.04, ph, .16, .14, .6, ACIER); sur_sphere(1.04, ph, .10, .09, .72, FENETRE)
for ph in (.75, 2.4, 3.9, 5.5): sur_sphere(1.30, ph, .5, .30, .22); sur_sphere(1.75, ph, .7, .5, .16)
for ph in np.arange(24) / 24 * 2 * np.pi: sur_sphere(1.02, ph, .05, .05, .22, ACIER)
for t in (1.17, 1.98):      # sillons du blindage : deux cercles en relief
    r = RG * np.sin(t); x = cg[0] + RG * np.cos(t); bx(r - .5, r + .16, x - .18, x + .18, MECA)
# collerette fixe, qui reste sur la coque quand la boule explose
groupe = 'avant'
for s, pan in ((1, pente_haute), (-1, pente_basse)):
    P_ = []
    for f in np.linspace(-.5, .5, 61) * np.pi:      # intersection approchée de la sphère et du pan
        u = 930 + np.sin(f) * (RG + .6) / E; best = None
        for k in np.linspace(0, 1.12, 240):
            p, n = pan(u, k); d = abs(np.linalg.norm(p - cg) - RG - .35)
            if best is None or d < best[0]: best = (d, p, n)
        if best[0] < .12: P_.append(best[1:])
    H1 = [p + n * .5 for p, n in P_]
    if len(P_) > 3: ajoute(tuyau([p + n * .1 for p, n in P_], 1.0, 10, mat=COQUE))
boite(17.0, X(181) - .3, -3.4, 3.4, Z(840), Z(850), COQUE, .15); boite(17.0, X(181) - .3, -3.4, 3.4, Z(1010), Z(1019), COQUE, .15)

# =====================================================================  MODULE ARRIÈRE
groupe = 'arriere'
deb = 1028.4; zd = Z(deb)
ajoute(coque_haute([deb, 1058, 1084, 1100, 1330, 1590])); ajoute(coque_basse([deb, 1058, 1084, 1100, 1330, 1590]))
ajoute(coeur([1092, 1330, 1600], PONT, LARG), False)
for s in (1,): boite(6.7, 9.6, PLAF, 11.3, Z(1029), Z(1094), MECA, .15)      # joues autour de la douille
boite(-7, 7, 9.45, 11.3, Z(1029), Z(1094), MECA, .15, False); boite(-7, 7, PLAF, PLAF + .5, Z(1029), Z(1094), MECA, .1, False)
bague(cj, 6.75, 8.2, zd - .1, zd + 1.0, ACIER); bague(cj, 6.8, 7.4, zd + .8, Z(1094), MECA, 40, False, .02)
for k in range(5): bague(cj, 6.35, 6.9, zd + 1.4 + k * 1.4, zd + 1.9 + k * 1.4, ACIER if k % 2 else COQUE)
ajoute(tour((0, JY, Z(1096)), (0, JY, Z(1070)), [(6.8, 0), (6.6, .25), (5.0, .45), (4.6, .3), (2.8, .35), (2.6, .7), (.3, .8)], 36, mat=MECA), False); bague(cj, 4.9, 5.6, Z(1070), Z(1084), LAMPE)
couloir([1036, 1088, 1140, 1190])
# cadre blindé de la face d accouplement, avec ses bandes lumineuses
for P_ in ([(8.4, 11.4), (11.6, 11.9), (21.2, 5.0), (21.2, 3.4), (17.0, 3.4), (9.6, 8.4), (8.4, 8.4)], [(11.4, -4.6), (17.0, -3.4), (21.6, -3.4), (21.6, -5.0), (14.5, -13.4), (11.4, -12.4)]):
    m = A(P_).mean(0); p = ajoute(Piece([A([x, y, z]) for z, f in ((zd + .3, 1), (zd - .35, .94)) for x, y in [(m + (A(q) - m) * f) for q in P_]], [list(range(len(P_))), list(range(len(P_), 2 * len(P_)))[::-1]] + [[i, i + len(P_), (i + 1) % len(P_) + len(P_), (i + 1) % len(P_)] for i in range(len(P_))], mat=COQUE, bis=.1)); p.creuse(p.face(A([m[0], m[1], zd - .35]), (0, 0, -1)), .55, .22, MECA)
for x, y in ((10.2, 9.9), (18.6, 4.6), (12.7, -10.8), (19.4, -4.6)): ajoute(cyl((x, y, zd + .2), (x, y, zd - .55), .75, 14, mat=ACIER)); ajoute(cyl((x, y, zd + .2), (x, y, zd - .7), .38, 6, mat=NOIR))
boite(16.4, 21.6, -3.3, 3.3, Z(1031), Z(1082), MECA, .15); boite(20.6, 22.3, -3.4, 3.4, Z(1030), Z(1036), COQUE, .12)
lampes((18.6, -2.3, zd + .15), (0, 4.6, 0), (0, 0, -1), 1, 4.4, .75, FENETRE); fouillis((21.6, -3.0, Z(1040)), (0, 0, Z(1078) - Z(1040)), (0, 6, 0), (1, 0, 0), .5, (.2, .8), (.6, 2.0), lampes=.1); lampes((22.5, 0, Z(1056)), (0, 0, 2.2), (1, 0, 0), 2, .7, 1.2, FENETRE)
fouillis((9.9, -3.0, zd + .3), (6.2, 0, 0), (0, 5.6, 0), (0, 0, -1), .5, (.15, .5), (.6, 1.8))
boite(9.2, 16.8, -4.75, -2.9, Z(1031), Z(1092), MECA, .15)
# --- hangar : une vraie salle ouverte sur le flanc
xf, xo_ = 11.6, X(167); u0, u1 = 1086, 1306; za, zb = Z(u0), Z(u1); ys, yp = -6.4, 5.7
boite(xf - 1.2, xo_ - .2, ys - .9, ys, za, zb, SOL, .1); boite(xf - 1.2, xf, ys - .5, yp + .6, za, zb, MECA, .1); boite(xf, xo_ - .4, yp, yp + .8, za, zb, MECA, .1)
boite(xf, xo_ - .5, ys, yp, za - .9, za + .5, COQUE, .12); boite(xf, xo_ - .5, ys, yp, zb - .5, zb + .9, COQUE, .12)
nb = 6
for i in range(nb + 1):
    z = za + (zb - za) * i / nb; boite(xf - .1, xf + 1.1, ys, yp, z - .4, z + .4, COQUE, .1); boite(xf, xo_ - 1.0, yp - .7, yp + .2, z - .35, z + .35, COQUE, .1)
    if i < nb:
        z2 = z + (zb - za) / nb; lampes((xf + .05, 3.4, z + .8), (0, 0, z2 - z - 1.6), (1, 0, 0), 1, 3.0, .35, FENETRE); lampes((xf + 3.0, yp - .05, z + 1.0), (0, 0, z2 - z - 2.0), (0, -1, 0), 1, 2.6, .5, LAMPE)
        fouillis((xf + .0, ys, z + .6), (0, 0, z2 - z - 1.2), (0, 8.6, 0), (1, 0, 0), .42, (.3, 1.1), (.7, 2.4), lampes=.05); tuyaux((xf, ys + 6.8, z), (0, 0, z2 - z), (0, 2.4, 0), (1, 0, 0), 2)
        if i % 2: boite(xf + 1.0, xf + 2.6, ys, ys + 1.5, z + 1.2, z + 3.4, ACIER, .1)
# encadrement de la porte : biseaux dans les coins, bande lumineuse
for zc, s in ((za, 1), (zb, -1)):
    for yy, t in ((ys, 1), (yp, -1)): ajoute(Piece([A([x, yy + t * q, zc + s * r]) for x in (xo_ - 1.6, xo_ - .05) for q, r in ((-.2, -.2), (2.6, -.2), (2.6, .5), (.5, 2.6), (-.2, 2.6))], [[0, 1, 2, 3, 4], [9, 8, 7, 6, 5]] + [[i, i + 5, (i + 1) % 5 + 5, (i + 1) % 5] for i in range(5)], mat=COQUE, bis=.1))
    lampes((xo_ - .02, ys + 3.0, zc + s * .1), (0, yp - ys - 6.0, 0), (1, 0, 0), 1, 5.6, .32, FENETRE)
# plateforme d envol
p = ajoute(Piece([A(v) for v in [(xo_ - .5, ys - .95, Z(1096)), (xo_ - .5, ys - .95, Z(1290)), (xo_ - .5, ys - .05, Z(1290)), (xo_ - .5, ys - .05, Z(1096)), (28.6, ys - .75, Z(1112)), (28.6, ys - .75, Z(1274)), (28.6, ys - .10, Z(1274)), (28.6, ys - .10, Z(1112))]], [[0, 1, 2, 3], [7, 6, 5, 4], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]], mat=SOL, bis=.1))
for u in (1130, 1192, 1255): boite(xo_ - .4, 27.4, ys - 1.7, ys - .8, Z(u) - .5, Z(u) + .5, MECA, .1, eff=.2, ax='-y'); lampes((28.62, ys - .42, Z(u) - 1.5), (0, 0, 3.0), (1, 0, 0), 2, .9, .22, LAMPE)
# colonne et fenêtres après le hangar
boite(xf, xo_ - .5, ys + .4, yp + .2, Z(1310), Z(1420), MECA, .15)
for i in range(3): lampes((xo_ - .45, -2.8 + i * 2.4, Z(1318)), (0, 0, 2.0), (1, 0, 0), 1, 1.6, .9, FENETRE)
# --- lance-missiles sur les pans (trois en haut, trois trappes en bas)
for u in (1131, 1193, 1255):
    p0, n = pente_haute(u, .40); s_ = unit(pente_haute(u, 1)[0] - pente_haute(u, 0)[0])
    for f in ('socle', 'corps', 'g', 'd', 'bg', 'bd'):
        if f == 'socle': p = boite(-2.0, 2.0, -.2, .45, -3.0, 3.0, MECA, .1, eff=.25)
        elif f == 'corps': p = boite(-1.55, 1.55, .3, 1.7, -2.3, 1.2, COQUE, .12, eff=.35); p.creuse(p.face(A([0, 1.7, 0]), (0, 1, 0)), .4, .15, MECA)
        elif f in 'gd': p = ajoute(cyl((-.8 if f == 'g' else .8, 1.0, -1.0), (-.8 if f == 'g' else .8, 1.0, -3.6), .52, 14, mat=ACIER))
        else: p = ajoute(cyl((-.8 if f == 'bg' else .8, 1.0, -3.4), (-.8 if f == 'bg' else .8, 1.0, -3.66), .34, 12, mat=NOIR))
        pose(p, p0, n, tuple(s_))
    p0, n = pente_basse(u, .45); s_ = unit(pente_basse(u, 1)[0] - pente_basse(u, 0)[0]); p = boite(-2.2, 2.2, -.2, .7, -2.2, 2.2, COQUE, .12, eff=.4); p.creuse(p.face(A([0, .7, 0]), (0, 1, 0)), .5, .5, NOIR); pose(p, p0, n, tuple(s_)); p = boite(-.9, .9, -.3, .5, -.9, .9, ACIER, .08, eff=.2); pose(p, p0, n, tuple(s_))
garnit([1050, 1100, 1160, 1230, 1290], pente_haute, 1, (.6, .9)); garnit([1100, 1160, 1230, 1290], pente_basse, 2, (.62, .92))
for u in (1112, 1160, 1205, 1262, 1280):
    for s in (1, -1): x = X(167); y = s * (6.4 if s > 0 else 7.1); boite(x - .8, x + .7, y - .4, y + .4, Z(u) - (2.6 if u == 1160 else 1.4), Z(u) + (2.6 if u == 1205 else 1.3), MECA, .1)
# --- pont surélevé de la troisième tourelle
def caisson(prof, mat=COQUE, bis=.18, sym=False, **k):      # empile des rectangles (y, u0, u1, demi-largeur)
    return ajoute(loft([[A([-w, y, Z(b)]), A([w, y, Z(b)]), A([w, y, Z(a)]), A([-w, y, Z(a)])] for y, a, b, w in prof], mat=mat, bis=bis), sym)
caisson([(10.5, 1048, 1600, 11.0), (12.0, 1050, 1600, 11.0), (15.8, 1090, 1600, 8.6)])
for s in (1,): boite(8.9, 10.6, 11.6, 13.3, Z(1100), Z(1285), MECA, .12, eff=.3); lampes((10.35, 13.9, Z(1112)), (0, 0, Z(1280) - Z(1112)), unit(A([.85, .53, 0])), 12, .7, .28)
fouillis((-8.2, 15.8, Z(1096)), (16.4, 0, 0), (0, 0, Z(1104) - Z(1096)), (0, 1, 0), .2, (.2, .5), (.6, 1.6), False); fouillis((-8.2, 15.8, Z(1226)), (16.4, 0, 0), (0, 0, Z(1248) - Z(1226)), (0, 1, 0), .2, (.2, .6), (.8, 2.4), False)
# --- tour de commandement
caisson([(15.6, 1250, 1640, 8.2), (17.2, 1262, 1625, 8.0), (21.6, 1312, 1572, 6.0)]); caisson([(21.4, 1345, 1566, 5.8), (22.4, 1362, 1556, 5.6), (26.6, 1408, 1524, 3.9)])
for s in (1,):      # contreforts et nervures
    for u, d in ((1330, 60), (1420, 40), (1500, -20), (1560, -60)): ajoute(Piece([A(v) for v in [(8.7, 15.6, Z(u) - 1.1), (8.7, 15.6, Z(u) + 1.1), (7.0, 15.6, Z(u) + 1.1), (7.0, 15.6, Z(u) - 1.1), (5.9, 22.2, Z(u + d * .8) - .8), (5.9, 22.2, Z(u + d * .8) + .8), (4.6, 22.2, Z(u + d * .8) + .8), (4.6, 22.2, Z(u + d * .8) - .8)]], [[3, 2, 1, 0], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], mat=COQUE, bis=.12))
    for u, d in ((1392, 28), (1536, -24)): ajoute(Piece([A(v) for v in [(6.1, 21.4, Z(u) - 1.0), (6.1, 21.4, Z(u) + 1.0), (4.6, 21.4, Z(u) + 1.0), (4.6, 21.4, Z(u) - 1.0), (4.4, 26.6, Z(u + d) - .7), (4.4, 26.6, Z(u + d) + .7), (3.2, 26.6, Z(u + d) + .7), (3.2, 26.6, Z(u + d) - .7)]], [[3, 2, 1, 0], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], mat=COQUE, bis=.12))
    n_ = unit(A([4.4, 2.0, 0])); fouillis((7.75, 17.9, Z(1345)), (0, 0, Z(1555) - Z(1345)), (-1.35, 3.0, 0), n_, .5, (.15, .6), (.6, 2.2), lampes=.12)
    n_ = unit(A([4.2, 1.7, 0])); fouillis((5.45, 22.8, Z(1405)), (0, 0, Z(1520) - Z(1405)), (-1.2, 3.0, 0), n_, .5, (.12, .45), (.5, 1.6), lampes=.15)
n_ = unit(A([0, Z(1312) - Z(1262), -4.4])); barres((-3.4, 17.6, Z(1267)), (6.8, 0, 0), (0, 3.6, Z(1308) - Z(1267)), n_, 8, .32, .4, MECA, False); n_ = unit(A([0, Z(1408) - Z(1362), -4.2])); barres((-2.3, 22.8, Z(1366)), (4.6, 0, 0), (0, 3.4, Z(1404) - Z(1366)), n_, 8, .28, .35, MECA, False)
n_ = unit(A([0, Z(1625) - Z(1572), 4.4])); barres((-3.2, 17.7, Z(1619)), (6.4, 0, 0), (0, 3.4, Z(1578) - Z(1619)), n_, 7, .32, .4, MECA, False)
# passerelle : octogone aplati, bande de vitres rouges
uc = 1456; L, W = 76 * E, 67 * E
def octo(y, k, l=L, w=W, c=.42): return [A([sx * w * k * (1 if t else 1 - c), y, Z(uc) + sz * l * k * (1 - c if t else 1)]) for sx, sz, t in ((1, 1, 0), (1, 1, 1), (1, -1, 1), (1, -1, 0), (-1, -1, 0), (-1, -1, 1), (-1, 1, 1), (-1, 1, 0))]
def ang(y, k): return [octo(y, k)[i] for i in range(8)]
ajoute(loft([octo(y, k) for y, k in ((26.2, .52), (27.0, .88), (27.7, .99), (28.4, 1.0))], mat=COQUE, bis=.14), False)
ajoute(loft([octo(y, k) for y, k in ((28.2, .955), (30.1, .955))], mat=MECA, bis=.08), False)
ajoute(loft([octo(y, k) for y, k in ((29.9, 1.0), (30.8, 1.0), (31.7, .90))], mat=COQUE, bis=.14), False)
O1 = octo(29.15, .962)
for i in range(8):      # vitres : l avant et les côtés
    a, b = O1[i], O1[(i + 1) % 8]; m = (a + b) / 2
    if m[2] > Z(uc) + L * .75: continue
    d = b - a; n_ = unit(np.cross(A([0, 1, 0]), d)); n_ = n_ if n_ @ (m - A([0, 29.15, Z(uc)])) > 0 else -n_; l_ = np.linalg.norm(d); k = max(2, int(l_ / 1.55))
    for j in range(k): lampes(a + d * (j + .06) / k, d * .88 / k, n_, 1, l_ * .84 / k, 1.15, LAMPE, False)
for x, z, r, h in ((0, 1462, 1.5, .7), (-4.2, 1420, 1.2, .5), (-4.6, 1500, 1.2, .5), (4.4, 1424, .8, .9)): ajoute(tour((x, 31.5, Z(z)), (x, 31.7 + h, Z(z)), [(r, 0), (r, .6), (r * .8, 1)], 20, mat=ACIER), False)
fouillis((-5.6, 31.7, Z(1400)), (11.2, 0, 0), (0, 0, Z(1512) - Z(1400)), (0, 1, 0), .10, (.15, .5), (.6, 1.8), False)
for x, u, h in ((-6.4, 1512, 9.2), (-5.5, 1500, 4.8), (5.6, 1490, 7.2), (6.3, 1504, 5.0), (3.0, 1516, 3.4)):      # antennes
    ajoute(tour((x, 31.2, Z(u)), (x, 31.7 + h, Z(u)), [(.34, 0), (.34, .16), (.16, .2), (.13, .66), (.07, .68), (.05, 1)], 8, mat=ACIER), False); ajoute(cyl((x, 31.3, Z(u)), (x, 32.3, Z(u)), .5, 8, mat=MECA), False)
# --- épaulements (terrasses rouges) et leurs mortiers
pt = [(9.0, 17.0, 1312), (9.0, 17.0, 1605), (16.4, 15.6, 1378), (16.4, 15.6, 1566), (18.4, 13.3, 1372), (18.4, 13.3, 1568), (10.5, 13.3, 1288), (10.5, 13.3, 1622), (17.2, 12.0, 1376), (17.2, 12.0, 1564), (10.5, 12.0, 1296), (10.5, 12.0, 1615), (9.0, 12.0, 1296), (9.0, 12.0, 1615)]
ajoute(enveloppe([(x, y, Z(u)) for x, y, u in pt], mat=COQUE, bis=.16))
ajoute(enveloppe([(x, y, Z(u)) for x, y, u in ((9, 12.3, 1300), (9, 12.3, 1610), (16.6, 12.3, 1384), (16.6, 12.3, 1556), (15.6, 9.6, 1384), (15.6, 9.6, 1556), (9, 9.6, 1305), (9, 9.6, 1605))], mat=MECA, bis=.12)); lampes((16.25, 11.0, Z(1392)), (0, 0, Z(1548) - Z(1392)), unit(A([1, -.35, 0])), 10, 1.0, .5, FENETRE)
n_ = unit(A([1.4, 7.4, 0]))
for u in (1418, 1467, 1516):
    for k in (0, 1):
        p = boite(-.75, .75, -.1, 1.0, -1.7, 1.5, MECA if k else ACIER, .1, eff=.25); o = A([13.0 + (k - .5) * 2.4, 16.25 - (k - .5) * .45, Z(u)]); pose(p, o, n_, (1, 0, 0)); p = ajoute(cyl((0, .8, -1.2), (0, 1.5, -2.7), .38, 10, mat=ACIER)); pose(p, o, n_, (1, 0, 0))
# --- ailes : deux plaques épaisses, une âme en retrait avec des fenêtres, des ouïes derrière
AI = [(1300, 21.9, 5.9), (1415, 35.0, 3.0), (1605, 35.0, 3.0), (1700, 19.5, 5.6), (1590, 16.0, 9.9), (1330, 16.0, 9.9)]
for s in (1, -1):
    V = [A([x, s * (y + (.6 if s < 0 and y > 4 else 0)), Z(u)]) for u, x, y in AI]; ajoute(coque(V, [[5, 0, 1], [5, 1, 2, 4], [4, 2, 3]], A([0, -s * .9, 0]), mat=COQUE, bis=.18))
    q0 = V[4] - V[2]; n_ = unit(np.cross(V[1] - V[2], q0)); n_ = n_ if n_[1] * s > 0 else -n_
    def w_(u, k): a = A([35.0, s * 3.0, Z(u)]); b = A([16.0, V[4][1], Z(u)]); return a + (b - a) * k
    if s > 0: p = dalle([w_(1432, .60), w_(1510, .60), w_(1522, .92), w_(1428, .92)], n_, .7, COQUE, .12); p.creuse(1, .7, .6, NOIR)
    else: p = dalle([w_(1440, .35), w_(1540, .35), w_(1540, .75), w_(1440, .75)], n_, .35, COQUE, .1); p.creuse(1, .5, .15, MECA)
    for _ in range(7):
        u = rg.uniform(1430, 1580); k = rg.uniform(.08, .5); w, l = rg.uniform(4, 12), rg.uniform(.03, .09); dalle([w_(u - w, k - l), w_(u + w, k - l), w_(u + w, k + l), w_(u - w, k + l)], n_, rg.uniform(.12, .25), COQUE if rg.random() < .7 else MECA, .05)
am = [(1318, 20.9, 5.6), (1420, 33.4, 2.9), (1597, 33.4, 2.9), (1680, 19.0, 5.6)]
ajoute(Piece([A([x, s * y, Z(u)]) for s in (1, -1) for u, x, y in am], [[3, 2, 1, 0], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], mat=MECA, bis=.12))
fouillis((33.4, -1.9, Z(1424)), (0, 0, Z(1592) - Z(1424)), (0, 3.8, 0), (1, 0, 0), .55, (.2, .8), (.7, 2.2), lampes=.06); lampes((34.0, .3, Z(1440)), (0, 0, Z(1580) - Z(1440)), (1, 0, 0), 9, 1.1, .6, FENETRE)
a = A([12.3, 0, Z(1412) - Z(1324)]); n_ = unit(A([-a[2], 0, a[0]])) * -1; fouillis((21.2, -3.0, Z(1324)), a, (0, 6.0, 0), n_ if n_[2] < 0 else -n_, .4, (.2, .6), (.7, 2.6))
a = A([19.4, 0, Z(1677)]) - A([33.2, 0, Z(1600)]); n_ = unit(A([-a[2], 0, a[0]])); n_ = n_ if n_[2] > 0 else -n_; barres(A([33.2, -2.3, Z(1600)]) + n_ * .1, a, (0, 4.6, 0), n_, 9, .26, .6, ACIER); 
for y in (-1, 1): barres(A([27.5, y * 3.2 - .5, Z(1631)]) + n_ * .1, a * .57, (0, 1.0, 0), n_, 2, .26, .6, ACIER)
for s in (1, -1): ajoute(tour((33.6, s * 2.6, Z(1606)), (33.6, s * 2.6, Z(1652)), [(.35, 0), (.35, .3), (.14, .35), (.06, 1)], 8, mat=ACIER))
# --- quille et poutre arrière
ajoute(loft([[A([sx * a_, y, Z(u)]) for sx, a_, y in ((-1, w, -4), (1, w, -4), (1, w, y0), (1, w2, y1), (-1, w2, y1), (-1, w, y0))] for u, w, y0, w2, y1 in ((1196, 10.9, -4.65, 10.9, -4.7), (1284, 11.0, -12.4, 9.5, -14.2), (1345, 13.6, -13.0, 8.3, -16.9), (1552, 13.6, -13.0, 8.3, -16.9), (1642, 9.5, -11.6, 7.0, -14.0), (1740, 7.0, -11.0, 5.4, -13.2), (1862, 4.3, -9.8, 3.4, -11.6))], mat=COQUE, bis=.18), False)
ajoute(loft([[A(q) for q in ((-w, -10, Z(u)), (w, -10, Z(u)), (w, y - 2.0, Z(u)), (w * .72, y, Z(u)), (-w * .72, y, Z(u)), (-w, y - 2.0, Z(u)))] for u, w, y in ((1560, 8.2, 17.4), (1625, 8.0, 17.6), (1760, 6.0, 16.3), (1862, 4.3, 15.2))], mat=COQUE, bis=.18), False)
p = dalle([(-5, -16.9, Z(1346)), (5, -16.9, Z(1346)), (5, -16.9, Z(1476)), (-5, -16.9, Z(1476))], (0, -1, 0), 1.0, COQUE, .15, False); p.creuse(1, .8, .3, MECA)
p = dalle([(-3, -16.9, Z(1498)), (3, -16.9, Z(1498)), (3, -16.9, Z(1545)), (-3, -16.9, Z(1545))], (0, -1, 0), .3, COQUE, .1, False); p.creuse(1, .5, .2, NOIR)
for u in (1440, 1470, 1500, 1530): boite(9.6, 12.6, -15.8, -13.9, Z(u) - .7, Z(u) + .7, MECA, .1)
fouillis((8.6, -16.8, Z(1356)), (0, 0, Z(1544) - Z(1356)), (4.6, 3.4, 0), unit(A([.59, -.8, 0])), .10, (.15, .4), (.8, 2.6)); fouillis((-7.6, -16.9, Z(1350)), (15.2, 0, 0), (0, 0, Z(1550) - Z(1350)), (0, -1, 0), .035, (.12, .3), (.8, 2.6), False)
for a_, b_, y0, y1, w in ((1640, 1745, 17.25, 16.35, 2.4), (1690, 1730, 16.95, 16.55, 3.4), (1768, 1845, 16.1, 15.35, 1.9)): p = dalle([(-w, y0, Z(a_)), (-w, y1, Z(b_)), (w, y1, Z(b_)), (w, y0, Z(a_))], (0, 1, 0), .5, COQUE if w != 3.4 else MECA, .1, False); p.creuse(1, .45, .4, NOIR)
for i in range(8): boite(-1.9, 1.9, 16.2, 17.2 - i * .1, Z(1652 + i * 11) - .3, Z(1652 + i * 11) + .3, ACIER, .06, False)
for s in (1,): fouillis((8.0, 9.0, Z(1640)), (-1.9, 0, Z(1750) - Z(1640)), (0, 5.4, 0), (1, 0, .1), .25, (.2, .6), (.7, 2.4)); fouillis((5.9, -8.5, Z(1765)), (-1.4, 0, Z(1850) - Z(1765)), (0, 20, 0), (1, 0, .1), .22, (.2, .5), (.7, 2.2), lampes=.08)
p = ajoute(Piece([A([x, y, Z(u)]) for u, k in ((1860, 1), (1866, .93)) for x, y in ((-3.6 * k, -7.5 * k), (3.6 * k, -7.5 * k), (4.0 * k, 0), (3.6 * k, 9.5 * k), (-3.6 * k, 9.5 * k), (-4.0 * k, 0))], [[5, 4, 3, 2, 1, 0], [6, 7, 8, 9, 10, 11]] + [[i, (i + 1) % 6, (i + 1) % 6 + 6, i + 6] for i in range(6)], mat=COQUE, bis=.12), False); p.creuse(p.face(A([0, 1, Z(1866)]), (0, 0, 1)), .8, .7, MECA)
fouillis((-2.5, -5.6, Z(1861)), (5, 0, 0), (0, 13.4, 0), (0, 0, 1), .6, (.2, .7), (.6, 2.0), False, lampes=.10)
# --- quatre réacteurs
for yy in (7.4, -6.6):
    xx = 12.4; c = lambda u: A([xx, yy, Z(u)]); R = 6.3
    ajoute(tour(c(1575), c(1850), [(R * a_, (u - 1575) / 275) for a_, u in ((.45, 1575), (.70, 1590), (.90, 1612), (.98, 1636), (1.0, 1658), (1.0, 1846), (.93, 1850))], 44, mat=COQUE))
    def bg(ri, re, a_, b_, m, ch=.12): return bague((xx, yy), ri, re, Z(a_), Z(b_), m, 44, True, ch)
    bg(R - .3, R + .28, 1656, 1662, MECA); bg(R - .3, R + .32, 1682, 1693, ROUGE); bg(R - .3, R + .28, 1776, 1782, MECA); bg(R - .3, R + .42, 1822, 1846, COQUE, .25); bg(R - .3, R + .34, 1790, 1812, ROUGE); bg(R - .5, R + .1, 1846, 1856, MECA)
    R2 = 5.3      # tuyère : pétales, intérieur brûlant
    q = np.arange(44) / 44 * 2 * np.pi; pr = [(R2 + .15, 1853), (R2 + .1, 1862), (R2 - .15, 1890), (R2 - .75, 1920), (R2 - 1.05, 1920), (R2 - 1.25, 1905), (R2 - 1.3, 1880), (R2 - 2.4, 1874), (.2, 1872)]
    ajoute(tour(c(1853), c(1920), [(r, (u - 1853) / 67) for r, u in pr[:5] + [(R2 - 1.2, 1900), (R2 - 1.25, 1886), (R2 - 1.6, 1884)]], 44, mat=ACIER)); ajoute(tour(c(1853), c(1920), [(4.05, .50), (4.05, .56), (3.4, .66), (2.2, .72), (.2, .74)], 40, mat=FEU)); bg(3.95, 4.72, 1912, 1921, MECA, .1); bg(1.5, 2.1, 1888, 1906, ACIER)
    for a_ in np.arange(20) / 20 * 2 * np.pi: n_ = A([np.cos(a_), np.sin(a_), 0]); p = boite(-.42, .42, -.25, .28, -3.6, 3.6, MECA, .07, eff=.1); d_ = unit(A([n_[0] * -.11, n_[1] * -.11, 1])); pose(p, c(1888) + n_ * (R2 - .22), unit(n_ + A([0, 0, .11])), tuple(-d_))
    for a_, w, l0, l1, h in ((.35, 1.5, 1698, 1772, .75), (1.25, 1.1, 1700, 1768, .45), (2.2, 1.5, 1698, 1772, .75), (3.3, 1.2, 1702, 1770, .5), (4.2, 1.5, 1698, 1772, .75), (5.3, 1.2, 1702, 1770, .5)):
        n_ = A([np.cos(a_), np.sin(a_), 0]); p = boite(-w, w, -.35, h, Z(l0) - Z(1735), Z(l1) - Z(1735), COQUE if h > .6 else MECA, .1, eff=.25); p.creuse(p.face(A([0, h, 0]), (0, 1, 0)), .35, .2, NOIR if h < .6 else None); pose(p, c(1735) + n_ * R, n_)
    for a_ in np.arange(12) / 12 * 2 * np.pi + .13: n_ = A([np.cos(a_), np.sin(a_), 0]); p = boite(-.5, .5, -.3, .5, -1.6, 1.6, ACIER, .06, eff=.12); pose(p, c(1834) + n_ * (R + .3), n_)
    boite(5.0, 8.6, yy - 2.0, yy + 2.0, Z(1660), Z(1800), MECA, .15)      # pylône vers la poutre
boite(9.5, 16.0, -1.6, 2.6, Z(1600), Z(1760), MECA, .2); fouillis((16.0, -1.4, Z(1650)), (0, 0, Z(1755) - Z(1650)), (0, 3.8, 0), (1, 0, 0), .5, (.2, .7), (.6, 2.0), lampes=.10)
boite(8.0, 17.6, -11.0, 11.0, Z(1560), Z(1596), COQUE, .2)

# =====================================================================  TOURELLE DOUBLE (dessinée une fois, posée cinq fois)
groupe = 'socle'
ajoute(tour((0, -.6, 0), (0, 1.5, 0), [(7.9, 0), (7.9, .45), (7.4, .62), (6.6, .62), (6.5, .75), (6.2, .98), (5.6, 1.0)], 44, mat=COQUE), False)
for a_ in np.arange(16) / 16 * 2 * np.pi: n_ = A([np.cos(a_), 0, np.sin(a_)]); p = boite(-.6, .6, -.1, .28, -.5, .5, MECA, .05, False, eff=.1); pose(p, n_ * 7.1 + A([0, .7, 0]), (0, 1, 0), tuple(n_))
groupe = 'corps'
TB = [((-5.6, 1.4), 3.6), ((-4.6, 1.4), 4.0), ((4.8, 1.4), 4.0), ((6.4, 2.0), 3.4)]
ajoute(tour((0, 1.0, 0), (0, 1.9, 0), [(5.4, 0), (5.4, .8), (5.0, 1)], 36, mat=MECA), False)
S_ = [(-5.0, 1.7), (5.4, 1.7), (6.6, 3.0), (6.2, 5.6), (4.6, 6.7), (-1.4, 6.7), (-4.4, 4.9), (-5.4, 3.0)]      # profil du blindage (z, y)
W_ = [4.0, 3.8, 3.5, 3.2, 2.7, 2.7, 3.1, 3.8]
V = [A([w, y, z]) for (z, y), w in zip(S_, W_)] + [A([-w, y, z]) for (z, y), w in zip(S_, W_)]; m = len(S_)
p = ajoute(Piece(V, [list(range(m)), list(range(m, 2 * m))[::-1]] + [[i, i + m, (i + 1) % m + m, (i + 1) % m] for i in range(m)], mat=COQUE, bis=.18), False)
for s in (1,):
    ajoute(enveloppe([(3.3, 2.2, -3.6), (3.3, 2.2, 3.4), (4.7, 2.2, -2.6), (4.7, 2.2, 2.6), (4.4, 4.6, -1.6), (4.4, 4.6, 1.8), (2.9, 5.0, -2.2), (2.9, 5.0, 2.4)], mat=COQUE, bis=.14)); pieces[-1].creuse(pieces[-1].face(A([4.6, 3.4, 0]), (1, 0, 0)), .6, .2, MECA)
    boite(2.6, 4.2, 3.4, 5.8, 3.6, 7.4, COQUE, .15, eff=.2, ax='x')
boite(-1.5, 1.5, 6.5, 7.4, -.6, 3.0, COQUE, .12, False, eff=.3); boite(-1.0, 1.0, 5.2, 6.4, -3.6, -1.2, MECA, .1, False, eff=.2); boite(-1.9, 1.9, 2.4, 5.2, 6.0, 7.5, MECA, .12, False, eff=.2)
ajoute(tour((-1.9, 6.5, 3.6), (-1.9, 7.6, 3.6), [(.6, 0), (.6, .6), (.35, 1)], 12, mat=ACIER), False)
groupe = 'canons'      # pivot : (0, 3.6, -3.4)
for s in (1,):
    c = lambda z: A([2.15, 3.6, z]); boite(1.05, 3.25, 2.45, 4.75, -6.6, -2.4, COQUE, .16, eff=.2)
    ajoute(tour(c(-6.2), c(-18.6), [(1.0, 0), (1.0, .10), (.80, .12), (.80, .30), (.86, .31), (.86, .36), (.60, .38), (.58, .86), (.82, .87), (.86, .985), (.70, 1.0), (.46, 1.0), (.44, .97)], 22, mat=ACIER)); ajoute(tour(c(-18.0), c(-18.2), [(.45, 0), (.4, 1)], 16, mat=NOIR))
    ajoute(tour(c(-7.6) + A([0, 1.15, 0]), c(-10.6) + A([0, .95, 0]), [(.24, 0), (.24, .5), (.14, .52), (.14, 1)], 10, mat=ACIER))
boite(-1.3, 1.3, 2.7, 4.5, -5.6, -2.4, MECA, .12, False)

# ---------------- peinture rouge : contours relevés en (u, demi-largeur en points)
ROUGE_H = [[(100, 43), (290, 84), (455, 113), (500, 113), (516, 90), (500, 64), (430, 47), (250, 42)],
    [(505, 78), (612, 98), (624, 134), (780, 171), (850, 176), (850, 121), (792, 119), (786, 92), (722, 90), (692, 112), (652, 113), (622, 94), (520, 73)],
    [(1012, 112), (1030, 176), (1070, 176), (1092, 132), (1060, 116)],
    [(1362, 146), (1428, 240), (1568, 240), (1568, 146), (1522, 146), (1510, 186), (1435, 186), (1424, 146)], [(1582, 160), (1636, 160), (1600, 196), (1582, 196)],
    [(1384, 136), (1562, 136), (1604, 84), (1384, 84)]]
ROUGE_B = [[(120, 44), (290, 80), (490, 120), (500, 92), (300, 60)], [(455, 58), (600, 88), (622, 132), (830, 170), (850, 172), (850, 60)], [(1010, 80), (1030, 172), (1072, 172), (1084, 80)]]
