# Goliath : le boss de 9 m, d'après la planche fournie (« 9M END-LEVEL BOSS »). Mètres, regarde vers +z, sa gauche vers +x.
# Chaque pièce mobile (os) est modelée dans son repère : l'origine est l'articulation. Les avant-bras sont le long de +z.
from outils import *
pieces = []
BL, SO, LU, AC, RO, LA = 0, 1, 2, 3, 4, 5      # blindage, mécanique sombre, lumière, acier nu, tôle rouillée, laiton
OC = [(.6, 1), (1, .55), (1, -.55), (.6, -1), (-.6, -1), (-1, -.55), (-1, .55), (-.6, 1)]
SY = (1, -1)
PEND = A([[1., 0, 0], [0, 0, -1.], [0, 1., 0]])      # avant-bras au repos : il pend (le +z de la pièce vers le bas, le +y vers l'avant)
OS = {'bassin': (A([0, 4.64, 0]), None), 'torse': (A([0, 5.67, 0]), None), 'tete': (A([0, 7.72, 1.0]), None), 'cheminee': (A([1.00, 8.14, -.80]), None),
      'bras': (A([2.22, 7.82, 0]), None), 'avant': (A([2.32, 5.92, 0]), PEND), 'main': (A([2.32, 4.12, 0]), PEND), 'doigt': (A([2.52, 3.40, 0]), PEND), 'griffe': (A([2.52, 3.06, 0]), PEND),
      'canon': (A([-2.32, 5.92, 0]), PEND), 'rotor': (A([-2.32, 3.72, 0]), PEND), 'cuisse': (A([1.25, 4.67, 0]), None), 'tibia': (A([1.25, 2.52, 0]), None), 'pied': (A([1.25, .75, 0]), None)}
def debout(hx=.98, hz=-.20, ec=1.62, pz=-.38, ou=.12, hy=4.54, ch=.75, L1=1.95, L2=2.10):      # hanche rentrée, pied écarté : la jambe en V à l'envers
    H = A([hx, hy, hz]); C = A([ec, ch, pz]); X = A([np.cos(ou), 0, -np.sin(ou)]); Z = A([np.sin(ou), 0, np.cos(ou)]); d = C - H; l = np.linalg.norm(d); d = d / l
    f = Z - d * (d @ Z); f = f / np.linalg.norm(f); a = np.arccos((L1 * L1 + l * l - L2 * L2) / (2 * L1 * l)); G = H + (d * np.cos(a) + f * np.sin(a)) * L1
    def os_(y): y = y / np.linalg.norm(y); x = X - y * (X @ y); x = x / np.linalg.norm(x); return np.stack([x, y, np.cross(x, y)], 1)
    return {'cuisse': (H, os_(H - G)), 'tibia': (G, os_(G - C)), 'pied': (C, np.stack([X, A([0, 1., 0]), Z], 1))}
OS.update(debout())
MIROIR = {'bassin', 'torse', 'tete'}      # côté +x modelé, puis reflété dans la même pièce
JUMEAU = {'bras', 'cuisse', 'tibia', 'pied'}      # une deuxième pièce, reflétée, pour l'autre côté
ici = 'torse'; COL = []
def aj(p, centre=False, col=False):
    p.centre = centre or ici not in MIROIR; p.os = ici; o, R = OS[ici]
    if col:
        q = A(p.V); COL.append((ici, np.concatenate([q, q * A([-1, 1, 1])]) if ici in MIROIR else q))
    p.V = [(v if R is None else R @ v) + o for v in p.V]; pieces.append(p); return p
def monde(v): o, R = OS[ici]; v = A(v, float); return (v if R is None else R @ v) + o
def cr(p, pt, n, marge, prof, mat=None, bord=None):      # creux ou relief dans la face proche de pt tournée vers n (repère de la pièce)
    R = OS[ici][1]; n = A(n, float); return p.creuse(p.face(monde(pt), n if R is None else R @ n), marge, prof, mat, bord)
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
def prisme(prof, axe, e, o=(0, 0, 0), **k):      # contour épaissi : 'z' dans le plan xy, 'x' dans le plan (z, y), 'y' dans le plan (x, z)
    o = A(o, float); f = {'z': lambda a, b, s: A([a, b, s]), 'x': lambda a, b, s: A([s, b, a]), 'y': lambda a, b, s: A([a, s, b])}[axe]
    return loft([[o + f(a, b, s) for a, b in prof] for s in e], **k)
def fan(pts, m, ep, **k): n = len(pts); return coque(list(pts) + [m], [[i, (i + 1) % n, n] for i in range(n)], ep, **k)      # plaque à facettes autour d'un sommet
def galet(P_, sym=True, **k): return enveloppe(list(P_) + ([(-x, y, z) for x, y, z in P_ if abs(x) > 1e-6] if sym else []), **k)
def nappe(f, nu, nv, ep, ferme=False, garde=None, **k):      # coque lisse : f(u, v) -> point, épaisseur vers l'intérieur
    U = np.arange(nu) / nu if ferme else np.linspace(0, 1, nu); W = np.linspace(0, 1, nv); G = A([[f(u, v) for v in W] for u in U]); N = np.zeros_like(G); e = 1e-3
    for i, u in enumerate(U):
        for j, v in enumerate(W):
            v = min(max(v, .004), .996); a = f(u + e, v) - f(u - e, v); b = f(u, v + e) - f(u, v - e); N[i, j] = unit(np.cross(a, b))
    if (N * (G - G.mean((0, 1)))).sum() < 0: N = -N
    F = [[i * nv + j, ((i + 1) % nu) * nv + j, ((i + 1) % nu) * nv + j + 1, i * nv + j + 1] for i in range(nu if ferme else nu - 1) for j in range(nv - 1) if garde is None or garde((i + .5) / nu, (j + .5) / (nv - 1))]
    k.setdefault('bis', .012); k['lisse'] = True; return coque(list(G.reshape(-1, 3)), F, -N.reshape(-1, 3) * ep, **k)
def ouies(c, n, haut, d, nb, fond=SO, centre=False, incl=.55):      # ouïe rougeoyante : cadre, fond, lamelles
    x, y, z = base(n, haut); c = A(c, float); b = .035 + .10 * min(d)
    p = aj(bloc(c, (d[0] + b * 1.7, d[1] + b * 1.7, .07), b * .8, (x, y), mat=BL, bis=.012, nom='cadre'), centre); cr(p, c + z * .07, z, b * 1.3, .055, fond, SO)
    for i in range(nb): aj(boite(c + y * d[1] * (2 * (i + .5) / nb - 1) + z * .035, (d[0] - .005, d[1] / nb * .74, .014), (x, y + z * incl * .6), mat=LU, bis=.004, nom='lamelle'), centre)
def riv(l, n, r=.045, centre=False):
    r *= .74
    for c in l: aj(tour(A(c, float) - unit(A(n, float)) * .05, A(c, float) + unit(A(n, float)) * .012, [(r * 1.2, 0), (r * 1.2, .80), (r * .95, .84), (r * .7, .96), (r * .3, 1.0)], 10, mat=AC, nom='rivet'), centre)
def rotule(c, r, l, axe=(1, 0, 0), centre=False):      # tambour, flasques à gorge, axe fendu
    c = A(c, float); a = unit(A(axe, float)); aj(tour(c - a * l / 2, c + a * l / 2, [(r * .9, 0), (r, .04)] + [q for i in range(4) for q in ((r, .12 + i * .2), (r * .93, .14 + i * .2), (r * .93, .18 + i * .2), (r, .20 + i * .2))] + [(r, .96), (r * .9, 1)], 28, mat=SO, nom='tambour'), centre)
    for s in (-1, 1):
        q = c + a * s * l / 2; p = aj(tour(q - a * s * .04, q + a * s * .16, [(r * 1.08, 0), (r * 1.08, .42), (r * 1.04, .62), (r * .95, .82), (r * .83, .95), (r * .79, .84), (r * .64, .88), (r * .61, 1.02), (r * .50, 1.12), (r * .30, 1.18), (0, 1.20)], 28, mat=BL, nom='flasque'), centre)
        for i in range(len(p.F)):
            if i // 28 == 5: p.M[i] = SO
        x, y, _ = base(a); aj(boite(q + a * s * .190, (r * .34, r * .055, .012), (x + y * .8, y - x * .8), mat=SO, bis=.002, nom='fente'), centre)
def verin(a, b, r, centre=False):
    a = A(a, float); b = A(b, float); m = a + (b - a) * .55
    aj(tour(a, m, [(r * .8, 0), (r, .05), (r, .82), (r * 1.2, .84), (r * 1.2, .97), (r * .9, 1), (0, 1)], 18, mat=SO, nom='verin'), centre); aj(cyl(m - (b - a) * .02, b, r * .55, 14, mat=AC, nom='tige'), centre)
def ligne(P_, n):      # courbe lissée passant par les points
    P_ = [A(p, float) for p in P_]; P_ = [2 * P_[0] - P_[1]] + P_ + [2 * P_[-1] - P_[-2]]; C = []
    for i in range(1, len(P_) - 2):
        for t in np.arange(n) / n: a, b, c, d = P_[i - 1:i + 3]; C.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return C + [P_[-2]]
def gaine(P_, r, pas=.10, mat=SO, centre=False, bagues=()):      # tuyau annelé
    C = A(ligne(P_, 24)); L = np.concatenate([[0], np.cumsum(np.linalg.norm(C[1:] - C[:-1], axis=1))]); n = max(int(L[-1] / pas), 2); R = []; at = lambda s: A([np.interp(s, L, C[:, i]) for i in range(3)])
    for i in range(n):
        for u, k in ((.04, 1), (.56, 1), (.64, .80), (.96, .80)):
            s = (i + u) / n * L[-1]; d = at(min(s + .02, L[-1])) - at(max(s - .02, 0)); a, f, _ = repere(d, (.2, .3, 1)); R.append([at(s) + (a * np.cos(q) + f * np.sin(q)) * r * k for q in np.arange(10) / 10 * 2 * np.pi])
    p = aj(loft(R, mat=mat, nom='gaine', lisse=True, bis=0), centre)
    for i in range(len(p.F)):
        if i // 40 in bagues: p.M[i] = LU
    return p
def tole(P_, z, k): return [A([x, y, z]) for x, y in P_]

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
# ================================================================ TORSE (origine : la taille), relevé point par point sur la planche
ici = 'torse'
def plan(a, b, c, x, y):      # le z du plan passant par a, b, c : garde les grandes facettes bien plates
    a, b, c = A(a, float), A(b, float), A(c, float); n = np.cross(b - a, c - a); return (x, y, a[2] - (n[0] * (x - a[0]) + n[1] * (y - a[1])) / n[2])
