"""Creek stones bedded in ash, with split logs and blackened ends."""
import os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field import made, wild, loft, split, bark


def firepit():
    s=made.Shape(779)
    char=(.027,.019,.014)
    # A bank of grey ash, and the hollow in its centre.
    s.tube([(0,0,0),(0,.097,0)],[1.61,1.53],19,(.112,.098,.081),.29,capc=char)
    for i in range(13):
        a=i*math.tau/13
        h=s.rng.uniform(.41,.69)
        r=s.rng.uniform(1.43,1.56)
        rings=[]
        for y,k in [(.0,.84),(.23,1.05),(.72,.98),(.94,.63),(1,.26)]:
            points=[]
            for j in range(7):
                b=j*math.tau/7+.22*i
                q=r+k*.339*math.sin(b)
                t=k*.415*math.cos(b)
                points.append((q*math.cos(a)-t*math.sin(a),y*h+s.rng.uniform(-.043,.034),
                               q*math.sin(a)+t*math.cos(a)))
            rings.append(points)
        shade=s.rng.uniform(.12,.255)
        loft(s,rings,(shade,shade*.974,shade*.91),.27)
    for i in range(21):
        x,z=s.rng.uniform(-.78,.78),s.rng.uniform(-.78,.78)
        s.tube([(x,.122,z),(x+.14,.105,z+.06)],.078,5,(.11,.11,.104),.53,rough=.32)
    for i in range(6):
        a=i*math.tau/6
        def at(r,y,q):
            return (r*math.cos(a)-q*math.sin(a),y,r*math.sin(a)+q*math.cos(a))
        s.tube([at(1.245,.28,0),at(.85,.44,.08),at(.2,.79,.18),at(-.065,.91,.21)],
               [.18,.196,.179,.132],8,bark,.32,rough=.12,capc=split)
        s.tube([at(.359,.708,.16),at(.135,.854,.196),at(-.102,.952,.219)],
               [.19,.167,.145],8,char,.48,rough=.15)
        for q in [-.1,.07]:
            s.tube([at(1.22,.426,q),at(.83,.61,q+.08),at(.3,.893,q+.162)],
                   [.012,.039,.017],5,(.25,.157,.072),.23)
    return s


if __name__=="__main__":
    os.makedirs(wild.props.OUT,exist_ok=True)
    wild.WILD["campfire"]=(firepit,dict(px=512,ao=.68,sat=.78,tris=2400,fine=6.,grime=.78))
    wild.one("campfire")
