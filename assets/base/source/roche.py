# Creuse la base ennemie dans la roche de l'astéroïde et écrit ../roche.glb.
# L'air est décrit par des distances (salles, galeries, gouffre), abîmées par du bruit ; la paroi est ensuite maillée (surface nets).
# Mètres, origine au centre de l'aire d'atterrissage, l'entrée vers +Z. À relancer après un changement : python roche.py,
# puis refaire la carte de navigation (voir scripts/base_ennemie.gd).
import json, struct, os
import numpy as np

PAS = 0.75
LO = np.array([-80.0, -37.0, -334.0]); HI = np.array([58.0, 50.0, 96.0])
N = ((HI - LO) / PAS).astype(int) + 1
X, Y, Z = (LO[i] + PAS * np.arange(N[i], dtype=np.float32) for i in range(3))
x = X[:, None, None].astype(np.float32); y = Y[None, :, None].astype(np.float32); z = Z[None, None, :].astype(np.float32)
rng = np.random.default_rng(12)

def bruit(l):      # bruit lisse de longueur d'onde l, entre -1 et 1
    m = []
    for a in (X, Y, Z):
        u = (a - a[0]) / l
        i = np.floor(u).astype(int); f = u - i; f = f * f * (3 - 2 * f)
        w = np.zeros((len(a), i.max() + 2), np.float32)
        w[np.arange(len(a)), i] = 1 - f; w[np.arange(len(a)), i + 1] = f
        m.append(w)
    g = rng.uniform(-1, 1, [w.shape[1] for w in m]).astype(np.float32)
    return np.einsum('ai,bj,ck,ijk->abc', m[0], m[1], m[2], g, optimize=True)

def boule(c, r):      # ellipsoïde, distance approchée en mètres
    q = np.sqrt(((x - c[0]) / r[0]) ** 2 + ((y - c[1]) / r[1]) ** 2 + ((z - c[2]) / r[2]) ** 2)
    g = np.sqrt(((x - c[0]) / r[0] ** 2) ** 2 + ((y - c[1]) / r[1] ** 2) ** 2 + ((z - c[2]) / r[2] ** 2) ** 2)
    return (q * (q - 1.0) / np.maximum(g, 1e-4)).astype(np.float32)

def boite(c, h, rond):
    q = [np.abs(a - b) - k + rond for a, b, k in zip((x, y, z), c, h)]
    d = np.sqrt(sum(np.maximum(a, 0) ** 2 for a in q)) + np.minimum(np.maximum(np.maximum(q[0], q[1]), q[2]), 0) - rond
    return d.astype(np.float32)

def doux(a, b, k):      # union arrondie
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * 0.25

def galerie(pts, r):      # tube autour d'une ligne posée au sol ; rend aussi la hauteur du sol
    best = np.full((len(X), len(Y), len(Z)), 1e3, np.float32); sol = np.zeros((len(X), 1, len(Z)), np.float32)
    plat = np.full((len(X), 1, len(Z)), 1e3, np.float32)
    for a, b in zip(pts[:-1], pts[1:]):
        a = np.array(a, float); b = np.array(b, float); d = b - a
        t = np.clip(((x - a[0]) * d[0] + (z - a[2]) * d[2]) / (d[0] ** 2 + d[2] ** 2), 0, 1).astype(np.float32)
        h = np.sqrt((x - a[0] - t * d[0]) ** 2 + (z - a[2] - t * d[2]) ** 2)
        s = a[1] + t * d[1]
        k = h < plat
        plat = np.where(k, h, plat); sol = np.where(k, s, sol)
    best = np.sqrt(plat ** 2 + (y - sol - 2.7) ** 2) - r
    return best.astype(np.float32), sol.astype(np.float32)

# ------------------------------------------------------------ plan (le même que dans scripts/base_ennemie.gd)
G1 = [(0, 0, -18), (-12, 0, -44), (-10, 0, -66), (4, 0, -84), (7, 0, -104)]
G2 = [(12, 0, -154), (28, -1, -178), (30, -2, -198), (16, -3, -218), (0, -4, -244)]
G3 = [(-30, -4, -272), (-50, -4, -256), (-57, -3, -218), (-46, -1, -186), (-34, 0, -164), (-14, 0, -150)]

