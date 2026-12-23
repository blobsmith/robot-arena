# Mastodonte : robot d'assaut lourd, d'après la planche fournie. Côté gauche du robot (+x) modelé, puis reflété. Regarde vers +z.
from outils import *
pieces = []
def aj(p, centre=False):
    p.centre = centre; pieces.append(p); return p
BL, SO, LU, AC, ROUGE = 0, 1, 2, 3, 4      # blindage, mécanique sombre, lumière, acier nu, peinture rouge
CR = [(0, 1), (.42, .93), (.8, .62), (1, .15), (.98, -.35), (.72, -.82), (0, -1), (-.72, -.82), (-.98, -.35), (-1, .15), (-.8, .62), (-.42, .93)]
OC = [(.6, 1), (1, .55), (1, -.55), (.6, -1), (-.6, -1), (-1, -.55), (-1, .55), (-.6, 1)]
def anneau(y, cx, w, zf, zb, forme=OC):
    zc = (zf + zb) / 2; h = (zf - zb) / 2; return [P(cx + a * w, y, zc + b * h) for a, b in forme]
def corps(st, forme=OC, **k): return loft([anneau(*s, forme=forme) for s in st], **k)
def boite(c, d, r=None, **k):      # pavé de demi-dimensions d (m), orienté par r = (droite, haut)
    x, y = (A([1., 0, 0]), A([0, 1., 0])) if r is None else (unit(A(r[0], float)), unit(A(r[1], float)))
    z = unit(np.cross(x, y)); y = np.cross(z, x); c = A(c, float)
    return enveloppe([c + x * a * d[0] + y * b * d[1] + z * e * d[2] for a in (-1, 1) for b in (-1, 1) for e in (-1, 1)], **k)
def tore(cs, **k):      # anneau fermé : liste de sections (4 points chacune)
    n = len(cs); m = len(cs[0]); V = [v for s in cs for v in s]
    return Piece(V, [[i * m + j, i * m + (j + 1) % m, ((i + 1) % n) * m + (j + 1) % m, ((i + 1) % n) * m + j] for i in range(n) for j in range(m)], **k)
def grille(c, d, n, r=None, inc=0, centre=False, os='Chest'):      # feu encastré : cadre, lueur, lamelles
    x, y = (A([1., 0, 0]), A([0, 1., 0])) if r is None else (unit(A(r[0], float)), unit(A(r[1], float)))
    z = unit(np.cross(x, y)); y = np.cross(z, x); c = A(c, float)
    p = aj(boite(c, (d[0] + .022, d[1] + .022, .035), (x, y), mat=BL, bis=.006, nom='cadre', os=os), centre); p.creuse(p.face(c + z * .035, z), .016, .022, LU, SO)
    for i in range(n): aj(boite(c + y * d[1] * (2 * (i + 1) / (n + 1) - 1) + z * .018, (d[0] + .002, .0045, .007), (x, y), mat=SO, bis=.0015, nom='lamelle', os=os), centre)