def coques(P_): COL.extend([('torse', A(P_, float) * A([s_, 1, 1])) for s_ in (1, -1)])
def durite(P_, r, bagues=(), mat=SO, n=30):      # tuyau lisse, quelques colliers
    C = A(ligne(P_, 24)); L = np.concatenate([[0], np.cumsum(np.linalg.norm(C[1:] - C[:-1], axis=1))]); at = lambda s: A([np.interp(s, L, C[:, i]) for i in range(3)]); R = []
    for i in range(n + 1):
        s = i / n * L[-1]; a, f, _ = repere(at(min(s + .03, L[-1])) - at(max(s - .03, 0)), (.2, .3, 1)); R.append([at(s) + (a * np.cos(q) + f * np.sin(q)) * r for q in np.arange(14) / 14 * 2 * np.pi])
    aj(loft(R, mat=mat, nom='durite', lisse=True, bis=0))
    for b in bagues: s = b * L[-1]; aj(tour(at(s - .045), at(s + .045), [(r * 1.02, 0), (r * 1.20, .15), (r * 1.20, .85), (r * 1.02, 1)], 18, mat=AC, nom='collier'))
aj(loft([[A([a * w, y, (zf + zb) / 2 + b * (zf - zb) / 2]) for a, b in OC] for y, w, zf, zb in ((-.02, .74, .90, -.86), (.30, .90, 1.02, -1.0), (.90, 1.24, 1.06, -1.05), (1.75, 1.36, 1.02, -1.05), (2.45, 1.28, .66, -1.0), (2.78, 1.0, .40, -.9))], mat=SO, bis=.03, nom='coeur_sombre'), True, True)
# ---- le cœur : un verre de 0,756 m, une grosse cage à huit pans posée dessus
CO = A([0, .87, 1.21]); RB = .765
p = aj(tour(CO - A([0, 0, .20]), CO + A([0, 0, .27]), [(.90, 0), (.90, .70), (.86, 1), (.80, 1), (.765, .80), (.765, 0)], 40, mat=SO, nom='bague_coeur'), True)
def bulle(t, a, r=RB): return CO + A([np.sin(t) * np.cos(a), np.sin(t) * np.sin(a), np.cos(t)]) * r
def barre(L_, w, e, **k):      # barreau massif, dessus plat et bords abattus, qui suit la bulle
    R = []
    for i, q in enumerate(L_):
        d_ = unit(L_[min(i + 1, len(L_) - 1)] - L_[max(i - 1, 0)]); o_ = unit(q - CO); s_ = unit(np.cross(d_, o_)); R.append([q + s_ * w * a + o_ * e * b for a, b in ((1, -.3), (1, .55), (.62, 1), (-.62, 1), (-1, .55), (-1, -.3))])
    return loft(R, **k)
T1, T2 = .545, 1.17
def anneau(t, w, e):      # octogone d'une seule pièce, coins d'onglet
    R = []
    for i in range(8):
        a = (i + .5) * np.pi / 4; q = bulle(t, a); o_ = unit(q - CO); s_ = A([np.cos(t) * np.cos(a), np.cos(t) * np.sin(a), -np.sin(t)]); R.append([q + s_ * w / np.cos(np.pi / 8) * x + o_ * e * y for x, y in ((1, -.3), (1, .55), (.62, 1), (-.62, 1), (-1, .55), (-1, -.3))])
    n_ = 8; return Piece([v for s in R for v in s], [[i * 6 + j, i * 6 + (j + 1) % 6, ((i + 1) % n_) * 6 + (j + 1) % 6, ((i + 1) % n_) * 6 + j] for i in range(n_) for j in range(6)], mat=RO, bis=.010, nom='cage')
aj(anneau(T1, .050, .070), True); aj(anneau(T2, .060, .075), True)
for i in range(8): a = (i + .5) * np.pi / 4; aj(barre([bulle(t, a) for t in np.linspace(T1 + .05, T2 - .03, 5)], .046, .058, mat=RO, bis=.010, nom='cage'), True)
# ---- pectoral : deux très grandes facettes plates, une arête vive qui pique en bec vers le cœur
a_, b_, c_ = (1.40, 1.88, 1.14), (.90, 1.99, 1.32), (.43, 1.62, 1.70); d_ = (.69, 1.23, 1.90); e_ = plan(a_, b_, c_, 1.10, 1.42); f_ = plan(a_, b_, c_, 1.46, 1.60)
j_ = (1.50, 1.04, 1.04); g_ = plan(f_, d_, j_, .72, .90); h_ = plan(f_, d_, j_, .88, .80); i_ = plan(f_, d_, j_, 1.12, .82); PEC = [a_, b_, c_, d_, e_, f_, g_, h_, i_, j_]
aj(tole_c(PEC, [[0, 1, 4, 5], [1, 2, 3, 4], [5, 4, 3, 6, 7, 8, 9]], (1.0, 1.35, .2), .17, False, mat=BL, bis=.030, nom='pectoral')); coques(PEC + [(1.3, 1.8, .9), (1.3, 1.1, .8)])
n_ = unit(np.cross(A(b_) - A(a_), A(c_) - A(a_))); n_ = n_ if n_[2] > 0 else -n_; m_ = unit(np.cross(A(d_) - A(f_), A(j_) - A(f_))); m_ = m_ if m_[2] > 0 else -m_
riv([plan(a_, b_, c_, 1.29, 1.78), plan(a_, b_, c_, .97, 1.88)], n_, .060); riv([plan(a_, b_, c_, .60, 1.60), plan(a_, b_, c_, 1.30, 1.62)], n_, .040); riv([plan(f_, d_, j_, 1.38, 1.14), plan(f_, d_, j_, .86, .94)], m_, .045)
# ---- plaque du bas : sous le pectoral, sa pointe serre le cœur ; elle porte le raccord du tuyau
k_ = [(.80, .98, 1.56), (.72, .62, 1.60)]; q_ = lambda x, y: plan((.72, .62, 1.60), (1.22, .66, 1.10), (.80, .16, 1.36), x, y); k_ += [q_(.59, .36), q_(.64, .24), (.80, .16, 1.36), q_(1.05, .26), (1.22, .66, 1.10), (1.16, .98, 1.20)]
aj(tole_c(k_, [[0, 1, 6, 7], [1, 2, 3, 4, 5, 6]], (.8, .6, .2), .13, False, mat=BL, bis=.022, nom='flanc')); coques(k_ + [(.9, .6, .8)]); riv([q_(.72, .36), q_(1.02, .36), q_(.80, .52)], (.7, -.2, .7), .040)
# ---- côté, sous le bras : une coque courbe qui file vers le dos
S_ = [(1.22, 1.02, 1.14), (1.50, 1.16, .98), (1.58, .92, .82), (1.34, .48, .80), (1.18, .62, 1.05), (1.50, 1.36, 0), (1.62, 1.00, 0), (1.36, .42, 0), (1.50, 1.38, -.84), (1.56, 1.04, -.82), (1.28, .50, -.84), (1.0, .20, .66), (1.0, .18, -.74)]
aj(tole_c(S_, [[0, 1, 2, 3, 4], [1, 5, 6, 2], [2, 6, 7, 3], [5, 8, 9, 6], [6, 9, 10, 7], [3, 7, 10, 12, 11]], (.7, .9, 0), .12, False, mat=BL, bis=.024, nom='cote')); riv([(1.45, .74, .40), (1.45, .74, -.45)], (.9, -.4, 0), .04)
# ---- bloc à grille : face inclinée, dessus en pente à fentes
u0, u1, u2 = (.89, 1.99, 1.34), (1.43, 1.90, 1.24), (.93, 2.53, 1.17); u3 = plan(u0, u1, u2, 1.39, 2.50); v2 = (.93, 3.00, .52); v3 = plan(u2, u3, v2, 1.32, 2.98)
p = aj(enveloppe([u0, u1, u2, u3, v2, v3, (.90, 1.70, .9), (1.45, 1.70, .8), (.93, 3.00, -.75), (1.32, 2.96, -.75), (1.50, 2.52, .62), (1.50, 1.80, .66), (1.50, 2.52, -.70), (1.50, 1.80, -.70), (.90, 1.7, -.75)], mat=BL, bis=.035, nom='bloc_epaule'), col=True)
def grille(p, P_, marge, prof, nb, larg, fond=SO, ep=.74, dehors=None):      # ouïe encastrée dans une facette : fond rougeoyant, lamelles fines
    P_ = A(P_); c = P_.mean(0); n = newell(P_); n = n if n @ (c - A([c[0] * .6, 1.9, 0]) if dehors is None else A(dehors, float)) > 0 else -n; cr(p, c, n, marge, prof, fond, SO); y = A([0, 1., 0]); y = unit(y - n * (y @ n)); x = np.cross(y, n); h = np.ptp(P_ @ y) / 2 - marge; w = np.ptp(P_ @ x) / 2 * larg
    for i in range(nb): aj(boite(c + y * h * (2 * (i + .5) / nb - 1) - n * prof * .60, (w, h / nb * ep, .018), (x, y + n * .30), mat=LU, bis=.010, nom='lamelle'))
grille(p, [u0, u1, u3, u2], .070, .07, 5, .74); c = A([u2, u3, v3, v2]).mean(0); n_ = newell(A([u2, u3, v3, v2])); n_ = n_ if n_[1] > 0 else -n_; cr(p, c, n_, .10, .03, SO)
w_ = unit(A(v2) - A(u2))
for i in range(5): aj(boite(c + A([-.13 + i * .065, 0, 0]) - n_ * .012, (.018, .20, .018), ((1, 0, 0), w_), mat=BL, bis=.004, nom='lamelle'))
# ---- le grand col : un octogone épais, lèvre haute devant, capot derrière
O_ = [(0, 1.51, 1.95), (.35, 1.51, 1.95), (.865, 2.12, 1.32), (.865, 2.78, .90), (.425, 3.39, .47), (0, 3.39, .47)]; I_ = [(0, 1.80), (.33, 1.80), (.70, 2.27), (.70, 2.89), (.385, 3.25), (0, 3.25)]; Q_ = []
for (x, y, z), (xi, yi) in zip(O_, I_):
    arr = -.46 if y > 3 else (-.40 if y > 2.5 else (.10 if y > 2 else 1.35)); xm, ym = x + (xi - x) * .62, y + (yi - y) * .62
    Q_.append([(xi, yi, max(z - .55, arr)), (xi, yi, z - .10), (xm, ym, z), (x, y, z - .05), (x, y, arr), (xi, yi, arr - .02)])
