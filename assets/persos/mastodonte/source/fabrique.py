# Fabrique mastodonte.glb et ses quatre textures : python fabrique.py [taille]   (4096 par défaut)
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
vis = np.zeros(len(Q), np.float32); tot = vis.copy(); R = 300; cote = 3.9
for i in range(90):
    z = 1 - 2 * (i + .5) / 90; a = i * 2.39996; r = np.sqrt(1 - z * z); d = A([r * np.cos(a), z, r * np.sin(a)]); sx, sy, _ = repere(d); c = A([0, 1.6, 0])
    def proj(x): return ((x - c) @ sx / cote * R + R / 2).astype(int).clip(0, R - 1), ((x - c) @ sy / cote * R + R / 2).astype(int).clip(0, R - 1), x @ d
    x, y, p = proj(nuage); prof = np.full(R * R, -9.0, np.float32); np.maximum.at(prof, y * R + x, p.astype(np.float32))
    co = Qn @ d; k = co > .05; x, y, p = proj(Q[k] + Qn[k] * .015); vu_ = np.clip(1 - (prof[y * R + x] - p - .02) / .05, 0, 1); poids = co[k] * (1.15 if d[1] > 0 else .75)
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

def griffes(g, dr):      # rayures longues dans une direction
    d = A(dr, float) / np.linalg.norm(dr); a, f, _ = repere(d); M = np.stack([a, f, d], 1).astype(np.float32); s_p = globals()['P3']; globals()['P3'] = s_p @ M; x = bruit(100, g, (1, 1, .03)); globals()['P3'] = s_p; return x
ray1 = griffes(8, (.6, -1, .2)); ray2 = griffes(9, (-.8, -1, -.3))
# couleur (valeurs affichées, 0..1)
base = A([[.345, .336, .316], [.110, .106, .102], [.30, .02, .015], [.42, .41, .39], [.42, .075, .058]], np.float32)[mt]
piece_var = rng.random(len(pieces)).astype(np.float32)[pi]
c = base * (.86 + .12 * b1 + .10 * b2 + .08 * b3 + .06 * b4 + .10 * piece_var)[:, None]
rug = A([.50, .55, .62, .38, .55], np.float32)[mt] + (b2 - .5) * .22 + (b4 - .5) * .10; met = A([.70, .55, .0, .92, .25], np.float32)[mt]
X = np.abs(P3[:, 0]) * 450; Y = 1480 - P3[:, 1] * 450; Z = P3[:, 2] * 450 - 15; peint = np.zeros(len(P3), np.float32); joint = peint.copy()
def seg(L, u, v):
    d = np.full(len(u), 99., np.float32)
    for (x0, y0, *_), (x1, y1, *_) in zip(L, L[1:]):
        t = np.clip(((u - x0) * (x1 - x0) + (v - y0) * (y1 - y0)) / ((x1 - x0) ** 2 + (y1 - y0) ** 2), 0, 1); d = np.minimum(d, np.hypot(u - x0 - t * (x1 - x0), v - y0 - t * (y1 - y0)))
    return d
