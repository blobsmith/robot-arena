# Mastodonte : robot d'assaut lourd, modelé d'après la planche (cotes relevées sur la grille). Côté gauche (+x) modelé, puis reflété. Regarde vers +z.
from outils import *
pieces = []; ici = 'Chest'
BL, SO, LU, AC, ROUGE = 0, 1, 2, 3, 4      # blindage, mécanique sombre, lumière, acier nu, peinture rouge
OC = [(.6, 1), (1, .55), (1, -.55), (.6, -1), (-.6, -1), (-1, -.55), (-1, .55), (-.6, 1)]
def J(x, y, p): return P(x, y, (p + 15) / 450.0)      # x depuis l'axe, y vers le bas (vue de face), p vers l'avant (vue de profil)
def JJ(L): return [J(*q) for q in L]
def aj(p, centre=False): p.centre = centre; p.os = ici; pieces.append(p); return p
def cr(p, pt, n, marge, prof, mat=None, bord=None): return p.creuse(p.face(A(pt, float), n), marge, prof, mat, bord)
def base(z, haut=(0, 1, 0)):
    z = unit(A(z, float)); x = np.cross(A(haut, float), z)
    if np.linalg.norm(x) < .05: x = np.cross(A([0, 0, 1.]), z)
    x = unit(x); return x, np.cross(z, x), z
def boite(c, d, r=None, **k):
    x, y = (A([1., 0, 0]), A([0, 1., 0])) if r is None else (unit(A(r[0], float)), unit(A(r[1], float)))
    z = unit(np.cross(x, y)); y = np.cross(z, x); c = A(c, float)
    return enveloppe([c + x * a * d[0] + y * b * d[1] + z * e * d[2] for a in (-1, 1) for b in (-1, 1) for e in (-1, 1)], **k)
def bloc(c, d, ch=.06, r=None, **k):      # pavé aux coins coupés
    x, y = (A([1., 0, 0]), A([0, 1., 0])) if r is None else (unit(A(r[0], float)), unit(A(r[1], float)))
    z = unit(np.cross(x, y)); c = A(c, float); w, h, e = d
    pf = [(w, h - ch), (w - ch, h), (-w + ch, h), (-w, h - ch), (-w, -h + ch), (-w + ch, -h), (w - ch, -h), (w, -h + ch)]
    return loft([[c + x * a + y * b + z * s for a, b in pf] for s in (-e, e)], **k)
def fan(pts, m, ep, **k): n = len(pts); return coque(list(pts) + [m], [[i, (i + 1) % n, n] for i in range(n)], ep, **k)      # plaque à facettes autour d'un sommet
def nappe(f, nu, nv, ep, ferme=False, garde=None, **k):      # coque lisse : f(u, v) -> point, épaisseur vers l'intérieur
    U = np.arange(nu) / nu if ferme else np.linspace(0, 1, nu); W = np.linspace(0, 1, nv); G = A([[f(u, v) for v in W] for u in U]); N = np.zeros_like(G); e = 1e-3
    for i, u in enumerate(U):
        for j, v in enumerate(W):
            v = min(max(v, .004), .996); a = f(u + e, v) - f(u - e, v); b = f(u, v + e) - f(u, v - e); N[i, j] = unit(np.cross(a, b))
    if (N * (G - G.mean((0, 1)))).sum() < 0: N = -N
    F = [[i * nv + j, ((i + 1) % nu) * nv + j, ((i + 1) % nu) * nv + j + 1, i * nv + j + 1] for i in range(nu if ferme else nu - 1) for j in range(nv - 1) if garde is None or garde((i + .5) / nu, (j + .5) / (nv - 1))]
    k.setdefault('bis', .012); k['lisse'] = True; return coque(list(G.reshape(-1, 3)), F, -N.reshape(-1, 3) * ep, **k)
def ligne(P_, n):      # courbe lissée passant par les points
    P_ = [A(p, float) for p in P_]; P_ = [2 * P_[0] - P_[1]] + P_ + [2 * P_[-1] - P_[-2]]; C = []
    for i in range(1, len(P_) - 2):
        for t in np.arange(n) / n: a, b, c, d = P_[i - 1:i + 3]; C.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return C + [P_[-2]]
def tole_c(P_, F, c, ep, sym=True, **k):      # tôle : chaque face est tournée vers le dehors du centre c, l'épaisseur va vers lui ; sym : reflétée en x
    P_ = [A(q, float) for q in P_]; c = A(c, float); V = list(P_); F = [list(f) for f in F]
    if sym:
        r_ = [i if abs(q[0]) < 1e-6 else -1 for i, q in enumerate(P_)]
        for i, q in enumerate(P_):
            if r_[i] < 0: r_[i] = len(V); V.append(q * A([-1, 1, 1]))
        F = [q for f in F for q in ([[f[0], f[1], r_[f[1]], r_[f[0]]]] if len(f) == 2 else [f, [r_[i] for i in f]])]      # deux points : la face passe d'un côté à l'autre
    G = []
    for f in F:
        q = A([V[i] for i in f]); G.append(f if newell(q) @ (q.mean(0) - c) > 0 else f[::-1])
    return coque(V, G, A([unit(c * A([0, 1, 1]) + A([v[0] * .35, 0, 0]) - v) * ep for v in V]), **k)
def plan(a, b, c, x, y):      # le z du plan passant par a, b, c : garde les grandes facettes bien plates
    a, b, c = A(a, float), A(b, float), A(c, float); n = np.cross(b - a, c - a); return (x, y, a[2] - (n[0] * (x - a[0]) + n[1] * (y - a[1])) / n[2])
def pan(L, ep, F=None, **k):      # plaque plane ou pliée, épaisseur vers l'arrière
    return coque(JJ(L), F or [list(range(len(L)))], ep, **k)
def anneaux(st, **k):      # corps à huit pans : (y, centre x, demi-largeur, avant, arrière, part plate)
    R = []
    for y, c, w, f, b, u in st:
        h = (f - b) * .27; R.append(JJ([(c + w * u, y, f), (c + w, y, f - h), (c + w, y, b + h), (c + w * u, y, b), (c - w * u, y, b), (c - w, y, b + h), (c - w, y, f - h), (c - w * u, y, f)]))
    return loft(R, **k)
def moyeu(c, a, r, ep, fente=True, centre=False, mat=BL):      # gros disque d'articulation : couronne, gorge sombre, bouton fendu
    c = A(c, float); a = unit(A(a, float)); r /= 450; ep /= 450
    p = aj(tour(c - a * ep * .5, c + a * ep, [(r, 0), (r, .62), (r * .95, .76), (r * .86, .86), (r * .76, .86), (r * .74, .70), (r * .64, .70), (r * .62, .88), (r * .55, 1), (r * .2, 1.02), (0, 1.02)], 36, mat=mat, nom='moyeu'), centre)
    for i in range(len(p.F)):
        if i // 36 in (4, 5): p.M[i] = SO
    if fente: x, y, _ = base(a); aj(boite(c + a * ep * 1.02, (r * .40, r * .075, .0035), (x + y * .8, y - x * .8), mat=SO, bis=.001, nom='fente'), centre)
def tambour(a, b, r, n=4, **k):      # axe sombre à gorges
    r /= 450; q = [(r * .9, 0), (r, .03)]
    for i in range(n): u = (i + .5) / n; e = .10 / n; q += [(r, u - 2 * e), (r * .9, u - e), (r * .9, u + e), (r, u + 2 * e)]
    return aj(tour(a, b, q + [(r, .97), (r * .9, 1)], 28, mat=k.pop('mat', SO), nom='tambour'), **k)
