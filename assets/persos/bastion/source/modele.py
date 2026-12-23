# Bastion : robot tourelle à quatre pattes, d'après la planche fournie (Hex-Quad Bastion). Mètres, sol à y = 0, regarde vers +z.
# Une seule patte est modelée, le long de +x : le jeu la pose quatre fois. Châssis et socle : côté +x modelé puis reflété.
from outils import *
pieces = []
def aj(p, centre=False):
    p.centre = centre; pieces.append(p); return p
BL, SO, LU, AC, ROUGE = 0, 1, 2, 3, 4      # blindage, mécanique sombre, lumière, acier nu, peinture rouge
HANCHE, FEMUR, GENOU, CHEV = A([.60, 1.20, 0]), A([.86, 1.18, 0]), A([1.93, 1.66, 0]), A([2.46, .44, 0])
EPAULE, COUDE = A([.80, 1.74, 1.02]), A([.80, 1.16, 1.24])
OS = {'Socle': A([0, 1.25, 0]), 'Tourelle': A([0, 1.80, 0]), 'Hanche': HANCHE, 'Femur': FEMUR, 'Tibia': GENOU, 'Pied': CHEV,
      'BrasG': EPAULE, 'AvantG': COUDE, 'Canons': COUDE + A([0, 0, .74]), 'BrasD': EPAULE * A([-1, 1, 1]), 'AvantD': COUDE * A([-1, 1, 1]),
      'PinceH': COUDE * A([-1, 1, 1]) + A([0, .10, .80]), 'PinceB': COUDE * A([-1, 1, 1]) + A([0, -.10, .80])}
SEUL = {'Hanche', 'Femur', 'Tibia', 'Pied'}      # pattes : pas de reflet dans le fichier

def base(z, haut=(0, 1, 0)):      # repère d'une plaque : droite, haut, sortie
    z = unit(A(z, float)); x = np.cross(A(haut, float), z)
    if np.linalg.norm(x) < .05: x = A([1., 0, 0])
    x = unit(x); return x, np.cross(z, x), z
def boite(c, d, r=None, **k):
    x, y = (A([1., 0, 0]), A([0, 1., 0])) if r is None else (unit(A(r[0], float)), unit(A(r[1], float)))
    z = unit(np.cross(x, y)); y = np.cross(z, x); c = A(c, float)
    return enveloppe([c + x * a * d[0] + y * b * d[1] + z * e * d[2] for a in (-1, 1) for b in (-1, 1) for e in (-1, 1)], **k)
def bloc(c, d, ch=.03, r=None, **k):      # pavé aux coins coupés (vu de face), extrudé en z
    x, y = (A([1., 0, 0]), A([0, 1., 0])) if r is None else (unit(A(r[0], float)), unit(A(r[1], float)))
    z = unit(np.cross(x, y)); c = A(c, float); w, h, e = d
    pf = [(w, h - ch), (w - ch, h), (-w + ch, h), (-w, h - ch), (-w, -h + ch), (-w + ch, -h), (w - ch, -h), (w, -h + ch)]
    return loft([[c + x * a + y * b + z * s for a, b in pf] for s in (-e, e)], **k)
def plaque(q, ep, jeu=.012, **k):      # plaque de blindage posée sur une face, avec un joint tout autour
    q = A(q, float); n = newell(q)
    q = retrait(q, n, jeu); return coque(list(q), [list(range(len(q)))], -n * ep, **k), n
def prisme(prof, axe, e, o=(0, 0, 0), **k):      # contour (a, b) épaissi le long de l'axe ('z' : dans le plan xy ; 'x' : dans le plan zy)
    o = A(o, float); f = (lambda a, b, s: o + A([a, b, s])) if axe == 'z' else (lambda a, b, s: o + A([s, b, a]))
    return loft([[f(a, b, s) for a, b in prof] for s in e], **k)
def ouies(c, n, haut, d, nb, **k):      # grille d'aération : cadre, fond noir, lamelles
    x, y, z = base(n, haut); c = A(c, float)
    ce = k.pop('centre', False)
    p = aj(boite(c, (d[0] + .022, d[1] + .022, .03), (x, y), mat=BL, bis=.006, nom='cadre', **k), ce); p.creuse(p.face(c + z * .03, z), .014, .028, k.get('fond', SO), SO)
    for i in range(nb):
        aj(boite(c + y * d[1] * (2 * (i + .5) / nb - 1) + z * .012, (d[0] + .004, d[1] / nb * .42, .009), (x, y + z * .55), mat=SO, bis=.002, nom='lamelle', **k), ce)
