# Fabrique bastion.glb et ses quatre textures : python fabrique.py [taille]   (4096 par défaut)
import sys, time, json, struct, zlib, os
from modele import *
N = int(sys.argv[1]) if len(sys.argv) > 1 else 4096
ICI = os.path.dirname(os.path.abspath(__file__)); SORTIE = os.path.dirname(ICI); t0 = time.time()
def dit(*a): print('%.0fs' % (time.time() - t0), *a, flush=True)
rng = np.random.default_rng(3)

# ---------------- polygones, puis îlots de texture : par pièce, par direction dominante, d'un seul tenant
pol = []      # points, normales, matière, bords, pièce
for ip, p in enumerate(pieces):
    for o in finir(p):
        if len(o[0]) >= 3: pol.append((o[0], o[1], o[2], o[3], ip))
ilots = {}
for k, (q, n, m, b, ip) in enumerate(pol):
    a = n.mean(0); d = int(np.argmax(np.abs(a))); ilots.setdefault((ip, d, a[d] > 0), []).append(k)
def cle(v): return tuple(np.round(v * 5000).astype(int))
liste = []
for (ip, d, s), ks in ilots.items():
    pere = {k: k for k in ks}
    def rac(k):
        while pere[k] != k: pere[k] = pere[pere[k]]; k = pere[k]
        return k
    vu = {}
    for k in ks:
        for v in pol[k][0]:
            c = cle(v)
            if c in vu: pere[rac(k)] = rac(vu[c])
            else: vu[c] = k
    g = {}
    for k in ks: g.setdefault(rac(k), []).append(k)
    for l in g.values(): liste.append((d, s, l))
AX = {0: (2, 1), 1: (0, 2), 2: (0, 1)}
boites = []
for d, s, l in liste:
    u, v = AX[d]; q = np.concatenate([pol[k][0] for k in l]); lo = q.min(0); hi = q.max(0); boites.append((lo[u], lo[v], hi[u] - lo[u], hi[v] - lo[v]))
def range_(ech, marge):
    o = sorted(range(len(boites)), key=lambda i: -boites[i][3]); x = y = h = 0; pos = {}
    for i in o:
        w = int(boites[i][2] * ech) + 2 * marge + 2; hh = int(boites[i][3] * ech) + 2 * marge + 2
        if w > N: return None
        if x + w > N: x = 0; y += h; h = 0
        if y + hh > N: return None
        pos[i] = (x + marge, y + marge); x += w; h = max(h, hh)
    return pos