def verin(a, b, r, centre=False):
    a = A(a, float); b = A(b, float); r /= 450; m = a + (b - a) * .58
    aj(tour(a, m, [(r * .8, 0), (r, .05), (r, .80), (r * 1.22, .83), (r * 1.22, .97), (r * .9, 1), (0, 1)], 16, mat=BL, nom='verin'), centre); aj(cyl(m - (b - a) * .02, b, r * .6, 14, mat=AC, nom='tige'), centre)
def gaine(L, r, pas=16, centre=False, mat=SO):      # tuyau annelé
    C = A(ligne(JJ(L), 16)); l = np.concatenate([[0], np.cumsum(np.linalg.norm(C[1:] - C[:-1], axis=1))]); n = max(int(l[-1] * 450 / pas), 2); R = []; at = lambda s: A([np.interp(s, l, C[:, i]) for i in range(3)])
    for i in range(n):
        for u, k in ((.04, 1), (.60, 1), (.68, .82), (.96, .82)):
            s = (i + u) / n * l[-1]; a, f, _ = repere(at(min(s + .01, l[-1])) - at(max(s - .01, 0)), (.2, .3, 1)); R.append([at(s) + (a * np.cos(q) + f * np.sin(q)) * r / 450 * k for q in np.arange(12) / 12 * 2 * np.pi])
    aj(loft(R, mat=mat, nom='gaine', lisse=True, bis=0), centre)
def vis(L, n, r=7.5, centre=False):
    for q in L: aj(rivet(J(*q), n, r / 450 * 1.0), centre)
def feu(c, n, haut, w, h, nb, centre=False, cadre=11, prof=.020):      # feu encastré : cadre épais, fond qui brille, lamelles
    x, y, z = base(n, haut); c = A(c, float); w /= 450; h /= 450; m = cadre / 450
    p = aj(bloc(c, (w + m, h + m, .022), m * .8, (x, y), mat=SO, bis=.004, nom='cadre'), centre); p.creuse(p.face(c + z * .022, z), m * .8, prof, LU, SO)
    for i in range(nb): aj(boite(c + y * h * (2 * (i + 1) / (nb + 1) - 1) + z * .012, (w * .98, .0045, .006), (x, y + z * .3), mat=SO, bis=.001, nom='lamelle'), centre)

# ================================================================ PIED : gros sabot à pans et à crampons, talon séparé, disques de cheville
hanche, genou, chev = J(190, 890, -35), J(255, 1110, 15), J(278, 1362, -62)
def sabot(st, **k):      # (y, centre, demi-largeur, avant, arrière, recul des coins, part plate du bout)
    return loft([JJ([(c + w, y, b), (c + w, y, f - e), (c + w * u, y, f), (c - w * u, y, f), (c - w, y, f - e), (c - w, y, b)]) for y, c, w, f, b, e, u in st], **k)
ici = 'LeftToes'
p = aj(sabot([(1474, 306, 122, 234, 6, 66, .66), (1446, 306, 125, 238, 2, 66, .66), (1414, 308, 116, 222, 2, 62, .66), (1384, 316, 84, 160, 10, 38, .72), (1375, 316, 74, 142, 20, 32, .72)], mat=BL, bis=.013, nom='sabot'))
cr(p, J(316, 1398, 192), (0, .9, .5), .024, -.010)
aj(sabot([(1476, 306, 118, 226, 12, 72, .66), (1468, 306, 118, 226, 12, 72, .66)], mat=SO, bis=.004, nom='semelle'))
def crampon(x, z, n, w=17):      # crampon trapu, évasé vers le sol, plaqué sur le bord du sabot
    c = J(x, 0, z); n = unit(A(n, float)); t = A([n[2], 0, -n[0]]); H = lambda y: A([0, (1480 - y) / 450, 0]); c = c * A([1, 0, 1]); R = []
    for y, l, e in ((1480, 1.10, 13), (1452, .95, 12), (1436, .70, 5)): R.append([c + H(y) + t * w * l / 450 * a + n * q / 450 for a, q in ((1, -16), (1, e * .5), (.72, e), (-.72, e), (-1, e * .5), (-1, -16))])
    return aj(loft(R, mat=BL, bis=.0045, nom='crampon'))
for x in (232, 306, 380): crampon(x, 238, (0, 0, 1))
for s in (1, -1): crampon(306 + s * 110, 200, (s * .82, 0, .5)); crampon(306 + s * 127, 120, (s, 0, 0)); crampon(306 + s * 127, 45, (s, 0, 0))
vis([(254, 1396, 186), (378, 1396, 186)], (0, .8, .6), 6)
ici = 'LeftFoot'
def talon(st, **k): return loft([JJ([(c + w, y, f), (c + w, y, b + e), (c + w * .62, y, b), (c - w * .62, y, b), (c - w, y, b + e), (c - w, y, f)]) for y, c, w, f, b, e in st], **k)
aj(talon([(1475, 272, 103, -84, -230, 46), (1444, 272, 105, -82, -232, 46)], mat=BL, bis=.010, nom='talon'))
p = aj(talon([(1446, 272, 98, -86, -224, 42), (1420, 273, 94, -86, -214, 40), (1378, 276, 66, -92, -186, 26), (1370, 276, 58, -98, -178, 22)], mat=BL, bis=.012, nom='talon')); cr(p, J(275, 1400, -205), (0, .4, -1), .022, .008)
for x, z, n in ((225, -229, (0, 0, -1)), (319, -229, (0, 0, -1)), (170, -135, (-1, 0, 0)), (374, -135, (1, 0, 0))): crampon(x, z, n)
aj(anneaux([(1464, 288, 74, 30, -110, .8), (1428, 288, 78, 30, -110, .8)], mat=SO, bis=.008, nom='pont'))
for s in (-1, 1): aj(cyl(J(288 + s * 48, 1450, -96), J(288 + s * 48, 1442, 18), 15 / 450, 14, mat=AC, nom='tige'))
tambour(J(172, 1362, -62), J(384, 1362, -62), 50)
moyeu(J(388, 1362, -62), (1, 0, 0), 63, 17); moyeu(J(168, 1362, -62), (-1, 0, 0), 63, 17)
aj(enveloppe(JJ([(222, 1375, -40), (344, 1375, -40), (222, 1430, -100), (344, 1430, -100), (222, 1430, 10), (344, 1430, 10)]), mat=SO, bis=.008, nom='pont'))
# cou-de-pied : la grosse plaque pliée au-dessus du sabot
aj(enveloppe(JJ([(256, 1334, 74), (366, 1332, 74), (234, 1346, 10), (386, 1344, 10), (244, 1374, 128), (380, 1372, 128), (214, 1414, 104), (404, 1410, 104), (206, 1422, 4), (410, 1418, 4), (236, 1420, 128), (386, 1418, 128)]), mat=BL, bis=.011, nom='cou_pied'))
aj(enveloppe(JJ([(274, 1338, 82), (350, 1336, 82), (266, 1366, 120), (358, 1364, 120), (274, 1338, 60), (350, 1336, 60), (266, 1366, 96), (358, 1364, 96)]) + A([0, .008, .010]), mat=BL, bis=.005, nom='cou_pied')); vis([(262, 1395, 132), (364, 1394, 132)], (0, 0, 1), 6)

