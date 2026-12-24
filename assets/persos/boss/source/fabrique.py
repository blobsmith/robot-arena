# Fabrique goliath.glb et ses quatre textures : python fabrique.py [taille]   (4096 par défaut)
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
marge = max(2, N // 1024); lo, hi = 20.0, 3000.0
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
pc = Pc[::pas, ::pas][G]; ce = A([not (p.os in JUMEAU or (p.os in MIROIR and not p.centre)) for p in pieces])[pc]; mi = Q[~ce] * A([-1, 1, 1], np.float32); nuage = np.concatenate([Q, mi]).astype(np.float32)
vis = np.zeros(len(Q), np.float32); tot = vis.copy(); R = 620; cote = 12.5
for i in range(90):
    z = 1 - 2 * (i + .5) / 90; a = i * 2.39996; r = np.sqrt(1 - z * z); d = A([r * np.cos(a), z, r * np.sin(a)]); sx, sy, _ = repere(d); c = A([0, 4.6, 0])
    def proj(x): return ((x - c) @ sx / cote * R + R / 2).astype(int).clip(0, R - 1), ((x - c) @ sy / cote * R + R / 2).astype(int).clip(0, R - 1), x @ d
    x, y, p = proj(nuage); prof = np.full(R * R, -99.0, np.float32); np.maximum.at(prof, y * R + x, p.astype(np.float32))
    co = Qn @ d; k = co > .05; x, y, p = proj(Q[k] + Qn[k] * .035); vu_ = np.clip(1 - (prof[y * R + x] - p - .05) / .14, 0, 1); poids = co[k] * (1.15 if d[1] > 0 else .75)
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
b1 = bruit(1.7); b2 = bruit(6, 1); b3 = bruit(20, 2); b4 = bruit(75, 3); trainee = bruit(9, 4, (1, .10, 1))
def griffes(g, dr):      # rayures longues dans une direction
    d = A(dr, float) / np.linalg.norm(dr); a, f, _ = repere(d); M = np.stack([a, f, d], 1).astype(np.float32); s_p = globals()['P3']; globals()['P3'] = s_p @ M; x = bruit(34, g, (1, 1, .03)); globals()['P3'] = s_p; return x
ray1 = griffes(8, (.6, -1, .2)); ray2 = griffes(9, (-.8, -1, -.3)); dit('bruits')
s_ = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
melange = lambda c, d, k: c + (A(d, np.float32) - c) * k[:, None]
nom = A([p.nom for p in pieces]); est = lambda *l: np.isin(nom, l)[pi]
osp = A([p.os for p in pieces])[pi]

# couleur (valeurs affichées, 0..1)
base = A([[.262, .260, .252], [.105, .103, .10], [.34, .03, .02], [.36, .345, .325], [.30, .185, .125], [.52, .37, .15]], np.float32)[mt]
piece_var = rng.random(len(pieces)).astype(np.float32)[pi]
c = base * (.86 + .12 * b1 + .10 * b2 + .08 * b3 + .06 * b4 + .10 * piece_var)[:, None]
rug = A([.60, .55, .25, .36, .68, .34], np.float32)[mt] + (b2 - .5) * .22 + (b4 - .5) * .10; met = A([.62, .55, .0, .92, .35, .92], np.float32)[mt]
# repère de chaque pièce, pour poser joints et impacts
Pl = np.zeros_like(P3); 
for o_, (og, R_) in OS.items():
    k = osp == o_; q = P3[k] - og.astype(np.float32); Pl[k] = q if R_ is None else q @ R_.astype(np.float32)
lx, ly, lz = Pl[:, 0], Pl[:, 1], Pl[:, 2]; joint = np.zeros(len(P3), np.float32); JL = []
def trait(k, d, w=.011):      # joint gravé le long de d = 0
    k = np.where(k)[0]; joint[k] = np.maximum(joint[k], s_(w - np.abs(d[k]), -.003, .003))
def ligne_(u, v, L_):      # distance à une ligne brisée tracée dans un plan
    d = np.full(len(u), 9., np.float32)
    for (a, b), (c_, e_) in zip(L_, L_[1:]):
        w_ = ((u - a) * (c_ - a) + (v - b) * (e_ - b)) / ((c_ - a) ** 2 + (e_ - b) ** 2); w_ = w_.clip(0, 1); d = np.minimum(d, np.hypot(u - a - w_ * (c_ - a), v - b - w_ * (e_ - b)))
    return d
kc = est('casque') & (N3[:, 1] > -.2); trait(kc, ligne_(np.abs(lx), lz, [(0, .625), (.145, .625), (.200, .52), (.195, -.60)]), .008)      # plaque du dessus
trait(kc & (np.abs(lx) > .27), ligne_(lz, ly, [(-.42, 1.03), (.10, 1.02), (.33, .925), (.27, .80)]), .008); trait(kc & (np.abs(lx) < .35) & (np.abs(lx) > .2), lz - .33, .006)
trait(est('tole_cuisse_av') & (N3[:, 2] > .2), ly + .45 * lx + .50); trait(est('tole_cuisse'), lz + .30 * ly - .12)
trait(est('col'), ly - 2.46); trait(est('cote'), lz - .30)
trait(est('corps_canon'), np.abs(lx) - .30); trait(est('avant_bras'), lz - 1.22); trait(est('bouclier'), lz - .02); trait(est('coque_bassin') & (N3[:, 2] > .2), np.abs(lx) - .24 - .22 * (ly + .4)); trait(est('caisson_mun'), lz - .62); trait(est('biceps'), ly + 1.30)
# impacts : trou déchiqueté, métal à vif, suie autour
trou = np.zeros(len(P3), np.float32); bordt = trou.copy(); suie = trou.copy()
IMP = [('bras', (.19, .18, .87), .055), ('bras', (.21, .08, -.87), .05), ('torse', (.96, 1.70, 1.50), .09), ('torse', (1.12, 1.38, 1.62), .075), ('torse', (1.32, 1.12, 1.30), .06),
       ('torse', (1.42, 1.08, -.95), .07), ('torse', (1.50, .75, .1), .08), *[('cuisse', tuple(cu(x, y, zf(x, y))), q_) for x, y, q_ in ((1.46, 4.02, .075), (1.10, 3.70, .04))], ('tibia', (.24, -.15, 1.0), .06), ('tibia', (-.45, -1.55, .55), .085),
       ('tibia', (.55, -1.05, .30), .06), ('tibia', (.74, -.95, -.55), .09), ('canon', (.45, .52, 1.2), .07), ('canon', (.67, .2, .5), .09), ('canon', (-1.15, .07, 1.2), .05), ('avant', (-.42, .50, 1.2), .07), ('avant', (.44, .69, .70), .06), ('avant', (.25, .62, .95), .05),
       ('tete', (.40, .80, .42), .022), ('bassin', (.16, -.42, 1.12), .035), ('pied', (.55, -.45, 1.25), .055), ('torse', (.62, 3.12, .2), .07)]
for g, (o_, ci, r_) in enumerate(IMP):
    for sx in ((1, -1) if o_ == 'torse' and g % 2 else (1,)):
        q = Pl - A(ci, np.float32) * A([sx, 1, 1], np.float32); k = np.where((osp == o_) & ((q * q).sum(1) < (r_ * 5) ** 2) & (mt != 2))[0]
        if not len(k): continue
        q = q[k]; i0 = np.argmin((q * q).sum(1)); n0 = N3[k][i0]; q = q - q[i0]; a_, f_, _ = repere(n0); u_, v_ = q @ a_.astype(np.float32), q @ f_.astype(np.float32); an = np.arctan2(v_, u_); rr = np.hypot(u_, v_)
        d = rr / r_ - (.80 + 1.5 * (b2[k] - .5) + 1.1 * (b3[k] - .5) + .45 * (b4[k] - .5) + .18 * np.sin(an * 2 + g)); face = (N3[k] @ n0 > .3)
        trou[k] = np.maximum(trou[k], s_(-d, -.03, .10) * face); bordt[k] = np.maximum(bordt[k], np.exp(-(np.maximum(d, 0) / .22) ** 2) * face); suie[k] = np.maximum(suie[k], np.exp(-np.maximum(d, 0) * 1.1) * face)
        fis = np.exp(-(np.abs(np.sin(an * 1.5 + g * 1.7)) * rr / .010) ** 2) * (d > 0) * s_(2.6 - rr / r_, 0, 1); joint[k] = np.maximum(joint[k], fis * .8 * face)      # fissures
# patine : nuages plus clairs et plus sombres, coulures qui partent des bords
c = melange(c, [.19, .178, .165], s_(b1 * .6 + b2 * .4, .45, .75) * .55 * (mt == 0)); c = melange(c, [.40, .395, .38], s_(b1 * .35 + b2 * .4 + b3 * .25, .56, .74) * .30 * (mt == 0))
rouge = np.zeros(len(P3), np.float32); peint = rouge
# rouille : au bord des tôles, sous les vis, en coulures, plus forte en bas du robot
pied_ = s_(P3[:, 1], 5.5, .3)
rou = s_(b1 * .40 + b2 * .35 + b3 * .25 + .16 * pied_ + .14 * np.exp(-cr / .05) + .10 * np.exp(-sa / .06) + .16 * (trainee - .5) + .10 * suie, .68, .86) * (mt != 2) * A([.85, .7, 0, .35, 1.5, .1], np.float32)[mt]; rou = np.clip(rou, 0, 1)
c = melange(c, np.stack([.235 + .13 * b3, .125 + .055 * b3, .070 + .02 * b3], 1), rou * .80); met *= 1 - .7 * rou; rug += .26 * rou
k_ = est('manchette') & (mt == 0); c = melange(c, [.40, .085, .045], k_ * s_(b1 * .6 + b2 * .4, .42, .66) * .75)      # la bague du poignet, rougie par la chaleur
# usure : arêtes saillantes mises à nu, éraflures ; crasse et suie dans les creux
arete = np.exp(-sa / .012) * s_(b3 * .5 + b2 * .5 + b4 * .25, .38, .72); gros = np.exp(-sa / .034) * s_(b2 * .4 + b3 * .5 + b4 * .3, .68, .84) * .7
nu = np.clip(np.maximum(arete, gros), 0, 1) * A([.9, .45, 0, .8, .7, .8], np.float32)[mt]; ecl = s_(b3 * .30 + b4 * .30 + b2 * .40, .80, .86) * (mt != 2) * .35; nu = np.maximum(nu, ecl * .8); eraf = np.maximum(s_(ray1, .84, .90) * s_(b2, .45, .7), s_(ray2, .86, .91) * s_(b1, .45, .7)) * A([.75, .3, 0, .4, .5, .3], np.float32)[mt]; nu = np.maximum(nu, eraf); nu = np.maximum(nu, bordt * (1 - trou) * .9); nu *= np.where(est('bloc_doigt', 'dos_main', 'talon_pouce', 'coussin'), .35, np.where(est('arceau'), .5, 1))
c = melange(c, np.where((mt == 5)[:, None], A([.70, .54, .27], np.float32), A([.50, .49, .47], np.float32)), nu); met = met + (.95 - met) * nu; rug = rug + (.30 - rug) * nu
# pointe_ = est('corne', 'pic_epaule', 'pic_dos', 'lame', 'ergot', 'griffe', 'griffe_pied', 'eperon', 'pic_epaule', 'aileron')
crasse = np.clip(np.exp(-cr / .028) * .9 + s_(1 - oc, .35, .85) * .75 + s_(trainee, .62, .9) * .28 * (np.abs(N3[:, 1]) < .7), 0, 1) * (.55 + .7 * b2) * (mt != 2); crasse = np.clip(crasse, 0, .92)
c = melange(c, [.045, .042, .04], crasse * .85); rug += crasse * .25; met *= 1 - .5 * crasse
c = melange(c, [.035, .032, .03], np.clip(suie * .45 * (1 - bordt * .8), 0, 1)); c = melange(c, [.012, .011, .011], np.maximum(trou, joint * .92)); met *= 1 - np.maximum(trou, joint * .8); rug = np.maximum(rug, np.maximum(trou, joint) * .85)
bas = s_(P3[:, 1], 1.3, .0) * (mt != 2) * s_(b2 * .5 + b3 * .5, .25, .8); c = melange(c, [.30, .27, .24], bas * .35); rug += bas * .1; met *= 1 - .15 * bas
c *= (.52 + .48 * s_(oc, .1, .8))[:, None]
# lumières : cœur orangé très clair, bords rouge profond
lum = mt == 2; coeur = np.where(lum, s_(sa, .002, .027) * (.55 + .45 * b2), 0); hal = (mt != 2) * 0
e = np.zeros_like(c); e[lum] = (A([.34, .035, .016]) + (A([1.0, .40, .22]) - A([.34, .035, .016])) * coeur[lum][:, None]) * (.85 + .3 * b2[lum])[:, None]; c[lum] *= .6
ch_ = lum & est('cheminee', 'sortie'); e[ch_] *= A([.80, .34, .30]) * (.45 + 1.1 * s_(b2[ch_] * .6 + b1[ch_] * .4, .30, .72))[:, None]      # cheminées : braise trouble derrière la grille
dit('peinture')
# relief : petits coups, rayures, grain, peinture en légère surépaisseur (en mètres)
h = b2 * .0011 + b3 * .0010 + b4 * .0006 - ecl * .0016 - eraf * .0014 + rou * (b4 - .3) * .0022 - joint * .012 - trou * .05 + bordt * (1 - trou) * .008; h *= (mt != 2)
Hh = H(); Hh[M_] = h
def etale(im, k):      # remplit le tour des îlots pour que les réductions de taille ne bavent pas
    m = M_.copy(); im = im.copy()
    for _ in range(k):
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            mm = np.roll(m, (dy, dx), (0, 1)); z = mm & ~m; im[z] = np.roll(im, (dy, dx), (0, 1))[z]; m |= z
    return im
Hh = etale(Hh, 2); gx = (np.roll(Hh, -1, 1) - np.roll(Hh, 1, 1)) * .5 * ech; gy = (np.roll(Hh, -1, 0) - np.roll(Hh, 1, 0)) * .5 * ech; gx[~M_] = 0; gy[~M_] = 0; gx = gx.clip(-.9, .9); gy = gy.clip(-.9, .9)
SENS = H(); k = 1 / np.sqrt(gx ** 2 + gy ** 2 + 1)
def png(n, a):
    a = np.clip(a[::-1] * 255 + .5, 0, 255).astype(np.uint8); hh, w, cc = a.shape; brut = np.concatenate([np.zeros((hh, 1), np.uint8), a.reshape(hh, -1)], 1).tobytes(); bl = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    open(os.path.join(SORTIE, n), 'wb').write(b'\x89PNG\r\n\x1a\n' + bl(b'IHDR', struct.pack('>IIBBBBB', w, hh, 8, 2, 0, 0, 0)) + bl(b'IDAT', zlib.compress(brut, 4)) + bl(b'IEND', b''))
def image(v, fond): a = np.full((N, N, 3), fond, np.float32); a[M_] = v; return etale(a, marge)
png('goliath_couleur.png', image(c, .1)); png('goliath_lumieres.png', image(e, 0)); png('goliath_matiere.png', image(np.stack([oc * .9 + .1, rug.clip(.12, 1), met.clip(0, 1)], 1), .5))
png('goliath_relief.png', np.stack([-gx * k, -gy * k, k], 2) * .5 + .5); dit('textures écrites')

# ---------------- glb : un maillage par pièce mobile, dans le repère de son articulation ; les jumelles sont reflétées
lot = {}
for n in OS:
    lot[n] = ([], [], [], [], {})
    if n in JUMEAU: lot[n + '_d'] = ([], [], [], [], {})
for ip, q, n, uv in tri:
    p = pieces[ip]
    if np.linalg.norm(np.cross(q[1] - q[0], q[2] - q[0])) < 1e-9: continue
    og, R_ = OS[p.os]; q = q - og; n = A([unit(x) for x in n])
    if R_ is not None: q = q @ R_; n = n @ R_
    for cote_, cible in ([(1, p.os)] + ([(-1, p.os + '_d')] if p.os in JUMEAU else []) + ([(-1, p.os)] if p.os in MIROIR and not p.centre else [])):
        q_, n_, u_, I, V = lot[cible]; f = A([cote_, 1, 1]); t = []
        for a in range(3):
            v = q[a] * f; m = n[a] * f; w = uv[a]; k = (tuple(np.round(v, 5)), tuple(np.round(m, 2)), tuple(np.round(w, 2)))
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
    nd.append({'name': n, 'mesh': len(me) - 1}); total += len(I) // 3
j = {'asset': {'version': '2.0'}, 'scene': 0, 'scenes': [{'nodes': [len(nd)]}], 'nodes': nd + [{'name': 'Goliath', 'children': list(range(len(nd)))}], 'meshes': me,
    'materials': [{'name': 'Blindage', 'pbrMetallicRoughness': {'metallicFactor': 1, 'roughnessFactor': 1}}], 'accessors': ac, 'bufferViews': bv, 'buffers': [{'byteLength': len(bloc_)}]}
js = json.dumps(j).encode(); js += b' ' * (-len(js) % 4)
open(os.path.join(SORTIE, 'goliath.glb'), 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(bloc_)) + struct.pack('<I4s', len(js), b'JSON') + js + struct.pack('<I4s', len(bloc_), b'BIN\0') + bloc_)
dit('goliath.glb', total, 'triangles')
with open(os.path.join(SORTIE, 'formes.gd'), 'w', encoding='utf-8', newline='\n') as o:
    o.write('extends RefCounted\n# Fabriqué par source/fabrique.py : enveloppes simples de chaque pièce du boss, pour les collisions.\nconst F := {\n')
    for n in lot:
        b = n.replace('_d', ''); m = A([-1, 1, 1]) if n != b else 1
        o.write('\t"%s": [%s],\n' % (n, ', '.join('[' + ', '.join('%.2f' % v for v in (q * m).reshape(-1)) + ']' for k, q in COL if k == b)))
    o.write('}\n')