def feu(c, n, haut, d, nb, **k):
    x, y, z = base(n, haut); c = A(c, float)
    p = aj(boite(c, (d[0] + .02, d[1] + .02, .03), (x, y), mat=SO, bis=.005, nom='cadre', **k)); p.creuse(p.face(c + z * .03, z), .014, .018, LU, SO)
    for i in range(nb): aj(boite(c + x * d[0] * (2 * (i + 1) / (nb + 1) - 1) + z * .016, (.006, d[1] + .003, .008), (x + y * .5, y), mat=SO, bis=.0015, nom='lamelle', **k))
def boulons(q, n, r=.016, m=.05, **k):      # une vis à chaque coin de la plaque
    q = retrait(A(q, float), n, m)
    for p in q: aj(rivet(p, n, r, **k))

# ================ TOURELLE : cœur sombre, plaques de blindage sur chaque pan
T = dict(os='Tourelle')
ANN = [(.50, 1.34), (.98, 1.14), (1.64, .40), (1.64, -.44), (1.12, -1.10), (.46, -1.24)]
TOUR = ANN + [(-x, z) for x, z in ANN[::-1]]
def niv(y, e, dz=0): return [A([x * e, y, z * e + dz]) for x, z in TOUR]
N0, N1, N2, N3, N4, N5 = (1.80, .66), (1.93, .90), (2.06, 1.0), (2.24, 1.0), (2.55, .56), (2.62, .47)
aj(loft([niv(y, e - .035) for y, e in (N0, N1, N2, N3, N4)], mat=SO, bis=.01, nom='coeur', **T), True)
def pt(i, n): y, e = n; x, z = TOUR[i % 12]; return A([x * e, y, z * e])
for i in range(5):
    j = i + 1
    for a, b, nom, ep in ((N1, N2, 'pan_bas', .05), (N2, N3, 'bandeau', .06), (N3, N4, 'pan', .06)):
        q = [pt(i, a), pt(j, a), pt(j, b), pt(i, b)]
        if np.dot(newell(A(q)), A([q[0][0], .2 if nom == 'pan' else 0, q[0][2]])) < 0: q = q[::-1]
        p, n = plaque(q, ep, mat=BL, bis=.012, nom=nom, **T); aj(p)
        if nom == 'pan' and i in (1, 2, 3): boulons(q, n, .017, .075, **T)
        if nom == 'bandeau' and i in (1, 3): p.creuse(p.face(A(q).mean(0), n), .045, .012)
        if nom == 'bandeau' and i == 2:
            for z in (-.30, 0, .27): aj(rivet(A([1.64, 2.15, z]), (1, 0, 0), .017, **T))
# dessous : jupe rentrante
for i in range(5):
    q = [pt(i, N0), pt(i + 1, N0), pt(i + 1, N1), pt(i, N1)]
    if np.dot(newell(A(q)), A([q[0][0], -1, q[0][2]])) < 0: q = q[::-1]
    p, n = plaque(q, .03, mat=SO, bis=.008, nom='jupe', **T); aj(p)
# pans du dessus : ouïes, trappes, feux
def sur(i, u, v, dec=0):      # point d'un pan supérieur (u le long du bord, v du bord vers le haut) et sa sortie
    a, b, c, d = pt(i, N3), pt(i + 1, N3), pt(i + 1, N4), pt(i, N4); p = (a * (1 - u) + b * u) * (1 - v) + (d * (1 - u) + c * u) * v
    n = np.cross(b - a, d - a); n = unit(n if n[1] > 0 else -n); return p + n * dec, n, unit((d + c) / 2 - (a + b) / 2)