# ================================================================ JAMBE
ici = 'LeftLowerLeg'
aj(cyl(genou, chev, 48 / 450, 20, mat=SO, nom='os'))
tambour(J(168, 1110, 15), J(342, 1110, 15), 46); moyeu(J(346, 1110, 15), (1, 0, 0), 60, 20); moyeu(J(162, 1112, 15), (-1, 0, 0), 60, 20)
p = aj(enveloppe(JJ([(208, 1052, 172), (306, 1046, 172), (216, 1134, 194), (318, 1129, 194), (232, 1210, 138), (316, 1204, 138), (182, 1108, 118), (342, 1100, 118), (190, 1168, 104), (338, 1162, 104), (200, 1056, 122), (314, 1050, 122), (236, 1208, 98), (312, 1202, 98)]), mat=BL, bis=.011, nom='genouillere'))
vis([(224, 1070, 178), (294, 1066, 178)], (0, .1, 1), 7)
for x in (238, 306): aj(boite(J(x, 1186, 156), (.010, .028, .008), ((1, 0, 0), (0, 1, -.75)), mat=SO, bis=.002, nom='fente'))
aj(anneaux([(1160, 258, 74, 30, -60, .6), (1215, 262, 84, 60, -80, .6), (1300, 282, 84, 60, -66, .6), (1332, 290, 74, 40, -50, .6)], mat=SO, bis=.012, nom='tibia_int'))
# tôle avant : une face plate et deux ailes repliées, bas découpé en arche
V = [(214, 1214, 136), (332, 1207, 136), (372, 1302, 126), (246, 1311, 126), (166, 1162, 62), (156, 1262, 40), (172, 1330, 32), (210, 1340, 84), (366, 1150, 62), (392, 1250, 40), (404, 1318, 32), (394, 1328, 84), (160, 1200, 0), (160, 1300, -20), (392, 1196, 0), (406, 1290, -20)]
aj(tole_c(JJ(V), [[0, 1, 2, 3], [0, 3, 7, 6, 5, 4], [1, 8, 9, 10, 11, 2], [4, 5, 12], [5, 6, 13, 12], [8, 14, 9], [9, 14, 15, 10]], J(280, 1250, -20), .040, False, mat=BL, bis=.011, nom='tibia'))
vis([(228, 1230, 134), (322, 1224, 134), (256, 1296, 128), (356, 1288, 128)], (0, -.05, 1), 7)
# mollet : une coque bombée derrière, deux joues sur les côtés
p = aj(anneaux([(1122, 256, 70, -28, -98, .6), (1146, 256, 104, -10, -140, .56), (1204, 258, 122, 10, -166, .56), (1244, 262, 112, 0, -146, .56), (1258, 264, 92, -20, -122, .56)], mat=BL, bis=.013, nom='mollet')); cr(p, J(256, 1176, -152), (0, .2, -1), .030, .009)
for s, c, w in ((1, 262, 124), (-1, 258, 124)):
    O = [(-92, 1130), (18, 1138), (52, 1194), (36, 1250), (-28, 1284), (-112, 1264), (-152, 1206)]; m = A(O).mean(0)
    q = aj(enveloppe(JJ([(c + s * (w - 44), y, z) for z, y in O] + [(c + s * w, m[1] + (y - m[1]) * .94, m[0] + (z - m[0]) * .94) for z, y in O] + [(c + s * (w + 13), m[1] + (y - m[1]) * .62, m[0] + (z - m[0]) * .62) for z, y in O]), mat=BL, bis=.007, nom='joue_mollet'))
    vis([(c + s * (w + 4), y, z) for z, y in ((12, 1200), (4, 1240), (-128, 1208))], (s, 0, 0), 6)
for x in (238, 306): verin(J(x, 1268, -96), J(x - 2, 1385, -132), 15)
aj(boite(J(272, 1300, -78), (.085, .10, .03), mat=SO, bis=.006, nom='plaque_int')); 
for y in (1276, 1300, 1324): aj(boite(J(272, y, -92), (.055, .014, .012), mat=BL, bis=.003, nom='lamelle_int'))

# ================================================================ CUISSE
ici = 'LeftUpperLeg'
_J0 = J
def J(x, y, p=0): return _J0(x + (y - 960) * .19, y, p)
_JJ0 = JJ
def JJ(l): return A([J(*q) for q in l])
aj(cyl(hanche, genou, 52 / 450, 20, mat=SO, nom='os'))
aj(anneaux([(812, 246.0, 46, 10, -92, 0.6), (846, 248.0, 70, 54, -142, 0.56), (902, 240.0, 84, 74, -164, 0.56), (985, 236.0, 104, 92, -140, 0.56), (1036, 232.0, 98, 78, -98, 0.56), (1082, 228.0, 72, 50, -60, 0.56)], mat=BL, bis=.013, nom='cuisse'))
V = [(230, 838, 66), (292, 844, 66), (308, 1000, 128), (200, 1016, 128), (114, 900, 88), (212, 890, 88), (326, 1036, 90), (316, 880, 30), (119, 1000, 70), (131, 1070, 82), (180, 1046, 120), (334, 1010, 40)]
aj(tole_c(JJ(V), [[0, 1, 2, 3, 4, 5], [1, 7, 11, 6, 2], [4, 3, 10, 9, 8]], J(235, 960, -60), .042, False, mat=BL, bis=.011, nom='tole_cuisse'))
vis([(284, 866, 78), (140, 916, 96), (214, 1000, 124), (296, 984, 124)], (0, .3, 1), 7)
aj(pan([(214, 966, 117), (268, 962, 117), (262, 974, 121), (222, 978, 121)], (0, 0, -.012), mat=ROUGE, bis=.001, nom='marque'))
moyeu(J(311, 908, -50), (1, .27, 0), 66, 20)
aj(enveloppe(JJ([(330, 930, -20), (330, 930, -100), (334, 1030, 20), (334, 1030, -70), (300, 920, -10), (300, 920, -110), (306, 1048, 24), (306, 1048, -78)]), mat=BL, bis=.009, nom='bande_cuisse'))
for x in (176, 208): aj(tour(J(x, 822, 34), J(x, 896, 64), [(.026, 0), (.032, .06), (.032, .34), (.026, .38), (.026, .56), (.032, .60), (.032, .94), (.026, 1)], 14, mat=SO, nom='piston'))
aj(tour(J(236, 1010, 74), J(258, 1060, 92), [(.10, 0), (.10, .3), (.088, .35), (.088, .6), (.10, .65), (.10, 1)], 18, mat=SO, nom='piston'))
for i in range(4): aj(boite(J(236 + i * 2, 1078 + i * 20, -44 + i * 6), (.085, .015, .03), mat=SO if i % 2 else BL, bis=.004, nom='lamelle_int'))

J, JJ = _J0, _JJ0

