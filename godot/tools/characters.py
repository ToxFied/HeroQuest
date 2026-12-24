"""Every hero and monster, posed from code.
Frames: 0-3 idle, 4-9 walk, 10-14 attack, 15-16 cast, 17 hurt, 18 down."""
import math
import os
import sys
from dataclasses import dataclass, field
from PIL import Image
from pixel import Canvas, R, sheet


def stage(size=48):
    """Characters keep simple coordinates; the padding leaves room for swings and tall hats."""
    return Canvas(size, pad=(24, 14) if size > 48 else (18, 16))


@dataclass
class Pose:
    bob: float = 0        # whole body up (negative) or down
    lean: float = 0       # upper body forward
    fa: float = 0         # front arm swing, degrees
    ba: float = 0         # back arm swing, degrees
    wa: float = 0         # extra weapon rotation
    reach: float = 0      # front hand pushed forward
    fl: tuple = (0, 0)    # front foot offset x, lift
    bl: tuple = (0, 0)    # back foot offset x, lift
    blink: bool = False
    mouth: bool = False
    t: int = 0            # frame inside the animation
    k: int = 0            # the same, squeezed into 0 to 3
    anim: str = 'idle'


def poses():
    out = []
    for i, b in enumerate([0, 0, 1, 1]):
        out.append(Pose(bob=b, fa=[0, 2, 4, 2][i], ba=[0, -2, -4, -2][i], blink=(i == 3), t=i, k=i))
    # front foot and back foot: strike, load, pass, then the same with the other leg
    steps = [((5, 0), (-5, 1.5)), ((3, 0), (-2, 4)), ((0, 0), (2, 3)), ((-5, 1.5), (5, 0)), ((-2, 4), (3, 0)), ((2, 3), (0, 0))]
    for i, (f, b) in enumerate(steps):
        swing = [-28, -12, 6, 28, 12, -6][i]
        out.append(Pose(bob=[1, 0, -1, 1, 0, -1][i], lean=1.5, fa=swing, ba=-swing, wa=swing * -0.3, fl=f, bl=b, t=i, k=[0, 1, 2, 3, 2, 1][i], anim='walk'))
    out.append(Pose(lean=-2, fa=95, wa=-45, ba=-12, bob=0, fl=(2, 0), bl=(-3, 0), t=0, k=0, anim='attack'))
    out.append(Pose(lean=-4, fa=142, wa=-85, ba=-22, bob=1, fl=(3, 1), bl=(-4, 0), t=1, k=0, anim='attack'))
    out.append(Pose(lean=6, fa=30, wa=62, reach=5, ba=-34, fl=(7, 0), bl=(-5, 0), mouth=True, t=2, k=1, anim='attack'))
    out.append(Pose(lean=6, fa=50, wa=86, reach=4, ba=-30, bob=1, fl=(7, 0), bl=(-5, 0), mouth=True, t=3, k=2, anim='attack'))
    out.append(Pose(lean=1, fa=15, wa=15, reach=1, fl=(2, 0), bl=(-1, 0), t=4, k=3, anim='attack'))
    out.append(Pose(lean=-1, fa=80, ba=-70, wa=-5, bob=1, t=0, k=0, anim='cast'))
    out.append(Pose(lean=1, fa=145, ba=-135, wa=-12, bob=-2, fl=(1, 0), bl=(-1, 0), mouth=True, t=1, k=1, anim='cast'))
    out.append(Pose(lean=-5, fa=-30, ba=40, bob=1, fl=(-1, 0), bl=(-4, 1.5), blink=True, mouth=True, t=0, k=0, anim='hurt'))
    out.append(Pose(lean=-1, fa=-40, ba=45, fl=(2, 0), bl=(-1, 0), blink=True, mouth=True, t=0, k=0, anim='down'))
    return out


def rot(x, y, deg):
    a = math.radians(deg)
    return x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)


def eyes(c, x, y, p, col='1a1020', gap=4, w=1, h=2, glow=None, white=None):
    for dx in (0, gap):
        if p.blink:
            c.px(x + dx, y + 1, '5a2a28' if glow is None else col, None, w + 1, 1)
        else:
            if white:
                c.px(x + dx - 1, y, white, None, w + 1, h)
            c.px(x + dx, y, col, glow, w, h)


# --- weapons, drawn pointing up from the hand ---------------------------------

def sword(c, length=17, blade=R['steel'], guard=R['gold'], wide=2.0):
    c.cap(0, 3, 0, 0, 1.0, 1.0, R['leather'])
    c.poly([(-wide, -2), (wide, -2), (wide, -length + 3), (0, -length), (-wide, -length + 3)], blade, bevel=1.6, dome=1.2)
    c.cap(-3.4, -1.5, 3.4, -1.5, 1.1, 1.1, guard)


def axe(c, length=14, blade=R['steel'], size=1.0):
    c.cap(0, 4, 0, -length, 1.0, 1.0, R['wood'])
    s = size
    c.poly([(0, -length + 1), (5 * s, -length - 2 * s), (7.5 * s, -length + 3 * s), (5 * s, -length + 8 * s), (0, -length + 5 * s)], blade, bevel=2, dome=1.1)


def club(c, length=18):
    c.cap(0, 4, 0, -length, 1.6, 4.6, R['wood'])
    for x, y in ((-3, -length + 4), (3, -length + 1), (0, -length - 3), (2, -length + 8)):
        c.ell(x, y, 1.3, 1.3, R['steel'])


def bow(c, draw=0.0):
    c.cap(0, -10, 3.6, -5, 0.8, 1.2, R['wood'])
    c.cap(3.6, -5, 3.6, 5, 1.2, 1.2, R['wood'])
    c.cap(3.6, 5, 0, 10, 1.2, 0.8, R['wood'])
    c.line(0, -10, -draw, 0, 'e8edf4')
    c.line(-draw, 0, 0, 10, 'e8edf4')


def arrow(c, x):
    c.line(x, 0, x + 13, 0, 'd39c62')
    c.px(x + 13, -1, 'e3edf5', None, 2, 2)
    c.px(x, -1, 'e5594a', None, 2, 1)


def staff(c, orb, length=21, glow=1.0):
    c.cap(0, 8, 0, -length + 8, 1.0, 1.1, R['wood'])
    c.cap(0, -length + 8, -2.5, -length + 4, 1.0, 0.8, R['wood'])
    c.cap(0, -length + 8, 2.8, -length + 4, 1.0, 0.8, R['wood'])
    c.ell(0, -length + 3, 3, 3, orb, glow=glow, lift=0.12)


def shield(c, x, y, rx=5, ry=6, face=R['wood'], rim=R['iron'], boss=R['gold']):
    c.ell(x, y, rx, ry, rim)
    c.ell(x, y, rx - 1.4, ry - 1.4, face)
    c.ell(x, y, 1.7, 1.7, boss)


# --- a chibi humanoid rig --------------------------------------------------------

@dataclass
class Rig:
    size: int = 48
    x: float = 24
    ground: float = 44
    leg: float = 6
    legw: float = 2.4
    body: tuple = (5.5, 6.5)
    head: tuple = (7.0, 6.5)
    arm: float = 2.1
    skin: object = field(default_factory=lambda: R['skin'])
    top: object = field(default_factory=lambda: R['leather'])
    legs: object = field(default_factory=lambda: R['leather'])
    boots: object = field(default_factory=lambda: R['leather'])
    shin: object = None
    sleeve: object = None
    cuff: object = None
    stance: float = 3.2
    neck: float = 0
    streak: tuple = ()    # inner and outer reach of the weapon, for melee swings
    streak_col: tuple = ('5b7ba8', 'a3c4e6', 'f4faff')


def humanoid(r, p, back=None, torso=None, face=None, weapon=None, off=None, hand_angle=0, front_first=False):
    c = stage(r.size)
    g = r.ground
    hip = g - r.leg - 1 + p.bob
    chest = hip - r.body[1]
    cx = r.x + p.lean * 0.5
    head_y = chest - r.body[1] * 0.35 - r.head[1] * 0.85 - r.neck
    hx = r.x + p.lean
    anchors = dict(hip=hip, chest=chest, cx=cx, hx=hx, hy=head_y, g=g)
    if back:
        back(c, p, anchors)
    shoulder = chest - r.body[1] * 0.25

    def arm(side, swing, reach=0.0):
        sx = cx + side * (r.body[0] - 0.4)
        ex, ey = rot(0, 5.2, -swing * 0.6 - (12 if side > 0 else -12))
        hx_, hy_ = rot(0, 4.6, -swing - (32 if side > 0 else 6))
        elbow = (sx + ex, shoulder + ey)
        hand = (elbow[0] + hx_ + reach, elbow[1] + hy_)
        return (sx, shoulder), elbow, hand

    def draw_arm(a, dim=0.0):
        (sx, sy), (ex, ey), (hx_, hy_) = a
        c.cap(sx, sy, ex, ey, r.arm, r.arm * 0.95, r.skin if r.sleeve is None else r.sleeve, lift=dim)
        c.cap(ex, ey, hx_, hy_, r.arm * 0.9, r.arm * 0.8, r.skin if r.cuff is None else r.cuff, lift=dim)
        c.ell(hx_, hy_, r.arm * 1.05, r.arm * 1.05, r.skin, lift=dim)

    back_arm = arm(-1, p.ba)
    front_arm = arm(1, p.fa, p.reach)
    anchors['back_hand'] = back_arm[2]
    anchors['hand'] = front_arm[2]

    # legs, far one first and in shadow
    for side, (fx, lift), dim in ((-1, p.bl, -0.2), (1, p.fl, 0.0)):
        x0 = cx + side * r.stance * 0.75
        x1 = r.x + side * r.stance + fx
        foot = g - r.legw * 0.5 - lift
        knee = ((x0 + x1) / 2 + 0.6 + lift * 0.7, (hip + foot) / 2 - lift * 0.25)
        c.cap(x0, hip, knee[0], knee[1], r.legw, r.legw * 0.92, r.legs, lift=dim)
        c.cap(knee[0], knee[1], x1, foot - 1, r.legw * 0.92, r.legw * 0.8, r.legs if r.shin is None else r.shin, lift=dim)
        c.ell(x1 + 1.1, g - max(1.5, r.legw * 0.55) - lift, r.legw + 1.1, max(1.9, r.legw * 0.7), r.boots, lift=dim)

    if off:
        off(c, p, anchors)
    draw_arm(back_arm, -0.16)
    c.ell(cx, chest + 0.5, r.body[0], r.body[1], r.top)
    if torso:
        torso(c, p, anchors)

    def put_weapon():
        if weapon:
            hx_, hy_ = front_arm[2]
            c.at(hx_, hy_, hand_angle + p.wa)
            weapon(c, p)
            c.reset()

    if front_first:
        put_weapon()
    c.ell(hx, head_y, r.head[0], r.head[1], r.skin)
    if face:
        face(c, p, anchors)
    if not front_first:
        put_weapon()
    draw_arm(front_arm)
    return finish(c, r, p, front_arm[2])


FLAT = Rig(size=0)  # for things that don't fall over


def finish(c, r, p, hand=None):
    if r.streak and hand and p.anim == 'attack' and p.k == 1:
        c.arc(r.x + p.lean, hand[1] - 5, r.streak[0], r.streak[1], -12, 112, r.streak_col)
    c.rim()
    if p.anim == 'down' and r is not FLAT:
        c.lie_down(r.ground)
    c.outline()
    return c


# --- heroes --------------------------------------------------------------------------

def barbarian(p):
    r = Rig(leg=9, streak=(15, 27), shin=R['fur'], body=(7.0, 6.8), head=(6.6, 6.2), arm=2.8, legw=2.7, skin=R['tan'], top=R['tan'], legs=R['tan'], boots=R['fur'], stance=3.8)

    def back(c, p, a):
        c.ell(a['hx'] - 2.5, a['hy'] + 3, 7.2, 7.5, R['black'])

    def torso(c, p, a):
        c.line(a['cx'] - 4, a['chest'] - 1, a['cx'] + 4, a['chest'] - 1, '8f4630')
        c.cap(a['cx'] - 5, a['chest'] - 4, a['cx'] + 4, a['chest'] + 5, 1.0, 1.0, R['leather'])
        c.poly([(a['cx'] - 6.5, a['hip'] - 2), (a['cx'] + 6.5, a['hip'] - 2), (a['cx'] + 5, a['hip'] + 4.5), (a['cx'], a['hip'] + 3), (a['cx'] - 5, a['hip'] + 5)], R['fur'], bevel=2.5)
        c.cap(a['cx'] - 6, a['hip'] - 2, a['cx'] + 6, a['hip'] - 2, 1.3, 1.3, R['leather'])
        c.ell(a['cx'] + 1, a['hip'] - 2, 1.8, 1.7, R['gold'])

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        c.poly([(x - 7, y - 1), (x - 6, y - 6), (x, y - 8), (x + 6, y - 6), (x + 6.5, y - 2.5), (x + 2, y - 3.5), (x - 4, y - 2.5), (x - 5, y + 3)], R['black'], bevel=3)
        c.cap(x - 6, y - 3.2, x + 6.4, y - 3.2, 1.0, 1.0, R['red'])
        c.px(x - 8, y - 2, 'b8303a', None, 2, 3)
        c.px(x - 9, y, '7a1b2b', None, 2, 3)
        eyes(c, x + 0.8, y - 0.6, p, gap=5, white='ffffff')
        c.px(x + 2.5, y + 1, 'f3c68c', None, 2, 2)
        c.poly([(x - 2, y + 3), (x + 6, y + 3), (x + 4.5, y + 7.5), (x + 1.5, y + 8.5), (x - 1.5, y + 6)], R['black'], bevel=2)
        if p.mouth:
            c.px(x + 1, y + 4, 'fff2e0', None, 3, 2)
        else:
            c.px(x + 1, y + 4, '5e2a22', None, 3, 1)

    return humanoid(r, p, back, torso, face, lambda c, p: sword(c, 22, wide=2.6), hand_angle=22)


def dwarf(p):
    r = Rig(leg=5.5, streak=(10, 21), shin=R['iron'], body=(7.6, 5.8), head=(7.0, 6.0), arm=2.6, legw=2.9, top=R['steel'], legs=R['leather'], boots=R['iron'], sleeve=R['steel'], stance=3.8, neck=1.5)

    def off(c, p, a):
        x, y = a['back_hand']
        shield(c, x - 1, y - 1, 6, 6.8, R['red'])

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        w = 1 if p.k % 2 else 0
        c.poly([(x - 7, y + 1), (x + 7.5, y + 1), (x + 8, y + 7), (x + 5, y + 12 + w), (x + 1.5, y + 14 + w), (x - 3, y + 12), (x - 7.5, y + 7)], R['ginger'], bevel=3.5)
        for dx in (-3, 1, 5):
            c.line(x + dx, y + 6, x + dx * 0.8, y + 10, '94361a')
        c.ell(x + 3, y + 0.8, 2.3, 1.9, R['skin'])
        c.cap(x - 1.5, y + 3, x + 6.5, y + 3, 1.2, 1.2, R['ginger'], lift=0.1)
        if p.mouth:
            c.px(x + 1, y + 5, '3d0f1f', None, 4, 2)
        c.poly([(x - 8, y - 3.5), (x - 6.5, y - 8.5), (x, y - 11), (x + 6.5, y - 8.5), (x + 8, y - 3.5)], R['steel'], bevel=3)
        c.cap(x - 7.5, y - 4.6, x + 7.8, y - 4.6, 1.1, 1.1, R['gold'])
        c.cap(x + 0.5, y - 10, x + 0.5, y - 5, 1.0, 1.0, R['gold'])
        c.cap(x - 7, y - 7, x - 10, y - 12, 1.8, 0.7, R['bone'])
        c.cap(x + 7, y - 7, x + 10, y - 12, 1.8, 0.7, R['bone'])
        eyes(c, x + 0.6, y - 2.4, p, gap=5, white='ffffff')

    def torso(c, p, a):
        c.cap(a['cx'] - 7, a['hip'] - 1, a['cx'] + 7, a['hip'] - 1, 1.4, 1.4, R['leather'])

    return humanoid(r, p, None, torso, face, lambda c, p: axe(c, 12, size=1.0), off=off, hand_angle=18)


