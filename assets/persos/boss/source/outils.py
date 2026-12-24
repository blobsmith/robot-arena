# Petite boîte à outils de modelage : polyèdres à faces planes, biseaux à normales douces, coques, pointes, révolutions.
import numpy as np
A = np.array
def P(x, y, z=0.0): return A([x / 450.0, (1480.0 - y) / 450.0, z])      # pixels de la planche (vue de face) -> mètres
def unit(v): return v / max(np.linalg.norm(v), 1e-9)
def newell(p):
    q = np.roll(p, -1, 0); n = np.cross(p, q).sum(0); return n / max(np.linalg.norm(n), 1e-12)

class Piece:
    def __init__(s, V, F, mat=0, os='Chest', bis=.006, nom='', lisse=False):
        s.V = [A(v, float) for v in V]; s.F = [list(f) for f in F]; s.M = [mat] * len(s.F)
        s.os = os; s.bis = bis; s.nom = nom; s.lisse = lisse; s.mir = False; s.centre = False
        vol = 0
        for f in s.F:
            p = A([s.V[i] for i in f]); c = p.mean(0)
            for i in range(len(f)): vol += np.dot(c, np.cross(p[i], p[(i + 1) % len(f)]))
        if vol < 0: s.F = [f[::-1] for f in s.F]
    def face(s, pt, n):      # face la plus proche de pt tournée vers n
        n = unit(A(n, float)); b = None
        for k, f in enumerate(s.F):
            p = A([s.V[i] for i in f]); d = np.dot(newell(p), n)
            if d < .3: continue
            e = np.linalg.norm(p.mean(0) - pt) - .02 * d
            if b is None or e < b[0]: b = (e, k)
        return b[1]
    def creuse(s, k, marge, prof, mat=None, mat_bord=None):   # panneau en creux (prof > 0) ou en relief dans la face k
        f = s.F[k]; p = A([s.V[i] for i in f]); n = newell(p); q = retrait(p, n, marge)
        i0 = len(s.V); s.V += list(q); a = list(range(i0, i0 + len(f)))
        s.V += list(q - n * prof); b = list(range(i0 + len(f), i0 + 2 * len(f)))
        m = s.M[k]
        for i in range(len(f)):
            j = (i + 1) % len(f)
            s.F.append([f[i], f[j], a[j], a[i]]); s.M.append(m)
            s.F.append([a[i], a[j], b[j], b[i]]); s.M.append(mat_bord if mat_bord is not None else m)
        s.F[k] = b
        if mat is not None: s.M[k] = mat
        return s

def retrait(p, n, w):      # polygone rétréci de w vers l'intérieur
    q = []; N = len(p)
    L = [np.linalg.norm(p[(i + 1) % N] - p[i]) for i in range(N)]; c = p.mean(0)
    for i in range(N):
        a = unit(p[i] - p[i - 1]); b = unit(p[(i + 1) % N] - p[i])
        ia = np.cross(n, a); ib = np.cross(n, b); k = 1 + np.dot(ia, ib)
        d = (ia + ib) / max(k, .35); ww = min(w, .32 * L[i - 1], .32 * L[i])
        d *= ww; m = np.linalg.norm(c - p[i])
        if np.linalg.norm(d) > .45 * m: d *= .45 * m / np.linalg.norm(d)
        q.append(p[i] + d)
    return A(q)

def loft(anneaux, **k):
    n = len(anneaux[0]); V = [v for r in anneaux for v in r]; F = []
    for i in range(len(anneaux) - 1):
        for j in range(n):
            a = i * n + j; b = i * n + (j + 1) % n; F.append([a, b, b + n, a + n])
    F.append(list(range(n))[::-1]); F.append(list(range((len(anneaux) - 1) * n, len(anneaux) * n)))
    return Piece(V, F, **k)

def coque(V, F, ep, **k):      # plaque : faces avant + épaisseur (vecteur) ; bords fermés
    V = [A(v, float) for v in V]; n = len(V); e = A(ep, float)
    W = V + [v + (e if e.ndim == 1 else e[i]) for i, v in enumerate(V)]
    ar = {}
    for f in F:
        for i in range(len(f)): ar[(f[i], f[(i + 1) % len(f)])] = 1
    G = [list(f) for f in F] + [[i + n for i in f[::-1]] for f in F]
    for (a, b) in ar:
        if (b, a) not in ar: G.append([b, a, a + n, b + n])
    return Piece(W, G, **k)