# ================================================================ BASSIN
ici = 'Hips'
aj(anneaux([(836, 0, 104, 120, -100, .6), (900, 0, 96, 130, -110, .6), (985, 0, 62, 110, -90, .6)], mat=SO, bis=.012, nom='bassin'), True)
for x0, x1, r in ((66, 96, 66), (96, 122, 78), (122, 146, 66)): aj(tour(J(x0, 906, -35), J(x1, 903, -35), [(r / 450 * .88, 0), (r / 450, .15), (r / 450, .85), (r / 450 * .88, 1)], 30, mat=SO, nom='rotule'))
def coque_bassin(z, V, F, **k): return aj(tole_c([J(x, y, z(q)) for x, y, q in V], F, J(0, 900, 0), .036, mat=BL, bis=.011, nom='coque_bassin'), True)
VB = [(0, 850, 176), (62, 850, 176), (72, 886, 196), (0, 886, 196), (64, 942, 192), (0, 942, 192), (54, 1004, 132), (36, 1026, 112), (0, 1026, 112), (90, 824, 150), (102, 886, 120), (92, 960, 92), (0, 1000, 144), (56, 1000, 140)]
for z in (lambda q: q, lambda q: -q * .82): coque_bassin(z, VB, [[0, 1, 2, 3], [3, 2, 4, 5], [5, 4, 13, 12], [12, 13, 6, 7, 8], [1, 9, 10, 2], [2, 10, 11, 4], [4, 11, 6, 13]])
vis([(52, 902, 200)], (0, 0, 1), 7); vis([(52, 902, -163)], (0, 0, -1), 7)
# ceinture : une grosse barre en V de chaque côté, devant et derrière
for s in (1, -1):
    z = (lambda q: q) if s > 0 else (lambda q: -q * .86)
    p = aj(enveloppe([J(x, y, z(q)) for x, y, q in ((74, 836, 186), (100, 908, 172), (196, 744, 96), (222, 792, 88), (212, 758, 60), (226, 790, 56), (80, 842, 140), (100, 900, 130), (196, 750, 40), (214, 796, 34), (188, 748, 110), (212, 800, 104), (84, 826, 184))], mat=BL, bis=.011, nom='ceinture'))
    aj(rivet(J(112, 846, z(170)) , (.35, 0, s), 13 / 450)); aj(rivet(J(204, 776, z(99)), (.6, 0, s), 8 / 450))
aj(enveloppe(JJ([(204, 752, 56), (204, 752, -50), (232, 764, 40), (232, 764, -34), (234, 788, 40), (234, 788, -34), (212, 800, 50), (212, 800, -44)]), mat=BL, bis=.010, nom='ceinture'))
p = aj(enveloppe(JJ([(s * x, y, z) for s in (1, -1) for x, y, z in ((56, 796, 208), (66, 812, 204), (58, 844, 206), (46, 850, 206), (46, 790, 208), (56, 796, 160), (66, 820, 150), (46, 850, 160), (46, 790, 160))]), mat=BL, bis=.007, nom='boucle'), True); cr(p, J(0, 820, 210), (0, 0, 1), .024, .014, SO)
aj(bloc(J(0, 822, 197), (.062, .030, .020), .012, mat=BL, bis=.005, nom='boucle'), True)
aj(enveloppe(JJ([(s * x, y, z) for s in (1, -1) for x, y, z in ((58, 790, -160), (44, 838, -172), (58, 790, -120), (44, 838, -120))]), mat=BL, bis=.008, nom='plaque_dos'), True); vis([(38, 804, -165), (32, 828, -170)], (0, 0, -1), 6)

# ================================================================ ABDOMEN : trois plaques emboîtées, vertèbres, tuyaux
ici = 'Spine'
aj(anneaux([(660, 0, 150, 190, -150, .6), (740, 0, 128, 170, -130, .6), (860, 0, 118, 120, -110, .6)], mat=SO, bis=.012, nom='ventre'), True)
def abdo(yt, yb, w, wx, z, dz, ch, s=1, os_='Spine'):      # plaque : face plate au milieu, aile relevée et tournée vers l'arrière
    global ici
    ici = os_; V = [(w, yt, z * s), (w * .92, yb, (z - dz) * s), (wx, yt - 26, (z - 62) * s), (wx + 4, yt - 2, (z - 72) * s), (wx * .90, yb - ch, (z - dz - 58) * s)]
    aj(tole_c(JJ(V), [[0, 1], [0, 2, 3, 4, 1]], J(0, (yt + yb) / 2, 0), .034, mat=BL, bis=.009, nom='abdo'), True); ici = 'Spine'
abdo(664, 690, 58, 122, 292, 6, 22, 1, 'Chest'); abdo(696, 744, 56, 112, 268, 16, 22); abdo(750, 800, 52, 98, 240, 18, 22)
vis([(88, 722, 238), (82, 776, 210)], (.7, 0, .8), 6)
for i, w in enumerate((104, 98, 92)): abdo(662 + i * 44, 698 + i * 44, 50, w, 178 - i * 8, 6, 14, -1, 'Chest' if i == 0 else 'Spine')
gaine([(150, 672, 120), (152, 730, 128), (122, 790, 120), (104, 836, 96)], 19); gaine([(178, 676, 50), (174, 740, 48), (150, 800, 30), (140, 850, 10)], 21); gaine([(166, 676, -70), (164, 740, -76), (140, 800, -70), (128, 850, -60)], 21)
aj(enveloppe(JJ([(120, 700, 96), (176, 706, 40), (120, 780, 80), (158, 774, 30), (120, 700, 0), (170, 706, 0), (120, 780, 0), (150, 774, 0)]), mat=SO, bis=.009, nom='flanc_int'))

# ================================================================ TORSE : cuirasse à grandes facettes plates, arête vive au milieu
ici = 'Chest'
aj(anneaux([(300, 0, 200, 40, -240, .6), (420, 0, 262, 170, -260, .6), (560, 0, 262, 190, -240, .6), (668, 0, 170, 180, -170, .6)], mat=SO, bis=.02, nom='coeur_sombre'), True)
b_, g_, h_, l_ = (78, 455, 322), (108, 562, 372), (268, 505, 238), (206, 706, 205); T1 = lambda x, y: plan(b_, g_, h_, x, y); T2 = lambda x, y: plan(g_, h_, l_, x, y)
PL = [(0, 455, 324), b_, T1(168, 372), T1(276, 384), h_, g_, (0, 560, 380), (0, 606, 352), (84, 604, 346), T2(102, 660), l_, T2(296, 600), (312, 575, 40), (214, 700, 20), (300, 400, 80)]
CT = J(0, 520, 0)
pl = aj(tole_c(JJ(PL), [[0, 1, 5, 6], [1, 2, 3, 4, 5], [6, 5, 8, 7], [5, 9, 8], [5, 4, 11, 10, 9], [4, 3, 14, 12, 11], [11, 12, 13, 10]], CT, .050, mat=BL, bis=.013, nom='plastron'), True)
# flancs et dos de la cuirasse
aj(tole_c(JJ([(300, 400, 80), (312, 575, 40), (214, 700, 20), (300, 400, -110), (312, 575, -120), (206, 690, -130), (236, 300, -236), (252, 560, -232), (180, 640, -214)]), [[0, 1, 4, 3], [1, 2, 5, 4], [3, 4, 7, 6], [4, 5, 8, 7]], CT, .045, mat=BL, bis=.013, nom='flanc'), True)
vis([(30, 540, 366), (92, 478, 334), (152, 430, 254), (236, 494, 262), (252, 420, 188)], (-.35, .3, 1), 7)
n2 = newell(A(JJ([g_, h_, l_]))); n2 = n2 if n2[2] > 0 else -n2
feu(J(*T2(218, 606)) + n2 * .006, n2, (-.72, 1, .1), 36, 17, 3, cadre=13)
feu(J(0, 630, 338), (0, -.18, 1), (0, 1, 0), 45, 15, 3, True, cadre=12)
vis([T2(150, 648), T2(262, 652), T2(206, 684), T2(262, 540)], n2, 6)
# le grand col : une bague épaisse à pans, lèvre basse devant, capot haut derrière
zc = lambda y: 62 + (y - 128) * .80
CO_ = [(0, 126), (80, 128), (150, 178), (186, 246), (182, 322), (150, 384), (80, 456), (0, 458)]; CI_ = [(0, 158), (62, 160), (116, 202), (146, 256), (143, 318), (112, 368), (62, 428), (0, 430)]
S_ = []
for (x, y), (u, v) in zip(CO_, CI_):
    rec = 86 if y > 300 else 120; m = (.74 * x + .26 * u, .74 * y + .26 * v); S_.append(JJ([(u, v, zc(v) - 60), (x, y, zc(y) - rec), (x, y, zc(y) - 8), (*m, zc(m[1]) + 12), (.12 * x + .88 * u, .12 * y + .88 * v, zc(v) + 10), (u, v, zc(v))]))