def elf(p):
    r = Rig(leg=10.5, shin=R['leather'], body=(4.8, 6.4), head=(6.4, 6.2), arm=1.9, legw=2.0, skin=R['pale'], top=R['green'], legs=R['fur'], boots=R['leather'], sleeve=R['green'], stance=2.6)

    def back(c, p, a):
        sway = [0, 1, 2, 1][p.k] if p.anim != 'attack' else 3
        c.poly([(a['cx'] - 3, a['chest'] - 5), (a['cx'] + 2, a['chest'] - 5), (a['cx'] - 2, a['g'] - 5), (a['cx'] - 9 - sway, a['g'] - 4)], R['green'], bevel=3, lift=-0.12)
        c.cap(a['cx'] - 6, a['chest'] - 6, a['cx'] - 3, a['chest'] + 5, 2.0, 1.8, R['leather'])
        for i in range(3):
            c.px(a['cx'] - 9 + i * 2, a['chest'] - 10 + i % 2, 'e5594a', None, 1, 3)
        c.ell(a['hx'] - 2.5, a['hy'] + 2.5, 6.2, 7.0, R['blond'])

    def torso(c, p, a):
        c.poly([(a['cx'] - 5, a['hip'] - 2), (a['cx'] + 5, a['hip'] - 2), (a['cx'] + 6, a['hip'] + 4), (a['cx'] - 6, a['hip'] + 4)], R['green'], bevel=2)
        c.cap(a['cx'] - 4.6, a['hip'] - 2.4, a['cx'] + 4.6, a['hip'] - 2.4, 1.0, 1.0, R['leather'])
        c.px(a['cx'], a['hip'] - 3, 'f5c542', None, 2, 2)

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        c.poly([(x - 4, y - 1), (x - 12, y - 5), (x - 5, y + 3)], R['pale'], bevel=1.6)
        c.poly([(x - 6.5, y + 1), (x - 6.8, y - 4), (x - 3, y - 7.5), (x + 3, y - 7.5), (x + 6.6, y - 3.5), (x + 6.5, y - 0.5), (x + 3.5, y - 3.5), (x - 1.5, y - 3), (x - 4.5, y + 1)], R['blond'], bevel=2.5)
        c.cap(x - 5.5, y - 3.8, x + 6, y - 3.4, 0.8, 0.8, R['gold'])
        c.px(x + 3, y - 5, '4cc4a0', 0.8, 2, 2)
        eyes(c, x + 0.6, y - 0.5, p, col='1f5a3a', gap=5, white='ffffff')
        c.px(x + 1, y + 4, 'c08d7c' if not p.mouth else '7a1b2b', None, 3, 1 if not p.mouth else 2)

    draw = 0
    if p.anim == 'attack':
        draw = [6, 0, 0, 2][p.k]

    def weapon(c, p):
        bow(c, draw)
        if p.anim == 'attack' and p.k == 0:
            arrow(c, -draw)

    q = p
    if p.anim == 'attack':
        q = Pose(bob=p.bob, lean=[-2, 0, 0, 0][p.k], fa=[62, 58, 55, 30][p.k], ba=[70, -10, -20, 0][p.k], reach=2, fl=(3, 0), bl=(-3, 0), mouth=p.k == 1, t=p.t, k=p.k, anim='attack')
    return humanoid(r, q, back, torso, face, weapon, hand_angle=0 if p.anim == 'attack' else 12)


def wizard(p):
    r = Rig(leg=7, body=(5.8, 6.8), head=(6.0, 5.8), arm=2.2, legw=2.0, top=R['blue'], legs=R['blue'], boots=R['leather'], sleeve=R['blue'], neck=1)

    def torso(c, p, a):
        sw = [0, 0, 1, 1][p.k]
        f = p.fl[0] * 0.5
        c.poly([(a['cx'] - 5.4, a['chest'] - 2), (a['cx'] + 5.4, a['chest'] - 2), (a['cx'] + 8 + f, a['g'] - 1), (a['cx'] - 8 - sw, a['g'] - 1)], R['blue'], bevel=4)
        c.line(a['cx'] - 7 - sw, a['g'] - 3, a['cx'] + 7 + f, a['g'] - 3, 'f5c542')
        c.cap(a['cx'] - 5, a['hip'] - 2.5, a['cx'] + 5.4, a['hip'] - 2.5, 1.0, 1.0, R['gold'])
        for x, y in ((-3, 3), (3, 5), (0, 1)):
            c.px(a['cx'] + x, a['hip'] + y, '9fd4ff')

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        w = 1 if p.k % 2 else 0
        c.poly([(x - 6, y + 0.5), (x + 6.5, y + 0.5), (x + 6, y + 6), (x + 3.5, y + 13 + w), (x + 1, y + 16 + w), (x - 2, y + 12), (x - 5.5, y + 6)], R['white'], bevel=3.5)
        c.line(x, y + 6, x + 0.5, y + 12, '8f98b5')
        c.line(x + 3, y + 5, x + 2.5, y + 10, '8f98b5')
        c.ell(x + 2.8, y + 0.6, 1.9, 1.6, R['skin'])
        c.cap(x - 1, y + 2.8, x + 6, y + 2.8, 1.1, 1.1, R['white'], lift=0.1)
        if p.mouth:
            c.px(x + 2, y + 4, '3d0f1f', None, 3, 2)
        c.ell(x, y - 5.4, 10, 2.4, R['blue'])
        c.poly([(x - 6.5, y - 6), (x - 3.5, y - 13), (x - 6 - w, y - 19), (x - 9 - w, y - 18), (x - 3, y - 20.5), (x + 3.5, y - 13), (x + 6.5, y - 6)], R['blue'], bevel=3.5)
        c.cap(x - 6, y - 6.6, x + 6.2, y - 6.6, 1.1, 1.1, R['gold'])
        eyes(c, x + 0.6, y - 2.2, p, gap=5, white='ffffff')
        c.art(x - 1, y - 14, ['.y.', 'yyy', '.y.'], {'y': ('fff0a0', 0.6)})

    if p.anim == 'attack':
        p = Pose(bob=p.bob, lean=[-2, 2, 2, 0][p.k], fa=[-20, 50, 55, 20][p.k], wa=[-10, 25, 20, 5][p.k], ba=[20, 60, 65, 10][p.k], mouth=p.mouth, t=p.t, k=p.k, anim='attack')
    return humanoid(r, p, None, torso, face, lambda c, p: staff(c, R['ice']), hand_angle=6)


def rogue(p):
    r = Rig(leg=9.5, streak=(9, 19), streak_col=('4b3378', 'b194e0', 'fbf0ff'), body=(4.8, 6.0), head=(6.2, 5.9), arm=1.8, legw=2.0,
            skin=R['skin'], top=R['black'], legs=R['dark'], shin=R['leather'], boots=R['leather'], sleeve=R['dark'], cuff=R['leather'], stance=3.0)

    def back(c, p, a):
        sw = [0, 1, 2, 1][p.k] + (4 if p.anim == 'attack' and p.k in (1, 2) else 0)
        x = a['cx']
        c.poly([(x - 4, a['chest'] - 6), (x + 3, a['chest'] - 6), (x + 1, a['g'] - 7), (x - 5, a['g'] - 4), (x - 11 - sw, a['g'] - 5 - sw * 0.6), (x - 8, a['chest'] + 4)], R['plum'], bevel=3)

    def off(c, p, a):
        x, y = a['back_hand']
        c.at(x, y, -150 if p.anim != 'attack' else -60)
        sword(c, 11, R['steel'], R['leather'], 1.4)
        c.reset()

    def torso(c, p, a):
        x = a['cx']
        c.cap(x - 4.4, a['hip'] - 2, x + 4.6, a['hip'] - 2, 1.1, 1.1, R['leather'])
        c.cap(x + 3, a['chest'] - 5, x - 4, a['hip'] - 2, 0.9, 0.9, R['leather'])
        c.px(x - 1, a['chest'] - 1, 'e3edf5', None, 1, 2)
        c.px(x + 1, a['hip'] - 3, 'f5c542', None, 2, 2)
        c.poly([(x - 4.4, a['hip'] - 1), (x + 4.4, a['hip'] - 1), (x + 5, a['hip'] + 3), (x + 1, a['hip'] + 2), (x - 5, a['hip'] + 4)], R['dark'], bevel=1.6)

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        # hood, eyes and a scarf over the rest
        c.poly([(x - 8, y + 6), (x - 8, y - 3), (x - 4, y - 9), (x + 2, y - 10.5), (x + 6.5, y - 6), (x + 7.6, y - 1), (x + 4, y - 3), (x - 1, y - 3), (x - 3, y + 1), (x - 3, y + 6)], R['plum'], bevel=3)
        c.line(x - 1, y - 4, x + 6, y - 4, '1a1020')
        c.poly([(x - 3, y + 1.5), (x + 7, y + 1.5), (x + 5, y + 6.5), (x - 3, y + 7)], R['plum'], bevel=2, lift=0.1)
        c.poly([(x - 5, y + 6), (x - 9, y + 5), (x - 14 - p.k % 2, y + 9), (x - 11, y + 10), (x - 6, y + 9)], R['rose'], bevel=1.4)
        c.cap(x - 5, y + 6.6, x + 4, y + 6.6, 1.4, 1.4, R['rose'])
        c.px(x - 4, y - 2, 'cc5f22', None, 2, 4)
        eyes(c, x + 0.6, y - 1.6, p, col='5a2a8a', gap=5, white='ffffff')

    return humanoid(r, p, back, torso, face, lambda c, p: sword(c, 12, R['steel'], R['leather'], 1.5), off=off, hand_angle=34)


def lute(c, swing):
    c.cap(0, 3, 0, -13, 1.0, 1.0, R['wood'])
    c.cap(-1.5, -14, 2, -14, 1.2, 1.2, R['leather'])
    c.ell(0, 6, 5.2, 6.4, R['ginger'])
    c.ell(0.4, 5, 1.7, 1.7, R['black'])
    c.line(0, 10, 0, -12, 'fff3ab')
    c.line(-3, 10, 3, 10, '4d2a22')


def bard(p):
    r = Rig(leg=8.5, streak=(11, 22), streak_col=('8a1f5c', 'f27aa8', 'fff2f8'), body=(5.6, 6.4), head=(6.4, 6.0), arm=2.1, legw=2.1,
            skin=R['skin'], top=R['rose'], legs=R['white'], shin=R['leather'], boots=R['leather'], sleeve=R['blond'], cuff=R['rose'], stance=3.0)

    def back(c, p, a):
        x = a['cx']
        sw = [0, 1, 1, 0][p.k]
        c.poly([(x - 5, a['chest'] - 5), (x - 1, a['chest'] - 5), (x - 4, a['hip'] + 5), (x - 11 - sw, a['hip'] + 6)], R['teal'], bevel=2.6)
        c.ell(a['hx'] - 2.6, a['hy'] + 2.6, 6.0, 6.2, R['fur'])

    def torso(c, p, a):
        x = a['cx']
        for i in range(3):
            c.px(x + 1, a['chest'] - 3 + i * 3, 'fff0a0', None, 2, 1)
        c.poly([(x - 5.4, a['hip'] - 2), (x + 5.4, a['hip'] - 2), (x + 6.6, a['hip'] + 3), (x, a['hip'] + 2), (x - 6.6, a['hip'] + 3.4)], R['rose'], bevel=2)
        c.cap(x - 5, a['hip'] - 2.4, x + 5.2, a['hip'] - 2.4, 1.0, 1.0, R['leather'])
        c.poly([(x - 3, a['chest'] - 6), (x + 5, a['chest'] - 6), (x + 3, a['chest'] - 2.5), (x + 1, a['chest'] - 3.5), (x - 1, a['chest'] - 2.5)], R['shirt'], bevel=1.2)

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        c.poly([(x - 6.4, y + 1), (x - 6.6, y - 4), (x + 6.4, y - 4), (x + 5, y - 2.5), (x - 2.6, y - 2.2), (x - 4, y + 3)], R['fur'], bevel=2)
        # a hat worn at an angle, with a feather that has seen things
        c.ell(x + 0.6, y - 4.6, 9, 2.2, R['teal'])
        c.poly([(x - 6.5, y - 5), (x - 6, y - 10), (x + 1, y - 12.5), (x + 6, y - 9), (x + 6.4, y - 5.4)], R['teal'], bevel=3)
        c.cap(x - 6, y - 5.8, x + 6, y - 6, 0.9, 0.9, R['gold'])
        w = [0, 1, 2, 1][p.k]
        c.poly([(x - 4, y - 7), (x - 8, y - 14), (x - 14 - w, y - 17), (x - 15 - w, y - 13), (x - 10, y - 8)], R['red'], bevel=1.8)
        c.line(x - 5, y - 8, x - 13 - w, y - 15, 'f79a72')
        eyes(c, x + 0.8, y - 1.2, p, col='1f3585', gap=5, white='ffffff')
        # a thin moustache and a goatee
        c.line(x + 0.5, y + 2.6, x + 6, y + 2.4, '4b332d')
        c.px(x + 7, y + 1, '4b332d')
        c.px(x + 2, y + 5.4, '4b332d', None, 2, 2)
        if p.mouth or p.anim == 'cast':
            c.px(x + 2, y + 3.6, '7a1b2b', None, 3, 2)

    def weapon(c, p):
        lute(c, p)

    q = p
    if p.anim in ('idle', 'cast'):
        # playing: neck up to the left, hand on the strings
        q = Pose(bob=p.bob, lean=p.lean, fa=[38, 44, 38, 32][p.k], ba=[46, 46, 48, 46][p.k], reach=-6, wa=-72, blink=p.blink, mouth=p.mouth, t=p.t, k=p.k, anim=p.anim)
    return humanoid(r, q, back, torso, face, weapon, hand_angle=20)


