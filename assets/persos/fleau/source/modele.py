# Fléau : guerrier à pointes, d'après la planche fournie. Côté gauche du robot (+x) modelé, puis reflété. Regarde vers +z.
from outils import *
pieces = []
def aj(p, centre=False):
    p.centre = centre; pieces.append(p); return p
BL, SO, LU, AC = 0, 1, 2, 3      # blindage, mécanique sombre, lumière, acier nu des pointes
ROUGE = 4                        # plaque peinte en rouge
CR = [(0, 1), (.5, .84), (.86, .52), (1, .1), (.95, -.4), (.6, -.88), (0, -1), (-.6, -.88), (-.95, -.4), (-1, .1), (-.86, .52), (-.5, .84)]
OC = [(.55, 1), (1, .5), (1, -.5), (.55, -1), (-.55, -1), (-1, -.5), (-1, .5), (-.55, 1)]
def anneau(y, cx, w, zf, zb, forme=CR):
    zc = (zf + zb) / 2; h = (zf - zb) / 2; return [P(cx + a * w, y, zc + b * h) for a, b in forme]
def corps(st, forme=CR, **k): return loft([anneau(*s, forme=forme) for s in st], **k)
def sym(l): return [A([-v[0], v[1], v[2]]) for v in l[::-1]]      # moitié gauche d'une ligne partant du centre

# ================ TÊTE
T = dict(os='Head')
aj(corps([(97, 0, 16, .20, .05), (112, 0, 38, .255, -.01), (138, 0, 50, .285, -.05), (170, 0, 54, .285, -.065), (205, 0, 53, .27, -.055), (235, 0, 47, .25, -.02), (258, 0, 36, .235, .04)], mat=BL, bis=.007, nom='crane', **T), True)
aj(bande([P(0, 90, .06), P(0, 92, .19), P(0, 118, .285), P(0, 150, .325), P(0, 172, .345)], [P(15, 100, .06), P(15, 101, .185), P(17, 124, .268), P(20, 150, .305), P(4, 176, .335)], A([-.004, -.03, -.03]), mat=BL, bis=.004, nom='cimier', **T))
aj(pointe([P(0, 100, .1), P(0, 72, .02)], .035, .013, 4, (1, 0, 0), mat=BL, bis=.003, nom='crete', **T), True)
for y, w in [(120, 30), (118, 44)]: aj(tuyau([P(w, y, .24 - w * .0012), P(w + 5, y - 6 + w * .1, .12), P(w + 4, y + w * .25, -.0)], .007, 6, mat=SO, nom='nervure', **T))
# front en V qui descend entre les yeux
aj(coque([P(0, 168, .35), P(0, 216, .375), P(16, 160, .335), P(24, 192, .335), P(55, 158, .22), P(57, 176, .21), P(36, 150, .295)],
    [[0, 1, 3, 2], [2, 3, 6], [6, 3, 5, 4]], (0, 0, -.05), mat=BL, bis=.005, nom='front', **T))
# yeux
aj(enveloppe([P(6, 216, .345), P(6, 226, .338), P(48, 181, .262), P(52, 190, .247), P(26, 211, .31), P(28, 196, .315), P(6, 216, .26), P(48, 184, .20)], mat=LU, bis=.003, nom='oeil', **T))
aj(coque([P(54, 178, .235), P(30, 212, .31), P(27, 222, .31), P(58, 198, .20), P(56, 214, .20), P(34, 232, .285)], [[0, 1, 2, 3], [3, 2, 5, 4]], (0, 0, -.05), mat=BL, bis=.004, nom='pommette', **T))
# masque rouge et croc
aj(coque([P(0, 224, .368), P(0, 262, .352), P(27, 209, .315), P(24, 236, .305), P(17, 262, .305), P(9, 254, .335)], [[0, 1, 5, 3], [0, 3, 2], [3, 5, 4]], (0, 0, -.05), mat=ROUGE, bis=.004, nom='masque', **T))
aj(coque([P(0, 254, .365), P(0, 292, .335), P(11, 262, .33), P(9, 280, .305)], [[0, 1, 3, 2]], (0, 0, -.05), mat=AC, bis=.004, nom='croc', **T))
j = aj(coque([P(56, 208, .18), P(58, 214, .07), P(52, 246, .10), P(48, 240, .20), P(28, 236, .28), P(20, 262, .295), P(12, 282, .285), P(30, 268, .22)],
    [[0, 3, 2, 1], [0, 4, 3], [3, 4, 5, 7], [5, 6, 7], [3, 7, 2]], (-.03, 0, -.035), mat=BL, bis=.005, nom='machoire', **T))