def bande_(k, d, w): k = np.where(k)[0]; peint[k] = np.maximum(peint[k], s_(w - d[k] + (b2[k] - .5) * 5 + (b3[k] - .5) * 3, -.8, .8))
def trait(k, d, w=1.7): k = np.where(k)[0]; joint[k] = np.maximum(joint[k], s_(w - np.abs(d[k]), -.5, .5))
av = N3[:, 2] > .05
bande_(est('plastron') & av, seg([(226, 390), (208, 438), (134, 515), (126, 560), (124, 712)], X, Y), 15)
bande_(est('epauliere'), seg([(436, 416), (506, 288)], X, Y), 17)
bande_(est('jupe'), seg([(566, 432), (582, 486)], X, Y), 9)
bande_(est('carenage'), np.abs(Y - 872), 23); bande_(est('manchette'), np.zeros(len(P3)), 40)
bande_(est('dos_main') & (N3[:, 0] > .2), np.abs(Y - 1086), 14)
bande_(est('propulseur') & (N3[:, 2] < 0), np.hypot((X - 172) * .6, Y - 462), 6)
# joints gravés entre les tôles, comme les traits du dessin
pf = est('plastron') & av
trait(pf, seg([(160, 404), (216, 452), (290, 490)], X, Y)); trait(pf & (Y < 560), seg([(0, 505), (38, 505), (58, 478)], X, Y)); trait(pf & (Y > 566), seg([(166, 540), (156, 700)], X, Y)); trait(pf & (Y > 540), seg([(262, 505), (240, 700)], X, Y))
ep_ = est('epauliere'); trait(ep_ & (np.abs(Z - 20) < 120) & (Y < 420), X - 452 - .12 * np.abs(Z - 20)); trait(ep_ & (np.abs(Z - 20) > 118), seg([(392, 300), (470, 330), (560, 384)], X, Y))
ca = est('casque'); trait(ca & (Z > 150), seg([(44, 160), (62, 205), (66, 240)], X, Y), 1.2); trait(ca & (X > 40), seg([(120, 236), (190, 214), (250, 236)], Z, Y), 1.2); trait(ca & (X > 40) & (Z < 170), Z - 166, 1.2)
trait(est('collier') & (Y < 400), Y - 330 + .3 * (X - 160), 1.4); trait(est('capot'), X - 58, 1.4); trait(est('capot'), Z + 70, 1.4)
trait(est('tole_cuisse') & av, seg([(236, 940), (238, 1010)], X, Y) , 1.0); trait(est('cuisse') & (np.abs(N3[:, 0]) > .5), Z + 20 - .4 * (Y - 960), 1.6)
trait(est('tibia') & (np.abs(N3[:, 0]) > .5), Y - 1246 + .5 * (Z - 20), 1.6); trait(est('mollet') & (N3[:, 2] < 0), X - 256, 1.3)
trait(est('sabot'), Y - 1440, 1.6); trait(est('sabot') & (Y < 1430), np.abs(X - 312) - 66 - .8 * (Y - 1385), 1.4); trait(est('talon') & (Y < 1440), X - 272, 1.3)
trait(est('avant_bras'), Z - 40, 1.4); trait(est('biceps') & (Z > 40), Y - 575 - .3 * (X - 440), 1.4); trait(est('omoplate', 'flanc'), Y - 480, 1.6)
trait(est('plaque_dos') & (N3[:, 2] < -.6), (P3[:, 0] * 450 + (Y - 388)) * .7, .8); trait(est('propulseur') & (X < 260), Y - 300, 1.5); trait(est('coque_bassin') & av, seg([(44, 1000), (40, 948), (0, 948)], X, Y), 1.4)
peint *= s_(b3 * .55 + b4 * .35 + b2 * .2, .20, .33); rouge = peint * .86 * (mt != 2)
# patine : nuages clairs et sombres dans l'acier
bl = mt == 0
c = melange(c, [.245, .238, .226], s_(b1 * .6 + b2 * .4, .48, .78) * .60 * bl); c = melange(c, [.46, .45, .425], s_(b1 * .30 + b2 * .4 + b3 * .30, .54, .74) * .42 * bl)
c = melange(c, np.stack([.50 + .06 * b2, .105 + .02 * b3, .085 + .01 * b3], 1), rouge); met *= 1 - .75 * rouge; rug += rouge * .06
# rouille et terre : surtout en bas, au bord des tôles, en coulures
pied_ = s_(P3[:, 1], 1.05, .05)
rou = np.clip(s_(b1 * .40 + b2 * .35 + b3 * .25 + .20 * pied_ + .12 * np.exp(-cr / .018) + .08 * np.exp(-sa / .02) + .14 * (trainee - .5), .68, .88) * A([.75, .5, 0, .35, .3], np.float32)[mt], 0, 1)
c = melange(c, np.stack([.30 + .13 * b3, .195 + .07 * b3, .125 + .03 * b3], 1), rou * .62); met *= 1 - .6 * rou; rug += .22 * rou
k_ = est('sabot', 'talon', 'crampon', 'cou_pied', 'semelle') * (mt == 0); c = melange(c, [.285, .225, .165], k_ * (.45 + .50 * b2) * .95); met *= 1 - .35 * k_; rug += .10 * k_
# usure : arêtes à nu, éclats, rayures
arete = np.exp(-sa / .0062) * s_(b3 * .5 + b2 * .5 + b4 * .25, .32, .64); gros = np.exp(-sa / .016) * s_(b2 * .4 + b3 * .5 + b4 * .3, .66, .82) * .75
nu = np.clip(np.maximum(arete, gros), 0, 1) * A([1., .45, 0, .8, .95], np.float32)[mt]; ecl = s_(b3 * .34 + b4 * .30 + b2 * .36, .76, .82) * (mt != 2) * .5; nu = np.maximum(nu, ecl * .8)
eraf = np.maximum(s_(ray1, .84, .90) * s_(b2, .45, .7), s_(ray2, .86, .91) * s_(b1, .45, .7)) * A([.8, .3, 0, .4, .6], np.float32)[mt]; nu = np.maximum(nu, eraf) * (1 - joint)
c = melange(c, [.60, .585, .555], nu); met = met + (.95 - met) * nu; rug = rug + (.28 - rug) * nu
crasse = np.clip(np.exp(-cr / .012) * .95 + s_(1 - oc, .35, .85) * .75 + s_(trainee, .60, .9) * .34 * (np.abs(N3[:, 1]) < .7), 0, 1) * (.55 + .7 * b2) * (mt != 2); crasse = np.clip(crasse, 0, .92)
c = melange(c, [.05, .046, .042], crasse * .85); rug += crasse * .25; met *= 1 - .5 * crasse
c = melange(c, [.022, .020, .020], joint * .92); met *= 1 - joint * .8; rug = np.maximum(rug, joint * .85)
chaud = est('tuyere', 'cheminee') * s_(b1 * .5 + trainee * .6, .35, .75) * (mt == 0); c = melange(c, [.17, .11, .085], chaud * .5)
suie = est('trou', 'cadre') * .4 * (mt != 2); c = melange(c, [.03, .03, .03], suie)
c *= (.48 + .52 * s_(oc, .1, .8))[:, None]
# lumières : cœur clair, bords rouge profond
lum = mt == 2; coeur = np.where(lum, s_(sa, .001, .012) * (.75 + .25 * b2), 0)
e = np.zeros_like(c); e[lum] = A([.36, .008, .005]) + (A([.80, .050, .032]) - A([.36, .008, .005])) * coeur[lum][:, None]; c[lum] *= .6
k_ = lum & est('tuyere'); e[k_] *= .75; k_ = lum & est('trou'); e[k_] *= .55
dit('peinture')
# relief (en mètres) : petits coups, éclats, rayures, joints en creux, peinture en légère surépaisseur
h = b2 * .0008 + b3 * .0006 + b4 * .00030 - ecl * .0007 - eraf * .0005 + peint * .0003 + rou * (b4 - .3) * .0008 - joint * .0042 - s_(bruit(28, 7), .80, .93) * .0018; h *= (mt != 2)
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
png('mastodonte_couleur.png', image(c, .1)); png('mastodonte_lumieres.png', image(e, 0)); png('mastodonte_matiere.png', image(np.stack([oc * .9 + .1, rug.clip(.12, 1), met.clip(0, 1)], 1), .5))
png('mastodonte_relief.png', np.stack([-gx * k, -gy * k, k], 2) * .5 + .5); dit('textures écrites')