D_ = [[q * A([-1, 1, 1]) for q in s] for s in S_[1:-1]][::-1]; R_ = S_ + D_; n_ = len(R_)
aj(Piece([v for s in R_ for v in s], [[i * 6 + j, i * 6 + (j + 1) % 6, ((i + 1) % n_) * 6 + (j + 1) % 6, ((i + 1) % n_) * 6 + j] for i in range(n_) for j in range(6)], mat=BL, bis=.009, nom='collier'), True)
aj(tour(J(0, 300, 60), J(0, 310, 130), [(.355, 0), (.355, .5), (.30, 1), (0, 1)], 24, mat=SO, nom='fond_collier'), True)
aj(tole_c(JJ([(0, 126, 54), (80, 128, 54), (152, 180, 70), (184, 246, 100), (0, 132, -70), (96, 142, -70), (168, 206, -70), (0, 214, -196), (106, 220, -196), (170, 268, -190)]), [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 6], [4, 5, 8, 7], [5, 6, 9, 8]], J(0, 330, -40), .05, mat=BL, bis=.011, nom='capot'), True)
aj(bloc(J(0, 126, -8), (.105, .055, .012), .02, ((1, 0, 0), (0, .05, -1)), mat=BL, bis=.005, nom='trappe_col'), True)
vis([(120, 172, -20), (140, 214, -120)], (.6, .8, 0), 6)
for y, w, q in ((190, 78, -40), (226, 100, -10)): aj(bloc(J(0, y, q), (w / 450, .012, .06), .01, mat=BL, bis=.003, nom='nervure_col'), True)
# les deux bretelles massives : elles passent par-dessus l'épaule, d'avant en arrière
BR = ligne([(232, 330), (190, 262), (120, 214), (20, 200), (-90, 214), (-170, 268), (-214, 350)], 3) if False else [(238, 334), (214, 290), (178, 250), (122, 220), (60, 206), (-10, 202), (-80, 210), (-140, 236), (-186, 282), (-212, 350)]
aj(loft([JJ([(176, y0, z0), (188, y0 - 7, z0 + 3), (268, y0 - 3, z0 + 2), (286, y0 + 12, z0 - 4), (286, y0 + 46, z0 - 30 if z0 > 0 else z0 + 30), (176, y0 + 46, z0 - 30 if z0 > 0 else z0 + 30)]) for z0, y0 in BR], mat=BL, bis=.009, nom='bretelle'))
aj(loft([JJ([(196, y0 - 4, z0), (202, y0 - 13, z0 + 5), (250, y0 - 11, z0 + 5), (256, y0 - 2, z0)]) for z0, y0 in BR[3:7]], mat=BL, bis=.004, nom='bretelle'))
vis([(196, 318, 236), (262, 320, 232)], (0, .55, .8), 6)
feu(J(224, 362, 240), (.18, .30, 1), (0, 1, -.3), 23, 21, 2, cadre=12); aj(enveloppe(JJ([(196, 334, 236), (252, 334, 230), (186, 402, 226), (258, 402, 206), (190, 334, 170), (258, 334, 170), (190, 402, 150), (258, 402, 150)]), mat=BL, bis=.006, nom='bretelle'))
# logement de l'épaule : grande bague sombre boulonnée
aj(tour(J(268, 412, 15), J(330, 412, 15), [(.375, 0), (.375, .36), (.352, .42), (.352, .62), (.325, .68), (.325, .86), (.285, 1), (.22, 1), (.22, .7), (0, .7)], 40, mat=SO, nom='logement'))
for i in range(14): t = i / 14 * 2 * np.pi; aj(rivet(J(306, 412 + 152 * np.cos(t), 15 + 152 * np.sin(t)), (1, 0, 0), .014, mat=AC))
# ---- dos : plaque boulonnée, évent, deux propulseurs
aj(anneaux([(214, 0, 104, -120, -258, .6), (300, 0, 112, -120, -300, .62), (500, 0, 112, -120, -300, .62), (600, 0, 84, -120, -262, .62)], mat=SO, bis=.012, nom='sac'), True)
aj(enveloppe(JJ([(s * x, y, z) for s in (1, -1) for x, y, z in ((50, 222, -262), (62, 240, -286), (62, 298, -318), (50, 298, -326), (44, 232, -286), (62, 222, -200), (70, 298, -200))]), mat=BL, bis=.009, nom='bloc_dos'), True)
for s in (1,): aj(bloc(J(82, 262, -272), (.030, .070, .06), .012, mat=BL, bis=.005, nom='bloc_dos'))
p = aj(bloc(J(0, 388, -328), (.212, .205, .042), .035, mat=BL, bis=.010, nom='plaque_dos'), True)
vis([(66, 328, -348), (66, 448, -348)], (0, 0, -1), 11)
aj(bloc(J(0, 562, -296), (.150, .172, .05), .03, ((1, 0, 0), (0, 1, .16)), mat=BL, bis=.009, nom='cadre_event'), True)
feu(J(0, 562, -318), (0, -.16, -1), (0, 1, 0), 42, 50, 6, True, cadre=9)
r0, r1, rh = J(186, 520, -292), J(186, 262, -232), J(186, 126, -200)
aj(tour(r0, r1, [(.130, 0), (.158, .05), (.158, .16), (.166, .17), (.166, .22), (.158, .23), (.158, .90), (.150, .95), (.128, 1)], 36, mat=BL, nom='propulseur'))
q_ = [(.10, 0), (.10, .10), (.128, .13), (.130, .70), (.138, .71), (.138, .80), (.122, .92), (.106, 1), (.086, 1), (.080, .80), (0, .78)]
p = aj(tour(r1, rh, q_, 36, mat=BL, nom='cheminee'))
for i in range(len(p.F)):
    if i // 36 in (0, 8, 9): p.M[i] = SO
p.M[-1] = SO; d = unit(rh - r1); s_1, f_1, _ = repere(d, (0, .3, 1)); L_ = np.linalg.norm(rh - r1)
for h1, n1, dec in ((.27, 12, 0), (.44, 12, .5), (.60, 12, 0)):
    for i in range(n1):
        a = (i + dec) / n1 * 2 * np.pi; o = s_1 * np.cos(a) + f_1 * np.sin(a); c_ = r1 + d * L_ * h1 + o * .127
        aj(tour(c_ - o * .01, c_ + o * .006, [(.019, 0), (.019, .75), (.015, 1), (.013, .9), (0, .8)], 10, mat=LU if h1 < .4 else SO, nom='trou'))
bo = unit(A([.03, -1, -.46])); t0 = J(186, 520, -296)
p = aj(tour(t0, t0 + bo * .30, [(.10, 0), (.118, .10), (.118, .26), (.128, .30), (.128, .44), (.140, .50), (.140, .64), (.134, .66), (.134, .72), (.148, .76), (.158, 1), (.140, 1), (.110, .62), (0, .56)], 36, mat=BL, nom='tuyere'))
for i in range(len(p.F)):
    if i // 36 in (0, 7): p.M[i] = SO
    if i // 36 in (11, 12): p.M[i] = LU