def kevin(p):
    r = Rig(leg=6.5, streak=(8, 17), body=(5.0, 5.4), head=(7.2, 5.8), arm=1.8, legw=1.8, skin=R['goblin'], top=R['shirt'], legs=R['dark'], boots=R['black'],
            sleeve=R['shirt'], stance=2.9, neck=3.0)

    def torso(c, p, a):
        x = a['cx']
        c.cap(x - 4.6, a['hip'] - 1, x + 4.8, a['hip'] - 1, 1.0, 1.0, R['leather'])
        c.px(x + 2, a['hip'] - 2, 'f5c542', None, 2, 2)
        c.poly([(x + 0.6, a['chest'] - 4.5), (x + 3.2, a['chest'] - 4.5), (x + 4, a['chest'] + 2), (x + 2, a['chest'] + 4.6), (x + 0.2, a['chest'] + 2)], R['red'], bevel=1.2)
        # the badge, still on
        c.line(x - 3.5, a['chest'] - 4, x - 2, a['chest'] + 1, '2f63c4')
        c.poly([(x - 4.4, a['chest'] + 0.6), (x - 0.6, a['chest'] + 0.6), (x - 0.6, a['chest'] + 4.6), (x - 4.4, a['chest'] + 4.6)], R['white'], bevel=0.8)
        c.px(x - 3.4, a['chest'] + 1.6, '5f9a35', None, 2, 2)

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        d = [0, 0, 1, 1][p.k]
        c.poly([(x - 5, y - 1), (x - 14, y - 3 + d), (x - 6, y + 3)], R['goblin'], bevel=2)
        c.poly([(x + 5, y - 1), (x + 13, y - 4 + d), (x + 6, y + 3)], R['goblin'], bevel=2)
        c.px(x - 10, y - 1 + d, 'd0567c', None, 3, 1)
        # side parting and reading glasses
        c.poly([(x - 6, y - 2.5), (x - 5, y - 6.6), (x + 1, y - 7.4), (x + 6, y - 5), (x + 3, y - 4), (x - 2, y - 4.6)], R['black'], bevel=1.5)
        for dx in (-1.6, 4.2):
            c.px(x + dx, y - 3, '231f30', None, 5, 5)
            c.px(x + dx + 1, y - 2, 'f2ffff', None, 3, 3)
        c.px(x + 3.2, y - 1, '231f30', None, 1, 1)
        if p.blink:
            c.px(x - 0.6, y - 1, '5f9a35', None, 3, 1)
            c.px(x + 5.2, y - 1, '5f9a35', None, 3, 1)
        else:
            c.px(x + 0.6, y - 1, '2a0f12', None, 1, 2)
            c.px(x + 6.4, y - 1, '2a0f12', None, 1, 2)
        c.poly([(x + 2, y + 1), (x + 4, y + 1), (x + 8, y + 3.6), (x + 2.8, y + 3.4)], R['goblin'], bevel=1.4, lift=0.1)
        c.line(x - 1, y + 4.4, x + 4, y + 4.4 + (0 if p.mouth else 0.8), '16302b')
        if p.mouth:
            c.px(x, y + 4, '3d0f1f', None, 4, 2)

    def weapon(c, p):
        # a letter opener
        c.cap(0, 2.6, 0, 0, 1.2, 1.2, R['red'])
        c.poly([(-1.1, 0), (1.1, 0), (0, -10)], R['steel'], bevel=1, dome=1.2)

    def off(c, p, a):
        x, y = a['back_hand']
        c.poly([(x - 3, y - 4), (x + 2, y - 4), (x + 1.6, y + 1.6), (x - 2.6, y + 1.6)], R['white'], bevel=1.4)
        c.px(x - 2, y - 4, '4d2a22', None, 3, 1)
        c.px(x - 2, y - 2, 'c23a44', None, 2, 2)

    return humanoid(r, p, None, torso, face, weapon, off=off, hand_angle=34)


# --- the same seven people, dressed for their other job -----------------------------------

def bouncer(p):
    r = Rig(leg=9, streak=(15, 27), streak_col=('8f4d16', 'f5c542', 'fff6d0'), body=(7.4, 7.0), head=(6.2, 6.2), arm=2.9, legw=2.7, skin=R['tan'], top=R['black'], legs=R['dark'], boots=R['black'], stance=3.8)

    def torso(c, p, a):
        x = a['cx']
        # a tight black shirt that says what he does
        c.ell(x - 3, a['chest'] - 2, 3.2, 2.6, R['black'], lift=0.1)
        c.ell(x + 3.4, a['chest'] - 2, 3.2, 2.6, R['black'], lift=0.1)
        c.px(x - 4, a['chest'] + 1, 'e8edf4', None, 9, 2)
        for i in range(0, 9, 3):
            c.px(x - 3 + i, a['chest'] + 1, '231f30', None, 1, 1)
        c.cap(x - 6, a['hip'] - 1.6, x + 6.4, a['hip'] - 1.6, 1.2, 1.2, R['leather'])
        c.ell(x + 1, a['hip'] - 1.6, 1.8, 1.5, R['steel'])

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        c.poly([(x - 6.4, y - 1), (x - 6, y - 5), (x - 1, y - 7.4), (x + 4.5, y - 6), (x + 6, y - 3), (x + 1, y - 4), (x - 4, y - 3)], R['black'], bevel=2)
        c.px(x - 2, y - 2, '09080f', None, 9, 3)
        c.px(x + 2, y, 'd98d5b', None, 1, 1)
        c.px(x - 1, y - 2, '7f8aa8', None, 2, 1)
        c.px(x + 4, y - 2, '7f8aa8', None, 2, 1)
        # an earpiece on a curly wire
        c.px(x - 5, y, 'e8edf4', None, 2, 2)
        for i in range(4):
            c.px(x - 5 - i % 2, y + 2 + i, 'c3cbdc')
        c.poly([(x - 2, y + 3), (x + 5.6, y + 3), (x + 4, y + 6.4), (x, y + 6.4)], R['fur'], bevel=1.4, lift=-0.1)
        c.px(x + 1, y + 3, 'fff2e0' if p.mouth else '5e2a22', None, 3, 1)

    def weapon(c, p):
        # one brass post from the queue, rope still on it
        c.cap(0, 6, 0, -17, 1.2, 1.2, R['gold'])
        c.ell(0, -18.5, 2.7, 2.7, R['gold'], lift=0.08)
        c.poly([(-4.6, 9), (-3.4, 6), (3.4, 6), (4.6, 9)], R['gold'], bevel=1.4)
        c.cap(1, -15, 6, -9, 1.4, 1.5, R['crimson'])
        c.cap(6, -9, 6.5, -4, 1.5, 1.2, R['crimson'])

    return humanoid(r, p, None, torso, face, weapon, hand_angle=22)


def sapper(p):
    r = Rig(leg=5.5, streak=(10, 21), shin=R['leather'], body=(7.6, 5.8), head=(7.0, 6.0), arm=2.6, legw=2.9, top=R['ginger'], legs=R['blue'], boots=R['leather'], sleeve=R['shirt'], stance=3.8, neck=1.5)

    def off(c, p, a):
        x, y = a['back_hand']
        c.poly([(x - 5, y - 4), (x + 4, y - 4), (x + 5, y), (x + 4, y + 5), (x - 5, y + 5), (x - 6, y)], R['red'], bevel=2.6)
        for dy in (-3, 3):
            c.cap(x - 5, y + dy, x + 4, y + dy, 0.8, 0.8, R['iron'])
        c.cap(x, y - 5, x + 2, y - 8, 0.6, 0.6, R['fur'])
        c.px(x + 2, y - 10, 'ffc233', 1.0, 2, 2)

    def torso(c, p, a):
        x = a['cx']
        for dx in (-4, 4):
            c.line(x + dx, a['chest'] - 5, x + dx, a['hip'], 'fff3ab')
            c.line(x + dx + 1, a['chest'] - 5, x + dx + 1, a['hip'], 'e8edf4')
        c.line(x - 7, a['hip'] - 3, x + 7, a['hip'] - 3, 'fff3ab')
        c.cap(x - 7, a['hip'] - 0.6, x + 7, a['hip'] - 0.6, 1.4, 1.4, R['leather'])

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        w = 1 if p.k % 2 else 0
        c.poly([(x - 7, y + 1), (x + 7.5, y + 1), (x + 7, y + 7), (x + 5, y + 10 + w), (x + 1, y + 9), (x - 3, y + 11 + w), (x - 7, y + 7)], R['black'], bevel=3.5)
        for dx in (-3, 1, 5):
            c.line(x + dx, y + 5, x + dx * 0.8, y + 8, '5b556e')
        c.ell(x + 3, y + 0.8, 2.3, 1.9, R['skin'])
        c.cap(x - 1.5, y + 3, x + 6.5, y + 3, 1.2, 1.2, R['black'], lift=0.12)
        if p.mouth:
            c.px(x + 1, y + 5, 'fff2e0', None, 4, 1)
        # hard hat with a lamp
        c.poly([(x - 7, y - 3.6), (x - 6.4, y - 8), (x - 2, y - 11), (x + 3, y - 11), (x + 7, y - 8), (x + 7.4, y - 3.6)], R['blond'], bevel=3)
        c.cap(x - 8.4, y - 3.8, x + 9.6, y - 3.8, 1.1, 1.1, R['blond'], lift=0.08)
        c.ell(x + 4.4, y - 7.4, 2.4, 2.4, R['iron'])
        c.ell(x + 4.8, y - 7.4, 1.6, 1.6, R['fire'], glow=1.0, lift=0.2)
        eyes(c, x + 0.6, y - 2.0, p, gap=5, white='ffffff')

    def weapon(c, p):
        c.cap(0, 4, 0, -13, 1.0, 1.0, R['wood'])
        c.cap(0, -13, 7, -10, 1.7, 0.5, R['steel'])
        c.cap(0, -13, -7, -10, 1.7, 0.5, R['steel'])

    return humanoid(r, p, None, torso, face, weapon, off=off, hand_angle=18)


def fencer(p):
    r = Rig(leg=10.5, streak=(14, 25), streak_col=('5b7ba8', 'c9e4ff', 'ffffff'), body=(4.8, 6.4), head=(6.4, 6.2), arm=1.9, legw=2.0, skin=R['pale'], top=R['shirt'], legs=R['white'], shin=R['white'], boots=R['black'], sleeve=R['shirt'], stance=2.8)

    def back(c, p, a):
        sw = [0, 1, 2, 1][p.k]
        c.cap(a['hx'] - 4, a['hy'] - 2, a['hx'] - 10 - sw, a['hy'] + 3, 3.0, 2.4, R['blond'])
        c.cap(a['hx'] - 10 - sw, a['hy'] + 3, a['hx'] - 11 - sw * 1.5, a['hy'] + 11, 2.4, 0.8, R['blond'])

    def torso(c, p, a):
        x = a['cx']
        c.line(x + 2, a['chest'] - 5, x + 3, a['hip'] - 2, '6d7390')
        for i in range(3):
            c.px(x + 3, a['chest'] - 3 + i * 3, 'f5c542')
        c.ell(x + 1.6, a['chest'] - 2, 1.6, 1.6, R['red'])
        c.cap(x - 5, a['hip'] - 2.4, x + 5, a['hip'] - 2.4, 1.5, 1.5, R['green'])
        c.poly([(x - 4, a['hip'] - 2), (x - 1.6, a['hip'] - 2), (x - 5, a['hip'] + 7), (x - 8, a['hip'] + 6)], R['green'], bevel=1.2)

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        c.poly([(x - 4, y - 1), (x - 11, y - 4.4), (x - 5, y + 3)], R['pale'], bevel=1.6)
        c.poly([(x - 6.4, y), (x - 6.8, y - 4), (x - 3, y - 7.2), (x + 3, y - 7.2), (x + 6.6, y - 4), (x + 6, y - 1.6), (x + 2, y - 3.6), (x - 3, y - 2.6)], R['blond'], bevel=2.4)
        # the mask, up on the forehead where it helps nobody
        c.ell(x + 1.5, y - 7.4, 5.8, 3.4, R['dark'])
        for i in range(4):
            c.line(x - 2 + i * 2.4, y - 10, x - 2 + i * 2.4, y - 6, 'a3b3c9')
        c.cap(x - 6, y - 5, x + 7, y - 5.6, 0.8, 0.8, R['steel'])
        eyes(c, x + 0.6, y - 0.8, p, col='1f5a3a', gap=5, white='ffffff')
        c.line(x, y - 2.6, x + 2, y - 2.4, 'a86d25')
        c.px(x + 2, y + 3.6, 'c08d7c' if not p.mouth else '7a1b2b', None, 3, 1 if not p.mouth else 2)

    def weapon(c, p):
        c.cap(0, 3, 0, 0, 0.9, 0.9, R['black'])
        c.ell(0, -1.4, 3.2, 2.2, R['gold'])
        c.cap(0, -2, 0, -22, 0.8, 0.45, R['steel'], lift=0.14)

    q = p
    if p.anim == 'attack':
        # a lunge: the arm goes out flat and the point leads
        q = Pose(bob=[0, 0, 3, 3, 0][p.t], lean=[-3, -4, 9, 9, 2][p.t], fa=[70, 88, 78, 76, 40][p.t], wa=[20, 12, 18, 20, 20][p.t], ba=[-60, -80, -70, -60, -20][p.t], reach=[-3, -5, 9, 8, 1][p.t], fl=[(3, 0), (3, 1), (12, 0), (12, 0), (4, 0)][p.t], bl=[(-3, 0), (-3, 0), (-7, 0), (-7, 0), (-2, 0)][p.t], mouth=p.t == 2, t=p.t, k=p.k, anim='attack')
    return humanoid(r, q, back, torso, face, weapon, hand_angle=52)


def intern(p):
    r = Rig(leg=8.5, body=(5.0, 6.0), head=(6.6, 6.2), arm=1.8, legw=1.9, skin=R['skin'], top=R['shirt'], legs=R['blue'], boots=R['white'], sleeve=R['shirt'], stance=2.8, neck=0.6)

    def torso(c, p, a):
        x = a['cx']
        c.cap(x - 4.6, a['hip'] - 1, x + 4.8, a['hip'] - 1, 0.9, 0.9, R['leather'])
        # a borrowed tie, a lanyard, a visitor's badge nobody ever replaced
        c.poly([(x + 0.6, a['chest'] - 4.5), (x + 3, a['chest'] - 4.5), (x + 3.8, a['chest'] + 3), (x + 1.8, a['chest'] + 5.4), (x, a['chest'] + 3)], R['blue'], bevel=1.2)
        c.line(x - 3.6, a['chest'] - 4.4, x - 2, a['chest'] + 0.6, 'b8303a')
        c.poly([(x - 4.8, a['chest'] + 0.6), (x - 0.8, a['chest'] + 0.6), (x - 0.8, a['chest'] + 5), (x - 4.8, a['chest'] + 5)], R['blond'], bevel=0.8)
        c.px(x - 4, a['chest'] + 1.6, 'd98d5b', None, 2, 2)

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        # hair that has slept under a desk
        c.poly([(x - 7, y + 2), (x - 7.4, y - 4), (x - 5, y - 9), (x - 3, y - 7), (x - 1, y - 11), (x + 2, y - 8), (x + 5, y - 10), (x + 5.6, y - 6), (x + 7.4, y - 5), (x + 6, y - 2), (x + 3, y - 3.6), (x - 1, y - 2.6), (x - 4, y - 1), (x - 5, y + 3)], R['fur'], bevel=2.6)
        # a paper hat, folded from a memo
        c.poly([(x - 6, y - 7), (x + 1, y - 15), (x + 8, y - 8), (x + 1, y - 9)], R['white'], bevel=1.6)
        c.line(x - 1, y - 10, x + 3, y - 11, '8f98b5')
        c.px(x + 1, y - 13, '2f63c4', None, 2, 2)
        eyes(c, x + 0.8, y - 1, p, gap=5, white='ffffff', h=3)
        c.px(x - 1, y + 2, 'b0603f', None, 3, 1)
        c.px(x + 5, y + 2, 'b0603f', None, 2, 1)
        if p.mouth:
            c.px(x + 2, y + 3.4, '3d0f1f', None, 3, 3)
        else:
            c.px(x + 2, y + 4, '7a3b2e', None, 3, 1)

    def off(c, p, a):
        x, y = a['back_hand']
        # four coffees in a tray
        c.poly([(x - 6, y - 1), (x + 5, y - 1), (x + 4, y + 2), (x - 5, y + 2)], R['fur'], bevel=1)
        for dx in (-4.4, 0, 3.4):
            c.poly([(x + dx - 1.8, y - 5), (x + dx + 1.8, y - 5), (x + dx + 1.4, y), (x + dx - 1.4, y)], R['white'], bevel=1)
            c.px(x + dx - 1, y - 6, '743f31', None, 3, 1)

    def weapon(c, p):
        # a mop. The wet end is charged
        c.cap(0, 9, 0, -12, 0.9, 0.9, R['wood'])
        for dx in (-3, -1, 1, 3):
            c.cap(dx * 0.4, -12, dx * 1.3, -17.5, 1.3, 1.1, R['ice'], glow=0.8)
        c.cap(-2, -12, 2, -12, 1.1, 1.1, R['blue'])

    if p.anim == 'attack':
        p = Pose(bob=p.bob, lean=[-2, 2, 2, 0][p.k], fa=[-20, 50, 55, 20][p.k], wa=[-10, 25, 20, 5][p.k], ba=[20, 30, 35, 10][p.k], mouth=p.mouth, t=p.t, k=p.k, anim='attack')
    return humanoid(r, p, None, torso, face, weapon, off=off, hand_angle=8)