# ---------------- glb : un maillage, peau rigide (l'épaulière partagée entre épaule et bras)
noms = []
def aj_os(n):
    if n in noms: return
    if n in PAR: aj_os(PAR[n])
    noms.append(n)
os_ = dict(OS); par = dict(PAR)
for n in list(OS):
    if n.startswith('Left'): d = 'Right' + n[4:]; os_[d] = OS[n] * A([-1, 1, 1]); q = PAR[n]; par[d] = 'Right' + q[4:] if q.startswith('Left') else q
PAR.update(par)
for n in os_: aj_os(n)
idx = {n: i for i, n in enumerate(noms)}; V = {}; sommets = []; I = []
def som(q, n, uv, j, w):
    n = unit(n); c_ = (tuple(np.round(q, 5)), tuple(np.round(n, 2)), tuple(np.round(uv, 2)), j)
    if c_ not in V: V[c_] = len(sommets); sommets.append((q, n, (uv[0] / N, 1 - uv[1] / N), j, w))
    return V[c_]
for ip, q, n, uv in tri:
    p = pieces[ip]
    if np.linalg.norm(np.cross(q[1] - q[0], q[2] - q[0])) < 1e-10: continue
    for cote_ in (1, -1):
        if p.centre and cote_ < 0: continue
        o = p.os if cote_ > 0 else p.os.replace('Left', 'Right'); j, w = (idx[o], 0), (1.0, 0.0)
        if 'Shoulder' in o: j = (idx[o], idx[o.replace('Shoulder', 'UpperArm')]); w = (.5, .5)
        f = A([cote_, 1, 1]); t = [som(q[a] * f, n[a] * f, uv[a], j, w) for a in range(3)]; I += t if cote_ > 0 else t[::-1]