p, n, h = sur(2, .27, .50); ouies(p, n, h, (.155, .13), 6, **T)
p, n, h = sur(2, .79, .42); aj(bloc(p + n * .006, (.12, .16, .018), .03, base(n, h)[:2], mat=BL, bis=.006, nom='trappe', **T)); aj(rivet(p + n * .024, n, .02, **T))
p, n, h = sur(1, .22, .45); aj(bloc(p + n * .006, (.13, .17, .018), .04, base(n, h)[:2], mat=BL, bis=.006, nom='trappe', **T))
p, n, h = sur(1, .80, .72); aj(bloc(p, (.06, .035, .03), .012, base(n, h)[:2], mat=SO, bis=.004, nom='poignee', **T))
p, n, h = sur(3, .40, .45); ouies(p, n, h, (.15, .11), 5, **T)
p, n, h = sur(3, .82, .5); aj(tour(p - n * .02, p + n * .035, [(.075, 0), (.075, .7), (.06, 1), (.04, 1), (.035, .75), (0, .75)], 18, mat=BL, nom='bouchon', **T))
c = (pt(0, N2) + pt(1, N3)) / 2; n = unit(np.cross(A([0, 1., 0]), pt(1, N2) - pt(0, N2))); n = n if n[2] > 0 else -n
feu(c + n * .0, n, (0, 1, 0), (.135, .048), 4, **T)
c = (pt(3, N2) + pt(4, N3)) / 2; n = unit(A([.78, 0, -.62])); feu(c + n * .005, n, (0, 1, 0), (.10, .04), 3, **T)
# plateau et trappe ronde
aj(loft([niv(2.50, .60), niv(2.585, .55), niv(2.61, .50)], mat=BL, bis=.010, nom='plateau', **T), True)
aj(tour(A([0, 2.58, .02]), A([0, 2.72, .02]), [(.52, 0), (.52, .45), (.49, .55), (.455, .55), (.45, .36), (.425, .36), (.42, .78), (.36, 1), (.13, 1), (.12, .88), (.0, .88)], 36, mat=BL, nom='trappe_ronde', **T), True)
p = pieces[-1]
for i in range(len(p.F)):
    if i // 36 in (4, 5): p.M[i] = SO
for i in range(8):
    a = (i + .5) * np.pi / 4; aj(rivet(A([np.sin(a) * .39, 2.70, .02 + np.cos(a) * .39]), (np.sin(a) * .35, 1, np.cos(a) * .35), .018, **T), True)
aj(bloc(A([0, 2.735, -.10]), (.17, .035, .022), .02, ((1, 0, 0), (0, 0, 1)), mat=SO, bis=.005, nom='charniere', **T), True)
aj(bloc(A([0, 2.615, .72]), (.20, .10, .022), .04, ((1, 0, 0), (0, 0, 1)), mat=BL, bis=.006, nom='trappe', **T), True)
# arrière : bloc moteur à ailettes et deux lanceurs relevés
m = aj(loft([[A([x, y, z]) for x, y in [(.29, 2.20), (.29, h - .05), (.24, h), (-.24, h), (-.29, h - .05), (-.29, 2.20)]] for z, h in ((-.52, 2.66), (-1.10, 2.62), (-1.38, 2.48))], mat=BL, bis=.012, nom='moteur', **T), True)
for i in range(9): aj(boite(A([0, 2.648 - i * .0042, -.60 - i * .058]), (.215, .022, .011), ((1, 0, 0), (0, 1, .35)), mat=SO, bis=.002, nom='lamelle', **T), True)
ouies(A([0, 2.32, -1.375]), (0, .1, -1), (0, 1, 0), (.18, .09), 5, centre=True, **T)
d = unit(A([.05, .30, -1])); xx, yy, zz = base(d)
def sec(t, w, h, ch): c = A([.70, 2.44, -.62]) + d * t; return [c + xx * a + yy * b for a, b in [(w, h - ch), (w - ch, h), (-w + ch, h), (-w, h - ch), (-w, -h + ch), (-w + ch, -h), (w - ch, -h), (w, -h + ch)]]
aj(loft([sec(0, .19, .13, .05), sec(.10, .225, .19, .06), sec(.86, .235, .20, .06), sec(.94, .215, .18, .05)], mat=BL, bis=.012, nom='lanceur', **T)); p = pieces[-1]
c = A([.70, 2.44, -.62]) + d * .94; p.creuse(p.face(c, d), .035, .09, SO, SO)
for a in (-.085, .085):
    for b in (-.07, .07): aj(tour(c + xx * a + yy * b - d * .085, c + xx * a + yy * b - d * .012, [(.062, 0), (.062, .9), (.055, 1), (.044, 1), (.042, .2), (0, .2)], 16, mat=AC, nom='tube', **T))