def pickpocket(p):
    r = Rig(leg=9.5, streak=(9, 19), streak_col=('4b3378', 'b194e0', 'fbf0ff'), body=(5.0, 6.0), head=(6.3, 6.0), arm=1.9, legw=2.0,
            skin=R['skin'], top=R['shirt'], legs=R['fur'], shin=R['fur'], boots=R['black'], sleeve=R['shirt'], cuff=R['black'], stance=3.0)

    def back(c, p, a):
        x, y = a['cx'] - 9, a['chest'] + 1 + p.k % 2
        c.ell(x, y, 6.4, 7.2, R['fur'])
        c.poly([(x + 2, y - 8), (x + 7, y - 9), (x + 6, y - 4), (x + 2, y - 5)], R['fur'], bevel=1.4)
        c.px(x - 2, y - 1, 'f5c542', None, 3, 1)
        c.px(x - 2, y + 1, 'f5c542', None, 3, 1)
        c.px(x - 1, y - 2, 'f5c542', None, 1, 5)

    def torso(c, p, a):
        x = a['cx']
        for i in range(4):
            yy = a['chest'] - 4 + i * 3
            w = [3.6, 4.4, 4.6, 4][i]
            c.line(x - w, yy, x + w, yy, '4b3378')
        c.poly([(x - 5, a['chest'] - 5), (x - 1.8, a['chest'] - 5.4), (x - 2.6, a['hip']), (x - 5.4, a['hip'] + 1)], R['plum'], bevel=1.4)
        c.poly([(x + 5, a['chest'] - 5), (x + 3.4, a['chest'] - 5.4), (x + 3.4, a['hip']), (x + 5.6, a['hip'] + 1)], R['plum'], bevel=1.4)
        c.cap(x - 4.6, a['hip'] - 0.4, x + 4.8, a['hip'] - 0.4, 1.0, 1.0, R['leather'])
        # three watches on one chain
        for i in range(3):
            c.ell(x - 1.6 + i * 2.4, a['hip'] + 2 + i % 2, 1.1, 1.1, R['gold'])

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        c.poly([(x - 6, y + 3), (x - 6.8, y - 3), (x - 3, y - 4), (x - 4, y + 3)], R['ginger'], bevel=1.6)
        c.px(x - 2, y - 2, '150e26', None, 9, 4)
        eyes(c, x + 0.6, y - 1, p, col='150e26', gap=5, white='ffffff')
        c.poly([(x - 7.4, y - 3), (x - 7, y - 7), (x - 1, y - 10), (x + 5, y - 8.6), (x + 7, y - 5), (x + 6, y - 3.4)], R['plum'], bevel=2.6)
        c.cap(x + 2, y - 3.8, x + 9.4, y - 3, 1.2, 0.9, R['plum'], lift=0.1)
        c.px(x - 1, y - 10, 'b194e0', None, 2, 1)
        c.line(x + 1, y + 4, x + 5, y + 3, '7a3b2e')
        c.px(x + 5, y + 2, '7a3b2e')
        c.px(x - 1, y + 2, 'b0603f', None, 2, 1)

    def off(c, p, a):
        x, y = a['back_hand']
        c.at(x, y, -140 if p.anim != 'attack' else -60)
        sword(c, 10, R['steel'], R['leather'], 1.3)
        c.reset()

    return humanoid(r, p, back, torso, face, lambda c, p: sword(c, 11, R['steel'], R['leather'], 1.4), off=off, hand_angle=34)


def drummer(p):
    r = Rig(leg=8.5, streak=(11, 21), streak_col=('8a1f5c', 'f27aa8', 'fff2f8'), body=(5.6, 6.4), head=(6.4, 6.0), arm=2.0, legw=2.1,
            skin=R['skin'], top=R['red'], legs=R['white'], shin=R['black'], boots=R['black'], sleeve=R['red'], cuff=R['white'], stance=3.0)

    def back(c, p, a):
        c.ell(a['hx'] - 3, a['hy'] + 2.4, 5.4, 5.6, R['ginger'])

    def torso(c, p, a):
        x = a['cx']
        for i in range(3):
            c.line(x - 3, a['chest'] - 5 + i * 2, x + 4, a['chest'] - 5 + i * 2, 'f5c542')
        # the drum, carried in front because of the argument about the van
        x, y = x + 4.5, a['hip'] - 1
        c.poly([(x - 8, y - 4), (x + 8, y - 4), (x + 8, y + 6), (x - 8, y + 6)], R['blue'], bevel=3)
        c.ell(x, y - 4, 8.4, 2.6, R['white'], lift=0.1)
        c.cap(x - 8, y + 6, x + 8, y + 6, 1.2, 1.2, R['gold'])
        c.cap(x - 8, y - 2.4, x + 8, y - 2.4, 0.9, 0.9, R['gold'])
        for i in range(4):
            c.line(x - 7 + i * 4, y - 1, x - 5 + i * 4, y + 5, 'fff3ab')
            c.line(x - 5 + i * 4, y + 5, x - 3 + i * 4, y - 1, 'fff3ab')

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        w = [0, 1, 1, 0][p.k]
        c.poly([(x - 6.4, y + 1), (x - 6.6, y - 3), (x - 3, y - 4), (x - 4, y + 3)], R['ginger'], bevel=1.6)
        # tall hat, tall feather
        c.poly([(x - 6, y - 4), (x - 5.6, y - 15), (x + 5.8, y - 15), (x + 6.2, y - 4)], R['black'], bevel=2.6)
        c.cap(x - 6, y - 4.6, x + 8, y - 4, 1.1, 1.0, R['black'], lift=0.12)
        c.line(x - 5, y - 6, x + 5, y - 6, 'f5c542')
        c.ell(x + 2, y - 9.6, 2.2, 2.4, R['gold'])
        c.poly([(x, y - 14), (x - 2 - w, y - 23), (x + 1 - w, y - 25), (x + 4, y - 22), (x + 3, y - 14)], R['white'], bevel=1.8)
        eyes(c, x + 0.8, y - 1.2, p, gap=5, white='ffffff')
        c.px(x - 1, y + 2, 'd0567c', None, 2, 1)
        c.px(x + 6, y + 2, 'd0567c', None, 2, 1)
        c.px(x + 2, y + 3.4, '7a1b2b', None, 3, 3 if p.mouth or p.anim == 'cast' else 1)

    def stick(c, length):
        c.cap(0, 2, 0, -length, 0.8, 0.8, R['wood'], lift=0.1)
        c.ell(0, -length, 1.6, 1.8, R['blond'])

    def off(c, p, a):
        x, y = a['back_hand']
        c.at(x, y, 40 + [0, 14, 0, -10][p.k])
        stick(c, 11)
        c.reset()

    q = p
    if p.anim in ('idle', 'cast'):
        q = Pose(bob=p.bob, lean=p.lean, fa=[40, 62, 40, 52][p.k], ba=[-6, -20, -34, -20][p.k], wa=[0, -30, 0, -18][p.k], blink=p.blink, mouth=p.mouth, t=p.t, k=p.k, anim=p.anim)
    return humanoid(r, q, back, torso, face, lambda c, p: stick(c, 12), off=off, hand_angle=20)


def manager(p):
    r = Rig(leg=7, streak=(8, 17), body=(5.6, 5.8), head=(7.2, 5.8), arm=2.0, legw=1.9, skin=R['goblin'], top=R['blue'], legs=R['blue'], boots=R['leather'],
            sleeve=R['blue'], cuff=R['blue'], stance=2.9, neck=3.0)

    def torso(c, p, a):
        x = a['cx']
        # a suit, bought for the interview
        c.poly([(x - 1.4, a['chest'] - 5), (x + 5, a['chest'] - 5), (x + 2.4, a['chest'] + 3.4)], R['shirt'], bevel=1)
        c.poly([(x + 0.8, a['chest'] - 4.5), (x + 3, a['chest'] - 4.5), (x + 3.4, a['chest'] + 1), (x + 2, a['chest'] + 3.4), (x + 0.6, a['chest'] + 1)], R['gold'], bevel=1)
        c.line(x - 1.4, a['chest'] - 5, x + 1.6, a['chest'] + 4, '141a48')
        c.line(x + 5, a['chest'] - 4, x + 2.6, a['chest'] + 4, '141a48')
        c.px(x + 2, a['chest'] + 5, 'f5c542', None, 1, 1)
        c.poly([(x - 5, a['hip'] - 1), (x + 5.6, a['hip'] - 1), (x + 6, a['hip'] + 2), (x + 2, a['hip'] + 1), (x - 5.4, a['hip'] + 2.4)], R['blue'], bevel=1.4)
        c.px(x - 4, a['chest'] - 2, 'e8edf4', None, 2, 1)

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        d = [0, 0, 1, 1][p.k]
        c.poly([(x - 5, y - 1), (x - 14, y - 3 + d), (x - 6, y + 3)], R['goblin'], bevel=2)
        c.poly([(x + 5, y - 1), (x + 13, y - 4 + d), (x + 6, y + 3)], R['goblin'], bevel=2)
        c.px(x - 10, y - 1 + d, 'd0567c', None, 3, 1)
        # slicked back, with a headset for the calls
        c.poly([(x - 7, y), (x - 6.6, y - 5), (x - 1, y - 8), (x + 5, y - 7), (x + 6.6, y - 4), (x + 1, y - 4.6), (x - 4, y - 3)], R['black'], bevel=2)
        c.line(x - 3, y - 6, x + 3, y - 6.6, '5b556e')
        c.cap(x - 5.6, y, x - 5.6, y + 1.4, 1.7, 1.7, R['iron'])
        c.line(x - 5, y + 3, x + 2, y + 6, '7f7e88')
        c.px(x + 2, y + 5, '231f30', None, 2, 2)
        eyes(c, x + 0.6, y - 2, p, col='2a0f12', gap=5, white='fff3ab')
        c.line(x - 1, y - 3.4, x + 2, y - 2.6, '1f3a22')
        c.line(x + 5, y - 2.6, x + 7, y - 3.4, '1f3a22')
        c.poly([(x + 2, y), (x + 4, y), (x + 8, y + 2.8), (x + 2.8, y + 2.6)], R['goblin'], bevel=1.4, lift=0.1)
        c.line(x - 1, y + 4, x + 4, y + 3.4, '16302b')
        if p.mouth:
            c.px(x, y + 4, '3d0f1f', None, 4, 2)

    def weapon(c, p):
        # a presentation pointer
        c.cap(0, 3, 0, 0, 1.2, 1.2, R['black'])
        c.cap(0, 0, 0, -13, 0.8, 0.5, R['steel'], lift=0.1)
        c.px(-1, -15, 'ff3a2a', 1.0, 2, 2)

    def off(c, p, a):
        x, y = a['back_hand']
        c.poly([(x - 4, y - 7), (x + 3, y - 8), (x + 4, y + 2), (x - 3, y + 3)], R['wood'], bevel=1)
        c.poly([(x - 3, y - 6), (x + 2.4, y - 6.8), (x + 3, y + 1), (x - 2, y + 2)], R['white'], bevel=0.6)
        for i in range(3):
            c.px(x - 2, y - 4 + i * 2, '8f98b5', None, 4 - i % 2, 1)
        c.px(x - 1, y - 9, 'c3cbdc', None, 3, 2)

    return humanoid(r, p, None, torso, face, weapon, off=off, hand_angle=34)


# --- monsters ----------------------------------------------------------------------------

def goblin(p, mask=False):
    r = Rig(leg=6, streak=(10, 20) if not mask else (), body=(4.6, 4.8), head=(7.2, 5.8), arm=1.7, legw=1.7, skin=R['goblin'], top=R['leather'] if not mask else R['purple'], legs=R['fur'] if not mask else R['violet'], shin=R['goblin'], boots=R['leather'], stance=2.8, neck=3.2)

    def torso(c, p, a):
        c.poly([(a['cx'] - 4.6, a['hip'] - 1.5), (a['cx'] + 4.6, a['hip'] - 1.5), (a['cx'] + 4, a['hip'] + 3), (a['cx'], a['hip'] + 2), (a['cx'] - 4, a['hip'] + 3.4)], R['fur'] if not mask else R['purple'], bevel=2)

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        d = [0, 0, 1, 1][p.k]
        c.poly([(x - 5, y - 1), (x - 15, y - 4 + d), (x - 6, y + 3)], R['goblin'], bevel=2)
        c.poly([(x + 5, y - 1), (x + 14, y - 5 + d), (x + 6, y + 3)], R['goblin'], bevel=2)
        c.px(x - 11, y - 2 + d, 'd0567c', None, 3, 1)
        if mask:
            c.poly([(x - 4, y - 6), (x + 6.5, y - 6), (x + 7, y), (x + 3.5, y + 6.5), (x, y + 6.5), (x - 4.5, y)], R['bone'], bevel=2.5)
            c.px(x - 1, y - 2, '09080f', None, 3, 3)
            c.px(x + 4, y - 2, '09080f', None, 2, 3)
            c.px(x, y - 1, 'd3a8ff', 1.0)
            c.px(x + 4, y - 1, 'd3a8ff', 1.0)
            c.line(x, y + 4, x + 5, y + 4, '4a3b46')
            for i, h in enumerate(('red', 'gold', 'teal')):
                c.poly([(x - 4 + i * 4, y - 5), (x - 6.5 + i * 5, y - 14 + abs(i - 1) * 2), (x - 2 + i * 4, y - 5)], R[h], bevel=1.2)
        else:
            c.ell(x - 0.5, y - 1, 2.3, 2.1, R['blond'], lift=0.2)
            c.ell(x + 5, y - 1, 2.0, 2.1, R['blond'], lift=0.2)
            if p.blink:
                c.line(x - 2, y - 1, x + 1, y - 1, '1f3a22')
                c.line(x + 4, y - 1, x + 6, y - 1, '1f3a22')
            else:
                c.px(x, y - 2, '2a0f12', None, 1, 3)
                c.px(x + 5, y - 2, '2a0f12', None, 1, 3)
            c.poly([(x + 1.5, y), (x + 4, y), (x + 8, y + 3.6), (x + 2.5, y + 3)], R['goblin'], bevel=1.6, lift=0.1)
            c.line(x - 1, y + 4, x + 5, y + 4, '16302b')
            c.px(x, y + 4, 'fffbe8', None, 1, 2)
            c.px(x + 4, y + 4, 'fffbe8', None, 1, 1)

    if mask:
        return humanoid(r, p, None, torso, face, lambda c, p: staff(c, R['magic'], 19), hand_angle=6)
    return humanoid(r, p, None, torso, face, lambda c, p: sword(c, 11, R['iron'], R['leather'], 1.6), hand_angle=40)