p.M[-1] = LU
aj(tour(t0 - bo * .05, t0 + bo * .04, [(.13, 0), (.15, .3), (.15, .7), (.12, 1)], 30, mat=SO, nom='propulseur'))
for x, y, q, w in ((112, 388, -292, .030), (256, 388, -262, .034)):
    aj(bloc(J(x, y, q), (w, .115, .055), .018, ((1, 0, 0), (0, 1, .22)), mat=BL, bis=.007, nom='bride')); aj(bloc(J(x, y, q) + A([0, .01, -.052]), (w * .55, .075, .012), .008, ((1, 0, 0), (0, 1, .22)), mat=SO, bis=.003, nom='bride'))
aj(enveloppe(JJ([(268, 250, -120), (292, 300, -130), (296, 420, -130), (250, 270, -210), (262, 440, -216), (230, 250, -190), (230, 440, -130), (230, 250, -120)]), mat=BL, bis=.012, nom='omoplate'))

# ================================================================ TÊTE : casque rond lisse, cimier, fente rouge en V, respirateur
ici = 'Neck'; gaine([(0, 440, 96), (0, 400, 130), (0, 350, 180)], 72, 18, True)
ici = 'Head'
HT = [(162, 16, 226, 176), (168, 50, 256, 150), (180, 72, 286, 134), (200, 90, 312, 120), (230, 103, 334, 112), (262, 108, 345, 110), (292, 107, 346, 114), (320, 102, 340, 122), (346, 90, 328, 134), (370, 72, 304, 152), (386, 50, 276, 172)]
HA = A(HT, float)
def hh(y): return [np.interp(y, HA[:, 0], HA[:, i]) for i in (1, 2, 3)]
def sur(x, y, o=0.0):      # point de la surface avant du casque, écarté de o
    w, f, b = hh(y); o = o * (1 - min(abs(x) / 97, 1) ** 5); c = (f + b) / 2; h = (f - b) / 2; t = max(1 - (x / w) ** 2, 0.02) ** .5; n = unit(A([x / w ** 2 * w, 0, t])); return J(x, y, c + h * t) + A([n[0], (262 - y) / 260 * .6, n[2]]) * o / 450
R = []
for y, w, f, b in HT: R.append([J(w * np.sin(a), y, (f + b) / 2 + (f - b) / 2 * np.cos(a)) for a in np.arange(28) / 28 * 2 * np.pi])
aj(loft(R, mat=BL, bis=0, lisse=True, nom='casque'), True)
def plaque(LH, LB, o, ep, **k):      # plaque qui épouse le casque entre deux lignes (haut, bas), densifiée
    def dens(L): return [tuple(A(a, float) + (A(b, float) - A(a, float)) * t) for a, b in zip(L, L[1:]) for t in (0, .5)] + [L[-1]]
    H_, B_ = dens(LH), dens(LB); n = len(H_); G = [[sur(*(A(h, float) + (A(b, float) - A(h, float)) * t), o) for h, b in zip(H_, B_)] for t in (0, .5, 1)]
    F = [[r * n + i, r * n + i + 1, (r + 1) * n + i + 1, (r + 1) * n + i] for r in range(2) for i in range(n - 1)]; V = [v for g in G for v in g]; c = J(0, 270, 228)
    return aj(coque(V, F, A([unit(c - v) * ep / 450 for v in V]), **k), True)
sy = lambda L: [(-x, y) for x, y in L[::-1] if x > 0] + L
plaque(sy([(0, 172), (30, 173), (38, 176)]), sy([(0, 226), (28, 226), (36, 218)]), 9, 20, mat=BL, bis=.004, nom='cimier')
# arcade au-dessus de la fente, masque au-dessous : la fente est au fond, entre les deux
plaque(sy([(0, 246), (40, 243), (76, 236), (94, 234)]), sy([(0, 277), (34, 273), (72, 259), (92, 254)]), 9, 20, mat=BL, bis=.004, nom='arcade')
plaque(sy([(0, 276), (34, 272), (72, 258), (90, 253)]), sy([(0, 306), (34, 300), (66, 288), (90, 278)]), 1.5, 10, mat=SO, bis=.001, nom='fond_visiere')
plaque(sy([(0, 282), (32, 278), (66, 266), (82, 261)]), sy([(0, 299), (32, 293), (62, 281), (82, 273)]), 4, 8, mat=LU, bis=.002, nom='visiere')
plaque(sy([(0, 306), (34, 300), (66, 288), (94, 278)]), sy([(0, 340), (34, 338), (62, 330), (88, 318)]), 9, 20, mat=BL, bis=.004, nom='masque')
# respirateur
aj(enveloppe(JJ([(s * x, y, z) for s in (1, -1) for x, y, z in ((14, 318, 354), (26, 328, 352), (30, 352, 350), (20, 398, 322), (14, 330, 366), (24, 350, 364), (17, 392, 340), (34, 360, 310), (24, 404, 296))]), mat=BL, bis=.006, nom='respirateur'), True)
aj(enveloppe(JJ([(s * x, y, z) for s in (1, -1) for x, y, z in ((15, 356, 366), (12, 390, 346), (15, 356, 350), (12, 390, 330))]), mat=SO, bis=.002, nom='ouie'), True)
for y, q in ((364, 363), (374, 357), (384, 351)): aj(boite(J(0, y, q), (.030, .005, .008), mat=BL, bis=.001, nom='ouie'), True)
a, b = J(92, 312, 226), J(58, 356, 330)
aj(tour(a, b, [(.050, 0), (.060, .08), (.060, .55), (.052, .58), (.052, .64), (.064, .68), (.064, .92), (.054, 1), (.040, 1), (.036, .94), (0, .94)], 22, mat=BL, nom='filtre')); aj(boite(b + unit(b - a) * -.008, (.026, .006, .004), (unit(np.cross(b - a, A([0, 1., 0]))) + A([0, .5, 0]), A([0, 1., .4])), mat=SO, bis=.001, nom='fente'))
gaine([(84, 330, 220), (96, 356, 190), (80, 390, 150)], 14, 10)
aj(enveloppe(JJ([(s * x, y, z) for s in (1, -1) for x, y, z in ((58, 352, 292), (44, 386, 280), (66, 350, 230), (50, 398, 220), (60, 380, 180))]), mat=SO, bis=.006, nom='machoire'), True)
moyeu(J(104, 266, 196), (1, 0, .05), 42, 18); aj(tour(J(90, 266, 196), J(106, 266, 196), [(.115, 0), (.115, .8), (.10, 1)], 30, mat=SO, nom='oreille'))
aj(boite(J(110, 222, 176), (.012, .035, .020), ((1, .1, 0), (0, 1, .4)), mat=BL, bis=.004, nom='oreille'))
for x, y in ((60, 224), (56, 206)): aj(rivet(sur(x, y, 1), sur(x, y, 9) - sur(x, y, 0), .012))

# ================================================================ ÉPAULE : grande coque bombée, bourrelet au bord, jupe trapue dessous
ici = 'LeftShoulder'; epaule = J(400, 420, 15)
AN = np.linspace(-1, 1, 13)
def arc(x, yt, hd, leg, o=0):      # arche : jambe avant, dessus, jambe arrière
    R = []
    for u in AN:
        t = abs(u); a = min(t / .72, 1) * np.pi / 2; h = yt + (leg - yt) * .52; y = h - (h - yt) * np.cos(a) if t <= .72 else h + (leg - h) * (t - .72) / .28
        R.append((x, y - o * np.cos(a), 20 + np.sign(u) * (hd + o) * np.sin(a) ** .9))
    return R