p.creuse(p.face(A([.70, 2.44, -.62]) + d * .48 + yy * .2, yy), .05, .012)
aj(bloc(A([.70, 2.44, -.62]) + d * .28 + yy * .205, (.17, .05, .02), .02, (xx, d), mat=SO, bis=.004, nom='ferrure', **T))
aj(bloc(A([.70, 2.44, -.62]) + d * .5 + xx * .235, (.22, .09, .018), .03, (d, yy), mat=BL, bis=.005, nom='trappe', **T))
aj(cyl(A([.70, 2.28, -.86]), A([.72, 2.52, -1.02]), .05, mat=SO, nom='support', **T))
# tête : long museau blindé
def mus(z, w, y0, y1, ch, k=.75): return [A([x, y, z]) for x, y in [(w, y1 - ch), (w * k, y1), (-w * k, y1), (-w, y1 - ch), (-w, y0 + ch * .8), (-w * .72, y0), (w * .72, y0), (w, y0 + ch * .8)]]
aj(loft([mus(.72, .55, 1.86, 2.60, .20), mus(1.10, .55, 1.82, 2.565, .20), mus(1.62, .50, 1.84, 2.47, .17), mus(1.93, .44, 1.91, 2.37, .12)], mat=BL, bis=.014, nom='museau', **T), True)
p = pieces[-1]; p.creuse(p.face(A([0, 2.52, 1.36]), (0, 1, .2)), .06, .012); p.creuse(p.face(A([.5, 2.1, 1.36]), (1, 0, 0)), .055, .014); p.creuse(p.face(A([-.5, 2.1, 1.36]), (-1, 0, 0)), .055, .014)
p.creuse(p.face(A([0, 2.14, 1.93]), (0, 0, 1)), .045, .05, SO, SO)
aj(coque([A([0, 2.44, 1.70]), A([.36, 2.44, 1.70]), A([.36, 2.375, 1.99]), A([0, 2.375, 2.02])], [[0, 3, 2, 1]], (0, -.05, 0), mat=BL, bis=.007, nom='visiere', **T))
aj(coque([A([0, 1.95, 1.99]), A([.33, 1.95, 1.965]), A([.42, 2.02, 1.93]), A([.36, 1.88, 1.86]), A([0, 1.87, 1.90])], [[0, 1, 2, 3, 4]], (0, .0, -.05), mat=BL, bis=.006, nom='menton', **T))
def oeil(x, y, r):
    c = A([x, y, 1.875])
    aj(tour(c, c + A([0, 0, .085]), [(r * 1.5, 0), (r * 1.5, .7), (r * 1.36, 1), (r * 1.12, 1), (r * 1.05, .6), (r, .6)], 24, mat=SO, nom='optique', **T), True)
    aj(tour(c, c + A([0, 0, .06 + r * .35]), [(r, 0), (r, .55), (r * .8, .8), (r * .42, .97), (.001, 1)], 24, mat=LU, nom='lentille', **T), True)
oeil(-.20, 2.15, .088); oeil(.045, 2.12, .036); oeil(.17, 2.17, .036); oeil(.225, 2.06, .036); oeil(.045, 2.235, .022)
for z in (1.16, 1.54): aj(rivet(A([.44, 2.475 - (z - 1.16) * .14, z]), (.5, .8, 0), .017, **T))
aj(bloc(A([.545, 2.18, 1.24]), (.17, .07, .02), .025, ((0, 0, -1), (0, 1, 0)), mat=BL, bis=.005, nom='trappe', **T))
for x in (.14, .30): aj(cyl(A([x - .06, 1.84, 1.60]), A([x + .06, 1.84, 1.60]), .075, 20, mat=SO, nom='rouleau', **T))
aj(cyl(A([-.42, 1.83, 1.42]), A([.42, 1.83, 1.42]), .055, 18, mat=AC, nom='axe', **T), True)
for x in (.22, .34): aj(tuyau([A([x, 1.86, 1.30]), A([x + .02, 1.76, 1.05]), A([x + .02, 1.80, .74])], .026, 10, mat=SO, nom='durite', **T))
# rotule des bras, sous le châssis
aj(enveloppe([A([.80 + a, y, 1.02 + b]) for a, b in ((-.17, -.16), (.17, -.16), (-.17, .14), (.17, .14)) for y in (1.80,)] + [A([.80 + a, 2.02, .96 + b]) for a, b in ((-.2, -.22), (.2, -.22), (-.2, .15), (.12, .15))], mat=SO, bis=.01, nom='attache', **T))
# couronne de rotation
aj(tour(A([0, 1.66, 0]), A([0, 1.86, 0]), [(.60, 0), (.64, .1), (.64, .45), (.56, .5), (.56, .7), (.72, .78), (.72, 1)], 40, mat=SO, nom='couronne', **T), True)
for i in range(20):
    a = (i + .5) * np.pi / 10; aj(rivet(A([np.sin(a) * .64, 1.715, np.cos(a) * .64]), (np.sin(a), 0, np.cos(a)), .02, **T), True)

