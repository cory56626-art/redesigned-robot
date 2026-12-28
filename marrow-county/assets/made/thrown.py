"""Things to throw that you'll only throw once: a bottle, a jar with a rag in it, a tin full of nails, a string of
firecrackers; and the can of lamp oil that goes in the jar.   python assets/made/thrown.py"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from field import made, wild, twist_wrap

glass, glassdark, lip = (.16, .30, .20), (.085, .17, .115), (.25, .42, .30)
clear, clearlow, amber = (.46, .50, .47), (.34, .27, .13), (.40, .25, .07)
rag, ragdark = (.50, .44, .34), (.27, .21, .14)
mustard = (.52, .33, .07)
tin, tinlow, rust = (.40, .40, .38), (.26, .25, .235), (.27, .13, .065)
red, reddark, paper, cord = (.47, .075, .05), (.30, .05, .04), (.62, .53, .37), (.33, .24, .133)


def bottle():
    # a pop bottle, straight up and down, with what's left of a label
    s = made.Shape(61)
    s.lathe([(.0, .03), (.14, .0), (.162, .025), (.166, .10), (.166, .56), (.150, .66), (.095, .78), (.066, .86), (.062, .97)], 14, glass, jitter=.12)
    s.lathe([(.062, .965), (.079, .975), (.081, 1.015), (.066, 1.03), (.045, 1.025), (.043, .965)], 14, lip, jitter=.06)
    s.lathe([(.1675, .19), (.170, .20), (.170, .47), (.1675, .48)], 14, paper, jitter=.18)
    s.lathe([(.1712, .25), (.1712, .31)], 14, mustard, jitter=.12)
    s.lathe([(.1712, .36), (.1712, .385)], 14, glassdark, jitter=.12)
    return s


def firejar():
    # a preserving jar, two thirds full, and a rag through the lid
    s = made.Shape(62)
    s.lathe([(.0, .025), (.19, .0), (.215, .03), (.22, .10), (.22, .36)], 14, amber, jitter=.16)
    s.lathe([(.22, .36), (.219, .47), (.20, .55), (.165, .585)], 14, clear, jitter=.1)
    s.lathe([(.172, .575), (.186, .585), (.186, .655), (.17, .668), (.0, .668)], 14, tin, jitter=.14)
    for k in range(4):
        a = k * math.pi / 2 + .4
        s.tube([(.217 * math.cos(a), .06, .217 * math.sin(a)), (.219 * math.cos(a), .5, .219 * math.sin(a))], .009, 4, clearlow, .1)
    # the rag: a twist up through it, and the end of it hanging over
    s.tube([(0, .62, 0), (.012, .74, .01), (-.01, .84, -.012), (.05, .93, .015), (.15, .95, .03), (.235, .86, .035), (.262, .73, .02)], [.062, .066, .06, .068, .06, .052, .03], 7, rag, .2, rough=.2)
    s.tube([(0, .80, 0), (-.05, .91, .03), (-.115, .955, .02), (-.17, .90, .015)], [.045, .052, .045, .02], 6, ragdark, .2, rough=.22)
    twist_wrap(s, (0, .70, 0), (0, 1, 0), .068, .05, 3, .012, cord, sides=5, steps_per_turn=8)
    return s


def nailbomb():
    # a food tin with the lid bent back down over it, and more nails than it'll hold
    s = made.Shape(63)
    s.lathe([(.0, .0), (.205, .0), (.216, .014), (.207, .03), (.207, .10), (.213, .125), (.207, .15), (.213, .175), (.207, .20), (.213, .225), (.207, .25), (.213, .275), (.207, .30), (.207, .50), (.217, .515), (.205, .53)], 16, tin, jitter=.12)
    s.lathe([(.196, .505), (.10, .52), (.0, .512)], 14, tinlow, jitter=.2)
    r = s.rng
    for i in range(15):
        a = 2 * math.pi * i / 15 + r.uniform(-.14, .14)
        out, y = r.uniform(.05, .16), .50
        lean = r.uniform(.05, .16)
        base = (out * math.cos(a), y, out * math.sin(a))
        top = ((out + lean) * math.cos(a), y + r.uniform(.13, .27), (out + lean) * math.sin(a))
        s.tube([base, top], .0135, 5, rust if i % 3 == 0 else tin, .2)
        d = [t - b for t, b in zip(top, base)]
        n = math.sqrt(sum(x * x for x in d))
        s.tube([top, tuple(t + x / n * .014 for t, x in zip(top, d))], .034, 6, tinlow, .2)
    # tape round it, twice, and firecrackers down the middle
    s.lathe([(.219, .33), (.226, .34), (.226, .455), (.219, .465)], 16, (.23, .235, .24), jitter=.1)
    s.lathe([(.222, .06), (.228, .07), (.227, .155), (.221, .165)], 16, (.21, .215, .22), jitter=.1)
    s.tube([(0, .46, 0), (.004, .74, .004)], .055, 8, red, .12, capc=paper)
    s.tube([(0, .73, 0), (.02, .82, .012), (.075, .87, .02), (.12, .85, .05)], .013, 5, cord, .2)
    return s


def crackers():
    # a string of them, plaited down one fuse and folded over on itself
    s = made.Shape(64)
    r = s.rng
    for row, x0 in ((0, -.10), (1, .10)):
        s.tube([(x0, .05, -.36), (x0 + .012, .062, -.1), (x0 - .01, .058, .16), (x0, .055, .37)], .013, 5, cord, .2)
        for i in range(7):
            z = -.33 + i * .108
            for sg in (-1, 1):
                a = sg * r.uniform(.95, 1.25)
                lift = r.uniform(.045, .085)
                p = (x0 + sg * .018, .058, z)
                q = (x0 + sg * .018 + math.sin(a) * .165, lift, z + r.uniform(.02, .06))
                s.tube([p, q], .038, 7, red if (i + row) % 3 else reddark, .18, capc=paper)
    s.tube([(-.10, .055, .36), (-.05, .06, .47), (.05, .058, .47), (.10, .055, .36)], .013, 5, cord, .2)
    s.tube([(.10, .055, -.35), (.13, .06, -.46), (.10, .05, -.56)], [.013, .011, .008], 5, (.55, .5, .42), .2)
    s.box((.25, .062, .15), (0, .072, .02), paper, .16)
    return s


def lampoil():
    # a flat can with a spout, and a handle over the top
    s = made.Shape(65)
    blue, cream = (.085, .14, .20), (.56, .50, .37)
    s.box((.46, .62, .25), (0, .31, 0), blue, .1)
    for y in (.02, .60):
        s.box((.485, .035, .275), (0, y, 0), tinlow, .16)
    s.box((.40, .27, .262), (0, .33, 0), cream, .13)
    s.box((.28, .06, .268), (0, .385, 0), red, .1)
    s.box((.20, .035, .268), (0, .29, 0), blue, .1)
    s.lathe([(.055, .61), (.055, .66), (.042, .67), (.036, .80), (.0, .80)], 10, tin, at=(-.145, 0, 0), jitter=.14)
    s.tube([(.015, .61, 0), (.03, .73, 0), (.11, .755, 0), (.185, .73, 0), (.20, .61, 0)], .018, 6, tinlow, .16)
    return s


if __name__ == '__main__':
    os.makedirs(wild.props.OUT, exist_ok=True)
    for name, fn in [('bottle', bottle), ('firejar', firejar), ('nailbomb', nailbomb), ('crackers', crackers), ('lampoil', lampoil)]:
        if len(sys.argv) > 1 and name not in sys.argv[1:]:
            continue
        wild.WILD[name] = (fn, dict(px=512, ao=.55, sat=.95, tris=1500, fine=6., grime=.6))
        wild.one(name)