# ================ TÊTE : casque rond, visière étroite, respirateur
T = dict(os='Head'); hz = .40
cas = [(174, 0, 34, hz + .13, hz - .13), (182, 0, 58, hz + .20, hz - .20), (206, 0, 80, hz + .265, hz - .245), (246, 0, 92, hz + .30, hz - .26), (292, 0, 95, hz + .30, hz - .25), (336, 0, 88, hz + .26, hz - .22), (372, 0, 70, hz + .20, hz - .16)]
aj(corps(cas, CR, mat=BL, bis=.006, nom='casque', **T), True)
aj(coque([P(0, 178, hz + .16), P(0, 206, hz + .285), P(0, 252, hz + .335), P(20, 180, hz + .15), P(24, 208, hz + .272), P(22, 250, hz + .322)], [[0, 1, 4, 3], [1, 2, 5, 4]], (0, -.03, -.035), mat=BL, bis=.005, nom='cimier', **T))
aj(coque([P(30, 184, hz + .15), P(35, 212, hz + .262), P(33, 250, hz + .308), P(62, 192, hz + .10), P(74, 216, hz + .20), P(80, 250, hz + .225)], [[0, 1, 4, 3], [1, 2, 5, 4]], (0, -.02, -.03), mat=BL, bis=.005, nom='calotte', **T))
# arcade, visière en T aplati, joues
aj(coque([P(0, 252, hz + .345), P(0, 272, hz + .355), P(48, 246, hz + .30), P(46, 268, hz + .31), P(92, 240, hz + .135), P(90, 264, hz + .145)], [[0, 1, 3, 2], [2, 3, 5, 4]], (0, 0, -.05), mat=BL, bis=.004, nom='arcade', **T))
V = [P(0, 274, hz + .325), P(0, 300, hz + .325), P(20, 298, hz + .318), P(28, 288, hz + .31), P(60, 284, hz + .262), P(76, 268, hz + .215), P(44, 270, hz + .29)]
aj(coque(V, [[0, 1, 2, 3, 6], [6, 3, 4, 5]], (0, 0, -.05), mat=LU, bis=.003, nom='visiere', **T))
aj(coque([P(30, 292, hz + .325), P(62, 288, hz + .28), P(88, 268, hz + .16), P(24, 322, hz + .315), P(58, 330, hz + .265), P(86, 316, hz + .13), P(50, 362, hz + .21)], [[0, 3, 4, 1], [1, 4, 5, 2], [3, 6, 4], [4, 6, 5]], (0, 0, -.05), mat=BL, bis=.005, nom='joue', **T))
aj(corps([(300, 0, 24, hz + .35, hz + .2), (322, 0, 30, hz + .385, hz + .2), (352, 0, 27, hz + .385, hz + .18), (384, 0, 17, hz + .33, hz + .16)], mat=BL, bis=.005, nom='respirateur', **T), True)
p = pieces[-1]; p.creuse(p.face(P(0, 336, hz + .39), (0, 0, 1)), .010, .008, SO)
for y in (330, 340, 350): aj(boite(P(0, y, hz + .377), (.026, .006, .012), mat=SO, bis=.0015, nom='ouie', **T), True)
aj(tour(P(40, 344, hz + .20), P(46, 354, hz + .325), [(.05, 0), (.05, .55), (.058, .6), (.058, .92), (.048, 1), (.038, 1), (.036, .86), (0, .86)], 18, mat=BL, nom='filtre', **T))
aj(disque(P(90, 290, hz + .0), (1, 0, 0), .105, .055, mat=BL, nom='oreille', gorge=SO, **T))
aj(boite(P(104, 246, hz - .02), (.018, .07, .035), mat=BL, bis=.005, nom='antenne', **T))
aj(tuyau([P(74, 350, hz + .12), P(82, 378, hz + .06), P(66, 408, hz - .05)], .016, 8, mat=SO, nom='durite', **T))
aj(souffle(P(0, 470, .18), P(0, 360, hz - .02), .155, 6, mat=SO, nom='cou', os='Neck'), True)

# ================ TORSE
K = dict(os='Chest')
aj(corps([(300, 0, 150, .08, -.42), (440, 0, 250, .30, -.46), (600, 0, 240, .46, -.42), (712, 0, 130, .30, -.28)], mat=SO, bis=.012, nom='torse', **K), True)
# plastron : grande cuirasse à facettes, plus large que haute
pl = aj(coque([P(0, 452, .60), P(0, 560, .74), P(0, 612, .74), P(0, 700, .58),
    P(128, 440, .56), P(132, 556, .70), P(126, 620, .685), P(96, 706, .52),
    P(232, 400, .46), P(262, 520, .50), P(240, 606, .50), P(168, 690, .40),
    P(300, 392, .24), P(318, 500, .24), P(296, 600, .22), P(210, 684, .16),
    P(306, 400, -.10), P(320, 500, -.14), P(296, 600, -.14), P(206, 684, -.12)],
    [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [4, 5, 9, 8], [5, 6, 10, 9], [6, 7, 11, 10], [8, 9, 13, 12], [9, 10, 14, 13], [10, 11, 15, 14], [12, 13, 17, 16], [13, 14, 18, 17], [14, 15, 19, 18]], (-.02, 0, -.075), mat=BL, bis=.010, nom='plastron', **K))
pl.creuse(pl.face(P(60, 510, .68), (0, .1, 1)), .022, .009); pl.creuse(pl.face(P(300, 450, .06), (1, 0, 0)), .03, .012)
# clavicules : blocs massifs de part et d'autre du casque
c = aj(enveloppe([P(150, 236, .30), P(196, 208, .10), P(286, 226, .06), P(300, 262, .26), P(302, 398, .32), P(156, 440, .56), P(232, 418, .50), P(160, 300, .46), P(270, 290, .38), P(196, 208, -.30), P(286, 226, -.30), P(306, 400, -.20), P(150, 420, -.30)], mat=BL, bis=.011, nom='clavicule', **K))
c.creuse(c.face(P(238, 218, -.1), (.2, 1, 0)), .03, .012)
aj(bande([P(164, 246, .335), P(226, 238, .29), P(276, 250, .20)], [P(166, 268, .40), P(230, 262, .36), P(284, 272, .25)], (0, 0, -.05), mat=BL, bis=.005, nom='sangle', **K))
grille(P(222, 362, .492), (.062, .058), 3, ((1, -.1, -.42), (.0, .92, -.30)))
# collier : anneau épais autour du casque, incliné vers l'avant
cs = []
for q in np.arange(10) / 10 * 2 * np.pi + np.pi / 10:
    u, v = np.sin(q), np.cos(q); e = 1 / max(abs(u), abs(v), .74 * (abs(u) + abs(v))); u *= e; v *= e
    z = .30 - .24 * v - .10 * max(v, 0)
    ci = A([u * 125 / 450, (1480 - 300 + v * 122) / 450, 0]); ce = A([u * 166 / 450, (1480 - 300 + v * 163) / 450, 0]); zz = A([0, 0, 1.0])
    cs.append([ci + zz * (z - .10), ce + zz * (z - .13), ce + zz * (z + .10), ci * .7 + ce * .3 + zz * (z + .16), ci + zz * (z + .12)])