# ================ SOCLE : moyeu, quatre chapes à 45 degrés
S = dict(os='Socle')
OCT = [(.30, .62), (.62, .30), (.62, -.30), (.30, -.62), (-.30, -.62), (-.62, -.30), (-.62, .30), (-.30, .62)]
def oc(y, e): return [A([x * e, y, z * e]) for x, z in OCT]
aj(loft([oc(.92, .52), oc(1.00, .72), oc(1.12, .92), oc(1.46, .94), oc(1.60, .82), oc(1.68, .80)], mat=SO, bis=.012, nom='moyeu', **S), True)
aj(tour(A([0, .80, 0]), A([0, 1.0, 0]), [(.20, 0), (.26, .15), (.26, .5), (.34, .55), (.34, 1)], 28, mat=SO, nom='fond', **S), True)
aj(tour(A([0, .785, 0]), A([0, .83, 0]), [(.15, 0), (.17, .4), (.17, 1)], 24, mat=AC, nom='fond2', **S), True)
for s in (1, -1):
    p = aj(loft([[A([a * w, y, s * z]) for a, z in ((1, zz_), (1, zz_ - .10), (-1, zz_ - .10), (-1, zz_))] for y, w, zz_ in ((1.02, .19, .56), (1.14, .24, .665), (1.44, .24, .675), (1.58, .19, .57))], mat=BL, bis=.012, nom='plastron', **S), True)
    p.creuse(p.face(A([0, 1.29, s * .67]), (0, 0, s)), .045, .014)
    for a in (-.19, .19):
        for y in (1.18, 1.40): aj(rivet(A([a, y, s * .672]), (0, 0, s), .016, **S), True)
p = aj(loft([[A([x_, y, a * w]) for a, x_ in ((1, zz_), (1, zz_ - .10), (-1, zz_ - .10), (-1, zz_))] for y, w, zz_ in ((1.02, .19, .56), (1.14, .24, .665), (1.44, .24, .675), (1.58, .19, .57))], mat=BL, bis=.012, nom='plastron', **S)); p.creuse(p.face(A([.67, 1.29, 0]), (1, 0, 0)), .045, .014)
q2 = np.sqrt(.5)
def tourne(p, a):      # autour de l'axe vertical
    c, s = np.cos(a), np.sin(a); p.V = [A([v[0] * c + v[2] * s, v[1], -v[0] * s + v[2] * c]) for v in p.V]; return p
for a in (np.pi / 4, -np.pi / 4):
    for y0, y1 in ((.97, 1.05), (1.35, 1.43)):
        aj(tourne(prisme([(.40, -.20), (.60, -.17), (.72, -.09), (.72, .09), (.60, .17), (.40, .20)], 'z', (y0, y1), mat=BL, bis=.010, nom='chape', **S), 0)); p = pieces[-1]
        p.V = [A([v[0], v[2], -v[1]]) for v in p.V]; tourne(p, a)
    for y0, y1 in ((.925, .975), (1.425, 1.48)): aj(tourne(tour(A([.60, y0, 0]), A([.60, y1, 0]), [(.09, 0), (.115, .2), (.115, .8), (.09, 1), (.04, 1), (.035, .6), (0, .6)] if y0 > 1 else [(0, .4), (.035, .4), (.04, 0), (.09, 0), (.115, .2), (.115, .8), (.09, 1)], 20, mat=AC, nom='pivot', **S), a))
    aj(tourne(tuyau([A([.50, 1.52, .13]), A([.70, 1.50, .16]), A([.80, 1.36, .15])], .024, 9, mat=SO, nom='durite', **S), a))

# ================ PATTE (dans le plan xy, vers +x)
H_ = dict(os='Hanche')
aj(cyl(A([.60, 1.05, 0]), A([.60, 1.35, 0]), .15, 24, mat=SO, nom='pivot', **H_))
aj(enveloppe([A([x, y, z]) for x, y, w in ((.60, 1.07, .13), (.60, 1.33, .13), (.80, 1.02, .10), (.80, 1.34, .10)) for z in (-w, w)], mat=SO, bis=.01, nom='rotule', **H_))
for s in (1, -1): aj(tour(FEMUR + A([0, 0, s * .06]), FEMUR + A([0, 0, s * .15]), [(.19, 0), (.20, .2), (.20, .8), (.18, 1), (0, 1)], 26, mat=BL, nom='joue_hanche', **H_))