for i in range(3): aj(enveloppe([P(31 + i * 6, 246 + 5 * i * 0 + a, .262 - i * .024 + b) + A([c, 0, 0]) for a in (-7, 7) for b in (0, .012) for c in (-.004, .004)], mat=SO, bis=.001, nom='ouie', **T))
aj(disque(P(53, 200, .075), (1, .0, .05), .068, .045, mat=BL, nom='oreille', gorge=SO, **T))
aj(pointe([P(60, 208, .10), P(74, 180, .03), P(93, 138, -.11)], .055, .016, 4, (1, 0, 0), mat=AC, bis=.003, nom='aileron', **T))
aj(pointe([P(36, 164, .245), P(52, 132, .19), P(73, 92, .08), P(72, 62, .0), P(57, 18, -.09)], .052, .043, 6, mat=AC, bis=.005, nom='corne', **T))
aj(pointe([P(38, 168, .262), P(53, 135, .215), P(66, 112, .15)], .030, .022, 4, mat=BL, bis=.003, nom='corne_plaque', **T))

# ================ COU
C = dict(os='Neck')
aj(souffle(P(0, 322, .0), P(0, 246, .09), .085, 7, mat=SO, nom='cou', **C), True)
for a in (.5, 1.25, 2.2): aj(tuyau([P(0, 318, .0) + A([np.sin(a) * .115, 0, np.cos(a) * .12]), P(0, 285, .05) + A([np.sin(a) * .10, 0, np.cos(a) * .10]), P(0, 246, .09) + A([np.sin(a) * .085, 0, np.cos(a) * .08])], .014, 8, mat=SO if a != .5 else ROUGE, nom='cable_cou', **C))

# ================ TORSE
K = dict(os='Chest')
aj(corps([(262, 0, 62, .10, -.20), (300, 0, 100, .20, -.25), (380, 0, 112, .24, -.27), (440, 0, 96, .24, -.24), (480, 0, 74, .20, -.18)], mat=SO, bis=.01, nom='torse', **K), True)
p = aj(coque([P(0, 352, .365), P(0, 392, .43), P(0, 418, .41), P(45, 320, .325), P(112, 309, .20), P(131, 335, .13), P(135, 384, .16), P(115, 397, .23), P(42, 412, .365), P(56, 362, .40), P(100, 356, .30)],
    [[0, 1, 9, 3], [1, 2, 8, 9], [3, 9, 10, 4], [4, 10, 5], [5, 10, 6], [6, 10, 7], [10, 9, 8, 7]], (-.0, 0, -.06), mat=BL, bis=.007, nom='pectoral', **K))