def skeleton(p, archer=False):
    r = Rig(leg=9.5, streak=(12, 23) if not archer else (), body=(4.6, 5.0), head=(6.4, 5.8), arm=1.2, legw=1.15, skin=R['bone'], top=R['black'], legs=R['bone'], boots=R['bone'], stance=2.8)

    def back(c, p, a):
        if archer:
            c.poly([(a['cx'] - 3, a['chest'] - 5), (a['cx'] + 3, a['chest'] - 5), (a['cx'], a['g'] - 7), (a['cx'] - 8, a['g'] - 5), (a['cx'] - 6, a['g'] - 9)], R['violet'], bevel=2.5)

    def torso(c, p, a):
        x, y = a['cx'], a['chest']
        for i, w in enumerate((4, 4.4, 3.8)):
            c.cap(x - w, y - 3 + i * 3, x + w, y - 3 + i * 3, 0.9, 0.9, R['bone'])
        c.cap(x + 0.5, y - 5, x + 0.5, a['hip'], 0.9, 0.9, R['bone'])
        c.cap(x - 3, a['hip'], x + 3.4, a['hip'], 1.5, 1.5, R['bone'])
        if not archer:
            c.poly([(x - 4, a['hip'] - 1), (x + 4, a['hip'] - 1), (x + 3, a['hip'] + 5), (x, a['hip'] + 3), (x - 2, a['hip'] + 6)], R['crimson'], bevel=1.5)

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        jaw = 1.6 if p.mouth else 0
        c.poly([(x - 2, y + 3), (x + 5.5, y + 3), (x + 5, y + 7 + jaw), (x - 1, y + 7 + jaw)], R['bone'], bevel=1.6)
        c.px(x - 1.5, y - 2, '09080f', None, 3, 3)
        c.px(x + 3.5, y - 2, '09080f', None, 3, 3)
        g = 'ff7a14' if not archer else 'b8f05a'
        if not p.blink:
            c.px(x, y - 1, g, 1.0)
            c.px(x + 5, y - 1, g, 1.0)
        c.px(x + 2, y + 2, '4a3b46', None, 1, 1)
        for i in range(0, 6, 2):
            c.px(x - 1 + i, y + 4, '4a3b46', None, 1, 2)
        if archer:
            c.poly([(x - 8, y + 5), (x - 7.5, y - 4), (x - 2, y - 9.5), (x + 4, y - 8.5), (x + 7.5, y - 3), (x + 4, y - 5), (x - 1.5, y - 5), (x - 4, y - 1), (x - 4, y + 6)], R['violet'], bevel=2.6)
        else:
            c.poly([(x - 7, y - 3), (x - 6, y - 7.5), (x, y - 9.5), (x + 5.5, y - 7.5), (x + 7, y - 3.6)], R['iron'], bevel=2.4)
            c.px(x - 3, y - 7, '94361a', None, 2, 2)

    if archer:
        draw = [6, 0, 0, 2][p.k] if p.anim == 'attack' else 0

        def weapon(c, p):
            bow(c, draw)
            if p.anim == 'attack' and p.k == 0:
                arrow(c, -draw)
        if p.anim == 'attack':
            p = Pose(bob=p.bob, lean=[-2, 0, 0, 0][p.k], fa=[62, 58, 55, 30][p.k], ba=[70, -10, -20, 0][p.k], reach=2, fl=(3, 0), bl=(-3, 0), mouth=p.k == 1, t=p.t, k=p.k, anim='attack')
        return humanoid(r, p, back, torso, face, weapon, hand_angle=0 if p.anim == 'attack' else 12)
    return humanoid(r, p, back, torso, face, lambda c, p: sword(c, 16, R['iron'], R['leather'], 1.8), hand_angle=28)


def orc(p):
    r = Rig(leg=8, streak=(12, 25), body=(8.0, 7.2), head=(6.6, 5.8), arm=3.0, legw=2.9, skin=R['orc'], top=R['leather'], legs=R['iron'], boots=R['iron'], stance=4.2, neck=1.5)

    def torso(c, p, a):
        x = a['cx']
        c.ell(x + 1, a['chest'] + 3, 5.5, 4.4, R['orc'])
        c.cap(x - 7, a['hip'] - 1, x + 7.4, a['hip'] - 1, 1.5, 1.5, R['iron'])
        c.ell(x + 1.5, a['hip'] - 1, 2.2, 2.0, R['bone'])
        c.px(x + 0.5, a['hip'] - 2, '09080f')
        c.px(x + 2.5, a['hip'] - 2, '09080f')
        for s in (-1, 1):
            c.ell(x + s * 7.4, a['chest'] - 3.6, 4.0, 3.2, R['iron'])
            c.cap(x + s * 8.5, a['chest'] - 6, x + s * 10, a['chest'] - 9, 1.2, 0.5, R['bone'])

    def face(c, p, a):
        x, y = a['hx'] + 1, a['hy'] + 1.5
        c.poly([(x - 6, y - 3), (x - 11, y - 4), (x - 6, y + 1)], R['orc'], bevel=1.5)
        c.ell(x + 1.5, y + 3.2, 6, 3.6, R['orc'])
        c.poly([(x - 5, y - 4), (x - 2, y - 11), (x + 2, y - 9), (x + 3, y - 5)], R['black'], bevel=1.6)
        eyes(c, x, y - 2, p, col='ffc233', gap=4, h=1, glow=0.7)
        c.line(x - 1, y - 3, x + 5, y - 3, '1b2f33')
        c.line(x - 2, y + 3, x + 6, y + 3, '1b2f33')
        c.poly([(x - 2.5, y + 4), (x - 0.5, y + 4), (x - 1.8, y - 0.5)], R['bone'], bevel=1)
        c.poly([(x + 4.5, y + 4), (x + 6.8, y + 4), (x + 6.2, y - 0.5)], R['bone'], bevel=1)

    return humanoid(r, p, None, torso, face, lambda c, p: axe(c, 13, R['iron'], 1.25), hand_angle=26)


def knight(p):
    r = Rig(leg=9, streak=(16, 29), streak_col=('7a1b2b', 'e5594a', 'ffd9c0'), body=(7.2, 7.2), head=(6.2, 6.4), arm=2.8, legw=2.7, skin=R['dark'], top=R['dark'], legs=R['dark'], boots=R['black'], stance=3.8, neck=1.5)

    def back(c, p, a):
        sw = [0, 1, 2, 1][p.k]
        c.poly([(a['cx'] - 6, a['chest'] - 6), (a['cx'] + 4, a['chest'] - 6), (a['cx'] + 2, a['g'] - 2), (a['cx'] - 6, a['g'] - 4), (a['cx'] - 12 - sw, a['g'] - 2)], R['crimson'], bevel=3)

    def torso(c, p, a):
        x = a['cx']
        c.line(x + 1, a['chest'] - 4, x + 1, a['hip'] - 2, '7f8aa8')
        c.cap(x - 6.5, a['hip'] - 1, x + 6.5, a['hip'] - 1, 1.3, 1.3, R['crimson'])
        for s in (-1, 1):
            c.ell(x + s * 7.2, a['chest'] - 3.4, 4.0, 3.6, R['dark'], lift=0.06)
            c.line(x + s * 7.2 - 2, a['chest'] - 1.5, x + s * 7.2 + 2, a['chest'] - 1.5, 'c23a44')

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        sw = [0, 0, 1, 1][p.k]
        c.poly([(x - 1, y - 6), (x + 1.5, y - 11), (x - 5, y - 13), (x - 12, y - 8 + sw), (x - 10, y - 2 + sw), (x - 6, y - 6)], R['red'], bevel=2.6)
        c.poly([(x - 6.4, y + 5), (x - 6.6, y - 3), (x - 2, y - 7.5), (x + 3.5, y - 7), (x + 7.5, y - 1), (x + 6, y + 7), (x - 2, y + 7.4)], R['dark'], bevel=3, lift=0.05)
        c.px(x - 1, y - 1, '09080f', None, 8, 2)
        if not p.blink:
            c.px(x + 1, y - 1, 'ff3a2a', 1.0, 2, 1)
            c.px(x + 5, y - 1, 'ff3a2a', 1.0, 2, 1)
        for i in range(3):
            c.px(x + 1 + i * 2, y + 3, '09080f', None, 1, 3)

    return humanoid(r, p, back, torso, face, lambda c, p: sword(c, 23, R['dark'], R['crimson'], 3.0), hand_angle=20)


def bat(p):
    c = stage()
    flap = {'idle': [-1, 0.2, 1, 0.2], 'walk': [-1, 0.4, 1, 0.4], 'attack': [-1.2, 1, 1, 0]}.get(p.anim, [0.6, -1, 0, 0])[p.k]
    x, y = 24 + p.lean, 23 + flap * 1.6 + (3 if p.anim == 'attack' and p.k in (1, 2) else 0)
    for s in (-1, 1):
        tip = (x + s * 18, y - 3 + flap * 9)
        mid = (x + s * 10, y - 8 + flap * 3)
        c.poly([(x + s * 3, y - 2), mid, tip, (x + s * 14, y + 3 + flap * 5), (x + s * 11, y + 2 + flap * 3), (x + s * 8, y + 6 + flap * 2), (x + s * 5, y + 3)], R['violet'], bevel=2)
        c.line(x + s * 3, y - 2, mid[0], mid[1], '9c74c8')
        c.line(mid[0], mid[1], tip[0], tip[1], '9c74c8')
        c.line(mid[0], mid[1], x + s * 9, y + 4 + flap * 2, '2a1746')
    c.ell(x, y + 0.5, 6, 6, R['purple'])
    for s in (-1, 1):
        c.poly([(x + s * 1.5, y - 4), (x + s * 5.5, y - 11), (x + s * 5.5, y - 2)], R['purple'], bevel=1.5)
    c.ell(x + 0.8, y + 2.6, 3.6, 2.8, R['violet'], lift=0.2)
    if p.blink:
        c.line(x - 3, y - 1, x - 1, y - 1, '1d1033')
        c.line(x + 2, y - 1, x + 4, y - 1, '1d1033')
    else:
        c.px(x - 3, y - 2, 'ffc233', 1.0, 2, 2)
        c.px(x + 2, y - 2, 'ffc233', 1.0, 2, 2)
    c.px(x - 1, y + 3, 'fffbe8', None, 1, 2)
    c.px(x + 2, y + 3, 'fffbe8', None, 1, 2)
    return finish(c, FLAT, p)


def slime(p, small=False):
    c = stage()
    s = 0.62 if small else 1.0
    sq = {'idle': [0, 0.06, 0.12, 0.06], 'walk': [0.2, -0.15, -0.2, 0.1], 'attack': [0.25, -0.25, -0.1, 0.1], 'hurt': [0.3], 'down': [0.62]}.get(p.anim, [0.15, -0.2, 0, 0])[p.k]
    hop = {'walk': [0, 4, 5, 0], 'attack': [0, 5, 2, 0]}.get(p.anim, [0, 0, 0, 0])[p.k]
    push = 5 if p.anim == 'attack' and p.k in (1, 2) else 0
    w, h = 13 * s * (1 + sq), 12 * s * (1 - sq)
    x, g = 24 + push, 44 - hop
    c.ell(x, g - h * 0.75, w, h, R['slime'], lift=0.08)
    c.poly([(x - w * 0.98, g - h * 0.6), (x + w * 0.98, g - h * 0.6), (x + w * 1.08, g - 1), (x + w * 0.6, g), (x - w * 0.6, g), (x - w * 1.08, g - 1)], R['slime'], bevel=3, lift=0.12)
    # soften the seam
    c.ell(x, g - h * 0.78, w * 0.9, h * 0.85, R['slime'], lift=0.14)
    if not small:
        c.ell(x - 4, g - h * 0.62, 3.4, 3.0, R['bone'], contrast=0.6, lift=-0.1)
        c.px(x - 6, g - h * 0.62, '17705c', None, 2, 2)
        c.px(x - 3, g - h * 0.62, '17705c', None, 2, 2)
        c.cap(x + 4, g - h * 0.3, x + 8, g - h * 0.4, 0.9, 0.9, R['bone'], contrast=0.6, lift=-0.1)
    ey = g - h * 1.05
    if p.blink:
        c.line(x + 1 * s, ey + 1, x + 4 * s, ey + 1, '0f3a3a')
        c.line(x + 7 * s, ey + 1, x + 10 * s, ey + 1, '0f3a3a')
    else:
        for ex in (0, 7):
            c.px(x + ex * s, ey - 1, 'ffffff', None, 3, 4 if not small else 3)
            c.px(x + ex * s + 1, ey, '0f2a30', None, 2, 2)
    c.px(x + 3.5 * s, ey + 4, '0f3a3a', None, 3, 3 if p.mouth else 1)
    c.px(x - w * 0.55, g - h * 1.35, 'f4ffe8', 0.4, 3, 2)
    c.px(x - w * 0.7, g - h * 1.1, 'f4ffe8', 0.4, 1, 2)
    return finish(c, FLAT, p)


def mimic(p):
    c = stage()
    gape = {'idle': [5, 6, 7, 6], 'walk': [4, 7, 4, 7], 'attack': [11, 2, 1, 5], 'down': [1]}.get(p.anim, [9, 10, 0, 0])[p.k]
    hop = {'walk': [0, 3, 0, 3]}.get(p.anim, [0] * 4)[p.k]
    x, g = 24 + p.lean, 43 - hop
    for i, dx in enumerate((-8, 7)):
        c.cap(x + dx, g - 5, x + dx + (2 if (p.k + i) % 2 else -1), g, 2.0, 1.8, R['purple'])
    c.poly([(x - 12, g - 14), (x + 12, g - 14), (x + 11, g - 3), (x - 11, g - 3)], R['wood'], bevel=2)
    for dx in (-10, 8):
        c.poly([(x + dx, g - 14), (x + dx + 3, g - 14), (x + dx + 3, g - 3), (x + dx, g - 3)], R['gold'], bevel=1)
    top = g - 14 - gape
    c.poly([(x - 11, g - 14), (x + 11, g - 14), (x + 11, top), (x - 11, top)], R['crimson'], bevel=1, flat=0)
    c.ell(x - 3, top + gape * 0.55, 2.6, 2.4, R['blond'], glow=0.6)
    c.px(x - 3, top + gape * 0.5, '240a1c', None, 1, 2)
    c.ell(x + 4.5, top + gape * 0.55, 2.0, 1.9, R['blond'], glow=0.6)
    c.px(x + 5, top + gape * 0.5, '240a1c', None, 1, 2)
    c.poly([(x - 12.5, top), (x - 11, top - 7), (x - 5, top - 9.5), (x + 5, top - 9.5), (x + 11, top - 7), (x + 12.5, top)], R['wood'], bevel=3)
    for dx in (-10, 8):
        c.poly([(x + dx, top), (x + dx + 0.5, top - 8), (x + dx + 3, top - 9), (x + dx + 3, top)], R['gold'], bevel=1)
    c.ell(x + 0.5, top - 1.5, 2.2, 2.4, R['gold'])
    for i in range(6):
        c.poly([(x - 11 + i * 4, top), (x - 7.4 + i * 4, top), (x - 9.2 + i * 4, top + 3.4)], R['bone'], bevel=0.9)
        c.poly([(x - 10 + i * 3.7, g - 13.5), (x - 6.8 + i * 3.7, g - 13.5), (x - 8.4 + i * 3.7, g - 17)], R['bone'], bevel=0.9)
    lick = {'attack': [2, 12, 12, 6]}.get(p.anim, [4, 5, 6, 5])[p.k]
    c.cap(x + 3, g - 14, x + 6 + lick * 0.6, g - 10 + lick * 0.4, 2.4, 2.2, R['pink'])
    c.cap(x + 6 + lick * 0.6, g - 10 + lick * 0.4, x + 7 + lick, g - 7, 2.2, 1.6, R['pink'])
    return finish(c, FLAT, p)