ST = [(326, 222, 148, 398), (352, 224, 164, 424), (392, 234, 174, 448), (436, 248, 178, 464), (476, 268, 176, 474), (508, 294, 170, 480), (540, 330, 158, 444), (562, 360, 142, 410), (577, 386, 124, 397)]
G = [arc(*s) for s in ST]; nv = len(AN); V = [J(*q) for g in G for q in g]; c0 = J(420, 440, 20)
aj(coque(V, [[i * nv + j, (i + 1) * nv + j, (i + 1) * nv + j + 1, i * nv + j + 1] for i in range(len(ST) - 1) for j in range(nv - 1)], A([unit(c0 - v) * .055 for v in V]), mat=BL, bis=0, lisse=True, nom='epauliere'))
G = [arc(x, y, h, l, o)[2:-2] for (x, y, h, l), o in zip([(322, 222, 148, 398), (330, 222, 152, 402), (366, 226, 168, 432), (386, 232, 173, 445), (396, 236, 174, 449)], (2, 10, 11, 9, 0))]; nb = nv - 4; V = [J(*q) for g in G for q in g]
aj(coque(V, [[i * nb + j, (i + 1) * nb + j, (i + 1) * nb + j + 1, i * nb + j + 1] for i in range(4) for j in range(nb - 1)], A([unit(c0 - v) * .07 for v in V]), mat=BL, bis=0, lisse=True, nom='bourrelet'))
JU = [(474, 470, 118), (540, 424, 104), (478, 476, 136), (548, 430, 116), (520, 524, 108), (588, 492, 84), (586, 420, 52), (606, 500, 40)]
V = [(556, 408, 66), (548, 424, 112), (500, 476, 146), (604, 500, 40), (592, 496, 86), (524, 530, 116), (556, 408, -26), (604, 500, 0), (548, 424, -72), (592, 496, -46), (500, 476, -106), (524, 530, -76)]
aj(tole_c(JJ(V), [[0, 1, 4, 3], [1, 2, 5, 4], [0, 3, 7, 6], [6, 7, 9, 8], [8, 9, 11, 10]], J(440, 440, 20), .045, False, mat=BL, bis=.011, nom='jupe'))
for z, n in ((196, 1), (-162, -1)): moyeu(J(393, 420, z), (0, 0, n), 55, 24); aj(tour(J(393, 420, z - 60 * n), J(393, 420, z), [(.09, 0), (.09, 1), (.07, 1)], 24, mat=SO, nom='axe_epaule'))
for s in (1, -1): vis([(348, 320, 20 + s * 168), (348, 356, 20 + s * 166), (548, 388, 20 + s * 148), (478, 448, 20 + s * 178)], (0, 0, s), 7)
vis([(568, 372, 62), (568, 372, -22)], (1, .6, 0), 7)

# ================================================================ BRAS
ici = 'LeftUpperArm'; coude, poignet = J(472, 680, 15), J(566, 938, 15)
aj(boule(epaule, .20, mat=SO, nom='rotule_epaule')); aj(cyl(epaule, coude, .105, mat=SO, nom='os'))
def rep(a, b):      # repère d'un segment : u vers l'extérieur, v le long, w vers l'avant (en unités de planche)
    d = unit(b - a); s = unit(A([d[1] * -1, d[0], 0])); s = s if s[0] > 0 else -s; f = A([0, 0, 1.]); return lambda u, v, w: a + (s * u + d * v + f * w) / 450
B_ = rep(epaule, coude)
def corps(K, st, **k):      # (v, u intérieur, u extérieur, avant, arrière, chanfrein)
    return loft([[K(*q) for q in ((o - e, v, f), (o, v, f - e), (o, v, b + e), (o - e, v, b), (i + e, v, b), (i, v, b + e), (i, v, f - e), (i + e, v, f))] for v, i, o, f, b, e in st], **k)
aj(corps(B_, [(66, -46, 56, 56, -56, 20), (92, -66, 78, 78, -78, 30), (150, -68, 80, 84, -84, 32), (196, -62, 74, 78, -78, 30), (218, -46, 56, 58, -58, 22)], mat=BL, bis=.012, nom='biceps'))
aj(corps(B_, [(100, -34, 46, 92, -92, 8), (118, -38, 50, 96, -96, 8), (182, -36, 48, 94, -94, 8), (196, -30, 42, 86, -86, 8)], mat=BL, bis=.009, nom='biceps'))
aj(corps(B_, [(190, -20, 32, 98, -98, 6), (236, -20, 32, 74, -74, 6)], mat=SO, bis=.005, nom='gaine_bras'))
for w in (-34, 0, 34): aj(tour(B_(-52, 212, w), B_(-46, 262, w), [(.026, 0), (.032, .1), (.032, .5), (.024, .55), (.024, 1)], 12, mat=SO, nom='piston'))
ici = 'LeftLowerArm'; W = rep(coude, poignet)
aj(tour(W(-86, 0, 0), W(86, 0, 0), [(.10, 0), (.11, .03), (.11, .20), (.095, .23), (.095, .34), (.11, .37), (.11, .63), (.095, .66), (.095, .77), (.11, .80), (.11, .97), (.10, 1)], 30, mat=SO, nom='axe_coude'))
moyeu(W(-90, 0, 0), W(-1, 0, 0) - W(0, 0, 0), 48, 16); moyeu(W(90, 0, 0), W(1, 0, 0) - W(0, 0, 0), 46, 16)
aj(cyl(coude, poignet, .125, 26, mat=SO, nom='os'))
def bague(v0, v1, prof, **k): return aj(tour(W(0, v0, 0), W(0, v1, 0), [(r / 450, t) for r, t in prof], 36, **k))
bague(30, 128, [(70, 0), (98, .06), (108, .16), (108, .84), (100, .97), (92, 1)], mat=BL, nom='avant_bras')
bague(122, 196, [(90, 0), (97, .05), (97, .95), (92, 1)], mat=BL, nom='avant_bras')
bague(194, 256, [(94, 0), (102, .06), (102, .88), (94, 1), (78, 1)], mat=BL, nom='manchette')
aj(corps(W, [(22, -118, -60, 52, -52, 18), (40, -122, -60, 60, -60, 20), (112, -120, -60, 60, -60, 20), (138, -106, -60, 46, -46, 16)], mat=BL, bis=.009, nom='avant_bras'))
# le gros bouclier extérieur : corps à pans, fenêtre en creux, corne qui dépasse le coude
X_ = lambda x, y, w: J(x, y, 15 + w)
aj(corps(X_, [(664, 550, 598, 116, -116, 14), (684, 530, 620, 130, -130, 18), (758, 526, 624, 134, -134, 18), (788, 548, 626, 134, -134, 18), (912, 546, 624, 130, -130, 18), (934, 560, 612, 116, -116, 14)], mat=BL, bis=.012, nom='carenage'))
aj(corps(X_, [(672, 590, 664, 76, -76, 26), (712, 584, 696, 100, -100, 36), (924, 584, 700, 98, -98, 36), (958, 600, 682, 78, -78, 28)], mat=BL, bis=.012, nom='carenage'))
aj(corps(X_, [(596, 594, 620, 40, -40, 10), (612, 588, 642, 58, -58, 16), (690, 582, 672, 70, -70, 20)], mat=BL, bis=.011, nom='corne'))
aj(corps(X_, [(626, 610, 662, 34, -34, 8), (684, 600, 682, 40, -40, 10)], mat=BL, bis=.007, nom='corne'))
def plaque_x(L, o0, o1, **k):
    m = A(L, float).mean(0); xo = lambda y: np.interp(y, [672, 712, 924, 958], [664, 696, 700, 682])
    return aj(loft([[J(xo(y) + o0, y, 15 + w) for y, w in L], [J(xo(m[0]) + o1 + (y - m[0]) * .02, m[0] + (y - m[0]) * .93, 15 + m[1] + (w - m[1]) * .93) for y, w in L]], **k))