aj(tore(cs, mat=BL, bis=.008, nom='collier', **K), True)
aj(tour(P(0, 300, -.16), P(0, 306, .13), [(.34, 0), (.34, .8), (.28, 1), (0, 1)], 20, mat=SO, nom='fond_collier', **K), True)
aj(boite(P(0, 140, -.06), (.13, .022, .12), ((1, 0, 0), (0, 1, .15)), mat=BL, bis=.006, nom='cle_collier', **K), True)
# feux du ventre du plastron
grille(P(0, 652, .672), (.095, .034), 1, ((1, 0, 0), (0, .90, -.42)), centre=True)
grille(P(214, 632, .455), (.095, .042), 3, ((.86, .46, -.36), (-.38, .87, -.18)))
aj(bande([P(0, 692, .625), P(98, 700, .56), P(172, 686, .435), P(214, 676, .19)], [P(0, 722, .60), P(92, 726, .53), P(164, 712, .41), P(204, 702, .17)], (0, .0, -.06), mat=AC, bis=.006, nom='ourlet', **K))
for q, n in [((40, 470, .632), (0, .2, 1)), ((150, 470, .575), (.4, .1, 1)), ((40, 600, .745), (0, 0, 1)), ((150, 600, .665), (.5, 0, 1)), ((250, 470, .47), (.6, 0, .8)), ((284, 560, .37), (.9, 0, .5)), ((312, 440, .10), (1, 0, 0)), ((312, 440, -.06), (1, 0, 0)), ((180, 290, .435), (0, .4, 1)), ((276, 330, .355), (.4, .1, 1)), ((276, 392, .39), (.4, .1, 1))]: aj(rivet(P(*q), n, .015, **K))
# dos : sac à deux réacteurs, plaque centrale, évents rouges
b = aj(corps([(170, 0, 96, -.20, -.50), (196, 0, 118, -.16, -.66), (330, 0, 112, -.20, -.74), (520, 0, 98, -.20, -.72), (590, 0, 74, -.22, -.56)], mat=BL, bis=.012, nom='sac', **K), True)
b.creuse(b.face(P(0, 430, -.74), (0, 0, -1)), .035, -.018); b.creuse(b.face(P(0, 260, -.70), (0, 0, -1)), .03, .012)
for q in [(62, 345, -.752), (62, 505, -.735), (62, 215, -.68)]: aj(rivet(P(*q), (0, 0, -1), .017, **K))
grille(P(0, 588, -.60), (.075, .075), 3, ((-1, 0, 0), (0, .95, -.32)), centre=True)
aj(coque([P(120, 210, -.40), P(290, 236, -.30), P(318, 400, -.20), P(316, 520, -.22), P(286, 610, -.20), P(150, 640, -.36), P(180, 320, -.60), P(276, 340, -.48), P(272, 500, -.48), P(170, 540, -.58)],
    [[0, 6, 7, 1], [1, 7, 8, 2], [2, 8, 3], [3, 8, 4], [4, 8, 9, 5], [6, 9, 8, 7]], (0, 0, .09), mat=BL, bis=.010, nom='omoplate', **K))
r0, r1 = P(206, 470, -.62), P(206, 226, -.56); rh = P(206, 128, -.535)
aj(tour(r0, r1, [(.12, 0), (.142, .06), (.142, .30), (.150, .32), (.150, .44), (.142, .46), (.142, .94), (.12, 1)], 24, mat=BL, nom='propulseur', **K))
aj(tour(r1, rh, [(.10, 0), (.10, .12), (.125, .16), (.128, .78), (.112, .92), (.098, 1), (.078, 1), (.074, .72), (0, .72)], 24, mat=BL, nom='cheminee', **K)); p = pieces[-1]
for i in range(len(p.F)):
    if i // 24 in (0, 5, 6, 7): p.M[i] = SO
