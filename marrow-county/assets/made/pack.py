"""A split-willow pack with ash stays, lashings and a rubbed leather lid."""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field import made, wild, twist_wrap, loft, heart, bark, split, twine


def pack():
    s = made.Shape(772)
    willow, old = (.265,.163,.078), (.126,.068,.036)
    def ring(y, w, d, wave=0):
        a = math.pi / 10
        def round_off(x):
            return math.copysign(abs(x)**.68, x)
        return [(w*round_off(math.cos(i*a)), y+.012*math.sin(i*2*a),
                 d*round_off(math.sin(i*a))*(1+wave*(-1)**i)) for i in range(20)]
    # Alternate in front of and behind the uprights.
    loft(s,[ring(.03,.52,.26), ring(.18,.66,.35), ring(1.32,.73,.425), ring(1.51,.63,.35)],bark,.22)
    for i in range(14):
        y=.12+.093*i
        w,d=.662+i*.006,.36+i*.006
        loft(s,[ring(y,w,d,.045*(-1)**i),ring(y+.075,w,d,.045*(-1)**i)],
             willow if i%4 else twine,.25,cap=False)
    for i in range(0,20,2):
        s.tube([ring(.07,.62,.33)[i],ring(.33,.68,.377)[i],ring(1.47,.758,.45)[i]],
               .022,5,heart,.14)
    loft(s,[ring(1.345,.775,.48),ring(1.47,.756,.485),ring(1.59,.63,.38),
            ring(1.615,.46,.28)],old,.15)
    for side in [-1,1]:
        x = side*.446
        s.tube([(x,0,-.28),(x*.97,.82,-.355),(x,1.72,-.34)],.044,7,bark,.12,capc=split)
        twist_wrap(s,(x,1.57,-.34),(0,1,0),.047,.12,4,.017,twine,sides=5,steps_per_turn=7)
        s.tube([(x,.21,-.34),(x,.4,-.58),(x,.99,-.76),(x,1.38,-.61),(x,1.5,-.36)],
               .053,7,old,.18)
        x=side*.32
        s.tube([(x,1.6,-.24),(x,1.64,.2),(x,1.53,.45),(x,1.25,.47),
                (x,1.04,.436),(x,.17,.35),(x,.045,.18)],.041,6,bark,.17)
        s.tube([(x-.09,1.1,.465),(x+.09,1.1,.465)],.028,7,split,.12)
    return s


if __name__=='__main__':
    os.makedirs(wild.props.OUT,exist_ok=True)
    wild.WILD['wovenpack']=(pack,dict(px=512,ao=.62,sat=.84,tris=2900,fine=7.,grime=.73))
    wild.one('wovenpack')