def spider(p):
    c = stage()
    x, g = 24 + p.lean * 0.8, 44
    y = g - 11 + p.bob - (4 if p.anim == 'attack' and p.k == 1 else 0) + (5 if p.anim == 'down' else 0)
    step = p.t if p.anim == 'walk' else 0
    curl = p.anim == 'down'
    for i in range(4):
        for s in (-1, 1):
            up = math.sin((step + i * 1.5 + (s > 0) * 3) * math.pi / 3) * 3 if p.anim == 'walk' else math.sin(p.k * 0.8 + i) * 0.5
            root = (x + s * (3 + i * 0.6), y + 1)
            knee = (x + s * (9 + i * 3.0), y - 8 + i * 2.4 - max(0, up))
            foot = (x + s * (11 + i * 3.6), g - 1 - max(0, up))
            if p.anim in ('attack', 'cast') and i == 0:
                knee, foot = (x + s * 8, y - 12), (x + s * 12 + 4, y - 16 if p.k == 0 else y - 2)
            if curl:
                knee, foot = (x + s * (7 + i * 1.5), y - 10 + i), (x + s * (3 + i), y - 5)
            c.cap(*root, *knee, 1.4, 1.1, R['black'], lift=0.08)
            c.cap(*knee, *foot, 1.1, 0.6, R['plum'], lift=0.1)
    c.ell(x - 5, y - 3, 8.4, 7.6, R['plum'])
    c.poly([(x - 8, y - 7), (x - 2, y - 7), (x - 5, y - 3)], R['red'], bevel=1, lift=0.1)
    c.poly([(x - 8, y + 1), (x - 2, y + 1), (x - 5, y - 3)], R['red'], bevel=1, lift=0.1)
    c.ell(x + 5, y, 5.6, 5.0, R['black'], lift=0.1)
    for dx, dy, w in ((3, -3, 2), (7, -3, 2), (2, 0, 1), (9, 0, 1), (5, -5, 1), (7, -5, 1)):
        c.px(x + dx, y + dy, 'ff3a2a' if not p.blink else '7a1b2b', 1.0 if not p.blink else None, w, w)
    for s in (0, 3.4):
        c.cap(x + 4 + s, y + 3, x + 4.6 + s, y + 6.4 + (1.5 if p.mouth else 0), 1.1, 0.5, R['bone'])
    return finish(c, FLAT, p)


def bomber(p):
    r = Rig(leg=6, body=(5.0, 5.0), head=(6.8, 5.6), arm=1.8, legw=1.8, skin=R['goblin'], top=R['ginger'], legs=R['fur'], boots=R['leather'], stance=3.0, neck=3.0)

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        d = [0, 0, 1, 1][p.k]
        c.poly([(x - 5, y), (x - 13, y - 2 + d), (x - 6, y + 4)], R['goblin'], bevel=2)
        c.poly([(x + 5, y), (x + 12, y - 3 + d), (x + 6, y + 4)], R['goblin'], bevel=2)
        c.poly([(x - 8, y - 2), (x - 6.6, y - 7), (x, y - 9), (x + 6, y - 7), (x + 7.6, y - 2)], R['iron'], bevel=2.6)
        c.ell(x + 0.4, y - 6.6, 1.8, 1.6, R['fire'], glow=0.5)
        for dx in (-1.6, 4):
            c.ell(x + dx + 1, y + 0.4, 2.5, 2.4, R['gold'])
            c.ell(x + dx + 1, y + 0.4, 1.6, 1.5, R['ice'], glow=0.25)
        c.line(x - 1, y + 4.6, x + 5, y + 4.6, '16302b')
        c.px(x + 1, y + 4.6, 'fffbe8', None, 1, 1)
        c.px(x + 3, y + 4.6, 'fffbe8', None, 1, 1)

    lit = p.anim in ('attack', 'cast')

    def weapon(c, p):
        c.reset()
        x, y = 24 + p.lean + 7, 44 - 11 + p.bob - (7 if lit else 0)
        c.ell(x, y, 7.4, 7.2, R['black'], lift=0.04)
        c.px(x - 4, y - 5, 'b5b4ba', None, 3, 2)
        c.poly([(x - 2, y - 9), (x + 2, y - 9), (x + 2, y - 6), (x - 2, y - 6)], R['iron'], bevel=1)
        c.line(x, y - 9, x + 3, y - 13, 'd39c62')
        s = p.k % 2
        c.px(x + 3, y - 15, 'ffc233', 1.0, 2, 2)
        c.px(x + 2 + s * 3, y - 16 - s, 'fff6b0', 1.0)
        c.px(x + 5 - s * 2, y - 13, 'ff7a14', 1.0)

    q = Pose(bob=p.bob, lean=p.lean, fa=34 if not lit else 70, ba=48 if not lit else 80, fl=p.fl, bl=p.bl, blink=p.blink, t=p.t, k=p.k, anim=p.anim)
    return humanoid(r, q, None, None, face, weapon)


def ghost(p):
    c = stage()
    drift = [0, -1, -2, -1][p.k]
    x, y = 24 + p.lean, 24 + drift + (3 if p.anim == 'down' else 0)
    wave = p.t
    pts = [(x - 9, y + 4), (x - 9, y - 4), (x - 5, y - 11), (x + 2, y - 13), (x + 8, y - 9), (x + 10, y - 2), (x + 10, y + 5)]
    tail = []
    for i in range(7):
        tx = x + 10 - i * 4
        tail.append((tx - 2 - i * 0.8, y + 14 + (3.2 if (i + wave) % 2 else -1) - i * 0.4))
    c.poly(pts + tail, R['ghost'], bevel=5, dome=0.9)
    c.glow[c.a] = 0.16
    for s, dy in ((-1, 2), (1, 0)):
        lift = -9 if p.anim in ('attack', 'cast') else 0
        c.cap(x + s * 8, y + 1 + dy, x + s * 13 + (5 if p.anim == 'attack' and p.k == 1 else 0), y + 5 + lift, 2.6, 1.8, R['ghost'], glow=0.16)
    if p.blink:
        c.px(x, y - 4, '2a4a6a', None, 3, 1)
        c.px(x + 6, y - 4, '2a4a6a', None, 3, 1)
    else:
        c.px(x, y - 6, '1c2a44', None, 3, 4)
        c.px(x + 6, y - 6, '1c2a44', None, 3, 4)
        c.px(x + 1, y - 5, '62bdf0', 1.0)
        c.px(x + 7, y - 5, '62bdf0', 1.0)
    c.px(x + 2, y, '1c2a44', None, 4, 5 if p.mouth else 2)
    # still wearing the tie
    c.poly([(x + 1.5, y + 5), (x + 5, y + 5), (x + 5.6, y + 11), (x + 3.4, y + 13.5), (x + 1, y + 11)], R['blue'], bevel=1.2)
    return finish(c, FLAT, p)


def imp(p):
    r = Rig(leg=7, body=(4.4, 4.8), head=(6.6, 5.6), arm=1.6, legw=1.6, skin=R['imp'], top=R['imp'], legs=R['imp'], boots=R['black'], stance=2.8, neck=2.6)

    def back(c, p, a):
        x, y = a['cx'], a['chest']
        f = [0, 3, 5, 3][p.k] if p.anim != 'attack' else -3
        c.poly([(x - 2, y - 3), (x - 9, y - 12 + f), (x - 17, y - 9 + f), (x - 13, y - 5 + f), (x - 14, y + 1), (x - 8, y - 1), (x - 3, y + 2)], R['crimson'], bevel=1.8)
        c.poly([(x + 2, y - 3), (x + 6, y - 11 + f), (x + 13, y - 11 + f), (x + 11, y - 5 + f), (x + 4, y)], R['crimson'], bevel=1.8, lift=-0.1)
        c.cap(x - 3, a['hip'], x - 9, a['hip'] + 4, 1.1, 0.8, R['imp'])
        c.cap(x - 9, a['hip'] + 4, x - 14, a['hip'] - 1, 0.8, 0.6, R['imp'])
        c.poly([(x - 13, a['hip']), (x - 18, a['hip'] - 3), (x - 14, a['hip'] - 5)], R['imp'], bevel=1)

    def torso(c, p, a):
        c.ell(a['cx'] + 1, a['chest'] + 2, 3.0, 3.0, R['ginger'], lift=0.1)

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        for s in (-1, 1):
            c.cap(x + s * 3.6, y - 4, x + s * 6.4, y - 8, 1.7, 1.2, R['bone'])
            c.cap(x + s * 6.4, y - 8, x + s * 5, y - 12, 1.2, 0.5, R['bone'])
            c.poly([(x + s * 5, y - 1), (x + s * 11, y - 4), (x + s * 6, y + 2)], R['imp'], bevel=1.4)
        if p.blink:
            c.px(x - 1, y - 1, '3a0c1e', None, 3, 1)
            c.px(x + 4, y - 1, '3a0c1e', None, 3, 1)
        else:
            c.px(x - 1, y - 2, 'fff6b0', 1.0, 3, 2)
            c.px(x + 4, y - 2, 'fff6b0', 1.0, 3, 2)
            c.px(x + 1, y - 2, '3a0c1e', None, 1, 2)
            c.px(x + 5, y - 2, '3a0c1e', None, 1, 2)
        c.line(x - 2, y - 4, x + 1, y - 3, '3a0c1e')
        c.line(x + 4, y - 3, x + 7, y - 4, '3a0c1e')
        c.px(x - 1, y + 2, '3a0c1e', None, 7, 3 if p.mouth else 2)
        for i in range(3):
            c.px(x + i * 2, y + 2, 'fffbe8')

    def weapon(c, p):
        big = {'attack': [3.4, 1.0, 0.0, 1.6], 'cast': [3.4, 4.6, 0, 0]}.get(p.anim, [2.0, 2.4, 2.2, 2.4])[p.k]
        if big > 0:
            c.ell(0, -3, big + 0.8, big + 1.2, R['fire'], glow=1.0, lift=0.1)
            c.px(-1 + p.k % 2, -7 - big, 'ffc233', 1.0, 1, 2)

    return humanoid(r, p, back, torso, face, weapon)


def necromancer(p):
    r = Rig(leg=8, body=(5.6, 7.0), head=(6.0, 5.8), arm=2.0, legw=1.6, skin=R['bone'], top=R['black'], legs=R['black'], boots=R['black'], sleeve=R['black'], stance=2.8, neck=1.5)

    def back(c, p, a):
        sw = [0, 1, 2, 1][p.k]
        x = a['cx']
        c.poly([(x - 6, a['chest'] - 8), (x + 5, a['chest'] - 8), (x + 5, a['g'] - 2), (x - 3, a['g']), (x - 12 - sw, a['g'] - 1)], R['teal'], bevel=3.4, lift=-0.1)

    def torso(c, p, a):
        x = a['cx']
        c.poly([(x - 5.4, a['chest'] - 3), (x + 5.4, a['chest'] - 3), (x + 7.6, a['g'] - 1), (x + 3, a['g'] - 2.4), (x - 1, a['g'] - 1), (x - 4, a['g'] - 2.4), (x - 7.6, a['g'] - 1)], R['black'], bevel=3.4, lift=0.06)
        c.poly([(x - 1, a['chest'] - 3), (x + 3, a['chest'] - 3), (x + 4, a['g'] - 3), (x - 2, a['g'] - 3)], R['teal'], bevel=1.4)
        c.px(x, a['chest'] + 2, 'b8f05a', 0.8, 2, 2)
        c.px(x + 1, a['hip'] + 2, 'b8f05a', 0.6, 1, 2)
        c.cap(x - 5, a['hip'] - 2, x + 5.6, a['hip'] - 2, 1.0, 1.0, R['bone'])

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        c.poly([(x - 8, y + 8), (x - 8.6, y - 3), (x - 4, y - 10), (x + 2, y - 12), (x + 7, y - 7), (x + 8, y), (x + 4.5, y - 3.6), (x - 1.6, y - 3.6), (x - 3.6, y + 1), (x - 3, y + 8)], R['teal'], bevel=3)
        c.px(x - 1.4, y - 2, '09080f', None, 3, 3)
        c.px(x + 3.6, y - 2, '09080f', None, 3, 3)
        if not p.blink:
            c.px(x, y - 1, 'b8f05a', 1.0)
            c.px(x + 5, y - 1, 'b8f05a', 1.0)
        c.poly([(x - 1, y + 3), (x + 6, y + 3), (x + 5, y + 6.4 + (1.4 if p.mouth else 0)), (x, y + 6.4 + (1.4 if p.mouth else 0))], R['bone'], bevel=1.4)
        for i in range(0, 6, 2):
            c.px(x + i, y + 3.6, '4a3b46', None, 1, 2)
        # half moon glasses: this one does paperwork too
        c.line(x - 2, y + 1, x + 7, y + 1, 'f5c542')

    def weapon(c, p):
        c.cap(0, 10, 0, -13, 1.0, 1.1, R['bone'])
        c.ell(0, -16, 3.6, 3.4, R['bone'])
        c.px(-2, -17, 'b8f05a', 1.0, 2, 2)
        c.px(1, -17, 'b8f05a', 1.0, 2, 2)
        for s in (-1, 1):
            c.cap(s * 3, -18, s * 5.6, -22, 1.1, 0.5, R['bone'])

    return humanoid(r, p, back, torso, face, weapon, hand_angle=5)


def golem(p):
    r = Rig(leg=8, streak=(12, 24), body=(9.4, 8.2), head=(5.6, 5.0), arm=4.0, legw=3.8, skin=R['stone'], top=R['stone'], legs=R['stone'], boots=R['stone'], stance=5.0, neck=-0.6)

    def torso(c, p, a):
        x, y = a['cx'], a['chest']
        c.poly([(x - 10, y - 7), (x + 9, y - 8), (x + 11, y - 1), (x + 8, y + 8), (x - 7, y + 8), (x - 11, y)], R['stone'], bevel=3.6)
        c.line(x - 7, y - 4, x - 3, y, '24222f')
        c.line(x - 3, y, x - 5, y + 5, '24222f')
        c.line(x + 8, y + 2, x + 4, y + 6, '24222f')
        # a letterbox that glows: somebody has been posting memos in there
        c.px(x - 1, y - 2, 'd23a0c', 1.0, 7, 3)
        c.px(x, y - 2, 'ffc233', 1.0, 5, 2)
        for s in (-1, 1):
            c.ell(x + s * 9.6, y - 5, 5.0, 4.4, R['stone'], lift=0.05)
        for dx, dy, w in ((-13, -9, 6), (-10, -10, 4), (6, -9, 4), (-6, 6, 4)):
            c.ell(x + dx + w / 2, y + dy, w / 2 + 0.6, 1.5, R['moss'])

    def face(c, p, a):
        x, y = a['hx'] + 1, a['hy'] + 2
        c.poly([(x - 6, y - 5), (x + 5.6, y - 5.4), (x + 6.6, y + 4), (x - 5.6, y + 4.6)], R['stone'], bevel=2.4, lift=0.04)
        c.px(x - 3, y - 2, '24222f', None, 9, 3)
        if not p.blink:
            c.px(x - 1, y - 1, 'ffc233', 1.0, 2, 1)
            c.px(x + 3, y - 1, 'ffc233', 1.0, 2, 1)
        c.ell(x - 3, y - 5, 3.4, 1.5, R['moss'])
        c.px(x - 1, y - 8, 'aabf70', None, 1, 2)
        c.px(x - 1, y - 10, 'f27aa8', None, 2, 2)

    def weapon(c, p):
        c.ell(0, 0.5, 5.2, 5.0, R['stone'], lift=0.04)
        c.line(-2, -2, 1, 1, '24222f')

    return humanoid(r, p, None, torso, face, weapon)