F_ = dict(os='Femur'); u = unit(GENOU - FEMUR); w = A([-u[1], u[0], 0]); Lf = np.linalg.norm(GENOU - FEMUR)
def fm(t, h, z=0): return FEMUR + u * t * Lf + w * h + A([0, 0, z])
aj(loft([[fm(t, a * h, b * e) for a, b in ((1, .6), (.6, 1), (-.6, 1), (-1, .6), (-1, -.6), (-.6, -1), (.6, -1), (1, -.6))] for t, h, e in ((-.02, .11, .055), (.18, .12, .10), (.5, .13, .11), (.82, .12, .10), (1.02, .11, .055))], mat=SO, bis=.008, nom='poutre', **F_))
for s in (1, -1):
    pr = [(-.10, -.16), (.02, -.20), (.30, -.17), (.72, -.17), (.98, -.20), (1.10, -.14), (1.12, .10), (1.0, .20), (.74, .19), (.30, .17), (.02, .20), (-.11, .13)]
    p = aj(loft([[fm(a, b, s * z) for a, b in pr] for z in (.155, .235)], mat=BL, bis=.012, nom='flasque', **F_))
    p.creuse(p.face(fm(.5, 0, s * .235), (0, 0, s)), .05, .012)
    for c, r in ((FEMUR, .20), (GENOU, .235)):
        aj(disque(c + A([0, 0, s * .215]), (0, 0, s), r, .075, mat=BL, gorge=SO, nom='moyeu_patte', **F_))
        for i in range(6): a = i * np.pi / 3 + .3; aj(rivet(c + A([np.cos(a) * r * .83, np.sin(a) * r * .83, s * .288]), (0, 0, s), .013, **F_))
    aj(rivet(fm(.36, .10, s * .235), (0, 0, s), .015, **F_)); aj(rivet(fm(.66, -.10, s * .235), (0, 0, s), .015, **F_))
aj(coque([fm(.20, .20, -.13), fm(.20, .20, .13), fm(.5, .235, .15), fm(.80, .215, .12), fm(.80, .215, -.12), fm(.5, .235, -.15)], [[0, 1, 2, 5], [5, 2, 3, 4]], -w * .06, mat=BL, bis=.010, nom='capot', **F_))
aj(coque([fm(.24, -.19, .11), fm(.24, -.19, -.11), fm(.76, -.19, -.11), fm(.76, -.19, .11)], [[0, 1, 2, 3]], w * .05, mat=BL, bis=.008, nom='capot', **F_))
for z in (-.07, .07): aj(cyl(fm(.10, -.235, z), fm(.55, -.255, z), .034, 14, mat=SO, nom='verin', **F_)); aj(cyl(fm(.52, -.254, z), fm(.90, -.21, z), .02, 12, mat=AC, nom='tige', **F_))

G_ = dict(os='Tibia'); v = unit(CHEV - GENOU); o = A([-v[1], v[0], 0]); Lt = np.linalg.norm(CHEV - GENOU)      # v vers le bas, o vers l'extérieur
def tb(t, h, z=0): return GENOU + v * t * Lt + o * h + A([0, 0, z])
aj(cyl(GENOU + A([0, 0, -.15]), GENOU + A([0, 0, .15]), .17, 24, mat=SO, nom='genou', **G_))
aj(loft([[tb(t, h + a * r, b * r) for a, b in OC_] for OC_ in [[(1, .55), (.55, 1), (-.55, 1), (-1, .55), (-1, -.55), (-.55, -1), (.55, -1), (1, -.55)]] for t, h, r in ((.0, .02, .12), (.3, .04, .125), (.8, .03, .10), (.98, 0, .075))], mat=SO, bis=.008, nom='os_tibia', **G_))
def tib(t, a, b, e, f): return [tb(t, h, z) for h, z in [(b, f), (b - .05, e), (a, e), (a, -e), (b - .05, -e), (b, -f)]]
p = aj(loft([tib(-.34, .15, .22, .15, .08), tib(-.27, .10, .30, .235, .14), tib(-.02, .16, .355, .275, .17), tib(.34, .12, .345, .265, .165), tib(.70, .08, .275, .205, .125), tib(.82, .08, .205, .165, .095)], mat=BL, bis=.014, nom='jambiere', **G_))
p.creuse(p.face(tb(.16, .35), o), .035, .014); p.creuse(p.face(tb(.52, .31), o), .032, -.014)
for s in (1, -1):
    p.creuse(p.face(tb(.16, .22, s * .27), (0, 0, s)), .04, .012)
    aj(coque([tb(.14, .13, s * .27), tb(.72, .09, s * .20), tb(.70, -.09, s * .165), tb(.30, -.13, s * .20)], [[0, 1, 2, 3] if s > 0 else [3, 2, 1, 0]], (0, 0, -s * .05), mat=BL, bis=.010, nom='joue_tibia', **G_))
    for t, h in ((-.20, .20), (.0, .30), (.32, .28), (.66, .18)): aj(rivet(tb(t, h * .82, s * (.262 if t < .5 else .213)), (0, 0, s), .016, **G_))