b1, b2, b3 = bruit(15.0), bruit(6.0), bruit(2.5)
fin = b1 * 1.9 + b2 * 0.9 + b3 * 0.42 + 0.16 * np.sin(y * 2.1 + b1 * 5.0)
petit = 0.55 * fin

salles = []      # (distance, sol)
salles.append((doux(boule((0, 7, 2), (27, 15, 33)), np.sqrt(x ** 2 + ((y - 8) / 0.82) ** 2) - 14.0 + np.maximum(6 - z, 0), 5.0) + fin, 0.0))      # aire d'atterrissage et sa bouche
salles.append((boule((8, 7, -129), (37, 19, 38)) + fin, 0.0))      # la mine
salles.append((boule((30, 2, -198), (15, 10, 15)) + petit, -2.0))  # carrefour
arene = doux(boule((0, 4, -278), (44, 27, 45)), boite((0, 5, -323), (8.5, 10.5, 12), 2.0), 3.0) + fin
for i in range(6):      # piliers de roche : des abris
    a = np.radians(30 + 60 * i); cx, cz = 25 * np.sin(a), -278 + 25 * np.cos(a)
    pil = np.sqrt((x - cx) ** 2 + (z - cz) ** 2) - (2.7 + 0.012 * (y - 6) ** 2) - 0.8 * fin
    arene = np.maximum(arene, -pil)
salles.append((arene, -4.0))
for g, r in ((G1, 5.2), (G2, 5.2), (G3, 4.9)):
    d, s = galerie(g, r)
    salles.append((np.minimum(d + petit, d + 1.1), s))

grain = 0.10 * b3 + 0.05 * b2
air = None; sols = None
for d, s in salles:
    v = np.maximum(d, (s - y) + grain)
    air = v if air is None else doux(air, v, 1.2)
# le gouffre qui coupe la mine en deux
gouffre = np.maximum(boite((8, -20, -129), (60, 24, 7.0), 1.0) + 0.7 * fin, boule((8, 2, -129), (36, 60, 60)) + fin)
air = np.minimum(air, gouffre)
# la face de l'astéroïde, dehors
face = 58.0 + 5.0 * b1 + 2.4 * b2 + 0.8 * b3 - 0.006 * (x ** 2 + (y - 6) ** 2) - z
air = doux(air, face, 4.0).astype(np.float32)
air[:, :, 0] = 1; air[0] = np.maximum(air[0], 0); 
air[0][:, Z < 40] = 1; air[-1][:, Z < 40] = 1; air[:, 0][:, Z < 40] = 1; air[:, -1][:, Z < 40] = 1

# ------------------------------------------------------------ maillage : un point par case traversée par la paroi
f = air
s = f < 0
c = [s[i:f.shape[0] - 1 + i, j:f.shape[1] - 1 + j, k:f.shape[2] - 1 + k] for i in (0, 1) for j in (0, 1) for k in (0, 1)]
n = sum(a.astype(np.int8) for a in c)
cases = np.argwhere((n > 0) & (n < 8))
num = np.full(n.shape, -1, np.int32); num[tuple(cases.T)] = np.arange(len(cases))
som = np.zeros((len(cases), 3)); cpt = np.zeros(len(cases))
coins = np.array([(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)])
for a in range(8):
    for b in range(a + 1, 8):
        if np.abs(coins[a] - coins[b]).sum() != 1: continue
        va = f[tuple((cases + coins[a]).T)]; vb = f[tuple((cases + coins[b]).T)]
        m = (va < 0) != (vb < 0)
        t = np.where(m, va / np.where(m, va - vb, 1), 0)[:, None]
        som += np.where(m[:, None], coins[a] + t * (coins[b] - coins[a]), 0); cpt += m
