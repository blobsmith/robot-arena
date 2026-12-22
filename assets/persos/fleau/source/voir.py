import time; t=time.time()
from modele import *
n=0; pire=[]
for p in pieces:
    o=finir(p); k=sum(len(q[0])-2 for q in o); n+=k*(1 if p.centre else 2); pire.append((k,p.nom)); assert all(np.isfinite(q[0]).all() for q in o),p.nom
print(len(pieces),'pieces',n,'triangles',round(time.time()-t,1),'s',sorted(pire)[-6:])