for z in (-.075, .075): aj(cyl(tb(.22, -.16, z), tb(.60, -.135, z), .036, 14, mat=SO, nom='verin', **G_)); aj(cyl(tb(.58, -.136, z), tb(.95, -.08, z), .021, 12, mat=AC, nom='tige', **G_))
aj(bloc(tb(-.12, .365), (.075, .05, .02), .02, ((0, 0, 1), v), mat=SO, bis=.004, nom='ferrure', **G_))
for s in (1, -1): aj(tour(CHEV + A([0, 0, s * .09]), CHEV + A([0, 0, s * .175]), [(.135, 0), (.14, .2), (.14, .8), (.12, 1), (.075, 1), (.07, .7), (0, .7)], 24, mat=BL, nom='cheville', **G_))

K_ = dict(os='Pied')
aj(cyl(CHEV + A([0, 0, -.088]), CHEV + A([0, 0, .088]), .115, 22, mat=SO, nom='rotule_pied', **K_))
c = CHEV * A([1, 0, 1])
aj(tour(c + A([0, .14, 0]), c + A([0, .43, 0]), [(.30, 0), (.30, .16), (.25, .30), (.205, .32), (.205, .44), (.185, .48), (.185, .58), (.15, .64), (.11, 1)], 30, mat=SO, nom='bague', **K_))
aj(tour(c + A([0, .03, 0]), c + A([0, .215, 0]), [(.30, 0), (.345, .12), (.345, .62), (.30, .92), (.24, 1)], 30, mat=AC, nom='semelle', **K_))
for i in range(4):
    a = np.pi / 4 + i * np.pi / 2; d_ = A([np.cos(a), 0, np.sin(a)]); s_ = A([-d_[2], 0, d_[0]]); g = lambda r, y, l: [c + d_ * r + s_ * l * q + A([0, y, 0]) for q in (-1, 1)]
    aj(enveloppe(g(.24, .02, .105) + g(.24, .20, .085) + g(.40, .165, .085) + g(.41, .0, .115) + g(.60, .0, .075) + g(.61, .055, .06), mat=AC, bis=.010, nom='ergot', **K_))
    aj(rivet(c + d_ * .335 + A([0, .186, 0]), d_ * .22 + A([0, 1, 0]), .022, **K_))

# ================ BRAS : minigun à gauche, pince à droite
def bras(sx, c):
    B = dict(os='Bras' + c); V_ = dict(os='Avant' + c); m = A([sx, 1, 1]); E_, C_ = EPAULE * m, COUDE * m; X = A([1., 0, 0])
    aj(cyl(E_ - X * .19, E_ + X * .19, .145, 24, mat=SO, nom='epaule', **B), True)
    for s in (1, -1): aj(disque(E_ + X * s * .17, (s, 0, 0), .155, .06, mat=BL, gorge=SO, nom='epaule', **B), True)
    d = unit(C_ - E_); f = np.cross(X, d); f = f if f[2] > 0 else -f; L = np.linalg.norm(C_ - E_)
    def br(t, w, a, b): return [E_ + d * t * L + X * x + f * z for x, z in [(w, a), (w * .6, b), (-w * .6, b), (-w, a), (-w, -a), (-w * .6, -b), (w * .6, -b), (w, -a)]]
    p = aj(loft([br(.12, .13, .07, .13), br(.26, .165, .10, .175), br(.66, .155, .10, .165), br(.80, .12, .06, .12)], mat=BL, bis=.010, nom='biceps', **B), True)
    p.creuse(p.face(E_ + d * .46 * L + f * .2, f), .03, .012)
    aj(cyl(E_ + d * .1 * L, C_, .085, 16, mat=SO, nom='os_bras', **B), True)
    aj(cyl(E_ + d * .25 * L - f * .20, C_ - f * .10 + d * .02, .03, 12, mat=AC, nom='tige', **B), True)
    aj(cyl(C_ - X * .155, C_ + X * .155, .125, 24, mat=SO, nom='coude', **B), True)
    # avant-bras le long de +z
    for s in (1, -1): aj(disque(C_ + X * s * .135, (s, 0, 0), .135, .055, mat=BL, gorge=SO, nom='coude', **V_), True)
    def av(z, r, k=.55): return [C_ + A([a * r, b * r, z]) for a, b in [(1, k), (k, 1), (-k, 1), (-1, k), (-1, -k), (-k, -1), (k, -1), (1, -k)]]
    return C_, V_, av