def ogre(p):
    r = Rig(size=80, x=40, ground=75, leg=12, streak=(20, 40), body=(15.5, 14.0), head=(9.5, 8.5), arm=5.4, legw=5.4, skin=R['ogre'], top=R['ogre'], legs=R['dark'], boots=R['leather'], stance=8, neck=5)

    def torso(c, p, a):
        x, y = a['cx'], a['chest']
        # a shirt that lost the fight with the belly, and a tie
        c.poly([(x - 14, y - 10), (x + 14, y - 10), (x + 15, y - 1), (x + 9, y + 3), (x + 1, y + 1), (x - 8, y + 3), (x - 15.5, y)], R['white'], bevel=4)
        c.ell(x + 2, y + 7, 12.5, 8.4, R['ogre'], lift=0.04)
        c.px(x + 2, y + 10, '87504a', None, 2, 2)
        c.poly([(x + 0.5, y - 9), (x + 5, y - 9), (x + 6.5, y + 4), (x + 3, y + 8), (x - 0.5, y + 4)], R['red'], bevel=1.6)
        for i in range(3):
            c.line(x + 0.5, y - 5 + i * 4, x + 5, y - 7 + i * 4, 'f79a72')
        c.cap(x - 13, a['hip'], x + 14, a['hip'], 2.0, 2.0, R['leather'])
        c.ell(x + 3, a['hip'], 2.8, 2.4, R['gold'])
        c.poly([(x - 11, y - 5), (x - 5, y - 5), (x - 5, y + 2), (x - 11, y + 2)], R['blue'], bevel=1.2)
        c.px(x - 10, y - 3, 'fff2e0', None, 3, 3)

    def face(c, p, a):
        x, y = a['hx'] + 2, a['hy'] + 4
        c.poly([(x - 8, y - 2), (x - 14, y - 5), (x - 8, y + 3)], R['ogre'], bevel=2)
        c.ell(x + 2, y + 4.5, 8.8, 5.4, R['ogre'])
        c.poly([(x - 8, y - 4), (x - 7, y - 9), (x - 3, y - 11), (x + 5, y - 10), (x + 6, y - 7), (x - 2, y - 7)], R['fur'], bevel=1.6)
        c.px(x - 1, y - 2, 'fff2e0', None, 4, 3)
        c.px(x + 6, y - 2, 'fff2e0', None, 3, 3)
        if p.blink:
            c.px(x - 1, y - 2, 'b87d66', None, 4, 2)
            c.px(x + 6, y - 2, 'b87d66', None, 3, 2)
        else:
            c.px(x + 1, y - 1, '231f30', None, 2, 2)
            c.px(x + 7, y - 1, '231f30', None, 2, 2)
        c.line(x - 2, y - 4, x + 3, y - 3, '54302f')
        c.line(x + 6, y - 3, x + 9, y - 4, '54302f')
        c.ell(x + 4.5, y + 2, 2.8, 2.2, R['pink'], contrast=0.7)
        if p.mouth:
            c.px(x - 1, y + 5, '3d0f1f', None, 9, 4)
            c.px(x, y + 7, 'fffbe8', None, 2, 2)
            c.px(x + 5, y + 7, 'fffbe8', None, 2, 2)
        else:
            c.line(x - 2, y + 7, x + 8, y + 6, '54302f')
            c.px(x, y + 4, 'fffbe8', None, 2, 3)
            c.px(x + 6, y + 4, 'fffbe8', None, 2, 3)

    def weapon(c, p):
        c.t = (c.t[0], c.t[1], c.t[2], 1.55)
        club(c, 16)

    return humanoid(r, p, None, torso, face, weapon, hand_angle=20)


def dragon(p):
    c = stage(80)
    down = p.anim == 'down'
    x, g = 38 + p.lean * 1.2, 75
    y = 48 + p.bob + (14 if down else 0)
    flap = {'idle': [0, 2, 4, 2], 'walk': [-6, 2, 8, 2], 'attack': [-8, 6, 8, 2], 'cast': [-10, -14, 0, 0], 'down': [16]}.get(p.anim, [4, 4, 4, 4])[p.k]
    D, B = R['dragon'], R['belly']
    # far wing, tail, near wing
    c.poly([(x + 2, y - 8), (x + 14, y - 32 + flap), (x + 34, y - 36 + flap), (x + 28, y - 24 + flap), (x + 30, y - 14 + flap * 0.6), (x + 20, y - 12), (x + 8, y - 2)], R['imp'], bevel=3, lift=-0.22)
    tail = [(x - 8, g - 8), (x - 20, g - 5), (x - 30, g - 8), (x - 36, g - 16 + flap * 0.4)]
    for i in range(3):
        c.cap(*tail[i], *tail[i + 1], 6.2 - i * 1.7, 4.6 - i * 1.6, D)
    c.poly([(x - 33, g - 14), (x - 42, g - 18 + flap * 0.4), (x - 37, g - 24 + flap * 0.4), (x - 32, g - 19)], R['imp'], bevel=1.6)
    # legs
    fx = p.fl[0] * 1.3
    c.ell(x - 7 - fx, g - 8 - p.bl[1], 7.5, 7.5, D, lift=-0.14)
    c.ell(x - 5 - fx, g - 2.4 - p.bl[1], 6, 2.8, D, lift=-0.14)
    c.ell(x, y + 10, 14.5, 15 if not down else 9, D)
    c.ell(x + 5, y + 12, 9.6, 12 if not down else 7, B, lift=0.03)
    for i in range(4):
        c.line(x - 2, y + 4 + i * 5, x + 13, y + 4 + i * 5, 'a67c43')
    c.ell(x + 4 + fx, g - 8 - p.fl[1], 8, 8, D)
    c.ell(x + 7 + fx, g - 2.6 - p.fl[1], 7, 3, D)
    for i in range(3):
        c.poly([(x + 7 + i * 3 + fx, g - 3), (x + 10 + i * 3 + fx, g - 3), (x + 10 + i * 3 + fx, g - 0.4)], R['bone'], bevel=0.8)
    c.poly([(x - 6, y - 4), (x - 14, y - 34 + flap), (x - 38, y - 38 + flap), (x - 30, y - 28 + flap), (x - 35, y - 17 + flap * 0.8), (x - 24, y - 17 + flap * 0.6), (x - 24, y - 7 + flap * 0.4), (x - 13, y - 6), (x - 8, y + 6)], R['imp'], bevel=3.4)
    for tip in ((-38, -38), (-35, -17), (-24, -7)):
        c.line(x - 13, y - 32 + flap, x + tip[0], y + tip[1] + flap * 0.8, '7a1a2a')
    c.cap(x - 7, y - 3, x - 14, y - 34 + flap, 2.4, 1.8, D)
    # neck and head
    hx, hy = x + 12 + p.lean * 0.8, y - 21 + (24 if down else 0)
    if p.anim == 'attack' and p.k in (1, 2):
        hx, hy = hx + 6, hy + 7
    c.cap(x + 3, y - 1, hx - 5, hy + 3, 8.0, 5.4, D)
    c.cap(x + 7, y + 1, hx - 1, hy + 6, 4.6, 3.4, B)
    for i in range(4):
        t = i / 3
        bx, by = x - 5 + (hx - 12 - x + 5) * t, y - 8 + (hy - 2 - y + 8) * t
        c.poly([(bx - 1, by + 3), (bx - 6, by - 2), (bx + 2, by - 3)], R['imp'], bevel=1.2)
    # pearls
    for i in range(5):
        c.ell(hx - 9 + i * 3.4, hy + 10 + math.sin(i / 4 * math.pi) * 2.6, 1.7, 1.7, R['white'])
    c.ell(hx, hy, 9.0, 8.0, D)
    jaw = 6 if p.mouth or p.anim == 'cast' else 0
    if jaw:
        c.poly([(hx + 1, hy + 2), (hx + 17, hy + 2), (hx + 15, hy + 5 + jaw * 0.7), (hx + 2, hy + 6 + jaw * 0.5)], R['crimson'], bevel=1.5, flat=1)
        c.px(hx + 8, hy + 5, 'ffc233', 1.0, 5, 2)
    c.poly([(hx, hy + 4 + jaw), (hx + 15, hy + 4 + jaw), (hx + 12, hy + 8 + jaw), (hx + 1, hy + 8 + jaw * 0.8)], D, bevel=2)
    c.poly([(hx + 2, hy - 4), (hx + 13, hy - 3), (hx + 19, hy), (hx + 18.5, hy + 4), (hx + 2, hy + 4.4)], D, bevel=2.8)
    c.px(hx + 16, hy - 1, '1a2416', None, 2, 1)
    for i in range(4):
        c.poly([(hx + 5 + i * 3.4, hy + 4), (hx + 7.4 + i * 3.4, hy + 4), (hx + 6.2 + i * 3.4, hy + 7)], R['bone'], bevel=0.8)
    # horns, a neat bun and reading glasses on the end of her nose
    c.cap(hx - 5, hy - 6, hx - 11, hy - 12, 2.2, 1.6, R['bone'])
    c.cap(hx - 11, hy - 12, hx - 9, hy - 18, 1.6, 0.6, R['bone'])
    c.ell(hx - 2, hy - 9.6, 5.4, 4.4, R['white'])
    c.ell(hx - 4, hy - 13.6, 3.2, 3.0, R['white'])
    c.line(hx - 7, hy - 15, hx + 1, hy - 12, 'd0567c')
    for dx in (1, 9):
        c.px(hx + dx, hy - 5, 'c23a44', None, 7, 6)
        c.px(hx + dx + 1, hy - 4, 'fff6cf', None, 5, 4)
    c.px(hx + 8, hy - 3, 'c23a44', None, 1, 1)
    if p.blink:
        c.px(hx + 2, hy - 2, '2f4a24', None, 5, 1)
        c.px(hx + 10, hy - 2, '2f4a24', None, 5, 1)
    else:
        c.px(hx + 4, hy - 4, '1a2416', None, 2, 4)
        c.px(hx + 12, hy - 4, '1a2416', None, 2, 4)
    # arms, one of them holding the red pen
    hand = (x + 17, y + 6 - (8 if p.anim in ('attack', 'cast') else 0))
    c.cap(x + 7, y + 3, *hand, 3.2, 2.6, D)
    c.cap(hand[0] - 2, hand[1] + 4, hand[0] + 4, hand[1] - 8, 1.1, 1.0, R['red'])
    c.px(hand[0] + 4, hand[1] - 10, 'fff2e0', None, 1, 2)
    c.ell(*hand, 2.8, 2.6, D)
    return finish(c, FLAT, p)


def zargon(p):
    r = Rig(size=80, x=40, ground=75, leg=11, body=(9.5, 12.0), head=(8.0, 8.0), arm=3.4, legw=3, skin=R['violet'], top=R['crimson'], legs=R['crimson'], boots=R['black'], sleeve=R['crimson'], stance=5)

    def back(c, p, a):
        sw = [0, 1, 2, 1][p.k]
        x = a['cx']
        c.poly([(x - 10, a['chest'] - 13), (x + 10, a['chest'] - 13), (x + 16, a['g'] - 1), (x + 6, a['g'] - 3), (x - 4, a['g']), (x - 14, a['g'] - 3), (x - 21 - sw, a['g'] - 1)], R['violet'], bevel=5)
        for s in (-1, 1):
            c.poly([(x + s * 5, a['chest'] - 9), (x + s * 17, a['chest'] - 19), (x + s * 12, a['chest'] - 3)], R['crimson'], bevel=2.4)

    def torso(c, p, a):
        x = a['cx']
        f = p.fl[0] * 0.6
        c.poly([(x - 9, a['chest'] - 5), (x + 9, a['chest'] - 5), (x + 13 + f, a['g'] - 1), (x + 4, a['g'] - 2), (x - 5, a['g'] - 1), (x - 13, a['g'] - 2)], R['crimson'], bevel=5)
        c.poly([(x - 2.5, a['chest'] - 8), (x + 4.5, a['chest'] - 8), (x + 5.5, a['g'] - 4), (x - 3.5, a['g'] - 4)], R['black'], bevel=2)
        c.line(x - 3, a['chest'] - 6, x - 3.5, a['g'] - 4, 'f5c542')
        c.line(x + 5, a['chest'] - 6, x + 5.5, a['g'] - 4, 'f5c542')
        c.cap(x - 9, a['hip'] - 5, x + 9.5, a['hip'] - 5, 1.6, 1.6, R['gold'])
        # a die on a chain
        c.poly([(x - 1.5, a['chest'] - 3), (x + 3.5, a['chest'] - 3), (x + 3.5, a['chest'] + 2), (x - 1.5, a['chest'] + 2)], R['bone'], bevel=1.2)
        c.px(x, a['chest'] - 2, '240a1c')
        c.px(x + 2, a['chest'], '240a1c')

    def off(c, p, a):
        x, y = a['back_hand']
        # the rulebook
        c.poly([(x - 8, y - 5), (x + 2, y - 7), (x + 3, y + 4), (x - 7, y + 6)], R['bone'], bevel=1)
        c.poly([(x - 9, y - 6), (x + 1, y - 8), (x + 2, y + 3), (x - 8, y + 5)], R['purple'], bevel=1.4)
        c.px(x - 5, y - 3, 'f5c542', None, 4, 1)
        c.px(x - 4, y - 1, 'f5c542', None, 3, 3)

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        c.poly([(x - 10, y + 9), (x - 11, y - 2), (x - 6, y - 10), (x + 3, y - 11.5), (x + 9, y - 6), (x + 10.5, y + 2), (x + 8, y + 9), (x, y + 11)], R['crimson'], bevel=4)
        c.poly([(x - 5, y + 6), (x - 6, y - 2), (x - 2, y - 6.5), (x + 4, y - 6.5), (x + 8, y - 1), (x + 7, y + 6), (x + 2, y + 9)], R['black'], bevel=2, flat=0)
        if p.blink:
            c.px(x - 3, y, 'd23a0c', 0.6, 4, 1)
            c.px(x + 4, y, 'd23a0c', 0.6, 3, 1)
        else:
            c.px(x - 3, y - 2, 'ffc233', 1.0, 4, 1)
            c.px(x - 2, y - 1, 'ff7a14', 1.0, 3, 2)
            c.px(x + 4, y - 2, 'ffc233', 1.0, 3, 1)
            c.px(x + 4, y - 1, 'ff7a14', 1.0, 3, 2)
        grin = 'fff6b0'
        if p.mouth:
            c.px(x - 2, y + 3, grin, 0.9, 8, 1)
            c.px(x - 1, y + 4, 'd23a0c', 0.8, 6, 2)
            c.px(x, y + 6, grin, 0.9, 4, 1)
        else:
            c.px(x - 2, y + 3, 'ff7a14', 0.8)
            c.px(x - 1, y + 4, 'ff7a14', 0.8, 5, 1)
            c.px(x + 4, y + 3, 'ff7a14', 0.8, 2, 1)
        for s in (-1, 1):
            c.cap(x + s * 7, y - 8, x + s * 12, y - 12, 2.4, 1.8, R['bone'])
            c.cap(x + s * 12, y - 12, x + s * 11, y - 19, 1.8, 0.6, R['bone'])
        c.poly([(x - 6, y - 8), (x - 5, y - 14), (x - 2, y - 10), (x + 1, y - 16), (x + 4, y - 10), (x + 6, y - 14), (x + 8, y - 7)], R['gold'], bevel=1.6)
        c.px(x + 1, y - 10, 'ff3a2a', 1.0, 2, 2)

    def weapon(c, p):
        c.t = (c.t[0], c.t[1], c.t[2], 1.5)
        staff(c, R['fire'], 22)

    return humanoid(r, p, back, torso, face, weapon, off=off, hand_angle=6)