marge = max(2, N // 1024); lo, hi = 50.0, 6000.0
for _ in range(24):
    e = (lo + hi) / 2
    if range_(e, marge): lo = e
    else: hi = e
ech = lo; pos = range_(ech, marge)
dit(len(pol), 'polygones', len(liste), 'îlots', '%.0f points de texture par mètre du modèle' % ech)

# ---------------- triangles, coordonnées de texture et peinture point par point
H = lambda *f: np.zeros((N, N, *f), np.float32)
Pt = H(3); Nm = H(3); Mt = np.full((N, N), -1, np.int8); Pc = np.zeros((N, N), np.int16); Bo = np.full((N, N), .5, np.float32); Cr = np.full((N, N), .5, np.float32)
tri = []      # par pièce : (positions, normales, uv)
for i, (d, s, l) in enumerate(liste):
    u, v = AX[d]; bx, by, _, _ = boites[i]; ox, oy = pos[i]
    for k in l:
        q, n, m, bords, ip = pol[k]; w = np.stack([ox + (q[:, u] - bx) * ech, oy + (q[:, v] - by) * ech], 1)      # v vers le haut = ligne vers le bas de l'image : corrigé à l'écriture
        for a in range(1, len(q) - 1): tri.append((ip, q[[0, a, a + 1]], n[[0, a, a + 1]], w[[0, a, a + 1]]))
        x0, y0 = np.floor(w.min(0)).astype(int) - 1; x1, y1 = np.ceil(w.max(0)).astype(int) + 2
        X, Y = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5); sl = np.s_[y0:y1, x0:x1]
        for a in range(1, len(q) - 1):
            A0, B0, C0 = w[0], w[a], w[a + 1]; det = (B0[0] - A0[0]) * (C0[1] - A0[1]) - (C0[0] - A0[0]) * (B0[1] - A0[1])
            if abs(det) < 1e-9: continue
            b1 = ((X - A0[0]) * (C0[1] - A0[1]) - (C0[0] - A0[0]) * (Y - A0[1])) / det; b2 = ((B0[0] - A0[0]) * (Y - A0[1]) - (X - A0[0]) * (B0[1] - A0[1])) / det; b0 = 1 - b1 - b2
            tol = .8 / max(np.sqrt(abs(det)), 1.0); ok = (b0 > -tol) & (b1 > -tol) & (b2 > -tol)
            dur = (b0 > -1e-3) & (b1 > -1e-3) & (b2 > -1e-3); ok &= dur | (Mt[sl] < 0)
            if not ok.any(): continue
            bb = np.stack([b0[ok], b1[ok], b2[ok]], 1); pt = bb @ q[[0, a, a + 1]]
            Pt[sl][ok] = pt; Nm[sl][ok] = bb @ n[[0, a, a + 1]]; Mt[sl][ok] = m; Pc[sl][ok] = ip
            sa = np.full(len(pt), .5, np.float32); cr = sa.copy()
            if abs(bords[0]) == 2 or (bords[0] == 0 and len(set(bords)) == 1 and max(map(abs, bords)) == 2):
                if bords[0] > 0: sa[:] = 0
                elif bords[0] < 0: cr[:] = 0
            else:
                for j, b in enumerate(bords):
                    if b == 0: continue
                    e0 = q[j]; e1 = q[(j + 1) % len(q)]; dd = e1 - e0; L2 = dd @ dd
                    if L2 < 1e-10: continue
                    t = np.clip((pt - e0) @ dd / L2, 0, 1); r = np.linalg.norm(pt - e0 - t[:, None] * dd, axis=1)
                    if b > 0: sa = np.minimum(sa, r)
                    else: cr = np.minimum(cr, r)
            Bo[sl][ok] = sa; Cr[sl][ok] = cr
M_ = Mt >= 0; dit('peinture prête', '%.0f %% de la texture utilisée' % (100 * M_.mean()), len(tri), 'triangles')

# ---------------- ombre des creux : le robot photographié en profondeur depuis 90 directions
pas = max(1, N // 1024); G = M_[::pas, ::pas]; Q = Pt[::pas, ::pas][G].astype(np.float32); Qn = Nm[::pas, ::pas][G]; Qn /= np.linalg.norm(Qn, axis=1, keepdims=True)
pc = Pc[::pas, ::pas][G]; ce = A([p.centre for p in pieces])[pc]; mi = Q[~ce] * A([-1, 1, 1], np.float32); nuage = np.concatenate([Q, mi]).astype(np.float32)
vis = np.zeros(len(Q), np.float32); tot = vis.copy(); R = 460; cote = 6.6
for i in range(90):
    z = 1 - 2 * (i + .5) / 90; a = i * 2.39996; r = np.sqrt(1 - z * z); d = A([r * np.cos(a), z, r * np.sin(a)]); sx, sy, _ = repere(d); c = A([0, 1.35, 0])
    def proj(x): return ((x - c) @ sx / cote * R + R / 2).astype(int).clip(0, R - 1), ((x - c) @ sy / cote * R + R / 2).astype(int).clip(0, R - 1), x @ d
    x, y, p = proj(nuage); prof = np.full(R * R, -9.0, np.float32); np.maximum.at(prof, y * R + x, p.astype(np.float32))
    co = Qn @ d; k = co > .05; x, y, p = proj(Q[k] + Qn[k] * .015); vu_ = np.clip(1 - (prof[y * R + x] - p - .025) / .07, 0, 1); poids = co[k] * (1.15 if d[1] > 0 else .75)
    vis[k] += vu_ * poids; tot[k] += poids
ao = np.zeros(G.shape, np.float32); ao[G] = vis / np.maximum(tot, 1e-6); AO = np.repeat(np.repeat(ao, pas, 0), pas, 1)[:N, :N]
w = np.repeat(np.repeat(G.astype(np.float32), pas, 0), pas, 1)[:N, :N]
def flou(x, r):
    for ax in (0, 1):
        c = np.cumsum(np.pad(x, [(r + 1, r) if a == ax else (0, 0) for a in (0, 1)], mode='edge'), ax, dtype=np.float64); n = x.shape[ax]
        x = ((np.take(c, range(2 * r + 1, 2 * r + 1 + n), ax) - np.take(c, range(n), ax)) / (2 * r + 1)).astype(np.float32)
    return x
r = pas * 2; AO = np.where(M_, flou(AO * w, r) / np.maximum(flou(w, r), 1e-3), 1).clip(0, 1); dit('ombres')

# ---------------- bruit dans l'espace (continu d'un îlot à l'autre)
P3 = Pt[M_]; N3 = Nm[M_]; N3 /= np.maximum(np.linalg.norm(N3, axis=1, keepdims=True), 1e-6); mt = Mt[M_]; pi = Pc[M_]; sa = Bo[M_]; cr = Cr[M_]; oc = AO[M_]
def bruit(f, g=0, et=(1, 1, 1)):
    q_, _ = np.linalg.qr(np.random.default_rng(g + 11).standard_normal((3, 3))); x = (P3 @ q_.astype(np.float32) if et == (1, 1, 1) else P3) * (f * A(et, np.float32)) + A([17.3, 5.1, 9.7], np.float32) * (g + 1); i = np.floor(x).astype(np.int32); f_ = x - i; f_ = f_ * f_ * (3 - 2 * f_); T = rng.random(4096).astype(np.float32); s = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1): s = s + T[((i[:, 0] + a) * 73 + (i[:, 1] + b) * 1571 + (i[:, 2] + c) * 911) & 4095] * (f_[:, 0] if a else 1 - f_[:, 0]) * (f_[:, 1] if b else 1 - f_[:, 1]) * (f_[:, 2] if c else 1 - f_[:, 2])
    return s
