import os,sys
import numpy as np
sys.path.insert(0,'/home/user/redesigned-robot/marrow-county/assets/people')
import fold
def lay(c):
    c.v[:,1]-=c.v[:,1].min(); return c
src=fold.BUILD
def out(n,c):
    fold.BUILD='/tmp/claude-0/s/464403850192/scratchpad/iconbuild'; os.makedirs(fold.BUILD+'/props',exist_ok=True)
    fold.write('icon_'+n,lay(c)); fold.BUILD=src
def plain(n):
    c=fold.read(n); c.v0=c.v.copy(); return c
for n in ('workcoat','oilskin','hidecoat'): out(n,fold.hung('wear_'+n))
for n in ('platevest','deputyvest','chaps','waders','hideleggings'): out(n,plain('wear_'+n))