# logement des yeux du torse
p = aj(coque([P(24, 418, .39), P(116, 391, .232), P(139, 398, .13), P(137, 440, .11), P(108, 446, .238), P(60, 455, .32), P(30, 440, .374)], [[0, 1, 4, 5, 6], [1, 2, 3, 4]], (0, 0, -.09), mat=BL, bis=.006, nom='logement', **K))
p.creuse(p.face(P(70, 425, .3), (0, 0, 1)), .025, .022, LU, SO)
aj(bande([P(48, 428, .348), P(106, 412, .25)], [P(48, 431.5, .348), P(106, 415.5, .25)], (0, 0, -.02), mat=SO, bis=.0015, nom='grille', **K))
aj(coque([P(0, 410, .455), P(0, 438, .47), P(0, 472, .40), P(38, 430, .385), P(20, 452, .385)], [[0, 1, 3], [1, 2, 4, 3]], (0, 0, -.08), mat=BL, bis=.006, nom='sternum', **K))
p = aj(coque([P(139, 402, .12), P(141, 405, -.06), P(132, 470, -.05), P(120, 478, .08), P(98, 500, .10), P(98, 466, .20)], [[0, 3, 2, 1], [0, 5, 4, 3]], (-.05, 0, -.02), mat=BL, bis=.006, nom='flanc', **K))
p.creuse(p.face(P(115, 470, .13), (.4, 0, 1)), .03, .012, SO)
aj(enveloppe([P(110 + a, 455 + b - a * .4, .165 + c - a * .002) for a in (-6, 6) for b in (-8, 8) for c in (0, .03)], mat=LU, bis=.002, nom='voyant', **K))
# col
H = [P(0, 335, .335), P(34, 308, .325), P(62, 296, .25), P(82, 252, .10), P(80, 232, -.06), P(52, 226, -.19), P(0, 224, -.24)]
B = [P(0, 372, .355), P(36, 345, .345), P(70, 322, .27), P(94, 300, .10), P(94, 290, -.08), P(60, 286, -.22), P(0, 284, -.27)]
aj(coque(H + B, [[i, i + 1, i + 8, i + 7] for i in range(6)], A([[-.02, 0, -.03]] * 3 + [[-.04, 0, 0]] * 2 + [[-.02, 0, .035]] * 2 + [[-.02, 0, -.03]] * 3 + [[-.04, 0, 0]] * 2 + [[-.02, 0, .035]] * 2) * A([1, 1, 1]), mat=BL, bis=.006, nom='col', **K))
p = aj(enveloppe([P(74, 262, .13), P(118, 268, .11), P(124, 312, .17), P(76, 312, .22), P(74, 262, -.12), P(120, 268, -.12), P(126, 316, -.15), P(74, 316, -.15)], mat=BL, bis=.008, nom='trapeze', **K))
p.creuse(p.face(P(100, 290, .16), (0, .2, 1)), .022, .03, SO); aj(enveloppe([P(x + a, 298 + b, .165 + c) for x in (94,) for a in (-7, 7) for b in (-9, 9) for c in (-.03, .0)], mat=LU, bis=.002, nom='voyant2', **K))
# dos
p = aj(coque([P(0, 250, -.30), P(0, 330, -.40), P(0, 395, -.40), P(0, 440, -.33), P(34, 256, -.29), P(42, 330, -.375), P(38, 388, -.37)], [[0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 3]], (0, 0, .09), mat=BL, bis=.007, nom='dorsale', **K))
aj(coque([P(0, 268, -.335), P(0, 318, -.40), P(22, 272, -.325), P(28, 318, -.385)], [[0, 2, 3, 1]], (0, 0, .05), mat=BL, bis=.005, nom='dorsale2', **K))
aj(enveloppe([P(a, 440 + b + abs(a) * .3, z) for a in (-34, 34) for b in (-10, 22) for z in (-.23, -.315)], mat=SO, bis=.006, nom='fente_dos', **K), True)
for y in (437, 452): aj(enveloppe([P(a, y + b, z) for a in (-24, 24) for b in (-4, 4) for z in (-.28, -.327)], mat=LU, bis=.002, nom='lum_dos', **K), True)
p = aj(enveloppe([P(50, 276, -.18), P(120, 284, -.12), P(136, 330, -.10), P(134, 392, -.10), P(100, 420, -.16), P(52, 400, -.20), P(58, 292, -.32), P(112, 296, -.30), P(124, 340, -.30), P(114, 384, -.31), P(62, 384, -.35)], mat=BL, bis=.009, nom='omoplate', **K))
aj(tour(P(90, 318, -.29), P(94, 304, -.37), [(.085, 0), (.085, .5), (.07, .75), (.058, .75), (.052, .55), (.0, .55)], 20, mat=BL, nom='socle', **K))
aj(pointe([P(91, 314, -.31), P(108, 252, -.38), P(127, 185, -.46), P(146, 122, -.58)], .062, .038, 6, (1, 0, 0), mat=AC, bis=.005, nom='pic_dos', **K))
a, b = P(96, 408, -.26), P(118, 478, -.42)
aj(tour(a, b, [(.10, 0), (.115, .15), (.115, .34), (.095, .38), (.095, .44), (.105, .48), (.105, .62), (.088, .66), (.088, .74), (.094, .78), (.080, 1), (.066, 1), (.056, .8), (.045, .72), (.0, .72)], 22, mat=SO, nom='tuyere', **K))
p = pieces[-1]
for i in range(len(p.F)):
    if i // 22 in (1, 5): p.M[i] = BL
    if i // 22 in (12, 13): p.M[i] = LU
p.M[-1] = LU; p.M[-2] = LU
for q, n in [((22, 372, .41), (.15, .2, 1)), ((104, 330, .235), (.5, .3, 1)), ((123, 372, .20), (.7, 0, 1)), ((70, 334, .352), (.3, .4, 1)), ((56, 402, .378), (.3, 0, 1))]: aj(rivet(P(*q), n, **K))
for q in [(74, 300, -.335), (112, 372, -.31), (70, 372, -.352)]: aj(rivet(P(*q), (.1, .1, -1), .013, **K))

