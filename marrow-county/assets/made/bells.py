"""What was swinging in the Bellwether; and what can be made of it: the same thing, hung in a bell cut out of a bit of car, on
a stick.   python assets/made/bells.py"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field import made, wild, loft, twist_wrap, heart, bark, split, twine

stone, stonelow, iron = (.50, .475, .40), (.30, .285, .24), (.10, .095, .09)
paint, steel, edge, dark = (.075, .175, .205), (.145, .138, .130), (.36, .346, .31), (.022, .020, .019)
PROFILE = [(-.02, .040), (.05, .046), (.40, .036), (.86, .040), (1.04, .052), (1.09, .150), (1.18, .232), (1.32, .240), (1.43, .176), (1.46, .070)]  # a rod, and a lump the size of your fist, square at the bottom


def tongue(s, at, way, k):
    """at: where it hangs from; way: which way it hangs; k: how big"""
    x, y, z = at
    s.tube([(x + way[0] * d * k, y + way[1] * d * k, z + way[2] * d * k) for d, _ in PROFILE], [r * k for _, r in PROFILE], 8, stone, .2, rough=.10, capc=stonelow)
    # two iron straps, for whatever that's worth
    for d, r in ((.97, .066), (.10, .062)):
        s.tube([(x + way[0] * e * k, y + way[1] * e * k, z + way[2] * e * k) for e in (d - .035, d + .035)], r * k, 8, iron, .15)


def clapper():
    s = made.Shape(511)
    # on its side, where it's rolled to
    tongue(s, (-.70, .16, .02), (.997, .02, .05), .84)
    # and the ring it hung by
    s.tube([(-.78 + .085 * math.cos(a), .155 + .085 * math.sin(a), .02) for a in [i * math.pi / 5 for i in range(11)]], .022, 6, iron, .15)
    s.tube([(-.86, .12, .05), (-1.0, .05, .12), (-1.12, .022, .06), (-1.22, .020, .13)], [.02, .02, .02, .014], 6, twine, .12)
    return s


def handbell():
    s = made.Shape(512)
    s.tube([(0, 0, 0), (.004, .05, 0), (-.006, .24, .004), (.006, .44, 0), (0, .62, 0), (0, .70, 0)], [.058, .076, .064, .070, .074, .050], 10, heart, .22, rough=.05, capc=split)
    for i in range(5):
        a = i * math.pi * .4
        x, z = .066 * math.sin(a), .066 * math.cos(a)
        s.tube([(x, .08, z), (x * .95, .30, z * .95), (x, .58, z)], [.002, .007, .002], 4, bark, .2)
    twist_wrap(s, (0, .22, 0), (0, 1, 0), .072, .20, 7, .015, twine, wobble=.004)
    # seven bits of a wing, beaten round and lapped one over the next
    n, sheet = 7, [(.63, .085), (.68, .150), (.78, .188), (.95, .212), (1.10, .252), (1.20, .315), (1.225, .322)]
    for i in range(n):
        a, b = 2 * math.pi * (i - .06) / n, 2 * math.pi * (i + 1.08) / n
        out = []
        lift = .010 + .010 * (i % 2)
        for y, r in sheet:
            y2 = y + (s.rng.uniform(-.014, .014) if y > 1.15 else 0)
            out.append([(math.cos(w) * (r + lift * (1.6 if j == 2 else 1)), y2, math.sin(w) * (r + lift * (1.6 if j == 2 else 1))) for j, w in enumerate((a, (a + b) / 2, b))])
        v = [p for q in out for p in q]
        f = [[k * 3 + j, (k + 1) * 3 + j, (k + 1) * 3 + j + 1, k * 3 + j + 1] for k in range(len(sheet) - 1) for j in range(2)]
        s.add(v, f, paint if i in (1, 4) else steel, .22)
        # (and pinned)
        for y, r in ((.80, .192), (1.06, .240)):
            w = b - .10
            s.tube([(math.cos(w) * (r + .012), y, math.sin(w) * (r + .012)), (math.cos(w) * (r + .040), y, math.sin(w) * (r + .040))], .020, 6, edge, .15)
    # the inside of it, and the edge
    inner = [[(math.cos(2 * math.pi * k / 14) * (r - .018), y, math.sin(2 * math.pi * k / 14) * (r - .018)) for k in range(14)][::-1] for y, r in sheet]
    v = [p for q in inner for p in q]
    s.add(v, [[k * 14 + j, (k + 1) * 14 + j, (k + 1) * 14 + (j + 1) % 14, k * 14 + (j + 1) % 14] for k in range(len(sheet) - 1) for j in range(14)], dark, .1)
    s.add(inner[0], [list(range(14))[::-1]], dark)
    s.tube([(math.cos(2 * math.pi * k / 21) * .328, 1.222 + .008 * math.sin(k * 2.4), math.sin(2 * math.pi * k / 21) * .328) for k in range(22)], .017, 6, edge, .22)
    # wire, where it's hung on to the stick
    twist_wrap(s, (0, .640, 0), (0, 1, 0), .088, .075, 4, .013, (.36, .345, .32), wobble=.004)
    tongue(s, (.0, .72, .0), (.085, .994, .06), .365)
    return s


if __name__ == '__main__':
    os.makedirs(wild.props.OUT, exist_ok=True)
    for name, fn, px, tris in [('clapper', clapper, 256, 700), ('handbell', handbell, 512, 1900)]:
        if len(sys.argv) > 1 and name not in sys.argv[1:]:
            continue
        wild.WILD[name] = (fn, dict(px=px, ao=.55, sat=.92, tris=tris, fine=6., grime=.45))
        wild.one(name)
