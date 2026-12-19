# Cartes de la Lune (couleur, relief) et de la Terre vues de l'espace, fabriquées par calcul (aucune photo).
# python cartes.py <dossier de sortie> : écrit des images brutes RGB, converties ensuite en webp par convertir.gd
import numpy as np, sys, os
out = sys.argv[1]
rng = np.random.default_rng(11)

def sphere(W, H):
    lon = (np.arange(W, dtype=np.float32) + .5) / W * 2 * np.pi - np.pi
    lat = np.pi / 2 - (np.arange(H, dtype=np.float32) + .5) / H * np.pi
    cl = np.cos(lat)[:, None]
    return lon, lat, np.stack([cl * np.sin(lon)[None], np.broadcast_to(np.sin(lat)[:, None], (H, W)), cl * np.cos(lon)[None]], -1).astype(np.float32)

L = rng.random((64, 64, 64), dtype=np.float32)
def noise(p):
    i = np.floor(p).astype(np.int32); f = p - i; f = f * f * (3 - 2 * f); i &= 63; j = (i + 1) & 63
    x0, y0, z0 = i[..., 0], i[..., 1], i[..., 2]; x1, y1, z1 = j[..., 0], j[..., 1], j[..., 2]
    fx, fy, fz = f[..., 0], f[..., 1], f[..., 2]
    a = (L[x0, y0, z0] * (1 - fx) + L[x1, y0, z0] * fx) * (1 - fy) + (L[x0, y1, z0] * (1 - fx) + L[x1, y1, z0] * fx) * fy
    b = (L[x0, y0, z1] * (1 - fx) + L[x1, y0, z1] * fx) * (1 - fy) + (L[x0, y1, z1] * (1 - fx) + L[x1, y1, z1] * fx) * fy
    return a * (1 - fz) + b * fz
def fbm(p, o):
    v = 0; a = .5
    for k in range(o): v = v + a * noise(p + 7.3 * k); p = p * 2.03; a *= .5
    return v
