import time; t0_ = time.time()
from modele import *
n = {}; faux = []
for p in pieces:
    o = finir(p); n[p.os] = n.get(p.os, 0) + sum(len(q[0]) - 2 for q in o) * (1 if p.centre else 2)
    if not all(np.isfinite(q[0]).all() for q in o): faux.append((p.os, p.nom))
print(len(pieces), 'pièces', n, sum(n.values()), faux, round(time.time() - t0_, 1), 's')