# ================ ABDOMEN
S = dict(os='Spine')
aj(corps([(440, 0, 66, .20, -.15), (500, 0, 58, .19, -.13), (560, 0, 54, .17, -.12), (625, 0, 62, .16, -.12)], mat=SO, bis=.008, nom='ventre', os='Spine'), True)
for i, (y, w, z) in enumerate([(476, 78, .335), (514, 70, .30), (552, 64, .275), (590, 60, .26)]):
    o = 'Chest' if i == 0 else 'Spine'
    aj(bande([P(0, y - 26, z - .012), P(24, y - 38, z - .035), P(46, y - 52, z - .09)], [P(0, y + 24, z + .012), P(25, y + 7, z - .015), P(47, y - 14, z - .075)], (0, 0, -.045), mat=BL, bis=.005, nom='abdo', os=o))
    aj(bande([P(66, y - 58, z - .13), P(w + 10, y - 60, z - .24), P(w + 6, y - 56, -.06)], [P(64, y - 28, z - .125), P(w + 6, y - 28, z - .24), P(w + 2, y - 26, -.06)], (-.04, 0, -.01), mat=BL if i % 2 == 0 else SO, bis=.004, nom='cote', os=o))
    aj(enveloppe([P(52 + a + b * .25, y - 34 + b, z - .095 + c) for a in (-3.5, 3.5) for b in (-14, 12) for c in (-.05, .012)], mat=LU, bis=.003, nom='lum_ventre', os=o))
    aj(bande([P(0, y - 20, -.185 - (.02 if i == 0 else 0)), P(26, y - 34, -.175), P(50, y - 42, -.12)], [P(0, y + 22, -.20), P(27, y + 2, -.185), P(52, y - 12, -.125)], (0, 0, .04), mat=BL, bis=.005, nom='vertebre', os=o))
    aj(tuyau([P(57, y - 45, -.13), P(62, y - 25, -.12), P(57, y - 5, -.13)], .014, 8, mat=SO, nom='durite', os=o))

# ================ BASSIN
B_ = dict(os='Hips')
aj(corps([(612, 0, 58, .15, -.14), (650, 0, 76, .16, -.16), (700, 0, 58, .13, -.14), (752, 0, 26, .08, -.09)], mat=SO, bis=.01, nom='bassin', **B_), True)
for s in (1, -1):
    z = lambda v: v if s > 0 else -v * .92
    p = aj(coque([P(34, 640, z(.235)), P(100, 572, z(.13)), P(122, 598, z(.10)), P(116, 622, z(.105)), P(40, 688, z(.215))], [[0, 1, 2, 3, 4]], (0, 0, -.05 * s), mat=BL, bis=.007, nom='ceinture', **B_))
    p.creuse(p.face(P(80, 625, z(.17)), (.2, 0, s)), .018, .008)
    aj(coque([P(0, 622, z(.25)), P(0, 700, z(.285)), P(0, 782, z(.16)), P(38, 628, z(.24)), P(44, 690, z(.215)), P(20, 776, z(.13))], [[0, 1, 4, 3], [1, 2, 5, 4]], (0, 0, -.06 * s), mat=BL, bis=.007, nom='bouclier_bassin', **B_))
    aj(coque([P(0, 636, z(.272)), P(0, 690, z(.297)), P(24, 640, z(.262)), P(17, 684, z(.27))], [[0, 1, 3, 2]], (0, 0, -.03 * s), mat=BL, bis=.004, nom='bassin_plaque', **B_))
aj(bande([P(103, 574, .13), P(116, 580, 0), P(103, 574, -.12)], [P(124, 612, .10), P(134, 616, 0), P(124, 612, -.09)], (-.05, 0, 0), mat=BL, bis=.006, nom='hanche_cote', **B_))
aj(boule(P(88, 678, 0), .135, mat=SO, nom='rotule', **B_))
for q in [(98, 594, .155), (52, 660, .225)]: aj(rivet(P(*q), (.3, 0, 1), .011, **B_))

# ================ JAMBE
U = dict(os='LeftUpperLeg'); hanche, genou, chev = P(88, 678, 0), P(151, 1008, 0), P(184, 1362, -.09)
aj(cyl(P(96, 700, 0), P(146, 990, 0), .10, mat=SO, nom='femur', **U))
for a in (0, 1, 2): aj(tuyau([P(66 + a * 12, 700, .13 - a * .01), P(58 + a * 14, 735, .16 - a * .01), P(74 + a * 14, 790, .15)], .017, 8, mat=SO, nom='muscle', **U))
p = aj(corps([(712, 128, 44, .165, -.15), (762, 110, 70, .225, -.185), (850, 113, 72, .235, -.18), (925, 125, 60, .20, -.135), (960, 131, 50, .165, -.10)], mat=BL, bis=.009, nom='cuisse', **U))
p.creuse(p.face(P(66, 850, .15), (-.7, 0, .8)), .022, .010); p.creuse(p.face(P(110, 850, -.17), (.2, 0, -1)), .02, .01); p.creuse(p.face(P(125, 940, .19), (.3, 0, 1)), .014, .008)
aj(coque([P(124, 618, .02), P(166, 684, .13), P(187, 765, .12), P(188, 905, .07), P(176, 945, .0), P(188, 905, -.07), P(187, 765, -.12), P(166, 684, -.11), P(197, 780, 0), P(196, 900, 0), P(172, 690, .01)],
    [[0, 1, 10], [0, 10, 7], [1, 2, 8, 10], [10, 8, 6, 7], [2, 3, 9, 8], [8, 9, 5, 6], [3, 4, 9], [9, 4, 5]], (-.05, 0, 0), mat=BL, bis=.007, nom='cuisse_cote', **U))