C_, V_, av = bras(1, 'G')
aj(loft([av(.04, .12), av(.16, .185), av(.46, .215), av(.60, .20), av(.66, .16)], mat=BL, bis=.012, nom='manchon', **V_), True); p = pieces[-1]
p.creuse(p.face(C_ + A([0, .2, .31]), (0, 1, 0)), .025, .012); p.creuse(p.face(C_ + A([.2, 0, .31]), (1, 0, 0)), .025, -.014)
aj(bloc(C_ + A([0, .235, .40]), (.055, .16, .035), .02, ((1, 0, 0), (0, 0, 1)), mat=SO, bis=.006, nom='viseur', **V_), True)
aj(tour(C_ + A([0, 0, .62]), C_ + A([0, 0, .76]), [(.175, 0), (.19, .15), (.19, .6), (.165, .8), (.165, 1), (.05, 1)], 30, mat=SO, nom='bague_canon', **V_), True)
aj(tuyau([C_ + A([.12, -.14, .10]), C_ + A([.17, -.27, .28]), C_ + A([.08, -.24, .48])], .036, 10, mat=SO, nom='durite', **V_), True)
aj(bloc(C_ + A([0, -.25, .34]), (.11, .13, .075), .03, ((1, 0, 0), (0, 0, 1)), mat=BL, bis=.008, nom='chargeur', **V_), True)
Q_ = dict(os='Canons'); o0 = C_ + A([0, 0, .74])
aj(cyl(o0, o0 + A([0, 0, .62]), .045, 14, mat=SO, nom='axe_canon', **Q_), True)
for i in range(6):
    a = i * np.pi / 3; k = o0 + A([np.cos(a) * .108, np.sin(a) * .108, 0])
    aj(tour(k, k + A([0, 0, .76]), [(.043, 0), (.043, .60), (.037, .62), (.037, .88), (.046, .90), (.046, .99), (.040, 1), (.026, 1), (.025, .86), (0, .86)], 14, mat=AC, nom='canon', **Q_), True)
    p = pieces[-1]
    for j in range(len(p.F)):
        if j // 14 >= 7: p.M[j] = SO
    p.M[-1] = SO
for z, r, e in ((.02, .165, .05), (.30, .162, .035), (.60, .162, .05)): aj(tour(o0 + A([0, 0, z]), o0 + A([0, 0, z + e]), [(r - .03, 0), (r, .15), (r, .85), (r - .03, 1), (.05, 1)], 26, mat=SO, nom='collier', **Q_), True)

C_, V_, av = bras(-1, 'D')
aj(loft([av(.04, .12), av(.16, .175), av(.44, .20), av(.56, .165)], mat=BL, bis=.012, nom='manchon', **V_), True); p = pieces[-1]
p.creuse(p.face(C_ + A([0, .2, .30]), (0, 1, 0)), .025, .012); p.creuse(p.face(C_ + A([-.2, 0, .30]), (-1, 0, 0)), .025, -.014)
aj(tour(C_ + A([0, 0, .54]), C_ + A([0, 0, .70]), [(.14, 0), (.155, .1), (.155, .5), (.125, .55), (.125, .75), (.15, .8), (.15, 1), (0, 1)], 26, mat=SO, nom='poignet', **V_), True)
for x in (-.095, .095): aj(prisme([(.66, -.13), (.66, .13), (.80, .175), (.86, .15), (.86, -.15), (.80, -.175)], 'x', (x - .022, x + .022), C_, mat=BL, bis=.008, nom='chape_pince', **V_), True)
aj(cyl(C_ + A([-.05, -.19, .10]), C_ + A([-.05, -.17, .52]), .035, 12, mat=SO, nom='verin', **V_), True)
for nom_, s in (('PinceH', 1), ('PinceB', -1)):
    W = dict(os=nom_); g = C_ + A([0, s * .10, .80])
    aj(cyl(g - A([.13, 0, 0]), g + A([.13, 0, 0]), .062, 20, mat=AC, nom='axe', **W), True)
    pr = [(-.05, .0), (.02, .085), (.16, .185), (.26, .195), (.20, .085), (.06, -.03)]
    aj(prisme([(a, b * s) for a, b in pr], 'x', (-.068, .068), g, mat=BL, bis=.010, nom='doigt', **W), True)
    aj(cyl(g + A([-.085, s * .15, .21]), g + A([.085, s * .15, .21]), .05, 18, mat=SO, nom='axe', **W), True)
    pr = [(.16, .19), (.27, .215), (.42, .13), (.53, -.03), (.545, -.085), (.44, -.02), (.33, .055), (.20, .09)]
    aj(prisme([(a, b * s) for a, b in pr], 'x', (-.058, .058), g, mat=BL, bis=.009, nom='doigt', **W), True)
    for a, b in ((.47, -.035), (.39, .02), (.31, .06)): aj(enveloppe([g + A([x, s * (b + .035), a + dz]) for x in (-.042, .042) for dz in (-.03, .03)] + [g + A([x, s * (b - .035), a + .005]) for x in (-.03, .03)], mat=AC, bis=.003, nom='dent', **W), True)