p.M[-1] = SO
d = unit(rh - r1); s, f, _ = repere(d, (0, .3, 1)); L = np.linalg.norm(rh - r1)
for h_, n_, dec in ((.34, 9, 0), (.60, 9, .5)):
    for i in range(n_):
        a = (i + dec) / n_ * 2 * np.pi; o = s * np.cos(a) + f * np.sin(a); c_ = r1 + d * L * h_ + o * .124
        aj(tour(c_ - o * .01, c_ + o * .006, [(.017, 0), (.017, .7), (.012, 1), (0, 1)], 8, mat=LU if h_ < .5 else SO, nom='trou', **K))
bo = unit(A([0, -1, -.42])); t0 = r0 + A([0, .02, 0])
aj(tour(t0, t0 + bo * .30, [(.09, 0), (.105, .15), (.105, .3), (.128, .36), (.135, .62), (.125, .66), (.125, .74), (.138, .78), (.142, 1), (.122, 1), (.10, .72), (0, .70)], 24, mat=SO, nom='tuyere', **K)); p = pieces[-1]
for i in range(len(p.F)):
    if i // 24 in (3, 4, 8): p.M[i] = BL
    if i // 24 == 9: p.M[i] = LU
p.M[-1] = LU
for y, w in ((290, .165), (400, .165)): aj(boite(P(150, y, -.66), (.05, .03, .05), mat=SO, bis=.005, nom='bride', **K))
aj(boite(P(206, 348, -.735), (.05, .10, .03), mat=BL, bis=.006, nom='trappe_dos', **K))

# ================ ABDOMEN
aj(corps([(690, 0, 128, .34, -.26), (780, 0, 108, .27, -.22), (880, 0, 112, .24, -.22)], mat=SO, bis=.01, nom='ventre', os='Spine'), True)
for i, (y, w, z) in enumerate([(742, 104, .47), (786, 94, .425), (828, 84, .385), (866, 74, .35)]):
    o = 'Chest' if i == 0 else 'Spine'
    q = aj(bande([P(0, y - 24, z), P(w * .55, y - 24, z - .02), P(w, y - 30, z - .10), P(w + 22, y - 34, z - .26)], [P(0, y + 20, z - .025), P(w * .5, y + 19, z - .045), P(w - 6, y + 8, z - .12), P(w + 14, y + 2, z - .27)], (0, 0, -.06), mat=BL, bis=.007, nom='abdo', os=o))
    aj(bande([P(0, y - 26, -.30), P(60, y - 26, -.28), P(w + 14, y - 32, -.16)], [P(0, y + 16, -.285), P(58, y + 14, -.265), P(w + 8, y + 4, -.15)], (0, 0, .05), mat=BL, bis=.006, nom='vertebre', os=o))
    aj(tuyau([P(w + 26, y - 40, .02), P(w + 34, y - 16, .03), P(w + 22, y + 12, .02)], .026, 10, mat=SO, nom='durite', os=o))
for x, z in ((128, .20), (120, -.13)): aj(tuyau([P(x + 18, 700, z), P(x + 26, 760, z + .02), P(x + 4, 850, z)], .032, 10, mat=SO, nom='durite', os='Spine'))

# ================ BASSIN
B_ = dict(os='Hips')
aj(corps([(850, 0, 120, .22, -.22), (900, 0, 130, .24, -.24), (980, 0, 74, .20, -.20), (1010, 0, 50, .15, -.15)], mat=SO, bis=.01, nom='bassin', **B_), True)
for s in (1, -1):
    z = lambda v: v if s > 0 else -v * .94
    q = aj(coque([P(0, 874, z(.385)), P(56, 872, z(.375)), P(86, 906, z(.33)), P(58, 994, z(.27)), P(34, 1034, z(.21)), P(0, 1040, z(.215)), P(0, 960, z(.36)), P(52, 950, z(.345))], [[0, 6, 7, 2, 1], [6, 5, 4, 3, 7], [7, 3, 2]], (0, 0, -.07 * s), mat=BL, bis=.008, nom='bouclier_bassin', **B_))
    q = aj(coque([P(62, 868, z(.36)), P(196, 780, z(.25)), P(232, 800, z(.17)), P(226, 850, z(.16)), P(92, 926, z(.30))], [[0, 1, 2, 3, 4]], (0, 0, -.075 * s), mat=BL, bis=.009, nom='ceinture', **B_))
    q.creuse(q.face(P(150, 850, z(.26)), (.2, 0, s)), .026, .010)
    aj(rivet(P(204, 818, z(.232)), (.35, 0, s), .02, **B_))