arr = [np.array([s[0] for s in sommets], '<f4'), np.array([s[1] for s in sommets], '<f4'), np.array([s[2] for s in sommets], '<f4'), np.array([(*s[3], 0, 0) for s in sommets], '<u2'), np.array([(*s[4], 0, 0) for s in sommets], '<f4'), np.array(I, '<u4'),
    np.array([np.array([[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [*(-os_[n]), 1]]).ravel() for n in noms], '<f4')]
typ = [('VEC3', 5126), ('VEC3', 5126), ('VEC2', 5126), ('VEC4', 5123), ('VEC4', 5126), ('SCALAR', 5125), ('MAT4', 5126)]; bv = []; ac = []; bloc = b''
for a, (ty, ct) in zip(arr, typ):
    b = a.tobytes(); bv.append({'buffer': 0, 'byteOffset': len(bloc), 'byteLength': len(b)}); q = {'bufferView': len(bv) - 1, 'componentType': ct, 'count': a.size if ty == 'SCALAR' else len(a), 'type': ty}
    if len(ac) == 0: q['min'] = [float(x) for x in a.min(0)]; q['max'] = [float(x) for x in a.max(0)]
    ac.append(q); bloc += b + b'\0' * (-len(b) % 4)
nd = []
for n in noms:
    e_ = os_[n] - (os_[PAR[n]] if n in PAR else 0); x = {'name': n, 'translation': [float(v) for v in e_]}; ch = [idx[m] for m in noms if PAR.get(m) == n]
    if ch: x['children'] = ch
    nd.append(x)
nd += [{'name': 'Mastodonte_mesh', 'mesh': 0, 'skin': 0}, {'name': 'Mastodonte', 'children': [idx['Hips'], len(noms)]}]
j = {'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': [len(noms) + 1]}], 'nodes': nd, 'meshes': [{'primitives': [{'attributes': {'POSITION': 0, 'NORMAL': 1, 'TEXCOORD_0': 2, 'JOINTS_0': 3, 'WEIGHTS_0': 4}, 'indices': 5, 'material': 0}]}],
    'materials': [{'name': 'Blindage', 'pbrMetallicRoughness': {'metallicFactor': 1, 'roughnessFactor': 1}}], 'skins': [{'joints': list(range(len(noms))), 'inverseBindMatrices': 6, 'skeleton': 0}], 'accessors': ac, 'bufferViews': bv, 'buffers': [{'byteLength': len(bloc)}]}
js = json.dumps(j).encode(); js += b' ' * (-len(js) % 4)
open(os.path.join(ICI, 'mastodonte.glb'), 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(bloc)) + struct.pack('<I4s', len(js), b'JSON') + js + struct.pack('<I4s', len(bloc), b'BIN\0') + bloc)
dit('mastodonte.glb', len(I) // 3, 'triangles', len(sommets), 'sommets', 'taille', arr[0].min(0), arr[0].max(0))