b1 = bruit(5); b2 = bruit(17, 1); b3 = bruit(55, 2); b4 = bruit(190, 3); trainee = bruit(40, 4, (1, .12, 1)); dit('bruits')
s_ = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
melange = lambda c, d, k: c + (A(d, np.float32) - c) * k[:, None]
nom = A([p.nom for p in pieces]); est = lambda *l: np.isin(nom, l)[pi]
osp = A([p.os for p in pieces])[pi]

# couleur (valeurs affichées, 0..1)
base = A([[.325, .328, .335], [.115, .115, .12], [.34, .03, .02], [.33, .315, .295], [.50, .085, .065]], np.float32)[mt]
piece_var = rng.random(len(pieces)).astype(np.float32)[pi]
c = base * (.86 + .12 * b1 + .10 * b2 + .08 * b3 + .06 * b4 + .10 * piece_var)[:, None]
rug = A([.46, .55, .25, .38, .5], np.float32)[mt] + (b2 - .5) * .22 + (b4 - .5) * .10; met = A([.75, .55, .0, .9, .25], np.float32)[mt]
# bandes rouges peintes, bords écaillés
peint = np.zeros(len(P3), np.float32); px, py, pz = P3[:, 0] + (b2 - .5) * .016, P3[:, 1], P3[:, 2] + (b1 - .5) * .02
def bande_(k, d, w): peint[k] = np.maximum(peint[k], s_(w - np.abs(d[k]), -.002, .003))
hautx = est('pan', 'bandeau', 'pan_bas')
for dx, dz, w in ((1.31, .77, .085), (1.64, -.02, .125), (1.38, -.77, .075)):      # rayons qui partent de la trappe
    L = np.hypot(dx, dz); bande_(hautx & ((px * dx + pz * dz) > 0), (px * dz - pz * dx) / L, w)