aj(bande([P(202, 776, .20), P(236, 790, 0), P(202, 776, -.19)], [P(218, 852, .16), P(250, 862, 0), P(218, 852, -.15)], (-.06, 0, 0), mat=BL, bis=.008, nom='hanche_cote', **B_))
hanche, genou, chev = P(198, 892, 0), P(256, 1140, .03), P(286, 1370, -.06)
aj(boule(hanche, .165, mat=SO, nom='rotule', **B_))

# ================ CUISSE
U = dict(os='LeftUpperLeg')
aj(cyl(P(204, 900, 0), genou, .115, mat=SO, nom='femur', **U))
for a in (0, 1): aj(tuyau([P(150 + a * 22, 896, .17), P(142 + a * 24, 940, .20), P(170 + a * 24, 1000, .19)], .026, 10, mat=SO, nom='muscle', **U))
p = aj(corps([(868, 238, 62, .20, -.18), (892, 236, 92, .275, -.25), (960, 232, 104, .315, -.275), (1036, 240, 96, .28, -.235), (1076, 246, 74, .215, -.17)], mat=BL, bis=.012, nom='cuisse', **U))
p.creuse(p.face(P(232, 1000, .30), (0, 0, 1)), .032, .012); p.creuse(p.face(P(236, 990, -.27), (0, 0, -1)), .032, .012); p.creuse(p.face(P(338, 990, 0), (1, 0, 0)), .035, .012)
aj(disque(P(318, 906, .0), (1, .08, 0), .125, .06, mat=BL, gorge=SO, nom='pivot_hanche', **U)); aj(disque(P(140, 912, .0), (-1, 0, 0), .10, .04, mat=BL, gorge=SO, nom='pivot_hanche', **U))
aj(enveloppe([P(232 + a, 1006 + b, .312) + A([0, 0, c]) for a, b in ((-18, -7), (18, -7), (0, 9)) for c in (-.02, .008)], mat=ROUGE, bis=.002, nom='marque', **U))
for q, n in [((186, 906, .285), (-.1, .3, 1)), ((282, 906, .285), (.1, .3, 1)), ((190, 1046, .28), (-.1, -.2, 1)), ((286, 1046, .275), (.1, -.2, 1))]: aj(rivet(P(*q), n, .016, **U))

# ================ JAMBE
L_ = dict(os='LeftLowerLeg')
aj(cyl(P(176, 1138, .02), P(336, 1142, .02), .125, 22, mat=SO, nom='axe_genou', **L_))
aj(disque(P(336, 1142, .02), (1, 0, 0), .118, .045, mat=BL, nom='disque_genou', **L_)); aj(disque(P(176, 1138, .02), (-1, 0, 0), .118, .045, mat=BL, nom='disque_genou', **L_))
g = aj(corps([(1066, 256, 58, .30, .10), (1086, 256, 76, .37, .10), (1140, 258, 84, .40, .08), (1184, 260, 76, .355, .06), (1206, 260, 60, .29, .06)], mat=BL, bis=.010, nom='genouillere', **L_))
g.creuse(g.face(P(258, 1112, .39), (0, .1, 1)), .024, -.014)
for x in (210, 306): aj(rivet(P(x, 1104, .372), (0, .15, 1), .017, **L_))
p = aj(corps([(1186, 264, 74, .19, -.20), (1206, 268, 104, .25, -.31), (1262, 276, 118, .285, -.345), (1318, 282, 112, .26, -.30), (1360, 286, 90, .20, -.22)], mat=BL, bis=.012, nom='tibia', **L_))
p.creuse(p.face(P(270, 1230, -.33), (0, 0, -1)), .03, .014, SO); p.creuse(p.face(P(390, 1290, 0), (1, 0, 0)), .035, .012)
for q in (P(250, 1232, -.335), P(290, 1232, -.335)): aj(cyl(q, q + A([0, -.09, -.0]), .022, 12, mat=AC, nom='verin', **L_))
aj(coque([P(196, 1222, .30), P(340, 1222, .30), P(214, 1290, .335), P(336, 1290, .335), P(240, 1330, .30), P(322, 1330, .30), P(176, 1232, .20), P(362, 1232, .20), P(186, 1300, .215), P(372, 1300, .215)], [[0, 2, 3, 1], [2, 4, 5, 3], [0, 6, 8, 2], [1, 3, 9, 7]], (0, 0, -.06), mat=BL, bis=.009, nom='garde', **L_))
for i, (y, z, w) in enumerate(((1338, .285, 92), (1362, .275, 84))): aj(bande([P(286 - w, y - 10, z - .11), P(286 - w * .55, y - 12, z), P(286 + w * .55, y - 12, z), P(286 + w, y - 10, z - .11)], [P(286 - w, y + 16, z - .10), P(286 - w * .55, y + 15, z + .015), P(286 + w * .55, y + 15, z + .015), P(286 + w, y + 16, z - .10)], (0, 0, -.05), mat=BL if i else AC, bis=.006, nom='lame_tibia', **L_))
aj(cyl(P(206, 1370, -.06), P(366, 1370, -.06), .105, 20, mat=SO, nom='axe_cheville', **L_))
for q, n in [((212, 1240, .312), (0, .1, 1)), ((326, 1240, .312), (0, .1, 1)), ((384, 1240, .05), (1, 0, 0)), ((384, 1240, -.12), (1, 0, 0))]: aj(rivet(P(*q), n, .016, **L_))

