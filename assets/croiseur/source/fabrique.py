# Fabrique croiseur.glb et peinture.png :  python fabrique.py
import time, json, struct, zlib, os
from modele import *
t0 = time.time(); ICI = os.path.dirname(os.path.abspath(__file__)); SORTIE = os.path.dirname(ICI)
def dit(*a): print('%.0fs' % (time.time() - t0), *a, flush=True)
PAS = 4.6      # côté maximal d un triangle : l ombre des creux est posée aux sommets
tris = []      # (groupe, matière, points 3x3, normales 3x3, uv 3x2, arête 3)
def uv_plan(q, n):
    b = np.cross((0, 0, 1.), n); l = np.linalg.norm(b)
    if l < .35: return np.stack([q[:, 0], q[:, 1]], 1)
    b /= l; return np.stack([q[:, 2], q @ b], 1)
def coupe(q, n, u, a, out):
    L = [np.linalg.norm(q[(i + 1) % 3] - q[i]) for i in range(3)]; i = int(np.argmax(L))
    if L[i] <= PAS: out.append((q, n, u, a)); return
    j = (i + 1) % 3; k = (i + 2) % 3; m = lambda v: (v[i] + v[j]) / 2
    for s in ((i, None, k), (None, j, k)):
        f = lambda v: np.stack([m(v) if x is None else v[x] for x in s]); coupe(f(q), f(n), f(u), f(a), out)
for p in pieces:
    for q, n, m, bords in finir(p):
        if len(q) < 3: continue
        N = newell(q); biseau = 1.0 if abs(bords[0]) == 2 and bords[0] > 0 and not p.lisse else 0.0
        if hasattr(p, 'axe') and p.lisse:      # révolution : on déroule
            o, d = p.axe; s, f, _ = repere(d, (0, .3, 1)); r = q - o; x = r @ d; th = np.arctan2(r @ f, r @ s); th = th[0] + (th - th[0] + np.pi) % (2 * np.pi) - np.pi
            u = np.stack([r @ s, r @ f], 1) / p.ray if m == FEU else np.stack([x, th * p.ray], 1) if abs(N @ d) < .75 else np.stack([r @ s, r @ f], 1)
        else: u = uv_plan(q, unit(n.mean(0)))
        for a in range(1, len(q) - 1):
            i = [0, a, a + 1]; t = q[i]
            if np.linalg.norm(np.cross(t[1] - t[0], t[2] - t[0])) < 2e-4: continue
            out = []; coupe(t, n[i], u[i], np.full(3, biseau), out)
            for g in ((1, -1) if p.sym else (1,)):
                if g < 0 and p.groupe == 'generateur': continue
                f = A([g, 1, 1.])
                for (qq, nn, uu, aa) in out: tris.append((p.groupe, m, (qq * f)[::g], (nn * f)[::g], uu[::g], aa))
dit(len(pieces), 'pièces', len(tris), 'triangles')
# ---------------- ombre des creux : le vaisseau photographié en profondeur depuis 72 directions
Q = A([t[2] for t in tris]); Nn = A([t[3] for t in tris]); Nn /= np.maximum(np.linalg.norm(Nn, axis=2, keepdims=True), 1e-9); G = A([t[0] for t in tris]); surf = np.linalg.norm(np.cross(Q[:, 1] - Q[:, 0], Q[:, 2] - Q[:, 0]), axis=1) / 2
def ombre(sel, taille, R, eps):
    q = Q[sel]; n = Nn[sel]; s = surf[sel]; r = np.random.default_rng(1); cote = taille / R; nb = np.maximum(1, np.ceil(s / (cote * cote) * 1.6)).astype(int); i = np.repeat(np.arange(len(q)), nb); a, b = r.random(len(i)), r.random(len(i)); k = a + b > 1; a[k], b[k] = 1 - a[k], 1 - b[k]
    nu = (q[i, 0] * (1 - a - b)[:, None] + q[i, 1] * a[:, None] + q[i, 2] * b[:, None]).astype(np.float32); c = (q.reshape(-1, 3).max(0) + q.reshape(-1, 3).min(0)) / 2
    P_ = (q * .94 + q.mean(1, keepdims=True) * .06).reshape(-1, 3).astype(np.float32); M = n.reshape(-1, 3).astype(np.float32); vis = np.zeros(len(P_), np.float32); tot = vis.copy(); D = 72
    for j in range(D):
        z = 1 - 2 * (j + .5) / D; an = j * 2.39996; w = np.sqrt(1 - z * z); d = A([w * np.cos(an), z, w * np.sin(an)]); sx, sy, _ = repere(d)
        def pr(x): return ((x - c) @ sx / cote + R / 2).astype(int).clip(0, R - 1), ((x - c) @ sy / cote + R / 2).astype(int).clip(0, R - 1), x @ d
        x, y, pf = pr(nu); prof = np.full(R * R, -999., np.float32); np.maximum.at(prof, y * R + x, pf.astype(np.float32)); co = M @ d; k = co > .05; x, y, pf = pr(P_[k] + M[k] * eps * 1.5)
        v = np.clip(1 - (prof[y * R + x] - pf - eps) / (eps * 3), 0, 1); vis[k] += v * co[k]; tot[k] += co[k]
    return (vis / np.maximum(tot, 1e-6)).reshape(-1, 3)