aj(disque(P(172, 700, .0), (1, .25, 0), .062, .035, mat=BL, gorge=SO, nom='pivot_hanche', **U))
for q, n in [((118, 730, .20), (0, .2, 1)), ((140, 880, .222), (.3, 0, 1)), ((88, 772, .205), (-.3, .1, 1)), ((190, 800, .06), (1, 0, .4)), ((190, 880, .035), (1, 0, .4))]: aj(rivet(P(*q), n, .012, **U))

L = dict(os='LeftLowerLeg')
aj(cyl(P(112, 1006, 0), P(192, 1010, 0), .085, mat=SO, nom='axe_genou', **L))
aj(disque(P(112, 1006, 0), (-1, 0, 0), .098, .04, mat=BL, nom='disque_genou', **L)); aj(disque(P(192, 1010, 0), (1, 0, 0), .098, .04, mat=BL, nom='disque_genou', **L))
aj(coque([P(151, 912, .33), P(151, 1000, .262), P(151, 1094, .17), P(126, 985, .15), P(177, 985, .15), P(122, 1040, .12), P(181, 1040, .12), P(151, 960, .315)],
    [[0, 3, 7], [0, 7, 4], [7, 3, 1], [7, 1, 4], [3, 5, 1], [1, 6, 4], [1, 5, 2], [1, 2, 6]], (0, -.02, -.06), mat=AC, bis=.006, nom='genouillere', **L))
p = aj(corps([(1042, 151, 52, .10, -.13), (1068, 151, 62, .14, -.21), (1128, 153, 64, .15, -.255), (1190, 158, 50, .135, -.215), (1270, 169, 39, .10, -.175), (1322, 178, 45, .095, -.175), (1342, 180, 41, .08, -.16)], mat=BL, bis=.009, nom='tibia', **L))
p.creuse(p.face(P(150, 1230, -.19), (.2, 0, -1)), .016, .012, SO)
aj(coque([P(112, 1052, .115), P(151, 1098, .20), P(191, 1052, .115), P(151, 1178, .175), P(120, 1100, .125), P(183, 1100, .125)], [[0, 4, 1], [4, 3, 1], [1, 3, 5], [1, 5, 2]], (0, 0, -.045), mat=ROUGE, bis=.005, nom='chevron', **L))
for s, x in ((1, 214), (-1, 90)):
    aj(coque([P(x, 1062, .05), P(x + s * 5, 1115, .06), P(x - s * 8, 1172, .03), P(x - s * 6, 1172, -.12), P(x + s * 5, 1115, -.17), P(x, 1062, -.12)], [[0, 1, 4, 5], [1, 2, 3, 4]], (-.045 * s, 0, 0), mat=BL, bis=.007, nom='mollet', **L))
    aj(rivet(P(x + s * 3.5, 1088, .02), (s, .1, 0), .011, **L))
aj(pointe([P(153, 1112, -.21), P(154, 1150, -.32), P(155, 1222, -.42)], .065, .05, 6, mat=AC, bis=.005, nom='ergot', **L))
for s, x, y in ((1, 212, 1260), (-1, 112, 1262)): aj(pointe([P(184 + s * 30, 1345, -.13), P(184 + s * 38, 1305, -.21), P(184 + s * (46 if s > 0 else 62), y, -.31)], .042, .016, 4, (1, 0, 0), mat=AC, bis=.004, nom='eperon', **L))
aj(cyl(P(150, 1362, -.09), P(218, 1362, -.09), .07, mat=SO, nom='axe_cheville', **L))