Q_ = Q_ + [[(-x, y, z) for x, y, z in s] for s in Q_[-2:0:-1]]; n = len(Q_); m = 6
aj(Piece([v for s in Q_ for v in s], [[i * m + j, i * m + (j + 1) % m, ((i + 1) % n) * m + (j + 1) % m, ((i + 1) % n) * m + j] for i in range(n) for j in range(m)], mat=BL, bis=.026, nom='col'), True)
COL.append(('torse', A([v for s in Q_ if s[3][1] > 2.7 for v in s[2:5]]))); COL.append(('torse', A([v for s in Q_ if s[3][1] < 2.2 for v in s[2:5]])))
aj(tour((0, 2.55, -.40), (0, 2.52, .15), [(.86, 0), (.86, .8), (.60, 1), (0, 1)], 24, mat=SO, nom='fond_col'), True)
for a in np.linspace(.15, np.pi - .15, 7): aj(boite((np.cos(a) * .70, 2.54 + np.sin(a) * .74, .05), (.05, .03, .26), ((-np.sin(a), np.cos(a), 0), (np.cos(a), np.sin(a), 0)), mat=SO, bis=.008, nom='nervure'), True)
# ---- dos : deux caissons à grille épaisse, échine à trois étages, deux sorties fines
B_ = [(.58, 2.46, -1.56), (1.28, 2.36, -1.26)]; B_ += [(1.32, 1.34, -1.34), plan(B_[0], B_[1], (1.32, 1.34, -1.34), .58, 1.36), (.42, 2.88, -1.12), (1.34, 2.74, -.84), (1.52, 2.30, -.80), (1.54, 1.28, -.84), (1.22, .92, -.98), (.46, .90, -1.34)]
p = aj(tole_c(B_, [[0, 1, 2, 3], [4, 5, 1, 0], [5, 6, 1], [6, 7, 2, 1], [7, 8, 2], [8, 9, 3, 2], [9, 4, 0, 3]], (.9, 1.9, -.2), .13, False, mat=BL, bis=.034, nom='caisson')); coques(B_)
grille(p, B_[:4], .125, .08, 5, .66); riv([(.64, 2.40, -1.56), (1.22, 2.31, -1.31), (1.25, 1.41, -1.38), (.64, 1.42, -1.65)], (.4, 0, -.9), .035)
p = aj(galet([(.30, 3.38, -.40), (.34, 3.14, -.78), (.35, 2.76, -1.34), (.52, 3.16, -.40), (.56, 2.72, -1.0), (.5, 2.6, -.5)], mat=BL, bis=.030, nom='echine_haut'), True); cr(p, (0, 2.95, -1.06), (0, .8, -.6), .10, -.03)
aj(boite((0, 2.69, -1.42), (.23, .075, .07), mat=SO, bis=.01, nom='loquet'), True); aj(boite((.235, 2.71, -1.45), (.035, .11, .06), mat=BL, bis=.012, nom='loquet')); aj(boite((0, 2.62, -1.50), (.24, .03, .04), mat=BL, bis=.010, nom='loquet'), True)
p = aj(galet([(.42, 2.66, -1.36), (.35, 2.36, -1.76), (.35, 1.76, -1.90), (.30, 1.68, -1.66), (.50, 2.66, -1.0), (.50, 1.70, -1.1)], mat=BL, bis=.034, nom='echine'), True); cr(p, (0, 2.06, -1.83), (0, 0, -1), .10, -.03); COL.append(('torse', A([(s * x, y, z) for s in (1, -1) for x, y, z in ((.42, 2.66, -1.36), (.35, 2.36, -1.76), (.35, 1.76, -1.90), (.3, .5, -1.7), (.5, 2.6, -1.0), (.4, .5, -1.1))])))
riv([(.20, 2.21, -1.835), (.20, 1.92, -1.90)], (0, 0, -1), .028)
aj(boite((0, 1.66, -1.60), (.30, .05, .16), mat=SO, bis=.01, nom='loquet'), True); aj(boite((.20, 1.62, -1.76), (.035, .09, .05), mat=SO, bis=.01, nom='loquet'))
p = aj(galet([(.30, 1.58, -1.60), (.23, 1.26, -1.92), (.23, .60, -1.90), (.20, .50, -1.74), (.40, 1.56, -1.2), (.38, 1.0, -1.5), (.30, .46, -1.1)], mat=BL, bis=.030, nom='caisson_bas'), True); cr(p, (0, .93, -1.91), (0, 0, -1), .085, .06, SO, SO)
for i in range(5): aj(boite((0, .70 + i * .115, -1.875), (.145, .040, .014), ((1, 0, 0), (0, 1, -.3)), mat=LU, bis=.004, nom='lamelle'), True)
d = unit(A([.37, -.80, -.50])); a = A([.88, 1.04, -1.02])
p = aj(tour(a, a + d * .88, [(.30, 0), (.30, .26), (.27, .32), (.205, .33), (.205, .48), (.19, .49), (.19, .52), (.205, .53), (.205, .68), (.19, .69), (.19, .72), (.215, .73), (.22, .96), (.20, 1), (.165, 1), (.155, .74), (0, .74)], 26, mat=SO, nom='sortie'))
for i in range(len(p.F)):
    if i // 26 in (11, 12, 13): p.M[i] = AC
    if i // 26 >= 14: p.M[i] = LU
p.M[-1] = LU
# ---- moyeu d'épaule, sombre, caché entre le buste et le bras
aj(tour((1.20, 2.12, 0), (1.62, 2.12, 0), [(.56, 0), (.56, .50), (.46, .62), (.46, 1), (0, 1)], 32, mat=SO, nom='moyeu_buste'))
# ---- ventre : les abdos, des plaques en V empilées sur un fond sombre ; les mêmes derrière
aj(loft([[A([a * w, y, (zf + zb) / 2 + b * (zf - zb) / 2]) for a, b in OC] for y, w, zf, zb in ((-.66, .34, 1.0, -.60), (-.40, .42, 1.12, -.80), (-.10, .50, 1.27, -1.0), (.22, .58, 1.40, -1.10))], mat=SO, bis=.02, nom='ventre'), True)
def abdo(w1, w2, yt, yb, zt, zb, ar, mo, s=1, ep=.10):
    P_ = [(w1, yt, zt * s), (w2, yb, zb * s), (w1 + ar, yt + mo, (zt - ar * .95) * s), (w2 + ar * .92, yb + mo * 1.1, (zb - ar * .95) * s)]; aj(tole_c(P_, [[0, 1], [0, 2, 3, 1]], (0, (yt + yb) / 2, 0), ep, mat=BL, bis=.030, nom='abdo'), True)
abdo(.38, .25, .14, -.15, 1.54, 1.46, .17, .13, ep=.13); abdo(.27, .17, -.17, -.42, 1.40, 1.30, .15, .12, ep=.13); abdo(.17, .12, -.44, -.64, 1.24, 1.15, .11, .09, ep=.12)
for y, w, z in ((.40, .30, 1.42), (.12, .25, 1.26), (-.16, .20, 1.10)): abdo(w, w * .72, y, y - .20, z, z - .07, .36, .20, -1)
# ---- vérins : deux de chaque côté, de la taille au dessous du torse
def verin2(a, b, r):      # a en bas : corps sombre, col brillant, tige, rotule en haut
    a = A(a, float); b = A(b, float); L_ = b - a
    aj(tour(a, a + L_ * .72, [(r * .75, 0), (r, .04), (r, .70), (r * 1.22, .72), (r * 1.22, .92), (r * .95, 1), (0, 1)], 18, mat=BL, nom='verin'))
    aj(cyl(a + L_ * .70, b, r * .66, 16, mat=AC, nom='tige')); aj(tour(b - unit(L_) * r * .9, b + unit(L_) * r * .9, [(r * .7, 0), (r * 1.1, .25), (r * 1.1, .75), (r * .7, 1)], 16, mat=BL, nom='rotule_v'))
verin2((.42, -.86, .34), (.72, .28, 1.22), .080); verin2((.70, -.90, .10), (.99, .32, .86), .110); verin2((.62, -.86, -.34), (.96, .34, -.80), .11)
# ---- raccord et tuyau : il part sur le côté et rentre sous le flanc, sans pendre
d = unit(A([.74, -.28, .60])); a = A([.98, .56, 1.27])
aj(tour(a, a + d * .40, [(.23, 0), (.23, .34), (.20, .42), (.175, .44), (.175, .62), (.205, .66), (.205, .90), (.17, 1), (0, 1)], 26, mat=BL, nom='raccord'))
durite([a + d * .36, a + d * .52, (1.48, .28, 1.34), (1.57, .27, 1.02), (1.52, .42, .68), (1.40, .72, .48)], .125, (.10, .46))

# ================================================================ TÊTE (origine : le cou ; l'œil en (0, .43, .60)), relevée sur la planche
ici = 'tete'
aj(tour((0, -.50, -.25), (0, .15, -.02), [q for i in range(5) for q in ((.34, (i + .06) / 5), (.34, (i + .6) / 5), (.27, (i + .68) / 5), (.27, (i + .98) / 5))], 20, mat=SO, nom='cou'), True)
aj(nappe(lambda u, v: A([0, .46, -.04]) + A([.42, .50, .50]) * A([np.sin(v * np.pi) * np.sin(u * 2 * np.pi), np.cos(v * np.pi), np.sin(v * np.pi) * np.cos(u * 2 * np.pi)]), 24, 12, .05, True, mat=SO, nom='crane'), True)
# casque : une longue coque, tendue de la visière jusqu'à l'arrière. Cinq lignes, du milieu au bord ; le front est un bandeau plat, les flancs s'arrondissent.
CQ = [[(0, .635, .84), (0, .745, .76), (0, .895, .61), (0, 1.03, .43), (0, 1.13, .17), (0, 1.16, -.12), (0, 1.13, -.42), (0, 1.01, -.61), (0, .84, -.66)],
      [(.275, .625, .82), (.272, .73, .735), (.262, .875, .585), (.252, 1.005, .405), (.242, 1.10, .16), (.232, 1.13, -.12), (.222, 1.10, -.41), (.205, .985, -.585), (.195, .83, -.63)],
      [(.330, .555, .735), (.362, .675, .635), (.378, .80, .49), (.386, .905, .325), (.388, .985, .125), (.380, 1.01, -.12), (.355, .98, -.38), (.32, .89, -.54), (.30, .80, -.57)],
      [(.385, .485, .640), (.440, .555, .525), (.478, .655, .385), (.500, .73, .24), (.508, .785, .08), (.500, .82, -.12), (.465, .84, -.33), (.42, .82, -.46), (.39, .78, -.50)],
      [(.400, .445, .605), (.462, .455, .475), (.500, .465, .345), (.522, .475, .22), (.532, .52, .07), (.525, .62, -.11), (.488, .73, -.29), (.445, .76, -.40), (.41, .75, -.44)]]
def lisse_(P_, m):      # courbe douce passant par tous les points
    P_ = [A(q, float) for q in P_]; R = []
    for i in range(len(P_) - 1):
        a, b, c, d = P_[max(i - 1, 0)], P_[i], P_[i + 1], P_[min(i + 2, len(P_) - 1)]
        for t_ in np.arange(m) / m: R.append(.5 * (2 * b + (c - a) * t_ + (2 * a - 5 * b + 4 * c - d) * t_ ** 2 + (3 * b - a - 3 * c + d) * t_ ** 3))
    return R + [P_[-1]]