bande_(est('museau') & (N3[:, 1] > -.2) & (pz > 1.2), pz - 1.60, .055); bande_(est('visiere'), np.abs(px) - .24, .035)
bande_(est('lanceur'), pz + 1.34, .06)
ray = np.hypot(P3[:, 0], P3[:, 2] - .02); ang = np.arctan2(P3[:, 0], P3[:, 2]); bande_(est('trappe_ronde') & (np.abs(np.abs(ang) - 1.9) < .22), ray - .30, .035); bande_(est('trappe_ronde') & (np.abs(ang) < .12), ray - .26, .06)
vt = (CHEV - GENOU) / np.linalg.norm(CHEV - GENOU); tv = (P3 - GENOU.astype(np.float32)) @ vt.astype(np.float32) + (b2 - .5) * .02
bande_(est('jambiere'), tv - .50, .085); bande_(est('biceps'), P3[:, 1] - 1.42, .035); bande_(est('manchon'), pz - 1.70, .035); bande_(est('plastron') & (np.abs(px) < .12), P3[:, 1] - 1.50, .03)
peint *= s_(b3 * .55 + b4 * .35 + b2 * .2, .20, .31); rouge = peint * .92 * (mt != 2)
c = melange(c, [.55, .085, .065], rouge); met *= 1 - .75 * rouge; rug += rouge * .08
# rouille : taches brunes autour des creux et des vis, plus fortes vers le bas
rou = s_(b1 * .45 + b2 * .4 + b3 * .25, .60, .82) * (.35 + .5 * np.exp(-cr / .03)) * (mt != 2) * (1 - rouge * .6); c = melange(c, [.25, .165, .11], rou * .75); met *= 1 - .6 * rou; rug += .18 * rou
# usure : arêtes saillantes mises à nu, éraflures ; crasse et suie dans les creux
arete = np.exp(-sa / .0055) * s_(b3 * .5 + b2 * .5 + b4 * .25, .38, .72); gros = np.exp(-sa / .016) * s_(b2 * .4 + b3 * .5 + b4 * .3, .68, .84) * .7
nu = np.clip(np.maximum(arete, gros), 0, 1) * A([.9, .45, 0, .8, .95], np.float32)[mt]; ecl = s_(b3 * .5 + b4 * .25 + b2 * .25 + b1 * .2, .90, .96) * (mt != 2) * .75; nu = np.maximum(nu, ecl * .8)
c = melange(c, [.52, .51, .50], nu); met = met + (.95 - met) * nu; rug = rug + (.30 - rug) * nu
# pointe_ = est('corne', 'pic_epaule', 'pic_dos', 'lame', 'ergot', 'griffe', 'griffe_pied', 'eperon', 'pic_epaule', 'aileron')
crasse = np.clip(np.exp(-cr / .012) * .9 + s_(1 - oc, .35, .85) * .75 + s_(trainee, .62, .9) * .28 * (np.abs(N3[:, 1]) < .7), 0, 1) * (.55 + .7 * b2) * (mt != 2); crasse = np.clip(crasse, 0, .92)
c = melange(c, [.045, .042, .04], crasse * .85); rug += crasse * .25; met *= 1 - .5 * crasse
bas = s_(P3[:, 1], .55, .0) * (mt != 2) * s_(b2 * .5 + b3 * .5, .25, .8); c = melange(c, [.40, .385, .365], bas * .35); rug += bas * .1; met *= 1 - .15 * bas
c *= (.52 + .48 * s_(oc, .1, .8))[:, None]
# lumières : cœur orangé très clair, bords rouge profond
lum = mt == 2; coeur = np.where(lum, s_(sa, .002, .017) ** 1.5, 0); hal = (mt != 2) * 0
e = np.zeros_like(c); e[lum] = (A([.50, .008, .004]) + (A([1.0, .055, .03]) - A([.50, .008, .004])) * coeur[lum][:, None]) * (.85 + .3 * b2[lum])[:, None]; c[lum] *= .6
dit('peinture')
# relief : petits coups, rayures, grain, peinture en légère surépaisseur (en mètres)
h = b2 * .0008 + b3 * .0005 + b4 * .00028 - ecl * .0006 + peint * .0003 - s_(bruit(28, 7), .80, .93) * .0016; h *= (mt != 2)
Hh = H(); Hh[M_] = h
def etale(im, k):      # remplit le tour des îlots pour que les réductions de taille ne bavent pas
    m = M_.copy(); im = im.copy()
    for _ in range(k):
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            mm = np.roll(m, (dy, dx), (0, 1)); z = mm & ~m; im[z] = np.roll(im, (dy, dx), (0, 1))[z]; m |= z
    return im