F_ = dict(os='LeftFoot')
aj(disque(P(218, 1362, -.09), (1, 0, 0), .078, .035, mat=BL, nom='disque_chev', **F_)); aj(disque(P(150, 1362, -.09), (-1, 0, 0), .078, .035, mat=BL, nom='disque_chev', **F_))
aj(enveloppe([P(158, 1352, .02), P(222, 1352, .02), P(150, 1398, .13), P(234, 1398, .13), P(150, 1412, .10), P(236, 1412, .10), P(156, 1362, -.03), P(224, 1362, -.03), P(154, 1408, -.05), P(230, 1408, -.05)], mat=BL, bis=.008, nom='cou_pied', **F_))
aj(enveloppe([P(160, 1385, -.12), P(214, 1385, -.12), P(152, 1478, -.12), P(222, 1478, -.12), P(158, 1400, -.27), P(216, 1400, -.27), P(150, 1478, -.33), P(224, 1478, -.33)], mat=BL, bis=.009, nom='talon', **F_))
aj(enveloppe([P(156, 1405, -.14), P(232, 1405, -.14), P(154, 1405, .11), P(240, 1405, .11), P(150, 1446, .20), P(246, 1446, .20), P(152, 1470, .20), P(244, 1470, .20), P(158, 1470, -.14), P(228, 1470, -.14)], mat=SO, bis=.008, nom='pied', **F_))
O = dict(os='LeftToes')
for x, d, w, l in ((166, -10, 20, .36), (198, 2, 22, .42), (232, 16, 20, .35)):
    aj(coque([P(x - w * .8, 1428, .13), P(x + w * .8, 1428, .13), P(x, 1418, .15), P(x - w + d * .4, 1462, .24), P(x + w + d * .4, 1462, .24), P(x + d * .4, 1434, .26), P(x + d, 1478, l), P(x - w + d * .3, 1479, .15), P(x + w + d * .3, 1479, .15)],
        [[2, 5, 3, 0], [2, 1, 4, 5], [5, 6, 3], [5, 4, 6], [0, 3, 7], [1, 8, 4], [3, 6, 7], [4, 8, 6]], (0, .0, -.035), mat=AC, bis=.005, nom='griffe_pied', **O))

# ================ ÉPAULE
E_ = dict(os='LeftShoulder')      # l'épaulière suit à moitié le bras (voir pose())
AR = [(np.cos(a), np.sin(a)) for a in np.linspace(-.32, np.pi + .32, 11)] + [(-.45, -.62), (.45, -.62)]
def arche(x, y, rz, ry, zc=-.02): return [P(x, y, zc) + A([0, b * ry, a * rz]) for a, b in AR]
epaule = P(188, 335, -.02)
aj(loft([arche(136, 318, .20, .185), arche(146, 312, .235, .215), arche(172, 308, .245, .225), arche(212, 312, .235, .20), arche(250, 322, .19, .155), arche(276, 334, .12, .095)], mat=BL, bis=.009, nom='epauliere', **E_))
aj(loft([arche(128, 316, .235, .215), arche(140, 312, .262, .24), arche(150, 311, .258, .236), arche(154, 311, .235, .215)], mat=BL, bis=.006, nom='bord_epaule', **E_))
aj(bande([P(196, 356, .205), P(258, 346, .15), P(280, 344, -.02), P(258, 346, -.19), P(196, 356, -.245)], [P(206, 392, .235), P(284, 398, .165), P(303, 402, -.02), P(284, 398, -.205), P(206, 392, -.275)], (-.035, .0, 0), mat=BL, bis=.007, nom='jupe', **E_))
aj(bande([P(186, 350, .22), P(228, 338, .205), P(262, 330, .13)], [P(180, 388, .225), P(224, 366, .22), P(268, 352, .145)], (-.01, 0, -.04), mat=BL, bis=.006, nom='bavette', **E_))
aj(bande([P(262, 330, -.17), P(228, 338, -.245), P(186, 350, -.26)], [P(268, 352, -.185), P(224, 366, -.26), P(180, 388, -.265)], (-.01, 0, .04), mat=BL, bis=.006, nom='bavette', **E_))
aj(pointe([P(226, 262, -.02), P(262, 222, -.02), P(280, 185, -.025), P(291, 130, -.03)], .088, .075, 6, mat=AC, bis=.006, nom='pic_epaule', **E_))
aj(pointe([P(262, 318, -.02), P(298, 292, -.02), P(334, 248, -.02)], .062, .055, 6, mat=AC, bis=.005, nom='pic_epaule', **E_))
aj(pointe([P(200, 292, .16), P(212, 270, .25), P(222, 238, .35)], .052, .046, 6, mat=AC, bis=.005, nom='pic_epaule', **E_))
aj(pointe([P(200, 292, -.20), P(212, 270, -.29), P(222, 238, -.39)], .052, .046, 6, mat=AC, bis=.005, nom='pic_epaule', **E_))
aj(pointe([P(176, 226, -.05), P(179, 190, -.08)], .036, .032, 6, mat=AC, bis=.004, nom='pic_epaule', **E_))
c = P(165, 340, .215); n = unit(A([-.05, -.05, 1])); aj(tour(c - n * .02, c + n * .022, [(.040, 0), (.040, .7), (.034, 1), (.026, 1), (.024, .85), (0, .85)], 20, mat=AC, nom='vis', **E_))
aj(enveloppe([c + A([a, b, d]) for a in (-.026, .026) for b in (-.005, .005) for d in (0, .024)], mat=SO, bis=.001, nom='vis_fente', **E_))