AO = np.ones((len(tris), 3), np.float32); vais = np.isin(G, ['avant', 'arriere', 'generateur']); AO[vais] = ombre(vais, 262., 1150, .30); tou = ~vais; AO[tou] = ombre(tou, 30., 500, .10); dit('ombres')
# ---------------- glb
lot = {}
for i, (g, m, q, n, u, a) in enumerate(tris):
    I_, Vx, D_ = lot.setdefault(g, {}).setdefault(m, ([], [], {}))
    for k in range(3):
        c = (tuple(np.round(q[k], 3)), tuple(np.round(Nn[i, k], 2)), tuple(np.round(u[k], 3)), round(float(a[k]), 1), round(float(AO[i, k]) * 16) / 16)
        if c not in D_: D_[c] = len(Vx); Vx.append((*q[k], *Nn[i, k], *u[k], a[k], AO[i, k]))
        I_.append(D_[c])
bv = []; ac = []; bl = b''; me = []; nd = []; morceaux = []; pos = 0
def champ(a, ty, ct, norm=False):
    global pos
    b = a.tobytes(); b += b'\0' * (-len(b) % 4); bv.append({'buffer': 0, 'byteOffset': pos, 'byteLength': len(b)}); x = {'bufferView': len(bv) - 1, 'componentType': ct, 'count': len(a), 'type': ty}
    if norm: x['normalized'] = True
    if ty == 'VEC3': x['min'] = [float(z) for z in a.min(0)]; x['max'] = [float(z) for z in a.max(0)]
    ac.append(x); morceaux.append(b); pos += len(b); return len(ac) - 1
for g, ms in lot.items():
    pr = []
    for m, (I_, Vx, _) in sorted(ms.items()):
        v = A(Vx, np.float32); co = np.zeros((len(v), 4), np.uint8); co[:, 0] = v[:, 8] * 255; co[:, 1] = v[:, 9].clip(0, 1) * 255; co[:, 3] = 255
        pr.append({'attributes': {'POSITION': champ(v[:, :3].astype('<f4'), 'VEC3', 5126), 'NORMAL': champ(v[:, 3:6].astype('<f4'), 'VEC3', 5126), 'TEXCOORD_0': champ(v[:, 6:8].astype('<f4'), 'VEC2', 5126), 'COLOR_0': champ(co, 'VEC4', 5121, True)}, 'indices': champ(A(I_, '<u4'), 'SCALAR', 5125), 'material': m})
    me.append({'name': g, 'primitives': pr}); nd.append({'name': g, 'mesh': len(me) - 1}); dit(g, sum(len(x[0]) for x in ms.values()) // 3, 'triangles')
bl = b''.join(morceaux); j = {'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': [len(nd)]}], 'nodes': nd + [{'name': 'Croiseur', 'children': list(range(len(nd)))}], 'meshes': me, 'materials': [{'name': n, 'doubleSided': False} for n in NOMS], 'accessors': ac, 'bufferViews': bv, 'buffers': [{'byteLength': len(bl)}]}
js = json.dumps(j).encode(); js += b' ' * (-len(js) % 4); open(os.path.join(SORTIE, 'croiseur.glb'), 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(bl)) + struct.pack('<I4s', len(js), b'JSON') + js + struct.pack('<I4s', len(bl), b'BIN\0') + bl)
# ---------------- masque de peinture : distance au contour (bords nets de près). R : pans du dessus, V : pans du dessous. 1024 x 160 points pour u 0..2048, h 0..320
W_, H_ = 1024, 160; X_, Y_ = np.meshgrid((np.arange(W_) + .5) * 2, (np.arange(H_) + .5) * 2); im = np.zeros((H_, W_, 3), np.uint8)
for c, L in enumerate((ROUGE_H, ROUGE_B)):
    best = np.full(X_.shape, -99.)
    for P_ in L:
        d = np.full(X_.shape, 1e9); ins = np.zeros(X_.shape, bool)
        for (ax, ay), (bx_, by) in zip(P_, P_[1:] + P_[:1]):
            t = np.clip(((X_ - ax) * (bx_ - ax) + (Y_ - ay) * (by - ay)) / ((bx_ - ax) ** 2 + (by - ay) ** 2), 0, 1); d = np.minimum(d, np.hypot(X_ - ax - t * (bx_ - ax), Y_ - ay - t * (by - ay)))
            k = (ay > Y_) != (by > Y_); ins ^= k & (X_ < (bx_ - ax) * (Y_ - ay) / ((by - ay) if by != ay else 1e-9) + ax)
        best = np.maximum(best, np.where(ins, d, -d))
    im[..., c] = np.clip(best / 16 * 127 + 128, 0, 255)
brut = np.concatenate([np.zeros((H_, 1), np.uint8), im.reshape(H_, -1)], 1).tobytes(); b_ = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
open(os.path.join(SORTIE, 'peinture.png'), 'wb').write(b'\x89PNG\r\n\x1a\n' + b_(b'IHDR', struct.pack('>IIBBBBB', W_, H_, 8, 2, 0, 0, 0)) + b_(b'IDAT', zlib.compress(brut, 9)) + b_(b'IEND', b'')); dit('fini')