def casque():
    L_ = [lisse_(l, 3) for l in CQ]; G = []
    for i in range(len(L_[0])):
        demi = [L_[0][i], (L_[0][i] + L_[1][i]) / 2] + lisse_([L_[k][i] for k in (1, 2, 3, 4)], 2); G.append([q * A([-1, 1, 1]) for q in demi[:0:-1]] + demi)
    G = A(G); a, b = G.shape[:2]; N = np.cross(np.gradient(G, axis=0), np.gradient(G, axis=1)); N /= np.linalg.norm(N, axis=2, keepdims=True); N *= 1 if N[a // 2, b // 2][1] > 0 else -1
    aj(coque(list(G.reshape(-1, 3)), [[i * b + j, i * b + j + 1, (i + 1) * b + j + 1, (i + 1) * b + j] for i in range(a - 1) for j in range(b - 1)], -N.reshape(-1, 3) * .055, mat=BL, bis=0, lisse=True, nom='casque'), True)
casque(); COL.append(('tete', A([A(q) * A([s_, 1, 1]) for l in CQ[1:] for q in l[::2] for s_ in SY])))
COL.append(('tete', A([(x * s_, y, z) for x, y, z in ((.40, .45, .62), (.27, .62, .80), (.46, .30, .30), (.20, .15, .74), (.20, -.17, .60), (.34, -.02, .22), (.40, .60, .2)) for s_ in SY])))      # le visage : œil, joues, menton
# visière : un renfoncement noir, l'œil au fond dans ses anneaux sombres
aj(galet([(.29, .64, .56), (.385, .45, .50), (.21, .15, .58), (.29, .64, .40), (.385, .45, .36), (.21, .15, .42)], mat=SO, bis=.012, nom='fond_visiere'), True)
aj(tour((0, .43, .52), (0, .43, .72), [(.262, 0), (.262, .30), (.240, .44), (.226, .44), (.220, .28), (.204, .28), (.200, .62), (.186, .74), (.170, .74), (.156, .56), (.156, 0)], 44, mat=SO, nom='optique'), True)
for s_ in SY:
    for y in (.50, .43, .36): aj(boite((s_ * .318, y, .575), (.010, .022, .03), ((1, 0, -.5 * s_), (0, 1, 0)), mat=SO, bis=.004, nom='cran'), True)
# sangle : elle part de l'oreille, passe sous le casque, tourne le coin de l'œil et descend au menton, toujours de la même largeur
def sangle(P_, l_, e):
    P_ = lisse_(P_, 3); R = []; n_ = len(P_)
    for i, q in enumerate(P_):
        d_ = unit(P_[min(i + 1, n_ - 1)] - P_[max(i - 1, 0)]); o_ = q - A([0, .42, q[2] - .30]); o_ = unit(o_ - d_ * (o_ @ d_)); w_ = np.cross(d_, o_); w_ = w_ if w_[1] < 0 else -w_; l = l_[0] + (l_[1] - l_[0]) * i / (n_ - 1)
        R.append([q + w_ * a * l + o_ * b * e for a, b in ((0, -1), (0, .55), (.16, 1), (.84, 1), (1, .55), (1, -1))])
    aj(loft(R, mat=BL, bis=.007, nom='sangle'))
sangle([(.490, .400, .16), (.462, .372, .42), (.400, .325, .585), (.305, .245, .690), (.215, .165, .745)], (.120, .066), .026)
# joue : une plaque plate et penchée, de la sangle au menton
J_ = [(.462, .300, .33), (.245, .085, .635), (.235, -.105, .575), (.375, .010, .36), (.455, .170, .27)]
aj(enveloppe([A(q) + unit(A([0, .15, .1]) - A(q)) * k for q in J_ for k in (0, .09)], mat=BL, bis=.018, nom='joue'))
aj(galet([(.43, .36, .30), (.33, .30, .56), (.22, .12, .62), (.20, -.13, .47), (.34, -.02, .22), (.30, .30, -.2), (.24, -.08, -.1)], mat=SO, bis=.02, nom='machoire'), True)
# menton : un bloc à pans, étroit en haut, large au milieu, coupé droit en bas ; une grille debout au centre
zm = lambda y: .650 + (y + .165) * .33
p = aj(galet([(.140, .160, zm(.160)), (.205, .030, zm(.030)), (.165, -.185, zm(-.185)), (.150, .155, .58), (.235, .020, .56), (.190, -.19, .46)], mat=BL, bis=.018, nom='menton'), True); cr(p, (0, 0, zm(0)), (0, -.33, 1), .058, .055, SO, SO)
for x in (-.066, -.022, .022, .066): aj(boite((x, -.012, zm(-.012) - .030), (.011, .088, .016), ((1, 0, 0), (0, 1, .33)), mat=BL, bis=.004, nom='barrette'), True)
# oreille : un disque plat à gorge, au ras du casque
p = aj(tour((.46, .58, .02), (.566, .58, .02), [(.25, 0), (.25, .55), (.232, .86), (.195, .90), (.182, .60), (.140, .60), (.128, .92), (.070, 1.0), (0, 1.0)], 36, mat=BL, nom='oreille')); [p.M.__setitem__(i, SO) for i in range(36 * 3, 36 * 5)]

# ================================================================ CHEMINÉE (origine : son pied)
ici = 'cheminee'
aj(tour((0, -.42, 0), (0, .10, 0), [(.38, 0), (.38, .72), (.35, .90), (.30, 1), (0, 1)], 28, mat=BL, nom='socle_cheminee'))
p = aj(tour((0, .04, 0), (0, .92, 0), [(.285, 0), (.285, .22), (.275, .24), (.258, .25), (.258, .38), (.280, .39), (.280, .42), (.258, .43), (.258, .56), (.280, .57), (.280, .60), (.258, .61), (.258, .69), (.285, .70), (.292, .72), (.292, .96), (.280, 1), (.235, 1), (.215, .82), (0, .82)], 28, mat=SO, nom='cheminee'))
for i in range(len(p.F)):
    if i // 28 in (3, 7, 11, 17, 18): p.M[i] = LU
    if i // 28 in (0, 1, 12, 13, 14, 15, 16): p.M[i] = AC
p.M[-1] = LU
for i in range(6): a = i * np.pi / 3; aj(boite((np.cos(a) * .262, .43, np.sin(a) * .262), (.022, .20, .018), ((-np.sin(a), 0, np.cos(a)), (0, 1, 0)), mat=SO, bis=.006, nom='montant_ch'))
# ================================================================ BRAS (origine : l'épaule, +x dehors, coude en (.10, -1.90, 0))
ici = 'bras'
# L'épaulière est une visière : deux joues plates boulonnées devant et derrière, un dessus plat qui descend vers une pointe, une jupe à pans dessous.
EK = .95; ED = A([.08, .02]); q2 = lambda x, y, z: A([x * EK + ED[0], y * EK + ED[1], z * EK])
PV = A([-.35, -.52])      # le boulon
RAIL = [A(q) for q in ((-.66, .50), (-.37, .53), (-.12, .50), (.08, .42), (.22, .32), (.40, .125), (.58, -.07), (.67, -.20), (.73, -.34))]
LARG = [1, 1, 1, 1, .99, .96, .92, .90, .88]
def vis(i, k, z, h=0.):      # rangée i du rail, k : 1 sur la crête, plus petit vers la joue
    a = PV + (RAIL[i] - PV) * (k + h); f = max(i - 5, 0) / 3; return q2(a[0], a[1] - f * .17 * (1 - k) / .38, z * LARG[i])
NR = len(RAIL); ARR = [(1, .56), (.965, .68), (.90, .79), (.81, .88), (.71, .94), (.62, .97)]
# dessus : large bande plate, un peu en relief
RG = [0, 1, 2, 3, 4, 7, 8]; ZD = (.56, .40, -.40, -.56); V = [vis(i, 1, z, .025) for i in RG for z in ZD]; n3 = lambda i, k: i * 4 + k
p = aj(coque(V, [[n3(i, k), n3(i + 1, k), n3(i + 1, k + 1), n3(i, k + 1)] for i in range(len(RG) - 1) for k in (0, 1, 2)], (-.05, -.13, 0), mat=BL, bis=.018, nom='epauliere_dessus'))
grille(p, [vis(4, 1, .40, .025), vis(7, 1, .40, .025), vis(7, 1, -.40, .025), vis(4, 1, -.40, .025)], .070, .07, 4, .78, ep=.58, dehors=(.7, .7, 0))
LOBE = [(.33, -.56), (.14, -.75), (-.10, -.84), (-.32, -.87), (-.55, -.76), (-.66, -.54), (-.66, -.02)]
for sz in (1, -1):
    V = [vis(i, k, z * sz) for i in range(NR) for k, z in ARR]; m = len(ARR); F = [[i * m + k, i * m + k + 1, (i + 1) * m + k + 1, (i + 1) * m + k] for i in range(NR - 1) for k in range(m - 1)]
    # la joue prolonge l'arrondi d'un seul tenant : une seule grande tôle, plate autour du boulon
    lb = [q2(x, y, (.97 if x < .2 else .91) * sz) for x, y in LOBE]; a0 = len(V); V += lb + [q2(-.20, -.35, .985 * sz)]; c0 = len(V) - 1
    bord = [i * m + m - 1 for i in range(NR)] + list(range(a0, c0)); F += [[bord[(k + 1) % len(bord)], bord[k], c0] for k in range(len(bord))]
    aj(coque(V, F if sz > 0 else [f[::-1] for f in F], (-.02, -.04, -.12 * sz), mat=BL, bis=.014, nom='epauliere', lisse=True))
    b0 = q2(PV[0], PV[1], .975 * sz); z_ = A([0, 0, sz])
    p = aj(tour(b0 - z_ * .03, b0 + z_ * .17, [(.235, 0), (.235, .50), (.205, .80), (.168, .80), (.158, .50), (.130, .50), (.122, .85), (.095, .92), (0, .92)], 30, mat=BL, nom='moyeu')); [p.M.__setitem__(i, SO) for i in range(30 * 3, 30 * 5)]
    aj(boite(b0 + z_ * .158, (.095, .018, .010), ((1, .9, 0), (-.9, 1, 0)), mat=SO, bis=.003, nom='fente'))
    riv([q2(-.56, -.70, .985 * sz), q2(-.58, -.05, .985 * sz), q2(.10, -.66, .955 * sz)], (0, 0, sz), .045)
COL.append(('bras', A([vis(i, k, z * sz) for i in range(0, NR, 2) for k, z in ((1, .56), (.62, .97)) for sz in (1, -1)] + [q2(x, y, .95 * sz) for x, y in LOBE[1:5] for sz in (1, -1)])))
riv([vis(2, 1, z, .025) for z in (.46, -.46)] + [vis(7, 1, z, .025) for z in (.42, .14, -.14, -.42)], (.6, .6, 0), .04)
# jupe à trois pans, évasée sous la pointe
for h, l, e, nm in ((0, 1, .13, 'jupe'),):
    T0, B0, B1, T1 = (.62, -.30, .47), (.78, -.86, .44), (.42, -1.06, .74), (.24, -.50, .88)
    V = [q2(*T0), q2(*B0), q2(*B1), q2(*T1)]; V += [v * A([1, 1, -1]) for v in V]
    p = aj(coque(V, [[0, 4, 5, 1], [3, 0, 1, 2], [4, 7, 6, 5]], (-e, .02, 0), mat=BL, bis=.024, nom=nm)); COL.append(('bras', A(V)))
    cr(p, q2(.70, -.60, 0), (1, -.2, 0), .075, .025); riv([q2(.60, -.98 + .14, .60), q2(.60, -.98 + .14, -.60)], (.6, 0, .6), .04)
# arceau épais côté cou : une seule tôle lisse, debout, à la verticale ; il coiffe l'épaulière. Le bras au repos penche de 0,16 : on redresse.
CR, SR = np.cos(.16), np.sin(.16); droit = lambda x, y, z: A([(x - 2.22) * CR + (y - 7.74) * SR, -(x - 2.22) * SR + (y - 7.74) * CR, z])
CA_ = [(0, 0), (0, .115), (.007, .135), (.022, .150), (.045, .155), (.195, .155), (.218, .150), (.233, .135), (.240, .115), (.240, 0)]; R = []
for i, q in enumerate(np.linspace(-.10, np.pi + .10, 49)):
    m = .93 if i in (0, 48) else 1.; e_ = 1 - .16 * abs(np.cos(q)) ** 3      # un peu plus étroit en bas
    R.append([droit(1.695 + (.14 + (x * 1.17 - .14) * m * e_), 7.67 + (.635 + r * m) * np.sin(q), (.88 + r * m) * np.cos(q)) for x, r in CA_])
aj(loft(R, mat=BL, bis=0, lisse=True, nom='arceau'))
# le creux sombre derrière l'arceau, qui se resserre vers le buste
R = [[droit(x, 7.66 + a * np.cos(q), b * np.sin(q)) for q in np.arange(44) / 44 * 2 * np.pi] for x, a, b in ((1.90, .70, .88), (1.76, .70, .88), (1.69, .67, .85), (1.63, .60, .76), (1.58, .50, .60), (1.55, .44, .48), (1.50, .42, .46))]
aj(loft(R, mat=SO, bis=0, lisse=True, nom='creux_epaule'))
aj(nappe(lambda u, v: A([.05, -.15, 0]) + A([.44, .52, .62]) * A([np.sin(v * np.pi) * np.cos(u * 2 * np.pi), np.cos(v * np.pi), np.sin(v * np.pi) * np.sin(u * 2 * np.pi)]), 24, 12, .05, True, mat=SO, nom='boule_epaule'))
aj(tour((.08, -.55, 0), (.10, -1.75, 0), [q for i in range(7) for q in ((.32, (i + .05) / 7), (.32, (i + .6) / 7), (.26, (i + .68) / 7), (.26, (i + .97) / 7))], 20, mat=SO, nom='soufflet'))
bx = lambda y, w0, w1, z, c: [A([a, y, b]) for a, b in ((w1, z - c), (w1 - c, z), (w0 + c, z), (w0, z - c), (w0, -z + c), (w0 + c, -z), (w1 - c, -z), (w1, -z + c))]
p = aj(loft([bx(-.70, -.24, .42, .36, .12), bx(-.84, -.32, .52, .44, .14), bx(-1.30, -.36, .58, .48, .15), bx(-1.52, -.26, .46, .40, .13)], mat=BL, bis=.022, nom='biceps'), col=True)
for s in (-1, 1): cr(p, (.1, -1.07, s * .47), (0, 0, s), .10, .035); aj(bloc((.11, -.90, s * .465), (.17, .055, .02), .02, mat=RO, bis=.005, nom='plaquette')); riv([(-.18, -1.36, s * .47), (.40, -1.36, s * .47)], (0, 0, s), .032)
cr(p, (.56, -1.07, 0), (1, 0, 0), .09, -.03)
for x in (-.36, .56): aj(prisme([(-.17, -1.30), (.17, -1.30), (.21, -1.90), (.12, -2.10), (-.12, -2.10), (-.21, -1.90)], 'x', (x - .06, x + .06), mat=BL, bis=.016, nom='chape'))
rotule((.10, -1.90, 0), .30, .66)

# ================================================================ AVANT-BRAS gauche (coude à l'origine, poignet à 1,92 ; +y devant, +x dehors)
ici = 'avant'
def sec(z, w, h, c, x=0, y=0): return [A([x + a, y + b, z]) for a, b in ((w, h - c), (w - c, h), (-w + c, h), (-w, h - c), (-w, -h + c), (-w + c, -h), (w - c, -h), (w, -h + c))]
def fourche(l):
    for s in (-1, 1): aj(prisme([(-.20, -.16), (-.20, .16), (-.04, .27), (l, .36), (l, -.36), (-.04, -.27)], 'x', (s * .49 - .065, s * .49 + .065), mat=BL, bis=.016, nom='fourche')); riv([(s * .565, .12, .28), (s * .565, -.12, .28)], (s, 0, 0), .035)
fourche(.50); aj(cyl((0, 0, -.1), (0, 0, 1.6), .33, 20, mat=SO, nom='ame'))
# le fût : un bloc à pans en haut, qui remonte de chaque côté du coude, puis un gros cylindre aussi large jusqu'au poignet
p = aj(loft([sec(.36, .54, .54, .18), sec(.46, .61, .61, .21), sec(1.00, .61, .61, .21), sec(1.07, .55, .55, .19)], mat=BL, bis=.026, nom='avant_bras'), col=True)
cr(p, (-.61, 0, .74), (-1, 0, 0), .10, .035)
for s in SY: aj(enveloppe([(-.62, s * .10, .12), (-.62, s * .38, .22), (-.36, s * .60, .28), (-.22, s * .60, .46), (-.62, s * .40, .60), (-.24, s * .56, .60), (-.42, s * .10, .12), (-.40, s * .40, .24), (-.30, s * .40, .60), (-.44, 0, .60)], mat=BL, bis=.028, nom='epaule_avant'))
for s in SY:      # tôle rapportée, découpée en marche d'escalier
    aj(prisme([(-.34, .42), (.24, .42), (.24, 1.34), (.02, 1.34), (-.12, 1.02), (-.34, .98)], 'y', tuple(sorted((s * .57, s * .655))), mat=BL, bis=.018, nom='tole_bras')); riv([(-.24, s * .665, .56)], (0, s, 0), .055)
aj(tour((0, 0, 1.00), (0, 0, 1.42), [(.50, 0), (.575, .06), (.575, 1), (.50, 1)], 36, mat=BL, nom='fut'))
aj(tour((0, 0, 1.40), (0, 0, 1.92), [(.50, 0), (.590, .04), (.605, .08), (.605, .62), (.585, .68), (.53, .70), (.53, .62), (.48, .62), (.48, .84), (.43, .86), (.43, .74), (.38, .74), (.38, 1), (0, 1)], 40, mat=BL, nom='manchette')); p = pieces[-1]; [p.M.__setitem__(i, SO) for i in range(40 * 6, len(p.F))]
for a in (1.9,): q = A([np.cos(a), np.sin(a), 0]); aj(boite(q * .604 + A([0, 0, 1.57]), (.05, .032, .010), ((-q[1], q[0], 0), (0, 0, 1)), mat=LU, bis=.004, nom='temoin'))
# bouclier du dehors : une longue tôle qui enveloppe le bras, dépasse au-dessus du coude, avance en marche devant et derrière
S_ = [(-.34, .62, .09, .70, .11, .76, .08), (-.24, .59, .21, .69, .24, .81, .17), (.18, .58, .30, .69, .35, .83, .24), (.42, .46, .69, .56, .70, .83, .42), (.56, .12, .70, .56, .70, .83, .42), (.92, .12, .70, .56, .70, .83, .42), (1.06, .27, .69, .55, .69, .82, .42), (1.74, .27, .66, .53, .66, .80, .41), (1.95, .42, .50, .52, .52, .76, .32)]
V = []; E_ = []
for z, xf, yf, xc, yc_, xo, yo in S_:
    V += [A([xf, yf, z]), A([xc, yc_, z]), A([xo, yo, z]), A([xo, -yo, z]), A([xc, -yc_, z]), A([xf, -yf, z])]
    E_ += [A(q) for q in (((-.12, 0, 0),) * 6 if z < .3 else ((0, -.09, 0), (-.03, -.09, 0), (-.10, -.03, 0), (-.10, .03, 0), (-.03, .09, 0), (0, .09, 0)))]
F = [[i * 6 + j, i * 6 + j + 1, (i + 1) * 6 + j + 1, (i + 1) * 6 + j] for i in range(len(S_) - 1) for j in range(5)]; n = newell(A([V[k] for k in F[5 * 5 + 2]])); F = F if n[0] > 0 else [f[::-1] for f in F]
p = aj(coque(V, F, A(E_), mat=BL, bis=.022, nom='bouclier')); COL.append(('avant', A(V[:18]))); COL.append(('avant', A(V[18:])))
cr(p, (.81, 0, 1.40), (1, 0, 0), .085, .07, SO, SO)
for i in range(5): aj(boite((.775, 0, 1.19 + i * .105), (.030, .30, .030), ((1, 0, .5), (0, 1, 0)), mat=LU, bis=.010, nom='lamelle'))
aj(bloc((.835, 0, .67), (.22, .20, .035), .05, ((0, 1, 0), (0, 0, 1)), mat=BL, bis=.014, nom='plaque_bras')); riv([(.835, .30, .30), (.835, -.30, .30), (.81, .33, 1.86), (.81, -.33, 1.86)], (1, 0, 0), .038)
gaine([(-.30, -.52, .85), (-.52, -.86, .45), (-.46, -.86, -.10), (-.22, -.46, -.38)], .085, .075)

# ================================================================ MAIN (origine : le poignet ; doigts vers +z, ils se ferment vers -y ; pouce du côté -x)
# Une grosse main d'acier : dos en une seule tôle épaisse, doigts en blocs aussi larges que hauts, bouts arrondis.
ici = 'main'
aj(tour((0, 0, -.16), (0, 0, .14), [(.42, 0), (.42, .22), (.36, .28), (.36, .50), (.40, .56), (.40, .80), (.32, 1), (0, 1)], 28, mat=SO, nom='poignet'))
aj(galet([(.40, .16, .02), (.40, -.20, .04), (.50, .16, .28), (.50, -.25, .26), (.50, .12, .66), (.50, -.17, .64)], mat=SO, bis=.030, nom='paume'), col=True)
aj(galet([(.34, .40, .02), (.40, .16, -.03), (.47, .42, .20), (.55, .16, .24), (.50, .40, .60), (.565, .14, .62), (.50, .30, .74), (.55, .14, .72), (.56, .02, .30), (.565, .0, .60)], mat=BL, bis=.034, nom='dos_main'), col=True)
riv([(.38, .425, .24), (-.38, .425, .24), (.42, .41, .56), (-.42, .41, .56)], (0, 1, 0), .042)
for x in (-.27, .27): aj(bloc((x, -.235, .42), (.22, .05, .20), .05, mat=BL, bis=.018, nom='coussin'))
aj(tour((-.54, .0, .72), (.54, .0, .72), [(.10, 0), (.13, .03), (.13, .97), (.10, 1)], 22, mat=SO, nom='axe_doigts'))
# talon du pouce : un bloc penché, attaché au côté de la paume
aj(enveloppe([(-.52, -.02, .04), (-.18, -.10, .02), (-.52, -.10, .46), (-.18, -.16, .44), (-.52, -.40, .10), (-.22, -.42, .10), (-.50, -.54, .22), (-.24, -.54, .22), (-.50, -.50, .38), (-.24, -.50, .38)], mat=BL, bis=.032, nom='talon_pouce'))
LG = .122      # demi-largeur d'un doigt
def axe_doigt(c=(0, 0, 0)):      # charnière sombre, petit boulon clair de chaque côté
    c = A(c, float); aj(tour(c - A([LG * .98, 0, 0]), c + A([LG * .98, 0, 0]), [(.105, 0), (.118, .06), (.118, .94), (.105, 1)], 20, mat=SO, nom='axe_doigt'))
    for s in (1, -1): aj(tour(c + A([s * LG * .9, 0, 0]), c + A([s * (LG + .022), 0, 0]), [(.060, 0), (.060, .7), (.050, .82), (.040, .82), (.038, 1), (0, 1)], 16, mat=AC, nom='boulon_doigt'))
def bloc_doigt(l, f=lambda v: v, bout=False):
    S = ((.05, .86, .105, .035, .008), (.11, 1, .132, .045, .008), (l - .08, .98, .126, .045, .005), (l - .02, .86, .100, .035, .003)) if not bout else ((.05, .86, .104, .035, .005), (.11, .99, .126, .045, .004), (l * .62, .93, .112, .045, -.004), (l * .86, .80, .088, .045, -.012), (l * .97, .62, .062, .036, -.018), (l, .42, .036, .022, -.020))
    aj(loft([[f(v) for v in sec(z, LG * w, h, c, 0, y)] for z, w, h, c, y in S], mat=BL, bis=.016, nom='bloc_doigt'))
ici = 'doigt'; axe_doigt(); bloc_doigt(.34); COL.append(('doigt', A([(a * .13, b * .14, c) for a in SY for b in SY for c in (0, .34)])))
ici = 'griffe'; axe_doigt(); bloc_doigt(.29); axe_doigt((0, 0, .29))      # deuxième bloc, puis le bout, déjà plié
PL = .60; plie = lambda v: A([v[0], v[1] * np.cos(PL) - v[2] * np.sin(PL), v[1] * np.sin(PL) + v[2] * np.cos(PL) + .29]); bloc_doigt(.33, plie, True); COL.append(('griffe', A([(a * .13, b * .13, c) for a in SY for b in SY for c in (0, .29)] + [plie(A([a * .08, b * .05, .33])) for a in SY for b in SY])))

# ================================================================ CANON du bras droit (coude à l'origine ; dehors = -x ; +y dessus), relevé sur la vue de profil
ici = 'canon'
fourche(.44); aj(cyl((0, 0, -.1), (0, 0, 2.0), .36, 20, mat=SO, nom='ame'))
p = aj(loft([sec(.16, .48, .46, .17), sec(.40, .64, .62, .21), sec(1.28, .65, .63, .21), sec(1.34, .60, .58, .20), sec(1.98, .55, .55, .20)], mat=BL, bis=.026, nom='corps_canon'), col=True)
cr(p, (.65, 0, .84), (1, 0, 0), .12, .035); cr(p, (0, -.63, .84), (0, -1, 0), .12, .035); cr(p, (.57, 0, 1.66), (1, 0, 0), .08, .03)
# dessus : bloc à pan coupé avec sa fenêtre, puis la boîte à la lueur rouge, ouverte vers l'avant
p = aj(enveloppe([(-.66, .30, .34), (-.36, .74, .44), (.16, .74, .44), (.22, .56, .34), (-.66, .30, 1.30), (-.36, .74, 1.20), (.16, .74, 1.20), (.22, .56, 1.30), (-.40, .3, .34), (-.40, .3, 1.30)], mat=BL, bis=.026, nom='bloc_dessus'))
cr(p, (-.51, .52, .82), (-.8, .55, 0), .11, .07, SO, SO); aj(boite((-.50, .50, .80), (.10, .035, .20), ((.55, .8, 0), (-.8, .55, 0)), mat=BL, bis=.012, nom='volet'))
p = aj(enveloppe([(x, y, z) for x, y in ((-.26, .40), (.40, .40), (-.26, .72), (-.18, .84), (.32, .84), (.40, .72)) for z in (1.32, 2.10 - (y - .40) * .62)], mat=BL, bis=.024, nom='boite_rouge')); cr(p, (.07, .62, 1.96), (0, .53, .85), .070, .13, SO, SO)
for y in (.55, .64, .73): aj(boite((.07, y - .04, 1.96 - (y - .62) * .62 - .055), (.225, .030, .02), mat=LU, bis=.008, nom='lamelle'))
riv([(-.52, .44, 1.86), (-.54, .46, 1.44), (.10, .75, .54)], (-.5, .8, 0), .036)
aj(enveloppe([(x, y, z) for x in (-.40, .40) for y, z in ((-.45, .95), (-.80, 1.15), (-.80, 1.80), (-.50, 2.05), (-.35, 2.05))], mat=BL, bis=.026, nom='quille'))
# caisson arrière, puis le gros chargeur carré au premier plan
p = aj(enveloppe([(x, y, z) for x, y, z in [(a, b, c) for a in (-.60, -.90) for b, c in ((.06, .14), (.18, .28), (.18, .80), (-.80, .80), (-.80, .24), (-.70, .14))] + [(-.97, b, c) for b, c in ((.06, .26), (.06, .80), (-.70, .80), (-.70, .26))]], mat=BL, bis=.026, nom='caisson_mun'), col=True)
cr(p, (-.97, -.3, .5), (-1, 0, 0), .07, .02); aj(bloc((-.95, -.02, .44), (.09, .07, .03), .02, ((0, 0, 1), (0, 1, 0)), mat=SO, bis=.008, nom='volet'))
for i in range(3): aj(boite((-.965, -.52, .32 + i * .08), (.02, .12, .020), mat=SO, bis=.006, nom='lamelle_c'))
p = aj(enveloppe([(-.60, y, z) for y in (.08, -.98) for z in (.66, 1.56)] + [(-.97, y, z) for y in (.08, -.98) for z in (.66, 1.56)] + [(-1.11, y, z) for y in (-.08, -.82) for z in (.80, 1.42)], mat=BL, bis=.034, nom='chargeur'), col=True)
cr(p, (-1.11, -.45, 1.11), (-1, 0, 0), .10, -.03); aj(bloc((-1.135, -.45, 1.11), (.24, .13, .02), .03, ((0, 0, 1), (0, 1, 0)), mat=SO, bis=.006, nom='fenetre')); aj(bloc((-1.152, -.38, 1.11), (.20, .045, .012), .02, ((0, 0, 1), (0, 1, 0)), mat=LA, bis=.005, nom='jauge'))
riv([(-.80, .085, .76), (-.80, .085, 1.46), (-.92, .085, 1.46)], (0, 1, 0), .032)
p = aj(tour((-.86, -.30, 1.50), (-.86, -.30, 2.06), [(.20, 0), (.20, .14), (.150, .16), (.150, .55), (.180, .58), (.180, .95), (.155, 1), (.095, 1), (.09, .7), (0, .7)], 24, mat=SO, nom='petit_canon')); [p.M.__setitem__(i, AC) for i in range(24 * 4, 24 * 7)]
# grosse bague, puis une gorge
p = aj(tour((0, 0, 1.92), (0, 0, 2.44), [(.46, 0), (.56, .03), (.60, .09), (.60, .52), (.57, .60), (.50, .62), (.50, .70), (.555, .73), (.555, .93), (.52, 1), (.44, 1), (.42, .85), (0, .85)], 44, mat=SO, nom='bague_canon')); [p.M.__setitem__(i, BL) for k in (0, 1, 2, 3, 6, 7, 8) for i in range(44 * k, 44 * k + 44)]
for i in range(12): a = i * np.pi / 6; riv([(np.cos(a) * .60, np.sin(a) * .60, 2.08)], (np.cos(a), np.sin(a), 0), .028)
# bande de cartouches : elle sort sous le chargeur, pend et revient sous le corps
B_ = ligne([(-.95, -.86, .84), (-.98, -1.26, 1.00), (-.93, -1.66, 1.38), (-.76, -1.80, 1.84), (-.52, -1.58, 2.10), (-.36, -1.14, 2.02), (-.30, -.66, 1.70)], 5)
for i, q in enumerate(B_):
    aj(tour(q - A([.24, 0, 0]), q + A([.36, 0, 0]), [(.055, 0), (.066, .02), (.066, .06), (.056, .08), (.064, .11), (.064, .58), (.042, .68), (.042, .74), (.030, .90), (.004, 1)], 10, mat=LA, nom='cartouche')); p = pieces[-1]
    for j in range(len(p.F)):
        if j // 10 >= 6: p.M[j] = AC
    if i: aj(boite((q + B_[i - 1]) / 2 - A([.05, 0, 0]), (.045, .030, .055), base(q - B_[i - 1], (1, 0, 0))[:2][::-1], mat=SO, bis=.008, nom='maillon'))
# deux gaines : du caisson vers le haut du bras, en arc
gaine([(-.84, -.12, .20), (-.90, .04, -.28), (-.80, .24, -.62), (-.46, .30, -.40)], .095, .08); gaine([(-.78, .02, .20), (-.82, .18, -.16), (-.66, .28, -.36), (-.40, .24, -.28)], .075, .07)

ici = 'rotor'      # les six tubes tournent autour de z ; bouche à 2,35 m
aj(cyl((0, 0, -.1), (0, 0, 2.1), .14, 16, mat=SO, nom='axe_canon'))
for i in range(6):
    a = i * np.pi / 3; k = A([np.cos(a) * .315, np.sin(a) * .315, 0])
    p = aj(tour(k, k + A([0, 0, 2.35]), [(.100, 0), (.100, .88), (.104, .89), (.132, .90), (.132, .975), (.118, 1), (.080, 1), (.075, .90), (0, .90)], 18, mat=AC, nom='tube_canon')); [p.M.__setitem__(j, SO) for j in range(18 * 6, len(p.F))]
for z, e, r in ((.34, .14, .51), (1.60, .17, .50), (1.98, .22, .53)):
    aj(tour((0, 0, z), (0, 0, z + e), [(.10, 0), (r * .9, 0), (r, .14), (r, .86), (r * .9, 1), (.10, 1)], 42, mat=BL, nom='collier'), col=z > 1.9)
    for i in range(6): a = i * np.pi / 3 + np.pi / 6; riv([(np.cos(a) * r * .72, np.sin(a) * r * .72, z + e)], (0, 0, 1), .034)

# ================================================================ BASSIN (origine : milieu des hanches, à 4,64 m), relevé sur la planche
ici = 'bassin'
sym = lambda l: [(x * s, y, z) for x, y, z in l for s in SY]
# proue : une arête en travers, une face qui remonte vers la boucle, une grande face qui rentre vers le bas
p = aj(enveloppe(sym([(.28, -.09, 1.32), (.20, -.95, .92), (.46, .08, .96), (.34, -.72, .74), (.20, .13, 1.16), (.46, .08, 0), (.34, -.72, 0), (.20, -.95, 0), (.20, .13, 0)]), mat=BL, bis=.030, nom='bloc_bassin'), True, True)
aj(enveloppe([(.17, .12, 1.15), (.35, .40, 1.03), (.50, .17, 1.00), (.29, -.07, 1.29), (.45, .06, .98), (.17, .12, .70), (.35, .40, .70), (.50, .17, .70), (.45, .06, .70)], mat=BL, bis=.030, nom='epaule_bassin'))
p = aj(enveloppe(sym([(.17, .47, 1.15), (.135, .43, 1.22), (.135, .22, 1.28), (.18, .15, 1.21), (.18, .15, .9), (.17, .47, .9)]), mat=BL, bis=.022, nom='boucle'), True)
# derrière : la même chose en plus plat, avec un panneau
p = aj(enveloppe(sym([(.30, .47, -.94), (.48, .47, -.86), (.58, .20, -.82), (.29, -.28, -1.08), (.36, -.66, -.78), (.27, -.92, -.84), (.48, .47, 0), (.58, .20, 0), (.36, -.66, 0), (.27, -.92, 0)]), mat=BL, bis=.030, nom='bloc_bassin'), True, True)
cr(p, (0, -.60, -.96), (0, -.3, -1), .085, .035); aj(boite((0, .40, -.96), (.20, .12, .05), mat=BL, bis=.016, nom='boucle'), True)
# les quatre barres en V, épaisses, coupées d'équerre au bout
for pts in ([(.36, .415, .74), (.51, .165, .74), (.36, .415, 1.01), (.51, .165, .98), (.80, .82, .42), (.80, .82, .70), (.965, .80, .38), (.965, .80, .64), (1.05, .61, .36), (1.05, .61, .62)],
            [(.44, .52, -.56), (.58, .18, -.56), (.44, .52, -.88), (.58, .18, -.82), (.84, .80, -.34), (.84, .80, -.62), (.985, .79, -.30), (.985, .79, -.56), (1.08, .60, -.28), (1.08, .60, -.54)]): aj(enveloppe(pts, mat=BL, bis=.030, nom='barre_bassin'))
aj(boite((.93, .66, .04), (.055, .075, .42), mat=SO, bis=.02, nom='pont_bassin'))
# hanche : la couronne sombre du bassin
aj(tour((.34, -.10, -.20), (.68, -.10, -.20), [(.50, 0), (.55, .08), (.55, .34), (.49, .42), (.49, .72), (.43, .80), (.43, 1), (0, 1)], 36, mat=SO, nom='couronne_hanche'))
for i in range(14): q = i * np.pi / 7; u = A([0, np.cos(q), np.sin(q)]); aj(boite(A([.535, -.10, -.20]) + u * .475, (.045, .065, .035), ((1, 0, 0), np.cross(u, A([1., 0, 0]))), mat=SO, bis=.010, nom='dent_hanche'))
aj(tour((0, .25, 0), (0, .90, 0), [(.62, 0), (.62, .3), (.55, .34), (.55, .5), (.62, .54), (.62, .84), (.54, 1), (0, 1)], 28, mat=SO, nom='taille'), True)

# ================================================================ CUISSE gauche (origine : la hanche ; relevée debout, en mètres depuis le sol et l'axe du corps)
ici = 'cuisse'
cu = lambda x, y, z: OS['cuisse'][1].T @ (A([x, y, z - max(4.40 - y, 0) * .19]) - OS['cuisse'][0])      # le bas recule : le genou reste sous la hanche
zx = lambda y: -.20 + (4.54 - y) * .44                       # le milieu de la cuisse, vu de profil
zf = lambda x, y: .48 - .14 * (x - .88) - .41 * (y - 4.34)    # la grande face de devant, plane
zb = lambda y: zx(y) - .43
fa = lambda *l: [cu(x, y, zf(x, y)) for x, y in l]; ba = lambda *l: [cu(x, y, zb(y)) for x, y in l]; li = lambda *l: [cu(*q) for q in l]
# corps
aj(enveloppe(fa((.88, 4.34), (1.58, 4.40), (1.73, 3.43), (1.05, 3.43)) + ba((.74, 4.05), (1.46, 4.36), (1.62, 3.38), (.95, 3.38)) + li((.58, 3.98, .12), (.80, 3.42, .42), (.60, 4.00, -.34), (.80, 3.38, .02), (1.70, 4.42, .04), (1.70, 4.40, -.34), (1.85, 3.50, .44), (1.84, 3.42, .06)), mat=BL, bis=.030, nom='cuisse_corps'), col=True)
# coiffe : elle monte devant et derrière la rotule, côté dehors
aj(enveloppe(fa((1.24, 4.93), (1.53, 4.95), (1.27, 4.28), (1.60, 4.28)) + ba((1.18, 4.86), (1.50, 4.86), (1.22, 4.28), (1.56, 4.28)) + li((1.14, 5.15, -.14), (1.46, 5.15, -.18), (1.12, 5.15, -.72), (1.45, 5.15, -.74), (1.62, 4.88, -.12), (1.61, 4.88, -.66), (1.69, 4.35, .04), (1.68, 4.35, -.36)), mat=BL, bis=.030, nom='cuisse_coiffe'), col=True)
def conge(l, f, e): return enveloppe([cu(x, y, f(x, y) - k) for x, y in l for k in (.012, e)], mat=BL, bis=.020, nom='cuisse_conge')
aj(conge(((1.29, 4.66), (1.29, 4.30), (.99, 4.30), (1.02, 4.345), (1.21, 4.42), (1.255, 4.50)), zf, .16)); aj(conge(((1.27, 4.62), (1.27, 4.02), (.76, 4.02), (.80, 4.08), (1.08, 4.17), (1.19, 4.32)), lambda x, y: zb(y), -.16))
# bas de cuisse : deux joues de part et d'autre du genou
aj(enveloppe(fa((1.62, 3.55), (1.745, 3.55), (1.665, 3.17), (1.76, 3.20)) + ba((1.58, 3.55), (1.60, 3.26)) + li((1.855, 3.55, .42), (1.83, 3.26, .54), (1.845, 3.50, .04), (1.81, 3.24, .18)), mat=BL, bis=.024, nom='cuisse_joue'), col=True)
aj(enveloppe(fa((1.00, 3.56), (1.145, 3.56), (1.05, 3.13), (1.125, 3.17)) + ba((.95, 3.50), (1.02, 3.20)) + li((.785, 3.56, .40), (.80, 3.06, .58), (.80, 3.50, -.02), (.82, 3.06, .20)), mat=BL, bis=.024, nom='cuisse_joue'), col=True)
aj(enveloppe(li((.50, 3.90, .02), (.50, 3.90, -.26), (.66, 3.98, .04), (.66, 3.98, -.28), (.535, 3.50, .24), (.535, 3.50, -.04), (.72, 3.02, .48), (.72, 3.02, .18), (.88, 3.02, .48), (.88, 3.02, .18)), mat=BL, bis=.022, nom='cuisse_dedans'))
for x, y in ((1.70, 4.24), (1.80, 3.62), (1.12, 4.16), (1.17, 3.62)): riv([cu(x if x < 1.3 else x - .15, y, zf(x if x < 1.3 else x - .15, y))], OS['cuisse'][1].T @ unit(A([.14, .41, 1])), .045)
# âme, rotule de hanche à trois bagues, plaque ronde dehors
aj(loft([[A([a * w, y, b * w]) for a, b in OC] for y, w in ((-.30, .30), (-.60, .36), (-1.38, .34), (-1.78, .24))], mat=SO, bis=.02, nom='noyau_cuisse'))
p = aj(tour(cu(.60, 4.54, -.20), cu(1.26, 4.54, -.20), [(.36, 0), (.42, .04), (.42, .24), (.38, .28), (.38, .33), (.45, .37), (.45, .62), (.40, .66), (.40, .71), (.45, .75), (.45, .98), (.40, 1), (0, 1)], 36, mat=SO, nom='rotule_hanche'))
for i in range(len(p.F)):
    if i // 36 in (1, 2, 5, 6, 9, 10): p.M[i] = AC if i // 36 == 6 else SO
aj(tour(cu(1.54, 4.525, -.17), cu(1.755, 4.565, -.17), [(.37, 0), (.385, .30), (.385, .72), (.36, .90), (.30, 1), (0, 1)], 36, mat=BL, nom='plaque_hanche'))
# genou : gros tambour cannelé, deux flasques épaisses
aj(tour((-.38, -1.95, 0), (.38, -1.95, 0), [(.36, 0), (.41, .03), (.41, .16), (.36, .19), (.36, .24), (.41, .27), (.41, .42), (.37, .45), (.37, .55), (.41, .58), (.41, .73), (.36, .76), (.36, .81), (.41, .84), (.41, .97), (.36, 1)], 32, mat=SO, nom='tambour_genou'))
for s in SY:
    p = aj(tour((s * .36, -1.95, 0), (s * .69, -1.95, 0), [(.26, 0), (.26, .24), (.31, .27), (.31, .70), (.29, .86), (.24, .96), (.20, .96), (.185, .86), (.15, .86), (.13, 1), (0, 1)], 32, mat=BL, nom='flasque')); [p.M.__setitem__(i, SO) for i in range(32 * 6, 32 * 8)]
    aj(prisme([(-.24, -1.12), (.24, -1.12), (.29, -1.95), (.16, -2.20), (-.16, -2.20), (-.29, -1.95)], 'x', (s * .27 - .055, s * .27 + .055), mat=SO, bis=.018, nom='chape'))
p = aj(bloc((.02, -1.36, .39), (.20, .115, .06), .04, mat=BL, bis=.016, nom='etrier_genou')); cr(p, (.02, -1.36, .45), (0, 0, 1), .05, .05, SO, SO)
for y in (-1.20, -1.38, -1.56): aj(boite((.0, y, -.30), (.20, .062, .06), mat=SO, bis=.016, nom='barreau'))

# ================================================================ TIBIA gauche (origine : le genou, cheville 2,10 m plus bas)
# Tracé sur la vue de profil agrandie quatre fois : t(x, X, Y) prend la demi-largeur et le point relevé sur l'image.
ici = 'tibia'
def levre(L_, c0, haut, a=.035, b=.035, e=.12):      # bord épais posé sur une arête ; haut : le côté qui dépasse
    L_ = list(L_) + [q * A([-1, 1, 1]) for q in L_[::-1]]; R = []; n_ = len(L_)
    for i, q in enumerate(L_):
        d_ = unit(L_[min(i + 1, n_ - 1)] - L_[max(i - 1, 0)]); o_ = q - c0; o_ = unit(o_ - d_ * (o_ @ d_)); w_ = np.cross(d_, o_); w_ = w_ if w_[1] * haut > 0 else -w_
        m = .2 if i in (0, n_ - 1) else 1.      # le bord s'amincit au bout
        R.append([q + o_ * k + w_ * l for k, l in ((a * m, -.05), (a * m, b * m), (-e, b * m), (-e, -.05))])
    aj(loft(R, mat=BL, bis=.012, nom='levre'))
def t(x, X, Y): dz, dh = (X - 515) / 282, (240 - Y) / 282; return A([x * .93, dz * .299 + dh * .954, dz * .954 - dh * .299])
aj(cyl((0, -.2, 0), (0, -2.1, 0), .27, 20, mat=SO, nom='ame'))
# genouillère, détachée devant la rotule : face haute, face basse qui rentre, deux joues
tg = lambda x, X, Y: t(x * 1.05, X + 2, Y + 4)
G_ = [tg(.28, 805, 160), tg(.30, 822, 300), tg(.21, 712, 468), tg(.405, 775, 130), tg(.50, 676, 222), tg(.50, 626, 345), tg(.35, 672, 467)]
p = aj(tole_c(G_, [[0, 1], [1, 2], [0, 3, 1], [3, 4, 5, 1], [1, 5, 6, 2]], tg(0, 640, 320), .15, mat=BL, bis=.030, nom='genouillere')); COL.append(('tibia', A([q * A([s_, 1, 1]) for q in G_ for s_ in (1, -1)])))
levre([G_[4], G_[3], G_[0]], tg(0, 640, 260), 1, .03, .03, .11)
f_ = unit(tg(0, 822, 300) - tg(0, 712, 468)); n_ = unit(np.cross(A([1., 0, 0]), f_)); n_ = n_ if n_[2] > 0 else -n_
aj(bloc(tg(0, 730, 440) + n_ * -.008, (.15, .10, .03), .02, ((1, 0, 0), f_), mat=SO, bis=.010, nom='encoche'))
n_ = unit(np.cross(A([1., 0, 0]), G_[0] - G_[1])); n_ = n_ if n_[2] > 0 else -n_
for s_ in (1, -1): aj(bloc(tg(s_ * .22, 812, 214) + n_ * .004, (.035, .085, .018), .02, ((1, 0, 0), G_[0] - G_[1]), mat=RO, bis=.006, nom='boulon')); aj(prisme([tuple(tg(0, *q)[[2, 1]]) for q in ((560, 200), (690, 235), (700, 330), (560, 330))], 'x', (s_ * .26 - .06, s_ * .26 + .06), mat=SO, bis=.014, nom='bras_genou'))
# tibia : grande tôle creusée devant, lèvre en haut, chevron en bas
th = lambda x, X, Y: t(x * 1.17, X, Y)
H_ = [th(*q) for q in ((.28, 684, 484), (.262, 654, 540), (.255, 636, 600), (.27, 634, 652), (.31, 656, 698), (.35, 700, 732),
    (.54, 578, 362), (.51, 594, 470), (.50, 598, 575), (.505, 594, 652), (.54, 612, 718), (.60, 640, 792), (.55, 505, 368), (.54, 455, 480), (.53, 425, 590), (.535, 385, 690), (.56, 430, 775), (.59, 482, 852))]
aj(tole_c(H_, [[i, i + 1] for i in range(5)] + [[i + k, i + k + 1, i + k + 7, i + k + 6] for i in range(5) for k in (0, 6)], t(0, 500, 600), .13, mat=BL, bis=.020, nom='jambiere')); COL.append(('tibia', A([q * A([s_, 1, 1]) for q in H_ for s_ in (1, -1)])))
levre([H_[12], H_[6], H_[0]], t(0, 500, 470), 1); levre([H_[17], H_[11], H_[5]], t(0, 520, 760), -1, .03, .03, .10)
for s_ in (1, -1):
    for x, X, Y, X2, Y2 in ((.23, 672, 512, 642, 590), (.25, 648, 684, 640, 662)):
        u = unit(t(0, X, Y) - t(0, X2, Y2)); n_ = unit(np.cross(A([1., 0, 0]), u)); n_ = n_ if n_[2] > 0 else -n_; aj(bloc(t(s_ * x, X, Y) + n_ * .012, (.03, .065, .018), .018, ((1, 0, 0), u), mat=RO, bis=.006, nom='boulon'))
    riv([t(s_ * .64, 560, 430), t(s_ * .655, 545, 760), t(s_ * .635, 425, 665)], (s_, 0, 0), .05)
# mollet : une seule grosse coque à facettes, échancrée en haut pour la rotule et en arche en bas
M_ = [t(.30, 322, 256), t(.47, 335, 256), t(.25, 212, 380), t(.49, 176, 442), t(.35, 212, 580), t(.64, 300, 640), t(.62, 372, 262), t(.69, 506, 384), t(.71, 492, 505), t(.67, 388, 645), t(.745, 250, 462), t(.765, 340, 345), t(.785, 448, 392), t(.785, 440, 510), t(.755, 345, 585)]
aj(tole_c(M_, [[2, 3], [3, 4], [0, 1, 3, 2], [3, 5, 4], [3, 1, 11, 10], [1, 6, 11], [6, 7, 12, 11], [7, 8, 13, 12], [8, 9, 14, 13], [9, 5, 14], [5, 3, 10, 14], [10, 11, 12], [10, 12, 13, 14]], t(0, 400, 430), .14, mat=BL, bis=.028, nom='mollet')); COL.append(('tibia', A([q * A([s_, 1, 1]) for q in M_ for s_ in (1, -1)])))
aj(galet([tuple(t(.42, *q)) for q in ((300, 330), (470, 380), (460, 560), (280, 560))], mat=SO, bis=.02, nom='coeur_mollet'))
u = unit(t(0, 212, 380) - t(0, 192, 430)); aj(bloc(t(0, 248, 366), (.21, .05, .07), .025, ((1, 0, 0), u), mat=BL, bis=.012, nom='butee'))
for s_ in (1, -1):
    aj(bloc(t(s_ * .72, 488, 505), (.045, .085, .07), .02, mat=BL, bis=.012, nom='attache')); riv([t(s_ * .765, 488, 505)], (s_, 0, 0), .04); riv([t(s_ * .79, 425, 405)], (s_, 0, 0), .045)
# bas de jambe derrière : caisson, plaque à lueur rouge, petit renvoi et tige vers le talon
aj(galet([tuple(t(.47, *q)) for q in ((262, 590), (400, 590), (400, 700), (300, 745), (238, 740))], mat=BL, bis=.022, nom='caisson_bas'))
u = t(0, 262, 590) - t(0, 238, 740); n_ = unit(np.cross(A([1., 0, 0]), u)); n_ = n_ if n_[2] < 0 else -n_; p = aj(bloc(t(0, 250, 665) + n_ * .02, (.24, .20, .05), .05, (np.cross(u, n_), u), mat=BL, bis=.012, nom='plaque_bas')); cr(p, t(0, 250, 665) + n_ * .07, n_, .05, .03, RO, SO)
for s_ in (1, -1):
    aj(prisme([tuple(t(0, *q)[[2, 1]]) for q in ((232, 548), (138, 655), (156, 695), (212, 722), (252, 610))], 'x', (s_ * .34 - .07, s_ * .34 + .07), mat=BL, bis=.018, nom='renvoi'))
    aj(cyl(t(s_ * .34, 180, 690), t(s_ * .34, 170, 925), .055, 14, mat=AC, nom='tige')); aj(cyl(t(s_ * .34, 168, 790), t(s_ * .34, 168, 880), .085, 14, mat=SO, nom='tige'))
rotule((0, -2.10, 0), .32, .98)

# ================================================================ PIED gauche (origine : la cheville, la semelle à -0,75)
ici = 'pied'; Y0 = -.75
f = lambda x, X, Y: A([x, max((797 - Y) / 282 * .95, Y0), (X - 340) / 282])
aj(galet([tuple(f(x, *q)) for x, q in ((.40, (260, 850)), (.40, (430, 850)), (.44, (300, 985)), (.44, (480, 985)), (.30, (330, 760)), (.30, (420, 790)))], mat=SO, bis=.025, nom='noyau_pied'))
for s_ in (1, -1):
    aj(prisme([tuple(f(0, *q)[[2, 1]]) for q in ((205, 868), (260, 850), (300, 895), (420, 890), (450, 850), (500, 905), (465, 975), (400, 990), (300, 985), (225, 935))], 'x', (s_ * .46 - .07, s_ * .46 + .07), mat=BL, bis=.016, nom='etrier'))
    q = f(s_ * .53, 455, 925); aj(tour(q, q + A([s_ * .14, 0, 0]), [(.17, 0), (.17, .6), (.145, .95), (.105, .95), (.10, .6), (.05, .6), (.04, 1), (0, 1)], 22, mat=SO, nom='galet_pied'))
# plaque inclinée du cou-de-pied
p = aj(galet([tuple(f(x, *q)) for x, q in ((.29, (612, 768)), (.26, (455, 845)), (.42, (662, 826)), (.42, (592, 915)), (.40, (500, 915)), (.36, (470, 880)))], mat=BL, bis=.024, nom='cou_pied'))
aj(boite(f(0, 640, 846), (.20, .075, .10), mat=SO, bis=.012, nom='creux_pied'))
# avant-pied : un gros bloc, deux oreilles derrière, deux orteils séparés par une encoche
p = aj(galet([tuple(f(x, *q)) for x, q in ((.60, (475, 1020)), (.56, (472, 985)), (.50, (500, 915)), (.69, (780, 1020)), (.69, (780, 930)), (.46, (612, 848)), (.47, (700, 842)), (.50, (778, 880)), (.64, (590, 922)))], mat=BL, bis=.030, nom='avant_pied'), col=True)
for s_ in (1, -1):
    aj(enveloppe([f(s_ * x, *q) for x in (.23, .43) for q in ((592, 895), (618, 842), (672, 828), (715, 852), (690, 910))], mat=BL, bis=.022, nom='oreille_pied'))
    p = aj(enveloppe([f(s_ * x, *q) for x, q in ((.17, (770, 1020)), (.70, (770, 1020)), (.17, (872, 1020)), (.68, (872, 1020)), (.17, (880, 950)), (.64, (880, 950)), (.17, (812, 886)), (.52, (812, 886)), (.17, (768, 872)), (.51, (768, 872)), (.70, (775, 930)))], mat=BL, bis=.028, nom='orteil'), col=True)
    riv([f(s_ * .34, 742, 860)], (0, 1, .4), .04)
aj(boite(f(0, 775, 985), (.18, .13, .12), mat=SO, bis=.012, nom='entre_orteils'))
# talon : un bloc au milieu, un aileron de chaque côté vers l'arrière
p = aj(galet([tuple(f(x, *q)) for x, q in ((.45, (42, 1020)), (.42, (46, 965)), (.33, (130, 878)), (.33, (195, 872)), (.42, (282, 945)), (.45, (295, 1020)))], mat=BL, bis=.028, nom='talon'), col=True); cr(p, f(0, 85, 925), (0, .7, -.7), .11, .03)
for s_ in (1, -1):
    d = unit(A([s_ * .80, 0, -.60])); l_ = A([-d[2], 0, d[0]]); o_ = A([s_ * .30, 0, -.20]); q = lambda a, b, y: o_ + d * a * .78 + l_ * b + A([0, y, 0])
    p = aj(enveloppe([q(*v) for v in ((.05, .26, Y0), (.05, -.26, Y0), (.90, .24, Y0), (.90, -.24, Y0), (.92, .22, -.60), (.92, -.22, -.60), (.52, .20, -.30), (.52, -.20, -.30), (.05, .24, -.26), (.05, -.24, -.26))], mat=BL, bis=.026, nom='aileron'), col=True)
    riv([q(.72, 0, -.445)], d * .6 + A([0, .8, 0]), .04)