# ================ BRAS
R = dict(os='LeftUpperArm'); coude, poignet = P(224, 522, -.05), P(264, 732, -.02)
aj(boule(epaule, .125, mat=SO, nom='rotule_epaule', **R)); aj(cyl(epaule, coude, .075, mat=SO, nom='humerus', **R))
def axe(a, b, st, forme=CR, **k):      # segment le long de a->b : (t, demi-largeur, avant, arrière)
    d = b - a; s = unit(np.cross(d, A([0, 0, 1.0]))) * -1; f = unit(np.cross(d, s)); f = f if f[2] > 0 else -f; s = s if s[0] > 0 else -s
    return loft([[a + d * t + s * u * w + f * ((zf + zb) / 2 + v * (zf - zb) / 2) for u, v in forme] for t, w, zf, zb in st], **k)
aj(axe(epaule, coude, [(.12, .085, .10, -.10), (.3, .11, .125, -.125), (.62, .108, .125, -.12), (.76, .088, .10, -.10)], mat=BL, bis=.008, nom='biceps', **R))
p = aj(axe(epaule, coude, [(.36, .06, .15, .08), (.42, .075, .158, .08), (.62, .07, .155, .08), (.7, .05, .14, .08)], OC, mat=BL, bis=.005, nom='biceps_plaque', **R)); p.creuse(p.face(P(208, 440, .1), (0, 0, 1)), .014, .008)
aj(souffle(P(205, 455, -.04), P(222, 512, -.05), .062, 4, mat=SO, nom='gaine', **R))
aj(enveloppe([P(213 + a, 478 + b, .045 + c) for a in (-9, 9) for b in (-4, 4) for c in (0, .035)], mat=LU, bis=.002, nom='lum_bras', **R))
V_ = dict(os='LeftLowerArm')
x = unit(A([1.0, .15, 0])); aj(cyl(coude - x * .085, coude + x * .085, .068, mat=SO, nom='axe_coude', **V_))
for s in (-1, 1): aj(disque(coude + x * .085 * s, x * s, .072, .034, mat=BL, nom='disque_coude', **V_))
p = aj(axe(coude, poignet, [(.06, .075, .075, -.10), (.2, .118, .12, -.15), (.42, .122, .125, -.15), (.72, .098, .10, -.12), (.86, .085, .085, -.10)], mat=BL, bis=.009, nom='avant_bras', **V_))
p.creuse(p.face(P(232, 600, .1), (-.6, 0, .9)), .02, .010)
aj(axe(coude, poignet, [(.84, .092, .095, -.11), (.87, .10, .105, -.12), (.95, .10, .105, -.12), (.98, .085, .09, -.10)], mat=BL, bis=.006, nom='manchette', **V_))
aj(coque([P(262, 512, .06), P(292, 548, .075), P(304, 610, .07), P(303, 690, .05), P(288, 712, .03), P(262, 512, -.12), P(294, 548, -.15), P(306, 610, -.15), P(304, 690, -.12), P(288, 712, -.10), P(300, 552, -.04), P(314, 612, -.04), P(312, 688, -.035)],
    [[0, 1, 10, 6, 5], [1, 2, 11, 10], [10, 11, 7, 6], [2, 3, 12, 11], [11, 12, 8, 7], [3, 4, 9, 8, 12]], (-.05, 0, 0), mat=BL, bis=.007, nom='brassard', **V_))
p = aj(enveloppe([P(234 + a * .7 + b * .12, 630 + b, .085 + c) for a, b in ((-13, -34), (13, -40), (17, 34), (-9, 40)) for c in (0, .05 - a * .0007)], mat=BL, bis=.005, nom='cadre_lum', **V_)); p.creuse(p.face(P(236, 630, .135), (0, 0, 1)), .011, .018, LU, SO)
for y, q in ((556, (300, 448, -.16)), (596, (340, 516, -.21)), (644, (339, 590, -.23)), (690, (335, 652, -.21))):
    a = P(300, y, -.07); b = P(*q); aj(pointe([a, a * .5 + b * .5 + P(12, 1480 + 12, 0), b], .058 if y < 600 else .046, .03, 4, (0, 0, 1), mat=AC, bis=.004, nom='lame', **V_))
