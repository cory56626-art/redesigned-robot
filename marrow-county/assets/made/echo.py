"""What was in the Repeater's throat, and what can be made of it: three pale pipes run together; and the same three down in
an empty tin, with fence wire to hold them.   python assets/made/echo.py"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field import made, wild, twist_wrap
import notebook

stone, stonelow, dark = (.62, .58, .48), (.44, .40, .32), (.035, .032, .03)
wire = (.36, .345, .32)


def pipes(s, at, k, lie=False):
    """at: where the foot of the middle one is. lie: along the ground, for what's lying about"""
    def put(p):
        x, y, z = p
        return (at[0] + x * k, at[1] + y * k, at[2] + z * k) if not lie else (at[0] + (y - .5) * k, at[1] + (z + .085) * k, at[2] + x * k)
    for x, long, z in ((-.125, .70, .012), (0, 1.0, .03), (.125, .82, .006)):
        n = 8
        path = [put((x * (1 - .12 * i / (n - 1)) + .006 * math.sin(i * 2.3 + x * 30), long * i / (n - 1), z + .018 * math.sin(i * .8))) for i in range(n)]
        s.tube(path, [(.056 + .010 * math.sin(i * 2.1 + x * 40)) * k * (1.25 if i == 0 else 1) for i in range(n)], 8, stone, .16, rough=.05, capc=dark)
        for u in (.36, .54, .72):
            y = long * u
            s.tube([put((x * .94, y, z + .050)), put((x * .94, y, z + .073))], .025 * k, 6, dark, .05)
    # where they've grown into one another
    for y in (.16, .52):
        s.tube([put((-.17, y, .0)), put((-.05, y + .03, .012)), put((.06, y - .01, .012)), put((.17, y + .02, .0))], [.03 * k, .062 * k, .058 * k, .028 * k], 7, stonelow, .2, rough=.12)


def reed():
    s = made.Shape(431)
    pipes(s, (0, 0, 0), .62, lie=True)
    return s


def echotin():
    s = notebook.tin()
    pipes(s, (0, .07, -.02), .64)
    # wire: round the tin twice, and up over the pipes to keep them in it
    twist_wrap(s, (0, .245, 0), (0, 1, 0), .236, .06, 3, .012, wire, wobble=.005)
    for a in (.5, 2.2, 4.0, 5.6):
        x, z = .232 * math.cos(a), .232 * math.sin(a)
        s.tube([(x, .24, z), (x * 1.02, .43, z * 1.02), (x * .55, .50, z * .45), (x * .30, .47, z * .30 - .01)], .010, 5, wire, .12)
    twist_wrap(s, (0, .485, -.01), (0, 1, 0), .118, .05, 3, .011, wire, wobble=.004)
    return s


if __name__ == '__main__':
    os.makedirs(wild.props.OUT, exist_ok=True)
    for name, fn in [('reed', reed), ('echotin', echotin)]:
        if len(sys.argv) > 1 and name not in sys.argv[1:]:
            continue
        wild.WILD[name] = (fn, dict(px=512, ao=.55, sat=.92, tris=1900, fine=6., grime=.45))
        wild.one(name)
