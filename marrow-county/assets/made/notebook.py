"""blender -b -t 4 -P assets/made/notebook.py. Same timber and flint as field.py."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field import made, wild, twist_wrap, loft, heart, bark, split, flint, twine

def haft(s, height, grip):
    s.tube([(0,0,0),(.004,.06,0),(-.01,grip,0),(.013,height*.62,.008),
            (0,height-.23,.005),(0,height,0)], [.064,.085,.072,.077,.089,.082],
           10,heart,.22,rough=.04,capc=split)
    for i in range(6):
        a=i*math.pi/3
        x,z=.074*math.sin(a),.074*math.cos(a)
        s.tube([(x,.1,z),(x+.012,height*.62,z+.009),(x,height-.23,z)],[.001,.008,.002],4,bark,.23)
    twist_wrap(s,(0,grip,0),(0,1,0),.078,.24,7,.019,bark,wobble=.004)

def spear():
    s=made.Shape(76)
    haft(s,4.55,1.24)
    # Two chipped edges and a high central ridge above the split shaft.
    rings=[]
    for y,width in [(4.36,.047),(4.52,.12),(4.57,.17),(4.72,.147),(4.89,.096),(5.16,.003)]:
        rings.append([(x*width,y+s.rng.uniform(-.014,.014),z*min(.062,width)) for x,z in
                      [(-1,0),(-.45,.71),(.06,1),(.61,.56),(1,0),(.38,-.75),(-.08,-1),(-.5,-.61)]])
    loft(s,rings,flint,.35)
    twist_wrap(s,(0,4.41,0),(0,1,0),.099,.32,9,.021,twine,wobble=.008)
    for side in [-1,1]:
        s.tube([(0,4.31,.085*side),(-.135,4.54,0),(0,4.71,-.08*side),(.135,4.54,0),(0,4.31,.085*side)],.023,6,twine,.12)
    return s

def mallet():
    s=made.Shape(260)
    haft(s,1.48,.26)
    s.tube([(0,1.25,z) for z in [-.42,-.38,-.22,0,.24,.34,.38]],
           [.148,.208,.207,.168,.196,.176,.124],10,flint,.26,rough=.08,capc=(.32,.31,.27))
    for side in (-1,1):
        for i in range(4):
            z=(i-1.5)*.045
            s.tube([(0,.96,z),(.194*side,1.18,-z),(.181*side,1.35,z),(0,1.49,-z)],.023,6,twine,.14)
    twist_wrap(s,(0,.986,0),(0,1,0),.096,.146,4,.022,twine)
    return s

def pebbles():
    s=made.Shape(391)
    for x,y,z,r in [(-.135,.07,0,.14),(.12,.061,.054,.116),(.064,.062,-.134,.094)]:
        s.tube([(x,y+r*d,z) for d in (-.49,-.18,.3,.55)],[r*.67,r,r*.92,r*.47],8,(.29,.28,.24),.28,rough=.18)
    return s

def tin(bound=False):
    s=made.Shape(123)
    rust=(.31,.126,.049)
    metal=(.29,.265,.205)
    rings=[]
    for y,r in [(0,.217),(.022,.233),(.046,.219),(.21,.224),(.382,.217),(.41,.23),(.438,.23),(.438,.207),(.055,.202)]:
        rings.append([(r*math.cos(a*.314159),y,r*math.sin(a*.314159)) for a in range(20)])
    loft(s,rings,metal,.17,capc=(.085,.073,.058))
    for y in [.07,.113,.153,.285,.331]:
        s.tube([(0,y,0),(0,y+.015,0)],.225,16,rust if y==.113 else metal,.25,cap=False)
    if bound:
        twist_wrap(s,(0,.267,0),(0,1,0),.24,.142,5,.019,twine,wobble=.006)
        s.tube([(-.236,.26,0),(-.24,.47,.01),(-.083,.584,.05),(.13,.542,.016),(.237,.42,.01),(.24,.26,0)],.021,6,twine,.11)
    return s

if __name__=='__main__':
    os.makedirs(wild.props.OUT,exist_ok=True)
    for name,fn in [('stonespear',spear),('mallet',mallet),('pebbles',pebbles),('emptytin',tin),('tripline',lambda:tin(True))]:
        wild.WILD[name]=(fn,dict(px=512,ao=.58,sat=.86,tris=1700,fine=6.,grime=.72))
        wild.one(name)