for q, n in [((262, 560, .102), (.2, 0, 1)), ((276, 690, .075), (.3, 0, 1)), ((305, 630, .03), (1, 0, .4))]: aj(rivet(P(*q), n, .010, **V_))

# ================ MAIN (paume vers la cuisse, griffes vers le bas)
N_ = dict(os='LeftHand'); m0 = P(265, 742, -.02)
aj(cyl(P(264, 722, -.02), P(265, 752, -.02), .052, mat=SO, nom='poignet', **N_))
aj(enveloppe([m0 + A(v) for v in [(-.035, 0, .06), (.035, 0, .06), (-.035, 0, -.06), (.035, 0, -.06), (-.042, -.06, .098), (.042, -.06, .098), (-.042, -.06, -.09), (.042, -.06, -.09), (-.034, -.135, .092), (.034, -.135, .092), (-.034, -.135, -.088), (.034, -.135, -.088)]], mat=SO, bis=.007, nom='paume', **N_))
aj(enveloppe([m0 + A(v) for v in [(.03, -.015, .055), (.03, -.015, -.055), (.03, -.125, .08), (.03, -.125, -.078), (.056, -.03, .04), (.056, -.03, -.04), (.056, -.11, .06), (.056, -.11, -.058)]], mat=BL, bis=.005, nom='dos_main', **N_))
OS = {}
def doigt(nom, p, dirs, longs, r):
    q = p
    for i, (d, l) in enumerate(zip(dirs, longs)):
        seg = ['Proximal', 'Intermediate', 'Distal'][i] if len(dirs) == 3 else ['Proximal', 'Distal'][i]
        o = 'Left' + nom + seg; OS[o] = q; d = unit(A(d, float)); e = q + d * l
        aj(cyl(q - A([0, 0, r * .95]) if nom != 'Thumb' else q - A([r, 0, 0]), q + A([0, 0, r * .95]) if nom != 'Thumb' else q + A([r, 0, 0]), r * .82, 10, mat=SO, os=o, nom='phalange_axe'))
        if i < len(dirs) - 1:
            s, f, _ = repere(d); aj(loft([[q + d * l * t + s * a * r * w + f * b * r * w for a, b in OC] for t, w in ((.12, .78), (.25, 1), (.75, .95), (.92, .74))], mat=BL, bis=.003, os=o, nom='phalange'))
        else: aj(pointe([q, q * .45 + e * .55 + A([.006, 0, 0]), e], r * 1.12, r * 1.05, 6, mat=AC, bis=.003, os=o, nom='griffe'))
        q = e
for nom, z, l in (('Index', .072, 1.0), ('Middle', .025, 1.08), ('Ring', -.023, 1.02), ('Little', -.069, .86)):
    doigt(nom, m0 + A([0, -.14, z]), [(.06, -1, z * .6), (-.22, -1, z * .5), (-.5, -1, z * .3)], [.072 * l, .058 * l, .078 * l], .0215)
doigt('Thumb', m0 + A([-.02, -.05, .095]), [(-.25, -.75, .7), (-.35, -1, .35)], [.075, .085], .024)

# ================ os (positions au repos), mêmes noms que le squelette de Titan
OS.update({'Hips': P(0, 668, 0), 'Spine': P(0, 612, 0), 'Chest': P(0, 490, 0), 'Neck': P(0, 312, 0), 'Head': P(0, 256, .07),
    'LeftShoulder': P(110, 325, -.02), 'LeftUpperArm': epaule, 'LeftLowerArm': coude, 'LeftHand': poignet, 'LeftUpperLeg': hanche, 'LeftLowerLeg': genou, 'LeftFoot': chev, 'LeftToes': P(200, 1455, .15)})
PAR = {'Spine': 'Hips', 'Chest': 'Spine', 'Neck': 'Chest', 'Head': 'Neck', 'LeftShoulder': 'Chest', 'LeftUpperArm': 'LeftShoulder', 'LeftLowerArm': 'LeftUpperArm', 'LeftHand': 'LeftLowerArm',
    'LeftUpperLeg': 'Hips', 'LeftLowerLeg': 'LeftUpperLeg', 'LeftFoot': 'LeftLowerLeg', 'LeftToes': 'LeftFoot'}
for f in ('Index', 'Middle', 'Ring', 'Little'): PAR['Left%sProximal' % f] = 'LeftHand'; PAR['Left%sIntermediate' % f] = 'Left%sProximal' % f; PAR['Left%sDistal' % f] = 'Left%sIntermediate' % f
PAR['LeftThumbProximal'] = 'LeftHand'; PAR['LeftThumbDistal'] = 'LeftThumbProximal'