plaque_x([(728, -58), (728, 58), (750, 66), (842, 66), (842, -66), (750, -66)], -10, 11, mat=BL, bis=.007, nom='carenage')
plaque_x([(752, -42), (752, 42), (766, 48), (824, 48), (824, -48), (766, -48)], 2, 13, mat=SO, bis=.003, nom='fenetre'); plaque_x([(768, -36), (768, 36), (820, 36), (820, -36)], 6, 17, mat=BL, bis=.005, nom='trappe')
for s in (1, -1):
    for x, y in ((544, 690), (606, 690), (604, 772), (564, 806), (562, 900), (608, 896)): aj(rivet(X_(x, y, 132 * s), (0, 0, s), .016))
    aj(rivet(X_(668, 730, 98 * s), (.3, 0, s), .015)); aj(rivet(X_(672, 908, 96 * s), (.3, 0, s), .015))
aj(tour(W(0, 250, 0), W(0, 282, 0), [(.20, 0), (.20, .4), (.17, .5), (.17, 1)], 26, mat=SO, nom='poignet_int'))

# ================================================================ MAIN : vrai poing fermé, trapu, doigts carrés, jointures rouges
ici = 'LeftHand'; OS = {}; H_ = lambda x, y, p: J(x, y, p)
aj(tour(J(566, 926, 15), J(578, 976, 15), [(.15, 0), (.165, .1), (.165, .35), (.14, .42), (.14, .58), (.165, .65), (.165, 1)], 24, mat=SO, nom='poignet_int'))
aj(enveloppe(JJ([(x, y, z) for x, y, d in ((530, 962, 78), (622, 958, 78), (520, 1006, 90), (640, 1010, 92), (528, 1078, 88), (546, 1100, 84), (612, 1100, 86), (636, 1066, 90)) for z in (15 + d, 15 - d)]), mat=SO, bis=.012, nom='paume'))
p = aj(enveloppe(JJ([(x, y, z) for x, y, d in ((566, 944, 62), (616, 942, 66), (650, 992, 84), (656, 1050, 90), (644, 1078, 92), (600, 1052, 100), (546, 1030, 98), (548, 980, 88), (600, 968, 96), (566, 966, 92)) for z in (15 + d, 15 - d)]), mat=BL, bis=.010, nom='dos_main'))
aj(bloc(J(646, 996, 15) + A([.004, 0, 0]), (.050, .042, .012), .010, ((0, 0, -1), (-.14, 1, 0)), mat=BL, bis=.005, nom='dos_main'))
def doigt(nom, pts, larg, haut, axe, bouts):      # phalanges carrées à coins coupés, articulations visibles
    global ici
    seg = ['Proximal', 'Intermediate', 'Distal'] if len(pts) == 4 else ['Proximal', 'Distal']; pts = [A(q, float) for q in pts]; ax = unit(A(axe, float)); la, ha = larg / 450, haut / 450
    for i, sg in enumerate(seg):
        ici = 'Left' + nom + sg; a, b = pts[i], pts[i + 1]; OS[ici] = a; d = unit(b - a); o = unit(np.cross(ax, d)); l = np.linalg.norm(b - a)
        aj(tour(a - ax * la * .98, a + ax * la * .98, [(ha * .6, 0), (ha * .72, .08), (ha * .72, .92), (ha * .6, 1)], 16, mat=SO, nom='phalange_axe'))
        R = [[a + d * l * t + ax * la * u * k_ + o * ha * v * k_ for u, v in ((.98, .45), (.60, 1), (-.60, 1), (-.98, .45), (-.98, -.6), (-.7, -.9), (.7, -.9), (.98, -.6))] for t, k_ in (((.10, .84), (.20, 1), (.84, 1), (.96, .86)) if i < len(seg) - 1 else ((.10, .84), (.20, 1), (.80, .98), (1.0, .80)))]
        aj(loft(R, mat=BL, bis=.0065, nom='phalange'))
    OS['Left' + nom + 'Tip'] = pts[-1]
for nom_, z, k in (('Index', 81, 1.0), ('Middle', 37, 1.05), ('Ring', -7, 1.03), ('Little', -51, .94)):
    x0, y0 = 622, 1060; pts = [J(x0, y0, z), J(x0 - 34 * k, y0 + 60 * k, z), J(x0 - 104 * k, y0 + 52 * k, z), J(x0 - 104 * k, y0 - 2, z)]
    doigt(nom_, pts, 21.5, 30, (0, 0, 1), None)
    ici = 'LeftHand'; aj(enveloppe(JJ([(632, 1030, z - 12), (632, 1030, z + 12), (664, 1050, z - 9), (664, 1050, z + 9), (668, 1078, z - 18), (668, 1078, z + 18), (640, 1092, z - 19), (640, 1092, z + 19), (612, 1070, z - 19), (612, 1070, z + 19)]), mat=ROUGE, bis=.006, nom='jointure'))
doigt('Thumb', [J(562, 982, 96), J(488, 996, 128), J(468, 1068, 108)], 29, 32, (.2, .1, 1), None)

# ================================================================ os (positions au repos)
OS.update({'Hips': J(0, 880, -15), 'Spine': J(0, 850, -15), 'Chest': J(0, 720, -15), 'Neck': J(0, 420, 100), 'Head': J(0, 372, 190),
    'LeftShoulder': J(250, 420, 15), 'LeftUpperArm': epaule, 'LeftLowerArm': coude, 'LeftHand': poignet, 'LeftUpperLeg': hanche, 'LeftLowerLeg': genou, 'LeftFoot': chev, 'LeftToes': J(300, 1450, 34)})
PAR = {'Spine': 'Hips', 'Chest': 'Spine', 'Neck': 'Chest', 'Head': 'Neck', 'LeftShoulder': 'Chest', 'LeftUpperArm': 'LeftShoulder', 'LeftLowerArm': 'LeftUpperArm', 'LeftHand': 'LeftLowerArm',
    'LeftUpperLeg': 'Hips', 'LeftLowerLeg': 'LeftUpperLeg', 'LeftFoot': 'LeftLowerLeg', 'LeftToes': 'LeftFoot'}
for f in ('Index', 'Middle', 'Ring', 'Little'): PAR['Left%sProximal' % f] = 'LeftHand'; PAR['Left%sIntermediate' % f] = 'Left%sProximal' % f; PAR['Left%sDistal' % f] = 'Left%sIntermediate' % f
PAR['LeftThumbProximal'] = 'LeftHand'; PAR['LeftThumbDistal'] = 'LeftThumbProximal'
for f in ('Index', 'Middle', 'Ring', 'Little', 'Thumb'): PAR['Left%sTip' % f] = 'Left%sDistal' % f      # bout des doigts : sert à redresser la dernière phalange