def bande(H, B, ep, **k):      # plaque pliée entre deux lignes de points (haut, bas)
    n = len(H); return coque(list(H) + list(B), [[i, i + 1, i + 1 + n, i + n] for i in range(n - 1)], ep, **k)

def enveloppe(pts, **k):      # enveloppe convexe
    p = A(pts, float); n = len(p); fs = {}
    for i in range(n):
        for j in range(i + 1, n):
            for l in range(j + 1, n):
                m = np.cross(p[j] - p[i], p[l] - p[i]); q = np.linalg.norm(m)
                if q < 1e-9: continue
                m /= q; d = (p - p[i]) @ m
                if d.max() > 1e-6 and d.min() < -1e-6: continue
                if d.max() > 1e-6: m = -m
                fs[tuple(np.round(m, 3) + 0.0)] = (m, tuple(np.where(np.abs(d) < 1e-6)[0]))
    F = []
    for m, ids in fs.values():
        q = p[list(ids)]; c = q.mean(0); u = unit(q[0] - c); v = np.cross(m, u)
        o = np.argsort(np.arctan2((q - c) @ v, (q - c) @ u)); F.append([ids[i] for i in o])
    us = sorted({i for f in F for i in f}); r = {a: b for b, a in enumerate(us)}
    return Piece([p[i] for i in us], [[r[i] for i in f] for f in F], **k)

def repere(d, avant=(0, 0, 1)):
    d = unit(A(d, float)); s = np.cross(d, A(avant, float))
    if np.linalg.norm(s) < .1: s = np.cross(d, A([0, 1.0, 0]))
    s = unit(s); return s, np.cross(s, d), d

def pointe(pts, l, e, n=6, avant=(0, 0, 1), **k):      # corne le long d'une ligne ; l, e : demi-largeur et demi-épaisseur à la base
    pts = [A(p, float) for p in pts]; fin = []
    for i in range(len(pts) - 1):      # ligne lissée (Catmull-Rom)
        a = pts[max(i - 1, 0)]; b = pts[i]; c = pts[i + 1]; d = pts[min(i + 2, len(pts) - 1)]
        m = 1 if len(pts) == 2 else 3
        for t in np.arange(m) / m: fin.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    if len(pts) == 2: fin = [pts[0], pts[0] * .55 + pts[1] * .45]
    fin.append(pts[-1]); L = np.cumsum([0] + [np.linalg.norm(fin[i + 1] - fin[i]) for i in range(len(fin) - 1)]); R = []
    pol = {4: [(1, 0), (0, 1), (-1, 0), (0, -1)], 6: [(1, 0), (.45, .8), (-.45, .8), (-1, 0), (-.45, -.8), (.45, -.8)]}[n]
    for i, p in enumerate(fin):
        d = fin[min(i + 1, len(fin) - 1)] - fin[max(i - 1, 0)]; s, f, _ = repere(d, avant); t = L[i] / L[-1]
        q = max((1 - t) ** .85, .035); R.append([p + s * a * l * q + f * b * e * q for a, b in pol])
    return loft(R, **k)

def tour(a, b, prof, n=20, **k):      # révolution autour de a->b ; prof = [(rayon, avancée 0..1)]
    a = A(a, float); b = A(b, float); s, f, d = repere(b - a, (0, .3, 1)); R = []
    for r, t in prof:
        c = a + (b - a) * t; R.append([c + (s * np.cos(q) + f * np.sin(q)) * max(r, 1e-4) for q in np.arange(n) / n * 2 * np.pi])
    k.setdefault('bis', 0); k['lisse'] = True
    return loft(R, **k)
def cyl(a, b, r, n=18, ch=.12, **k): return tour(a, b, [(r * (1 - ch), 0), (r, ch * .5), (r, 1 - ch * .5), (r * (1 - ch), 1)], n, **k)
def disque(c, d, r, ep, **k):      # rondelle à gorge (articulations)
    c = A(c, float); d = unit(A(d, float)); m = k.pop('mat', 0); g = k.pop('gorge', 4)
    p = tour(c, c + d * ep, [(r, 0), (r, .75), (r * .92, 1), (r * .74, 1), (r * .7, .6), (r * .52, .6), (r * .48, 1.05), (r * .2, 1.05), (r * .15, .9)], 24, mat=m, **k)
    for i, f in enumerate(p.F):
        if i // 24 == 4: p.M[i] = g
    return p