# ================ PIED : grosse chaussure à crampons
F_ = dict(os='LeftFoot')
aj(disque(P(366, 1370, -.06), (1, 0, 0), .10, .045, mat=BL, nom='disque_chev', **F_)); aj(disque(P(206, 1370, -.06), (-1, 0, 0), .10, .045, mat=BL, nom='disque_chev', **F_))
p = aj(corps([(1376, 288, 84, .16, -.24), (1398, 288, 112, .26, -.32), (1430, 290, 132, .34, -.37), (1452, 290, 136, .35, -.38)], mat=BL, bis=.011, nom='pied', **F_))
aj(corps([(1450, 290, 130, .33, -.36), (1476, 290, 130, .33, -.36)], mat=SO, bis=.006, nom='semelle', **F_))
for x in (-1, 0, 1): aj(boite(P(290 + x * 82, 1460, -.355), (.072, .044, .05), mat=BL, bis=.008, nom='crampon', **F_))
for z in (-.18, .05):
    for s in (-1, 1): aj(boite(P(290 + s * 132, 1460, z), (.03, .044, .07), mat=BL, bis=.008, nom='crampon', **F_))
O = dict(os='LeftToes')
aj(coque([P(180, 1424, .27), P(224, 1404, .31), P(356, 1404, .31), P(400, 1424, .27), P(172, 1456, .40), P(222, 1440, .50), P(358, 1440, .50), P(408, 1456, .40), P(172, 1472, .40), P(222, 1472, .52), P(358, 1472, .52), P(408, 1472, .40)],
    [[0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [4, 8, 9, 5], [5, 9, 10, 6], [6, 10, 11, 7]], (0, .0, -.075), mat=BL, bis=.009, nom='bout', **O))
for x, z in ((-98, .43), (-50, .50), (0, .515), (50, .50), (98, .43)): aj(boite(P(290 + x, 1461, z), (.036, .042, .035), mat=AC, bis=.007, nom='crampon', **O))

# ================ ÉPAULE : grande calotte à facettes
E_ = dict(os='LeftShoulder'); epaule = P(398, 424, -.02)
AR = [(np.cos(a), np.sin(a)) for a in np.linspace(-.30, np.pi + .30, 11)] + [(-.42, -.55), (.42, -.55)]
def arche(x, y, rz, ry, zc=-.02): return [P(x, y, zc) + A([0, b * ry, a * rz]) for a, b in AR]
e = aj(loft([arche(322, 392, .32, .28), arche(334, 386, .365, .335), arche(388, 384, .385, .36), arche(452, 398, .37, .325), arche(516, 428, .315, .255), arche(554, 462, .23, .165)], mat=BL, bis=.011, nom='epauliere', **E_))
aj(loft([arche(306, 392, .345, .31), arche(322, 387, .405, .375), arche(342, 386, .405, .375), arche(350, 386, .372, .345)], mat=BL, bis=.008, nom='bord_epaule', **E_))
aj(bande([P(352, 452, .345), P(462, 460, .325), P(546, 482, .19), P(564, 486, -.02), P(546, 482, -.23), P(462, 460, -.365), P(352, 452, -.385)], [P(368, 500, .355), P(474, 520, .335), P(556, 544, .195), P(576, 550, -.02), P(556, 544, -.235), P(474, 520, -.375), P(368, 500, -.395)], (-.05, 0, 0), mat=BL, bis=.009, nom='jupe', **E_))
for s in (1, -1):
    ce = P(396, 436, .385 if s > 0 else -.425)
    aj(tour(ce - A([0, 0, .06 * s]), ce + A([0, 0, .035 * s]), [(.115, 0), (.115, .6), (.105, .75), (.085, .75), (.082, .9), (.076, 1), (0, 1)], 24, mat=BL, nom='moyeu', **E_)); aj(boite(ce + A([0, 0, .034 * s]), (.052, .010, .008), ((1, .35, 0), (-.35, 1, 0)), mat=SO, bis=.002, nom='fente', **E_))
for q, n in [((350, 262, .16), (0, .8, .6)), ((420, 268, .16), (.15, .8, .6)), ((350, 262, -.20), (0, .8, -.6)), ((420, 268, -.20), (.15, .8, -.6)), ((470, 420, .345), (.3, .1, 1)), ((556, 512, .10), (1, 0, .3)), ((556, 512, -.14), (1, 0, -.3))]: aj(rivet(P(*q), n, .016, **E_))

# ================ BRAS
R = dict(os='LeftUpperArm'); coude, poignet = P(446, 694, -.03), P(532, 938, .03)
aj(boule(epaule, .21, mat=SO, nom='rotule_epaule', **R)); aj(cyl(epaule, coude, .115, mat=SO, nom='humerus', **R))
def axe(a, b, st, forme=OC, dx=0, **k):      # segment le long de a->b : (t, demi-largeur, avant, arrière)
    d = b - a; s = unit(np.cross(d, A([0, 0, 1.0]))) * -1; f = unit(np.cross(d, s)); f = f if f[2] > 0 else -f; s = s if s[0] > 0 else -s
    return loft([[a + d * t + s * (u * w + dx) + f * ((zf + zb) / 2 + v * (zf - zb) / 2) for u, v in forme] for t, w, zf, zb in st], **k)
p = aj(axe(epaule, coude, [(.30, .13, .15, -.15), (.40, .165, .19, -.19), (.70, .155, .185, -.18), (.84, .12, .14, -.14)], mat=BL, bis=.010, nom='biceps', **R))
p.creuse(p.face(P(428, 570, .18), (0, 0, 1)), .025, .010); p.creuse(p.face(P(428, 570, -.2), (0, 0, -1)), .025, .010)
aj(souffle(P(436, 640, -.03), P(446, 690, -.03), .10, 3, mat=SO, nom='gaine', **R))
V_ = dict(os='LeftLowerArm'); x = unit(A([1.0, .22, 0]))
aj(cyl(coude - x * .15, coude + x * .15, .10, 20, mat=SO, nom='axe_coude', **V_))
for s in (-1, 1): aj(disque(coude + x * .15 * s, x * s, .105, .045, mat=BL, nom='disque_coude', **V_))
aj(cyl(coude, poignet, .12, 20, mat=SO, nom='radius', **V_))
p = aj(axe(coude, poignet, [(.14, .13, .15, -.17), (.22, .20, .225, -.235), (.60, .215, .24, -.25), (.70, .205, .23, -.24)], CR, mat=BL, bis=.010, nom='avant_bras', **V_))
p = aj(axe(coude, poignet, [(.70, .225, .25, -.26), (.73, .24, .265, -.275), (.90, .24, .265, -.275), (.94, .21, .235, -.245)], CR, mat=BL, bis=.007, nom='manchette', **V_))
# carénage extérieur qui dépasse le coude
q = aj(coque([P(506, 612, .12), P(566, 632, .18), P(606, 700, .235), P(664, 748, .23), P(690, 900, .22), P(662, 956, .18), P(560, 740, .285), P(584, 900, .29), P(588, 950, .25),
    P(506, 612, -.12), P(566, 632, -.18), P(606, 700, -.24), P(664, 748, -.24), P(690, 900, -.23), P(662, 956, -.19), P(560, 740, -.30), P(584, 900, -.305), P(588, 950, -.26)],
    [[0, 6, 2, 1], [6, 7, 4, 3, 2], [7, 8, 5, 4], [1, 2, 11, 10], [2, 3, 12, 11], [3, 4, 13, 12], [4, 5, 14, 13], [9, 10, 11, 15], [15, 11, 12, 13, 16], [16, 13, 14, 17]], (-.075, 0, 0), mat=BL, bis=.010, nom='carenage', **V_))
q.creuse(q.face(P(676, 820, 0), (1, 0, 0)), .04, .016); q.creuse(q.face(P(610, 820, .27), (.3, 0, 1)), .032, .012)
aj(boite(P(686, 826, -.0), (.03, .13, .07), ((1, .17, 0), (-.17, 1, 0)), mat=BL, bis=.008, nom='trappe', **V_))
for q, n in [((568, 760, .30), (.2, 0, 1)), ((588, 936, .275), (.2, 0, 1)), ((664, 780, .21), (.8, 0, .6)), ((676, 926, .19), (.8, 0, .6)), ((664, 780, -.22), (.8, 0, -.6)), ((676, 926, -.2), (.8, 0, -.6))]: aj(rivet(P(*q), n, .016, **V_))

# ================ MAIN : gros poing articulé
N_ = dict(os='LeftHand'); m0 = P(536, 960, .03)
aj(souffle(P(530, 926, .03), P(538, 970, .03), .115, 3, mat=SO, nom='poignet', **N_))
aj(enveloppe([m0 + A(v) for v in [(-.08, .0, .12), (.085, .0, .12), (-.08, .0, -.12), (.085, .0, -.12), (-.10, -.07, .19), (.10, -.07, .19), (-.10, -.07, -.18), (.10, -.07, -.18), (-.085, -.235, .18), (.085, -.235, .18), (-.085, -.235, -.17), (.085, -.235, -.17)]], mat=SO, bis=.010, nom='paume', **N_))
p = aj(enveloppe([m0 + A(v) for v in [(.07, -.0, .13), (.07, -.0, -.125), (.07, -.235, .175), (.07, -.235, -.165), (.135, -.04, .10), (.135, -.04, -.095), (.14, -.20, .14), (.14, -.20, -.13)]], mat=BL, bis=.009, nom='dos_main', **N_)); p.creuse(p.face(m0 + A([.14, -.12, 0]), (1, 0, 0)), .025, .010)
OS = {}
def doigt(nom, p, dirs, longs, r):
    q = p; n = len(dirs)
    for i, (d, l) in enumerate(zip(dirs, longs)):
        o = 'Left' + nom + (['Proximal', 'Intermediate', 'Distal'][i] if n == 3 else ['Proximal', 'Distal'][i]); OS[o] = q; d = unit(A(d, float)); e = q + d * l; pouce = nom == 'Thumb'
        ax = A([r, 0, 0]) if pouce else A([0, 0, r])
        aj(cyl(q - ax * .95, q + ax * .95, r * .84, 12, mat=SO, os=o, nom='phalange_axe'))
        s, f, _ = repere(d); fin = i == n - 1
        aj(loft([[q + d * l * t + s * a * r * w + f * b_ * r * w for a, b_ in OC] for t, w in (((.12, .82), (.24, 1), (.78, .98), (.92, .8)) if not fin else ((.12, .82), (.26, 1), (.8, .9), (1, .62)))], mat=BL, bis=.005, os=o, nom='phalange'))
        if i == 0: aj(boite(q + d * l * .30 + (A([r * 1.0, 0, 0]) if not pouce else A([0, 0, r])), (.014, l * .26, r * .62) if not pouce else (r * .62, l * .26, .014), mat=ROUGE, bis=.005, os=o, nom='jointure'))
        q = e
for nom, z, l in (('Index', .135, 1.0), ('Middle', .045, 1.06), ('Ring', -.045, 1.02), ('Little', -.133, .9)):
    doigt(nom, m0 + A([.035, -.245, z]), [(-.10, -1, 0), (-.75, -1, 0), (-1, -.55, 0)], [.115 * l, .095 * l, .09 * l], .043)
doigt('Thumb', m0 + A([-.05, -.09, .19]), [(-.35, -.75, .55), (-.5, -1, .1)], [.12, .12], .045)

# poings plus gros que nature, comme sur la planche
G = 1.42
for p in pieces:
    if p.os == 'LeftHand' or any(f in p.os for f in ('Index', 'Middle', 'Ring', 'Little', 'Thumb')): p.V = [poignet + (v - poignet) * G for v in p.V]
OS = {n: poignet + (v - poignet) * G for n, v in OS.items()}

# ================ os (positions au repos)
OS.update({'Hips': P(0, 880, 0), 'Spine': P(0, 850, 0), 'Chest': P(0, 720, 0), 'Neck': P(0, 450, .16), 'Head': P(0, 390, .30),
    'LeftShoulder': P(250, 420, -.02), 'LeftUpperArm': epaule, 'LeftLowerArm': coude, 'LeftHand': poignet, 'LeftUpperLeg': hanche, 'LeftLowerLeg': genou, 'LeftFoot': chev, 'LeftToes': P(290, 1455, .26)})
PAR = {'Spine': 'Hips', 'Chest': 'Spine', 'Neck': 'Chest', 'Head': 'Neck', 'LeftShoulder': 'Chest', 'LeftUpperArm': 'LeftShoulder', 'LeftLowerArm': 'LeftUpperArm', 'LeftHand': 'LeftLowerArm',
    'LeftUpperLeg': 'Hips', 'LeftLowerLeg': 'LeftUpperLeg', 'LeftFoot': 'LeftLowerLeg', 'LeftToes': 'LeftFoot'}
for f in ('Index', 'Middle', 'Ring', 'Little'): PAR['Left%sProximal' % f] = 'LeftHand'; PAR['Left%sIntermediate' % f] = 'Left%sProximal' % f; PAR['Left%sDistal' % f] = 'Left%sIntermediate' % f
PAR['LeftThumbProximal'] = 'LeftHand'; PAR['LeftThumbDistal'] = 'LeftThumbProximal'