def slime_queen(p):
    """Doris. A lot of slime, a small crown and very good lashes."""
    c = stage(80)
    sq = {'idle': [0, 0.03, 0.07, 0.03], 'walk': [0.1, -0.08, -0.12, 0.06], 'attack': [0.16, -0.16, -0.1, 0.12], 'cast': [0.18, -0.2, 0, 0], 'hurt': [0.2], 'down': [0.62]}[p.anim][p.k]
    hop = {'walk': [0, 5, 7, 0], 'attack': [0, 12, 3, 0], 'cast': [0, 14, 0, 0]}.get(p.anim, [0, 0, 0, 0])[p.k]
    push = 6 if p.anim == 'attack' and p.k in (1, 2) else 0
    w, h = 26 * (1 + sq), 23 * (1 - sq)
    x, g = 39 + push + p.lean * 0.4, 75 - hop
    S = R['slime']
    # a skirt of puddle, then the bulk of her
    c.poly([(x - w * 1.02, g - h * 0.7), (x + w * 1.02, g - h * 0.7), (x + w * 1.2, g - 2), (x + w * 0.9, g), (x + w * 0.45, g - 2.4), (x, g), (x - w * 0.5, g - 2.4), (x - w * 0.95, g), (x - w * 1.2, g - 2)], S, bevel=5, lift=0.05)
    c.ell(x, g - h * 0.86, w, h, S, lift=0.08)
    c.ell(x + 1, g - h * 1.42, w * 0.72, h * 0.72, S, lift=0.12)
    # lunch, visible
    def inside(dx, dy, draw):
        c.at(x + dx * (1 + sq), g + dy * (1 - sq), [0, 4, 8, 4][p.k] - 4)
        draw()
        c.reset()
    inside(-13, -13, lambda: (c.ell(0, 0, 4.4, 4.0, R['bone'], contrast=0.6, lift=-0.14), c.px(-2, 0, '17705c', None, 2, 2), c.px(1, 0, '17705c', None, 2, 2), c.px(-1, 3, '17705c', None, 3, 1)))
    inside(13, -9, lambda: (c.cap(-5, 2, 4, -3, 1.2, 1.2, R['bone'], contrast=0.6, lift=-0.14), c.ell(-5, 2, 1.7, 1.7, R['bone'], contrast=0.6, lift=-0.14), c.ell(4, -3, 1.7, 1.7, R['bone'], contrast=0.6, lift=-0.14)))
    inside(2, -8, lambda: (c.poly([(-4, -2.4), (4, -2.4), (3, 2.4), (-3, 2.4)], R['steel'], contrast=0.6, lift=-0.16, bevel=1.4), c.cap(-3, -4, 3, -4, 0.8, 0.8, R['steel'], contrast=0.6, lift=-0.16)))
    inside(-3, -20, lambda: (c.poly([(-3, -3), (3, -3), (3, 3), (-3, 3)], R['white'], contrast=0.5, lift=-0.16, bevel=1), c.px(-1, -1, '17705c', None, 2, 2)))
    # a pearl necklace
    ny = g - h * 0.98
    for i in range(9):
        t = i / 8
        c.ell(x - w * 0.52 + w * 1.06 * t, ny + math.sin(t * math.pi) * 5, 1.9, 1.9, R['white'])
    c.ell(x + 0.4, ny + 7.4, 2.6, 3.0, R['pink'], glow=0.3)
    # face
    fy = g - h * 1.62
    if p.blink or p.anim == 'down':
        for ex in (-4, 10):
            c.line(x + ex, fy + 2, x + ex + 6, fy + 2, '0f3a3a')
            c.line(x + ex + 6, fy + 2, x + ex + 8, fy, '0f3a3a')
    else:
        for ex in (-4, 10):
            c.ell(x + ex + 3.5, fy + 1.5, 4.4, 4.8, R['white'], flat=4)
            c.px(x + ex + 3, fy - 1, '0f2a30', None, 3, 5)
            c.px(x + ex + 3, fy - 1, 'ffffff', None, 1, 2)
            c.poly([(x + ex - 1.4, fy - 1), (x + ex + 3.5, fy - 4.4), (x + ex + 8.4, fy - 1), (x + ex + 3.5, fy - 1.6)], R['purple'], bevel=1)
            for k in range(3):
                c.line(x + ex + 5 + k * 1.4, fy - 3 + k, x + ex + 7 + k * 1.6, fy - 6 + k * 1.6, '0f2a30')
    if p.mouth or p.anim in ('attack', 'cast'):
        c.ell(x + 6.5, fy + 10.5, 5.0, 4.4, R['red'])
        c.ell(x + 6.5, fy + 10.5, 3.2, 2.8, R['black'], flat=0)
    else:
        c.poly([(x + 1.5, fy + 9), (x + 4.6, fy + 7.4), (x + 6.5, fy + 8.6), (x + 8.4, fy + 7.4), (x + 11.5, fy + 9), (x + 6.5, fy + 12.4)], R['red'], bevel=1.6)
    c.px(x + 14, fy + 7, '0f3a3a', None, 2, 2)
    for ex in (-5, 14):
        c.ell(x + ex, fy + 7, 2.8, 1.6, R['pink'], contrast=0.4)
    # shine
    c.px(x - w * 0.52, g - h * 1.86, 'f4ffe8', 0.5, 6, 3)
    c.px(x - w * 0.62, g - h * 1.62, 'f4ffe8', 0.5, 3, 4)
    c.px(x - w * 0.86, g - h * 1.1, 'f4ffe8', 0.4, 2, 5)
    # crown, slightly sunk in
    ty = g - h * 2.08 + (3 if p.k % 3 else 2)
    c.poly([(x - 10, ty + 2), (x - 12, ty - 11), (x - 6, ty - 5), (x - 3, ty - 14), (x + 2, ty - 6), (x + 7, ty - 14), (x + 9, ty - 5), (x + 15, ty - 11), (x + 13, ty + 2)], R['gold'], bevel=2.4)
    c.cap(x - 10, ty + 1.4, x + 13, ty + 1.4, 1.7, 1.7, R['gold'], lift=0.1)
    for dx, col in ((-6, 'red'), (1.5, 'ice'), (9, 'red')):
        c.ell(x + dx, ty - 1.6, 1.8, 1.8, R[col], glow=0.4)
    return finish(c, FLAT, p)


def lich(p):
    """Nigel, from support. He has been awake since the last update."""
    r = Rig(size=80, x=40, ground=75, leg=12, body=(9.0, 11.5), head=(10.2, 9.4), arm=2.6, legw=2.4, skin=R['bone'], top=R['ice'], legs=R['dark'], boots=R['white'], sleeve=R['ice'], cuff=R['bone'], stance=5, neck=2)

    def back(c, p, a):
        sw = [0, 1, 2, 1][p.k]
        x = a['cx']
        # robe hem, plus the cables he trails everywhere
        c.poly([(x - 10, a['chest'] - 11), (x + 9, a['chest'] - 11), (x + 14, a['g'] - 3), (x + 7, a['g'] - 1), (x + 2, a['g'] - 4), (x - 5, a['g'] - 1), (x - 11, a['g'] - 4), (x - 19 - sw, a['g'] - 1)], R['dark'], bevel=5)
        for i, col in enumerate(('blue', 'gold', 'red')):
            c.cap(x - 11 - i * 2, a['hip'] + i * 3, x - 18 - i * 3 - sw, a['g'] - 2 - i, 1.1, 1.0, R[col])
            c.poly([(x - 21 - i * 3 - sw, a['g'] - 5 - i), (x - 17 - i * 3 - sw, a['g'] - 5 - i), (x - 17 - i * 3 - sw, a['g'] - i), (x - 21 - i * 3 - sw, a['g'] - i)], R['white'], bevel=0.8)

    def torso(c, p, a):
        x = a['cx']
        f = p.fl[0] * 0.6
        # a cardigan over the robe
        c.poly([(x - 8, a['hip'] - 4), (x + 8.6, a['hip'] - 4), (x + 12 + f, a['g'] - 1), (x + 4, a['g'] - 3), (x - 4, a['g'] - 1), (x - 12, a['g'] - 3)], R['dark'], bevel=4)
        c.poly([(x - 9.4, a['chest'] - 9), (x - 1, a['chest'] - 10), (x + 0.6, a['hip'] + 2), (x - 10, a['hip'] + 3)], R['blue'], bevel=3)
        c.poly([(x + 9.4, a['chest'] - 9), (x + 4, a['chest'] - 10), (x + 3.6, a['hip'] + 2), (x + 10.6, a['hip'] + 3)], R['blue'], bevel=3)
        c.poly([(x - 1, a['chest'] - 10), (x + 4, a['chest'] - 10), (x + 3.6, a['hip'] + 1), (x + 0.6, a['hip'] + 1)], R['shirt'], bevel=1)
        c.poly([(x + 0.4, a['chest'] - 9), (x + 3, a['chest'] - 9), (x + 3.6, a['chest'] + 5), (x + 1.8, a['chest'] + 8), (x, a['chest'] + 5)], R['teal'], bevel=1.2)
        for i in range(3):
            c.px(x + 4, a['chest'] - 2 + i * 5, 'f5c542', None, 2, 2)
        # three pens and a pager
        for i, col in enumerate(('c23a44', '2f63c4', '3f8a3f')):
            c.px(x - 7 + i * 2, a['chest'] - 4, col, None, 1, 4)
        c.px(x - 8, a['chest'] - 1, '1f3585', None, 7, 4)
        c.px(x - 8, a['hip'] - 2, '231f30', None, 5, 4)
        c.px(x - 7, a['hip'] - 1, '62bdf0', 1.0, 3, 1)

    def off(c, p, a):
        x, y = a['back_hand']
        # a laptop, open, with nothing good on it
        c.poly([(x - 9, y + 1), (x + 4, y + 1), (x + 6, y + 4), (x - 11, y + 4)], R['iron'], bevel=1)
        c.poly([(x - 11, y - 10), (x + 3, y - 10), (x + 4, y + 1), (x - 10, y + 1)], R['iron'], bevel=1.2)
        c.poly([(x - 9.4, y - 8.6), (x + 1.8, y - 8.6), (x + 2.6, y - 0.6), (x - 8.6, y - 0.6)], R['ice'], bevel=0.6, glow=1.0)
        c.px(x - 6, y - 6, '1c4a7a', 0.6, 5, 1)
        c.px(x - 6, y - 4, '1c4a7a', 0.6, 3, 1)

    def face(c, p, a):
        x, y = a['hx'], a['hy']
        jaw = 3 if p.mouth or p.anim == 'cast' else 0
        c.poly([(x - 3, y + 5), (x + 8, y + 5), (x + 7, y + 11 + jaw), (x - 1.6, y + 11 + jaw)], R['bone'], bevel=2)
        for dx in (-3, 5):
            c.ell(x + dx + 1.5, y - 0.4, 2.7, 3.0, R['black'], flat=0)
            if not p.blink:
                c.ell(x + dx + 1.8, y - 0.4, 1.5, 1.6, R['ice'], glow=1.0, lift=0.2)
        c.poly([(x + 1.6, y + 3), (x + 3.6, y + 3), (x + 2.8, y + 5)], R['black'], flat=0, bevel=1)
        for i in range(0, 10, 2):
            c.px(x - 2 + i, y + 7, '4a3b46', None, 1, 3)
        if jaw:
            c.px(x - 1, y + 9, '09080f', None, 8, 2)
        # the last of his hair, and a headset he has never taken off
        for dx, dy, tx, ty in ((-7, -4, -12, -8), (-6, -6, -10, -12), (-8, -1, -13, -3)):
            c.cap(x + dx, y + dy, x + tx, y + ty, 1.5, 0.6, R['white'])
        c.cap(x - 7, y - 4.6, x - 1, y - 8.4, 1.0, 1.0, R['red'])
        c.cap(x - 1, y - 8.4, x + 4, y - 8.2, 1.0, 0.8, R['red'])
        c.ell(x - 7.6, y + 1.6, 2.6, 3.6, R['red'], lift=0.1)
        c.px(x - 8, y + 1, '62bdf0', 1.0, 2, 2)
        c.line(x - 3, y - 5, x + 3, y - 4, '86756f')
        c.line(x + 5, y - 4, x + 9, y - 5, '86756f')
        c.line(x - 8, y + 5, x - 3, y + 12, '5b556e')
        c.cap(x - 3, y + 12, x, y + 12.4, 1.2, 1.2, R['black'], lift=0.1)

    def weapon(c, p):
        # a staff with a spinning fan on top
        c.cap(0, 16, 0, -20, 1.4, 1.5, R['iron'])
        c.ell(0, -26, 8, 8, R['iron'])
        c.ell(0, -26, 6.4, 6.4, R['ice'], glow=0.8, lift=-0.1)
        for i in range(4):
            t = math.radians(i * 90 + p.t * 30)
            c.cap(0, -26, math.cos(t) * 5, -26 + math.sin(t) * 5, 1.2, 2.0, R['white'])
        c.ell(0, -26, 1.8, 1.8, R['black'])

    return humanoid(r, p, back, torso, face, weapon, off=off, hand_angle=5)


ALL = dict(
    barbarian=barbarian, dwarf=dwarf, elf=elf, wizard=wizard,
    goblin=goblin, skeleton=skeleton, bat=bat, slime=slime,
    slimelet=lambda p: slime(p, True), archer=lambda p: skeleton(p, True),
    orc=orc, shaman=lambda p: goblin(p, True), knight=knight, mimic=mimic,
    rogue=rogue, bard=bard, kevin=kevin, spider=spider, bomber=bomber, ghost=ghost,
    imp=imp, necromancer=necromancer, golem=golem, ogre=ogre, dragon=dragon, zargon=zargon,
    bouncer=bouncer, sapper=sapper, fencer=fencer, intern=intern, pickpocket=pickpocket, drummer=drummer, manager=manager,
    slime_queen=slime_queen, lich=lich,
)


def main(out):
    os.makedirs(out, exist_ok=True)
    for name, draw in ALL.items():
        a, n = sheet([draw(p) for p in poses()])
        a.save(f'{out}/{name}.png')
        n.save(f'{out}/{name}_n.png')


if __name__ == '__main__':
    main(sys.argv[1])