def sm(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def save(n, a): (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8).tofile(os.path.join(out, n))

# ---- Lune
W, H = 4096, 2048
lon, lat, P = sphere(W, H)
h = fbm(P * 2.5 + 20, 8) * .06
alb = .50 + .22 * (fbm(P * 5 + 3, 7) - .5)
def crater(r, depth, fresh, soft=1.):
    global h, alb
    c = rng.normal(size=3); c /= np.linalg.norm(c)
    la, lo = np.arcsin(c[1]), np.arctan2(c[0], c[2])
    R = r * (9 if fresh > .8 else 2.4)
    y0, y1 = max(0, int((np.pi / 2 - la - R) / np.pi * H)), min(H, int((np.pi / 2 - la + R) / np.pi * H) + 2)
    cm = min(np.cos(min(abs(la) + R, 1.57)), 1); half = np.pi if cm < .05 else min(np.pi, R / cm)
    n = int(half / np.pi * W / 2) + 1; xc = int((lo + np.pi) / (2 * np.pi) * W)
    xs = np.arange(xc - n, xc + n + 1) % W if 2 * n + 1 < W else np.arange(W)
    ix = np.ix_(np.arange(y0, y1), xs); p = P[ix]
    d = np.sqrt(np.maximum(((p - c.astype(np.float32)) ** 2).sum(-1), 1e-12)) / r
    old = h[ix]
    wob = 1 + .10 * (noise(p * 3 / r + 5) - .5) if r > .008 else 1
    e = d * wob
    bowl = np.maximum(e * e - 1, -.72)
    if r > .035: bowl = bowl + .35 * np.exp(-(e / .16) ** 2)              # piton central
    rim = .32 * np.exp(-((e - 1) / .16) ** 2) + .12 * np.exp(-np.maximum(e - 1, 0) * 2.2) * (e > 1)
    k = 1 - sm(.75, 1.05, e)
    h[ix] = old * (1 - k * .8) + k * .8 * (old.mean()) + np.where(e < 1, bowl * depth, 0) + rim * depth
    g = np.exp(-np.maximum(e - .9, 0) * 2.0) * .10 * fresh
    if fresh > .8:                                                          # jeune : traînées claires
        t = np.cross(c, [0, 1, .01]); t /= np.linalg.norm(t); b = np.cross(c, t)
        an = np.arctan2(p @ t.astype(np.float32), p @ b.astype(np.float32)); s = rng.random() * 50
        ray = noise(np.stack([np.cos(an) * 6 + s, np.sin(an) * 6 + s, d * .25], -1)); ray = sm(.55, .85, ray)
        g = g + ray * .26 * np.exp(-e / 3.2) * (e > .8)
    alb[ix] = alb[ix] + g
for r in np.sort(.02 * rng.power(1, 420) ** -.55)[::-1]: crater(min(r, .13), .16 * min(r, .13) ** .8, .2)
m = fbm(P * 1.15 + np.array([4, 9, 2], np.float32), 6) + .10 * P[..., 2] + .05 * P[..., 0]
q = np.quantile(m[H // 5:-H // 5], .70); mare = sm(q, q + .025, m + .05 * (fbm(P * 14, 4) - .5))
large = sm(q - .004, q + .06, m); h = h * (1 - .9 * large) + large * (.020 + .004 * fbm(P * 12 + 9, 5)); alb = alb * (1 - mare) + mare * (.20 + .12 * (fbm(P * 6 + 30, 6) - .4))
for i, r in enumerate(np.sort(np.minimum(.0021 * rng.random(52000) ** -.54, .06))[::-1]):
    crater(r, .20 * r ** .92, 1. if (i in range(4, 60, 5)) else rng.random() * .6)
alb += .05 * (fbm(P * 60, 4) - .47)
gy, gx = np.gradient(h); gx = gx / (2 * np.pi / W) / np.maximum(np.cos(lat), .05)[:, None]; gy = -gy / (np.pi / H)
n = np.stack([-gx * 1.1, -gy * 1.1, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
save("lune_relief.raw", n * .5 + .5)
save("lune_couleur.raw", np.clip(alb, .05, 1)[..., None] * np.array([1.02, 1., .965]))

# ---- Terre : continents à grands traits, côtes irrégulières, déserts, glaces et nuages
W, H = 2048, 1024
lon, lat, P = sphere(W, H)
C = [[(-168,66),(-125,70),(-95,72),(-80,66),(-64,60),(-56,52),(-66,44),(-75,38),(-81,30),(-81,25),(-90,30),(-97,26),(-97,20),(-88,21),(-87,16),(-83,10),(-78,8),(-85,11),(-95,16),(-106,22),(-114,31),(-123,38),(-124,48),(-135,58),(-152,60),(-165,60)],
 [(-78,9),(-62,11),(-50,1),(-35,-6),(-39,-18),(-48,-27),(-58,-37),(-66,-46),(-69,-55),(-75,-48),(-71,-30),(-71,-18),(-81,-5)],
 [(-17,15),(-16,24),(-9,32),(-5,36),(10,37),(20,32),(32,31),(38,20),(43,12),(51,12),(41,-2),(40,-15),(33,-26),(27,-34),(18,-34),(12,-17),(9,-1),(8,5),(-8,5)],
 [(-9,37),(-9,43),(-1,46),(4,52),(9,55),(6,60),(15,68),(28,71),(45,68),(70,72),(105,77),(140,73),(178,68),(163,60),(157,52),(142,55),(130,43),(122,39),(121,30),(108,20),(107,10),(100,13),(103,2),(98,10),(92,22),(80,14),(77,8),(72,20),(58,25),(50,29),(58,20),(45,13),(35,29),(36,36),(27,37),(23,38),(17,41),(12,44),(16,39),(8,44),(2,42),(0,38)],
 [(114,-22),(122,-17),(131,-12),(137,-16),(142,-11),(146,-19),(153,-27),(150,-37),(140,-38),(130,-32),(116,-34)],
 [(-52,60),(-42,61),(-22,70),(-20,80),(-40,83),(-68,78),(-54,70)], [(44,-25),(50,-15),(47,-25)], [(96,5),(106,-6),(115,-9),(119,1),(112,6),(104,-1)], [(130,-1),(141,-3),(150,-10),(138,-8)], [(131,33),(141,36),(144,44),(139,38)], [(-5,50),(1,52),(-3,58),(-6,56)]]
LO = np.degrees(np.broadcast_to(lon, (H, W))) + 9 * (fbm(P * 9 + 3, 5) - .47); LA = np.degrees(np.broadcast_to(lat[:, None], (H, W))) + 8 * (fbm(P * 9 + 33, 5) - .47)
land = np.zeros((H, W), bool)
for c in C:
    ins = np.zeros((H, W), bool)
    for (x0, y0), (x1, y1) in zip(c, c[1:] + c[:1]):
        if y0 != y1: ins ^= ((y0 > LA) != (y1 > LA)) & (LO < (x1 - x0) * (LA - y0) / (y1 - y0) + x0)
    land |= ins
land |= LA < -72
al = np.abs(LA); t = fbm(P * 7 + 50, 6)[..., None]
col = np.array([.10, .20, .06]) * (1 - t) + np.array([.20, .25, .10]) * t
des = (np.exp(-((al - 24) / 9) ** 2) * sm(.35, .6, t[..., 0]))[..., None]; col = col * (1 - des) + np.array([.62, .46, .28]) * des
ice = sm(60, 72, al + 10 * (t[..., 0] - .5))[..., None]; col = col * (1 - ice) + .85 * ice
sea = np.array([.012, .05, .16]) + np.array([.0, .05, .07]) * fbm(P * 4, 4)[..., None]; si = sm(72, 78, al)[..., None]; sea = sea * (1 - si) + .8 * si
col = np.where(land[..., None], col, sea)
w = np.stack([fbm(P * 3 + 11, 4), fbm(P * 3 + 47, 4), fbm(P * 3 + 83, 4)], -1) - .47
cl = fbm(P * np.array([4, 9, 4], np.float32) + w * 9, 8); cl = sm(.46, .68, cl + .07 * np.cos(np.radians(al) * 6))[..., None] * .93
save("terre_couleur.raw", np.sqrt(col * (1 - cl) + cl * .95))