def rivet(c, n, r=.011, **k):
    c = A(c, float); n = unit(A(n, float)); k.setdefault('mat', 3)
    return tour(c - n * .012, c + n * .007, [(r * 1.25, 0), (r * 1.25, .66), (r, .7), (r * .8, .95), (r * .3, 1.0)], 8, **k)
def boule(c, r, **k): return tour(c - A([0, r, 0]), c + A([0, r, 0]), [(r * np.sin(q), .5 - .5 * np.cos(q)) for q in np.linspace(.15, np.pi - .15, 9)], 18, **k)
def tuyau(pts, r, n=8, **k):
    pts = [A(p, float) for p in pts]; R = []
    for i, p in enumerate(pts):
        s, f, _ = repere(pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)], (0, .3, 1)); R.append([p + (s * np.cos(q) + f * np.sin(q)) * r for q in np.arange(n) / n * 2 * np.pi])
    k['lisse'] = True; k.setdefault('bis', 0); return loft(R, **k)
def souffle(a, b, r, n, **k):      # gaine annelée
    pr = []
    for i in range(n): pr += [(r, (i + .1) / n), (r, (i + .6) / n), (r * .82, (i + .7) / n), (r * .82, (i + 1) / n)]
    return tour(a, b, pr, 16, **k)

# ---------------- maillage final : biseau puis triangles. Rend des polygones [points, normales, matière, bords convexes ou creux]
def finir(p):
    V = A(p.V); out = []; nf = [newell(V[f]) for f in p.F]; he = {}
    for k, f in enumerate(p.F):
        for i in range(len(f)): he[(f[i], f[(i + 1) % len(f)])] = k
    def creux(a, b):      # +1 arête saillante, -1 rentrante, 0 presque plate
        k, o = he.get((a, b)), he.get((b, a))
        if k is None or o is None: return 0
        s = np.dot(np.cross(nf[k], nf[o]), V[b] - V[a]); s /= max(np.linalg.norm(V[b] - V[a]), 1e-9)
        return 0 if abs(s) < .56 else (1 if s > 0 else -1)
    if p.lisse:
        for k, f in enumerate(p.F):
            N = []
            for v in f:
                n = np.zeros(3)
                for j, g in enumerate(p.F):
                    pass
                N.append(n)
            out.append([V[f], None, p.M[k], [creux(f[i], f[(i + 1) % len(f)]) for i in range(len(f))], f])
        vf = {}
        for k, f in enumerate(p.F):
            for v in f: vf.setdefault(v, []).append(k)
        for k, o in enumerate(out):
            N = []
            for v in o[4]:
                n = sum(nf[j] for j in vf[v] if np.dot(nf[j], nf[k]) > .72); N.append(unit(n))
            o[1] = A(N)
        return [o[:4] for o in out]
    ins = [retrait(V[f], nf[k], p.bis) for k, f in enumerate(p.F)]; ou = [{v: i for i, v in enumerate(f)} for f in p.F]
    for k, f in enumerate(p.F): out.append([ins[k], np.tile(nf[k], (len(f), 1)), p.M[k], [creux(f[i], f[(i + 1) % len(f)]) for i in range(len(f))]])
    for (a, b), k in he.items():
        if a > b or (b, a) not in he: continue
        o = he[(b, a)]; c = creux(a, b)
        out.append([A([ins[k][ou[k][b]], ins[k][ou[k][a]], ins[o][ou[o][a]], ins[o][ou[o][b]]]), A([nf[k], nf[k], nf[o], nf[o]]), p.M[k] if p.M[k] != 2 else p.M[o], [2 * c] * 4])
    for v in range(len(V)):
        ks = [k for k, f in enumerate(p.F) if v in ou[k]]
        if len(ks) < 3: continue
        seq = [ks[0]]
        while True:
            k = seq[-1]; f = p.F[k]; nx = f[(ou[k][v] + 1) % len(f)]; o = he.get((nx, v))
            if o is None or o == seq[0] or len(seq) > 20: break
            seq.append(o)
        if len(seq) < 3: continue
        q = A([ins[k][ou[k][v]] for k in seq]); N = A([nf[k] for k in seq])
        if np.dot(newell(q), N.sum(0)) < 0: q = q[::-1]; N = N[::-1]
        m = [p.M[k] for k in seq]; out.append([q, N, min(m), [2 * max(creux(v, w) for w in {p.F[k][(ou[k][v] + 1) % len(p.F[k])] for k in seq})] * len(seq)])
    return out