Hh = etale(Hh, 2); gx = (np.roll(Hh, -1, 1) - np.roll(Hh, 1, 1)) * .5 * ech; gy = (np.roll(Hh, -1, 0) - np.roll(Hh, 1, 0)) * .5 * ech; gx[~M_] = 0; gy[~M_] = 0; gx = gx.clip(-.8, .8); gy = gy.clip(-.8, .8)
SENS = H(); k = 1 / np.sqrt(gx ** 2 + gy ** 2 + 1)
def png(n, a):
    a = np.clip(a[::-1] * 255 + .5, 0, 255).astype(np.uint8); hh, w, cc = a.shape; brut = np.concatenate([np.zeros((hh, 1), np.uint8), a.reshape(hh, -1)], 1).tobytes(); bl = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    open(os.path.join(SORTIE, n), 'wb').write(b'\x89PNG\r\n\x1a\n' + bl(b'IHDR', struct.pack('>IIBBBBB', w, hh, 8, 2, 0, 0, 0)) + bl(b'IDAT', zlib.compress(brut, 4)) + bl(b'IEND', b''))
def image(v, fond): a = np.full((N, N, 3), fond, np.float32); a[M_] = v; return etale(a, marge)
png('bastion_couleur.png', image(c, .1)); png('bastion_lumieres.png', image(e, 0)); png('bastion_matiere.png', image(np.stack([oc * .9 + .1, rug.clip(.12, 1), met.clip(0, 1)], 1), .5))
png('bastion_relief.png', np.stack([-gx * k, -gy * k, k], 2) * .5 + .5); dit('textures écrites')

# ---------------- glb : un maillage par pièce mobile, origine sur son articulation
lot = {n: ([], [], [], [], {}) for n in OS}
for ip, q, n, uv in tri:
    p = pieces[ip]
    if np.linalg.norm(np.cross(q[1] - q[0], q[2] - q[0])) < 1e-10: continue
    q_, n_, u_, I, V = lot[p.os]
    for cote_ in ((1,) if p.centre or p.os in SEUL else (1, -1)):
        f = A([cote_, 1, 1]); t = []
        for a in range(3):
            v = q[a] * f - OS[p.os]; m = unit(n[a]) * f; w = uv[a]; k = (tuple(np.round(v, 5)), tuple(np.round(m, 2)), tuple(np.round(w, 2)))
            if k not in V: V[k] = len(q_); q_.append(v); n_.append(m); u_.append((w[0] / N, 1 - w[1] / N))
            t.append(V[k])
        I += t if cote_ > 0 else t[::-1]
bv = []; ac = []; bloc_ = b''; me = []; nd = []; total = 0
for n, (q_, n_, u_, I, _) in lot.items():
    ids = []
    for a, ty, ct in ((np.array(q_, '<f4'), 'VEC3', 5126), (np.array(n_, '<f4'), 'VEC3', 5126), (np.array(u_, '<f4'), 'VEC2', 5126), (np.array(I, '<u4'), 'SCALAR', 5125)):
        b = a.tobytes(); bv.append({'buffer': 0, 'byteOffset': len(bloc_), 'byteLength': len(b)}); x = {'bufferView': len(bv) - 1, 'componentType': ct, 'count': len(a), 'type': ty}
        if not ids: x['min'] = [float(z) for z in a.min(0)]; x['max'] = [float(z) for z in a.max(0)]
        ids.append(len(ac)); ac.append(x); bloc_ += b + b'\0' * (-len(b) % 4)
    me.append({'name': n, 'primitives': [{'attributes': {'POSITION': ids[0], 'NORMAL': ids[1], 'TEXCOORD_0': ids[2]}, 'indices': ids[3], 'material': 0}]})
    nd.append({'name': n, 'mesh': len(me) - 1, 'translation': [float(z) for z in OS[n]]}); total += len(I) // 3
j = {'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': [len(nd)]}], 'nodes': nd + [{'name': 'Bastion', 'children': list(range(len(nd)))}], 'meshes': me,
    'materials': [{'name': 'Blindage', 'pbrMetallicRoughness': {'metallicFactor': 1, 'roughnessFactor': 1}}], 'accessors': ac, 'bufferViews': bv, 'buffers': [{'byteLength': len(bloc_)}]}
js = json.dumps(j).encode(); js += b' ' * (-len(js) % 4)
open(os.path.join(SORTIE, 'bastion.glb'), 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(bloc_)) + struct.pack('<I4s', len(js), b'JSON') + js + struct.pack('<I4s', len(bloc_), b'BIN\0') + bloc_)
dit('bastion.glb', total, 'triangles')