P = cases + som / cpt[:, None]
tri = []
for ax in range(3):
    u, w = (ax + 1) % 3, (ax + 2) % 3
    d = np.zeros(3, int); d[ax] = 1
    sl = tuple(slice(1 if i != ax else 0, -1) for i in range(3))
    p = s[sl]; q = np.roll(s, -1, ax)[sl]
    e = np.argwhere(p != q); e += np.array([1 if i != ax else 0 for i in range(3)])
    du = np.zeros(3, int); du[u] = 1; dw = np.zeros(3, int); dw[w] = 1
    ok = (e[:, ax] < f.shape[ax] - 1)
    e = e[ok]
    v = [num[tuple((e - o).T)] for o in (du + dw, dw, 0 * du, du)]
    sens = s[tuple(e.T)]
    q4 = np.stack(v, 1); q4[sens] = q4[sens][:, ::-1]
    q4 = q4[(q4 >= 0).all(1)]
    tri.append(q4[:, [0, 1, 2]]); tri.append(q4[:, [0, 2, 3]])
T = np.concatenate(tri)

def lit(p):      # valeur du champ en un point quelconque (coordonnées de grille)
    p = np.clip(p, 0, np.array(f.shape) - 1.001); i = p.astype(int); t = p - i; r = 0
    for k in coins: r = r + f[tuple((i + k).T)] * np.prod(np.where(k, t, 1 - t), 1)
    return r
G = np.stack([lit(P + d) - lit(P - d) for d in np.eye(3) * 0.8], 1)
NOR = -G / np.maximum(np.linalg.norm(G, axis=1), 1e-6)[:, None]      # vers l'air
occ = sum(np.clip(-lit(P + NOR * k / PAS) / k, 0, 1) for k in (1.5, 4.0, 8.0)) / 3      # creux : plus sombres
OCC = np.clip(0.25 + 1.0 * occ, 0, 1)
W = (P * PAS + LO).astype(np.float32)
# sens des triangles : la face avant regarde l'air (glTF : sens inverse des aiguilles)
fn = np.cross(W[T[:, 1]] - W[T[:, 0]], W[T[:, 2]] - W[T[:, 0]])
mal = (fn * NOR[T].mean(1)).sum(1) < 0
T[mal] = T[mal][:, ::-1]

# ------------------------------------------------------------ morceaux, pour ne dessiner que ce qu'on voit
cen = W[T].mean(1)
cle = np.floor(cen[:, 2] / 46).astype(int) * 100 + (np.floor((cen[:, 0] + 24) / 60)).astype(int)
noeuds, mailles, vues, acc, blob = [], [], [], [], b''
def ajoute(a, cible, ct, ty, mm=False, norm=False):
    global blob
    blob += b'\0' * (-len(blob) % 4)
    vues.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, "target": cible}); blob += a.tobytes()
    d = {"bufferView": len(vues) - 1, "componentType": ct, "count": len(a), "type": ty}
    if norm: d["normalized"] = True
    if mm: d["min"] = a.min(0).tolist(); d["max"] = a.max(0).tolist()
    acc.append(d); return len(acc) - 1
for k in np.unique(cle):
    t = T[cle == k]; g, inv = np.unique(t, return_inverse=True)
    col = np.repeat((OCC[g] * 255).astype(np.uint8)[:, None], 4, 1); col[:, 3] = 255
    pr = {"attributes": {"POSITION": ajoute(W[g], 34962, 5126, "VEC3", True), "NORMAL": ajoute(NOR[g].astype(np.float32), 34962, 5126, "VEC3"),
        "COLOR_0": ajoute(col, 34962, 5121, "VEC4", norm=True)}, "indices": ajoute(inv.reshape(-1).astype(np.uint32), 34963, 5125, "SCALAR")}
    mailles.append({"name": "Roche%d" % len(mailles), "primitives": [pr]}); noeuds.append({"name": "Roche%d" % len(noeuds), "mesh": len(mailles) - 1})
blob += b'\0' * (-len(blob) % 4)
j = json.dumps({"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": list(range(len(noeuds)))}], "nodes": noeuds, "meshes": mailles,
    "bufferViews": vues, "accessors": acc, "buffers": [{"byteLength": len(blob)}]}).encode()
j += b' ' * (-len(j) % 4)
with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'roche.glb'), 'wb') as o:
    o.write(struct.pack('<III', 0x46546C67, 2, 28 + len(j) + len(blob)) + struct.pack('<II', len(j), 0x4E4F534A) + j + struct.pack('<II', len(blob), 0x004E4942) + blob)
print(len(W), 'points', len(T), 'triangles', len(mailles), 'morceaux', len(blob) // 1024, 'Ko')
