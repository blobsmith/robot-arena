import time; t=time.time()
from modele import *
n=0; os_={}
for p in pieces:
    o=finir(p); k=sum(len(q[0])-2 for q in o); m=k*(1 if p.centre or p.os in SEUL else 2); n+=m; os_[p.os]=os_.get(p.os,0)+m; assert all(np.isfinite(q[0]).all() for q in o),p.nom
print(len(pieces),'pieces',n,'triangles',os_, 'dans le jeu', n+3*sum(os_[k] for k in SEUL), round(time.time()-t,1),'s')
