"""Item, ability and status icons (24 px) and Zargon's portraits (72 px)."""
import os
import sys
from pixel import Canvas, R
from characters import sword, axe, bow, arrow, staff, club

ICONS = {}


def icon(f):
    ICONS[f.__name__.strip('_')] = f
    return f


def blade(c, length, colours, guard, wide, angle=45, x=5, y=19):
    c.at(x, y, angle)
    sword(c, length, colours, guard, wide)
    c.reset()


# --- weapons
@icon
def hand_axe(c): c.at(6, 19, 38); axe(c, 13, size=0.9); c.reset()
@icon
def stick(c):
    c.cap(4, 20, 18, 6, 1.1, 1.1, R['wood']); c.cap(11, 13, 9, 9, 0.9, 0.6, R['wood'])
    c.poly([(16, 9), (15, 5), (21, 2), (19, 8)], R['fur'], bevel=1.2)
@icon
def broadsword(c): blade(c, 19, R['steel'], R['gold'], 2.7)
@icon
def vampire_fork(c):
    c.cap(4, 20, 14, 10, 1.4, 1.2, R['crimson'])
    for d in (-3, 0, 3): c.cap(14 + d * .7, 10 + d * .7, 19 + d * .7, 5 + d * .7, 0.8, 0.6, R['steel'])
    c.cap(11.6, 7.6, 16.4, 12.4, 1.1, 1.1, R['steel']); c.ell(20, 9, 1.2, 1.6, R['red'])
@icon
def frying_pan(c):
    c.cap(3, 21, 10, 14, 1.4, 1.4, R['leather']); c.ell(14.5, 9.5, 7.4, 7.2, R['iron']); c.ell(14.5, 9.5, 5.4, 5.2, R['dark'])
    c.ell(14, 10, 3.6, 3, R['white']); c.ell(14.6, 9.6, 1.5, 1.4, R['gold'])
@icon
def tax_axe(c):
    c.at(6, 19, 38); axe(c, 13, R['gold'], 1.0); c.reset(); c.art(15, 7, ['.x.', 'xx.', '.xx', 'xx.', '.x.'], {'x': '4f2413'})
@icon
def doom_blade(c):
    blade(c, 19, R['purple'], R['crimson'], 2.7); c.px(12, 11, 'ff7a14', 1, 2, 2); c.px(15, 8, 'd592e6', 1)


# --- armour
def vest(c, a, trim):
    c.poly([(5, 4), (9, 3), (12, 6), (15, 3), (19, 4), (22, 9), (18.5, 11), (18.5, 21), (5.5, 21), (5.5, 11), (2, 9)], a, bevel=3)
    c.line(12, 7, 12, 20, trim)
@icon
def cardboard(c):
    vest(c, R['fur'], '775441'); c.art(7, 13, ['xxx', '...', 'xxx'], {'x': '4b332d'}); c.px(14, 9, 'd39c62', None, 4, 3)
@icon
def chain_mail(c):
    vest(c, R['steel'], '6b7a99')
    for y in range(8, 21, 2):
        for x in range(6 + (y // 2) % 2, 18, 2): c.px(x, y, '3e4763')
@icon
def plate_mail(c):
    vest(c, R['steel'], '3e4763'); c.cap(6, 6, 9, 5, 2.4, 2, R['gold']); c.cap(18, 6, 15, 5, 2.4, 2, R['gold']); c.cap(6, 15, 18, 15, 0.9, 0.9, R['gold'])
@icon
def leather(c):
    vest(c, R['black'], 'b5b4ba'); c.poly([(9, 3), (12, 8), (7, 9)], R['black'], bevel=1, lift=.2); c.poly([(15, 3), (12, 8), (17, 9)], R['black'], bevel=1, lift=.2)
@icon
def hedgehog(c):
    vest(c, R['leather'], '28141a')
    for i, (x, y) in enumerate(((6, 9), (10, 11), (14, 11), (18, 9), (8, 15), (12, 16), (16, 15), (10, 20), (14, 20))): c.poly([(x - 1.5, y + 1), (x + 1.5, y + 1), (x + (i % 3 - 1), y - 5)], R['bone'], bevel=1)
@icon
def bathrobe(c):
    vest(c, R['blue'], '141a48'); c.cap(6, 14, 18, 14, 1.2, 1.2, R['white']); c.cap(12, 14, 13, 19, 1, 1, R['white'])
    for x, y in ((8, 9), (16, 10), (8, 18), (16, 18)): c.px(x, y, 'fff0a0')


# --- trinkets
@icon
def boots(c):
    for x in (0, 9):
        c.poly([(3 + x, 4), (8 + x, 4), (8 + x, 14), (13 + x, 17), (13 + x, 20), (3 + x, 20)], R['leather'], bevel=2.5); c.cap(3.5 + x, 5, 7.5 + x, 5, 1.2, 1.2, R['fur'])
@icon
def lunchbox(c):
    c.cap(8, 8, 8, 5, .9, .9, R['iron']); c.cap(16, 8, 16, 5, .9, .9, R['iron']); c.cap(8, 5, 16, 5, .9, .9, R['iron'])
    c.poly([(3, 8), (21, 8), (21, 20), (3, 20)], R['red'], bevel=2.4); c.line(4, 12, 20, 12, '3d0f1f'); c.px(11, 11, 'f5c542', None, 3, 3)
@icon
def helmet(c):
    c.poly([(5, 5), (19, 5), (17, 20), (7, 20)], R['iron'], bevel=3); c.ell(12, 5, 7.4, 2, R['iron'], lift=.1); c.cap(5, 6, 19, 6, .8, .8, R['steel'])
    c.px(9, 12, '09080f', None, 2, 2); c.px(14, 12, '09080f', None, 2, 2)
@icon
def rabbit_foot(c):
    c.ell(11, 14, 4.4, 6.4, R['white']); c.ell(8, 18, 3, 3, R['white']); c.ell(13, 18.5, 3, 2.8, R['white']); c.cap(10, 7, 14, 7, 1.8, 1.8, R['gold']); c.cap(13, 5, 17, 2, .8, .8, R['gold'])
    c.px(8, 18, 'f08fa0', None, 2, 1)
@icon
def glasses(c):
    for x in (7, 17): c.ell(x, 13, 4.8, 4.8, R['gold']); c.ell(x, 13, 3.4, 3.4, R['ice'], flat=3); c.px(x - 2, 11, 'ffffff', None, 2, 1)
    c.cap(11, 12, 13, 12, .9, .9, R['gold'])
@icon
def rubber_duck(c):
    c.ell(11, 16, 8, 5.4, R['blond']); c.poly([(3, 15), (2, 10), (7, 13)], R['blond'], bevel=1.5); c.ell(15, 8.5, 4.6, 4.6, R['blond']); c.cap(18.5, 9.5, 21, 9.5, 1.5, 1.1, R['fire'])
    c.px(15, 7, '1a1020', None, 2, 2); c.px(15, 7, 'ffffff')
@icon
def crown(c):
    c.poly([(3, 7), (7.5, 12), (12, 4), (16.5, 12), (21, 7), (19, 19), (5, 19)], R['gold'], bevel=2.4); c.px(11, 14, 'e5594a', None, 2, 3); c.px(7, 15, '5298ea', None, 2, 2); c.px(15, 15, '79b84a', None, 2, 2)


# --- potions
def bottle(c, liquid, glow=0.4):
    c.cap(12, 4, 12, 8, 2, 2, R['white']); c.cap(12, 3, 12, 4, 1.9, 1.9, R['wood']); c.ell(12, 14.5, 7.2, 6.8, R['white'], flat=1); c.ell(12, 15, 5.9, 5.4, liquid, glow=glow); c.px(8, 11, 'ffffff', None, 2, 2)
@icon
def healing(c): bottle(c, R['red']); c.px(11, 13, 'ffffff', None, 2, 6); c.px(9, 15, 'ffffff', None, 6, 2)
@icon
def rage(c):
    c.poly([(9, 7), (15, 7), (17, 11), (17, 21), (7, 21), (7, 11)], R['fire'], bevel=3); c.cap(12, 2.5, 12, 7, 1.8, 1.8, R['green']); c.poly([(7, 12), (17, 12), (17, 18), (7, 18)], R['white'], bevel=.8); c.poly([(10, 17), (12, 12.6), (14.4, 17)], R['red'], bevel=1)
@icon
def stone(c): bottle(c, R['steel']); c.poly([(9, 12), (15, 12), (15, 16), (12, 19), (9, 16)], R['gold'], bevel=1.4)
@icon
def speed(c):
    c.poly([(5, 9), (17, 9), (15.5, 19), (6.5, 19)], R['white'], bevel=3); c.ell(11, 9, 6, 1.8, R['leather'], flat=1); c.cap(17, 11, 19.5, 13, 1, 1, R['white']); c.cap(19.5, 13, 16.5, 16, 1, 1, R['white'])
    c.cap(3.5, 20.5, 18.5, 20.5, 1, 1, R['white']); c.line(9, 6, 9, 3, 'c3cbdc'); c.line(13, 6, 13, 2, 'c3cbdc')
@icon
def mystery(c): bottle(c, R['poison'], 0.7); c.art(10, 12, ['.xx.', 'x..x', '..x.', '..x.', '....', '..x.'], {'x': '16302b'})


# --- abilities
@icon
def cleave(c):
    for i, (x, y) in enumerate(((3, 15), (6, 8), (12, 4.5), (18, 7), (21, 13))): c.ell(x, y, 1 + i * .55, 1 + i * .55, R['fire'], glow=.8)
    blade(c, 13, R['steel'], R['gold'], 2, 60, 8, 20)
@icon
def charge(c):
    for y in (7, 12, 17): c.cap(2, y, 9, y, .7, .9, R['fire'], glow=.6)
    c.poly([(9, 3), (22, 12), (9, 21), (12, 12)], R['red'], bevel=2.6)
@icon
def taunt(c):
    c.poly([(3, 4), (21, 4), (21, 12), (12, 22), (3, 12)], R['steel'], bevel=2); c.poly([(6, 7), (18, 7), (18, 11.5), (12, 18.5), (6, 11.5)], R['red'], bevel=2); c.cap(12, 8, 12, 15, 1, 1, R['gold']); c.cap(8, 10.5, 16, 10.5, 1, 1, R['gold'])
@icon
def bomb(c):
    c.ell(11, 14.5, 7.6, 7.4, R['black']); c.cap(15, 8, 17, 6, 1.7, 1.7, R['iron']); c.cap(17, 5.5, 20, 4, .7, .7, R['fur']); c.ell(20.5, 3.6, 2, 2, R['fire'], glow=1); c.px(7, 10, 'b5b4ba', None, 2, 2)
@icon
def volley(c):
    for a, x, y in ((-20, 4, 18), (0, 4, 12), (20, 4, 6)): c.at(x, y, a); arrow(c, 0); c.reset()
@icon
def pin(c):
    c.ell(12, 19, 8, 3, R['leather']); c.cap(12, 18, 12, 6, .9, .9, R['wood']); c.poly([(8, 2), (12, 5), (16, 2), (16, 7), (12, 10), (8, 7)], R['red'], bevel=1.4); c.ell(12, 18.6, 2, 1, R['black'], flat=0)
@icon
def fireball(c):
    c.poly([(3, 3), (13, 4), (20, 10), (20, 17), (15, 21), (8, 19), (4, 12), (8, 13)], R['fire'], bevel=4, glow=1); c.ell(14.5, 15, 4, 4, R['fire'], glow=1, lift=.35)
@icon
def mend(c): c.ell(12, 12, 10, 10, R['green']); c.poly([(10, 5), (14, 5), (14, 10), (19, 10), (19, 14), (14, 14), (14, 19), (10, 19), (10, 14), (5, 14), (5, 10), (10, 10)], R['white'], bevel=1.6, glow=.5)
@icon
def swap(c):
    c.poly([(3, 8), (14, 8), (14, 4), (21, 9.5), (14, 14), (14, 11), (3, 11)], R['magic'], bevel=1.6, glow=.6); c.poly([(21, 14), (10, 14), (10, 11), (3, 16.5), (10, 22), (10, 18), (21, 18)], R['ice'], bevel=1.6, glow=.6)


# --- interface
@icon
def attack(c): blade(c, 17, R['steel'], R['gold'], 1.8, 45, 5, 19); blade(c, 17, R['steel'], R['gold'], 1.8, -45, 19, 19)
@icon
def search(c): c.cap(4, 20, 9, 15, 1.7, 1.5, R['wood']); c.ell(14, 9.5, 7, 7, R['gold']); c.ell(14, 9.5, 5.2, 5.2, R['ice'], flat=3); c.px(11, 7, 'ffffff', None, 2, 2)
@icon
def gold(c):
    for x, y in ((8, 17), (16, 18), (12, 13), (13, 8)): c.ell(x, y, 5.4, 3.6, R['gold']); c.ell(x, y - .5, 3.6, 2, R['gold'], lift=.18)
@icon
def fate(c):
    c.poly([(12, 1.5), (21.5, 8), (19, 20), (5, 20), (2.5, 8)], R['magic'], bevel=3.4, glow=.5); c.poly([(12, 6), (17, 15), (7, 15)], R['magic'], bevel=2, lift=.35, glow=.9); c.px(11, 10, '4a1a8a', None, 2, 3)
@icon
def key(c): c.ell(7.5, 8, 5, 5, R['gold']); c.ell(7.5, 8, 2.3, 2.3, R['black'], flat=0); c.cap(11, 11.5, 20, 20.5, 1.2, 1.2, R['gold']); c.cap(17, 17.5, 20, 14.5, 1, 1, R['gold']); c.cap(14, 14.5, 16.5, 12, 1, 1, R['gold'])
@icon
def heart(c): c.ell(7.8, 9, 5.2, 5.2, R['red']); c.ell(16.2, 9, 5.2, 5.2, R['red']); c.poly([(3, 10.5), (21, 10.5), (12, 21)], R['red'], bevel=4); c.px(6, 6, 'ffc9c4', None, 2, 2)
@icon
def defence(c): c.poly([(3, 3), (21, 3), (21, 12), (12, 22), (3, 12)], R['steel'], bevel=3); c.cap(12, 5, 12, 18, .8, .8, R['iron'])
@icon
def move(c): c.poly([(6, 3), (13, 3), (13, 13), (20, 16), (20, 20), (6, 20)], R['leather'], bevel=3); c.cap(6.6, 4, 12.6, 4, 1.3, 1.3, R['fur']); c.cap(6, 20, 20, 20, 1, 1, R['black'])
@icon
def end(c): c.cap(5, 3, 19, 3, 1.3, 1.3, R['gold']); c.cap(5, 21, 19, 21, 1.3, 1.3, R['gold']); c.poly([(6, 4), (18, 4), (13, 12), (18, 20), (6, 20), (11, 12)], R['ice'], bevel=2, lift=-.2); c.poly([(8, 7), (16, 7), (12, 12)], R['gold'], bevel=1); c.poly([(7, 20), (17, 20), (12, 15)], R['gold'], bevel=1)
@icon
def bag(c): c.poly([(8, 6), (16, 6), (21, 14), (19, 21), (5, 21), (3, 14)], R['leather'], bevel=4); c.cap(8, 6.5, 16, 6.5, 1.3, 1.3, R['gold']); c.poly([(8, 5), (6, 1.5), (18, 1.5), (16, 5)], R['leather'], bevel=1.4)
@icon
def rooted(c): c.ell(12, 12, 3, 3, R['ice']); [c.cap(12, 12, 12 + x, 12 + y, 1.2, .7, R['ice'], glow=.4) for x, y in ((9, 0), (-9, 0), (4.5, 8), (-4.5, 8), (4.5, -8), (-4.5, -8))]
@icon
def hexed(c): c.ell(12, 12, 10, 7, R['purple']); c.ell(12, 12, 5, 5.4, R['poison'], glow=.8); c.px(11, 8, '09080f', None, 2, 8)
@icon
def skull(c): c.ell(12, 10, 8.6, 7.8, R['bone']); c.poly([(8, 15), (16, 15), (15.5, 21), (8.5, 21)], R['bone'], bevel=1.6); c.px(7, 9, '09080f', None, 4, 4); c.px(13, 9, '09080f', None, 4, 4); c.px(11, 14, '09080f', None, 2, 2); c.line(10, 18, 10, 20, '4a3b46'); c.line(13, 18, 13, 20, '4a3b46')

# --- more weapons, armour and trinkets
@icon
def plunger(c): c.cap(19, 4, 11, 13, 1.3, 1.3, R['wood']); c.at(9, 15, 45); c.poly([(-6, 5), (-4.5, -1), (0, -3.5), (4.5, -1), (6, 5)], R['red'], bevel=2.6); c.reset()
@icon
def trombone(c):
    c.cap(3, 17, 17, 8, 1.1, 1.1, R['gold']); c.cap(7, 21, 19, 13, 1.1, 1.1, R['gold']); c.cap(3, 17, 7, 21, 1.1, 1.1, R['gold'])
    c.poly([(15, 12), (15, 7), (20, 1), (23, 9)], R['gold'], bevel=2); c.ell(21.4, 5, 1.8, 3.6, R['ginger'], flat=1); c.cap(8, 13, 11, 18.5, .9, .9, R['iron'])
@icon
def torch_club(c):
    c.cap(5, 21, 13, 12, 1.8, 2.2, R['wood']); c.cap(12, 13, 14, 11, 2.8, 2.8, R['bone']); c.poly([(11, 11), (12, 5), (15, 7), (18, 1), (20, 7), (19, 12), (15, 14)], R['fire'], bevel=2.6, glow=1); c.ell(16, 10, 1.8, 2, R['blond'], glow=1)
@icon
def big_sword(c): blade(c, 20, R['steel'], R['ginger'], 4.6, 45, 5, 19); c.ell(4, 20, 2, 2, R['red'])
@icon
def tuxedo(c):
    vest(c, R['black'], '15120e'); c.poly([(9, 3), (15, 3), (12, 15)], R['white'], bevel=1); c.poly([(8, 4), (12, 6), (16, 4), (16, 8), (12, 6), (8, 8)], R['red'], bevel=1); c.px(12, 10, '15120e'); c.px(12, 13, '15120e')
@icon
def oven_mitts(c):
    c.cap(8, 4, 8, 8, 1, 1, R['leather']); c.cap(16, 4, 16, 8, 1, 1, R['leather']); c.poly([(7, 7), (17, 7), (17, 11), (21, 13), (20, 22), (4, 22), (3, 13), (7, 11)], R['fire'], bevel=2.4); c.poly([(8, 14), (16, 14), (15, 19), (9, 19)], R['ginger'], bevel=1.4); c.px(10, 9, 'e3edf5', None, 5, 1)
@icon
def whistle(c): c.poly([(8, 7), (22, 7), (22, 12), (15, 12)], R['steel'], bevel=1.6); c.ell(9, 14, 6.6, 6.4, R['steel']); c.ell(9, 14, 3, 3, R['black'], flat=0); c.ell(9.5, 14.6, 1.5, 1.5, R['ginger']); c.cap(4, 9, 3, 3, .8, .8, R['red']); c.cap(3, 3, 10, 2, .8, .8, R['red'])
@icon
def scarf(c):
    c.ell(11, 7, 8.4, 4.6, R['red']); c.ell(11, 5.6, 5.4, 2.2, R['black'], flat=0); c.poly([(12, 9), (18, 8), (21, 21), (15, 22)], R['red'], bevel=2)
    for y in (12, 16, 20): c.line(14, y + 1, 20, y - 1, 'ffd968')
@icon
def stapler(c): c.poly([(2, 18), (22, 18), (22, 21), (2, 21)], R['iron'], bevel=1.4); c.poly([(3, 12), (6, 8), (20, 6), (22, 9), (20, 14), (4, 16)], R['red'], bevel=2.6); c.cap(19, 15, 20, 18, 1.4, 1.4, R['iron']); c.px(8, 10, 'ffc9c4', None, 6, 1)
@icon
def smoke(c):
    c.poly([(6, 9), (18, 9), (19, 21), (5, 21)], R['white'], flat=1, bevel=2); c.cap(7, 8, 17, 8, 1.4, 1.4, R['wood'])
    for x, y, r in ((9, 17, 3), (14, 18, 3), (12, 14, 3.4), (12, 4, 2.4), (16, 3, 1.7)): c.ell(x, y, r, r, R['steel'])
@icon
def tonic(c): c.poly([(9, 2), (15, 2), (15, 7), (18, 10), (18, 22), (6, 22), (6, 10), (9, 7)], R['green'], bevel=2.4); c.poly([(6, 12), (18, 12), (18, 18), (6, 18)], R['white'], bevel=.8); c.art(9, 12, ['.xx...', 'x..x.x', 'x...xx', 'x..xxx', '.xx...'], {'x': 'b8303a'}); c.cap(10, 2, 14, 2, 1.2, 1.2, R['gold'])


# --- more abilities
@icon
def shove(c): c.cap(1, 13, 7, 13, 3, 3, R['skin']); c.poly([(7, 8), (13, 6), (14, 20), (7, 19)], R['skin'], bevel=2); [c.cap(12, 7.5 + i * 3.2, 17 - (i == 3), 7.5 + i * 3.2, 1.6, 1.5, R['skin']) for i in range(4)]; [c.line(20, y, 22, y, 'ffd968') for y in (6, 12, 18)]
@icon
def shadowstep(c): c.poly([(8, 2), (16, 2), (19, 10), (17, 21), (13, 18), (10, 22), (6, 18), (5, 10)], R['purple'], bevel=4); c.poly([(9, 7), (15, 7), (15, 12), (9, 12)], R['black'], flat=0, bevel=1); c.px(9, 9, 'd592e6', 1, 2, 2); c.px(14, 9, 'd592e6', 1, 2, 2); c.cap(1, 8, 4, 8, .8, .8, R['purple']); c.cap(1, 14, 5, 14, .8, .8, R['purple'])
@icon
def vanish(c): c.ell(12, 12, 10, 6.4, R['white']); c.ell(12, 12, 4.6, 4.8, R['purple']); c.ell(12, 12, 2, 2.2, R['black'], flat=0); c.cap(4, 21, 20, 3, 1.5, 1.5, R['red'])
@icon
def ballad(c): c.cap(8, 18, 8, 5, 1, 1, R['pink'], glow=.4); c.cap(18, 15, 18, 3, 1, 1, R['pink'], glow=.4); c.poly([(7.4, 3.5), (19, 1.5), (19, 6), (7.4, 8)], R['pink'], bevel=1.4, glow=.4); c.ell(5.6, 18.6, 3.6, 2.8, R['pink'], glow=.4); c.ell(15.6, 15.6, 3.6, 2.8, R['pink'], glow=.4)
@icon
def encore(c):
    import math
    for i in range(14):
        a = math.radians(-60 + i * 20); c.ell(12 + math.cos(a) * 8, 13 + math.sin(a) * 8, 1.7, 1.7, R['gold'])
    c.poly([(10, 1), (18, 5), (10, 10)], R['gold'], bevel=1.6); c.art(9, 9, ['.xx.', 'x..x', '...x', '..x.', '.x..', 'xxxx'], {'x': 'ffffff'})
@icon
def heckle(c): c.poly([(2, 3), (22, 3), (22, 16), (12, 16), (6, 22), (7, 16), (2, 16)], R['white'], bevel=2); c.art(5, 6, ['.x..x.x..x.x', 'xxx.x.x..x.x', '.xx..xx.x.x.', 'xxxx.x.x..x.', '.x.........x'], {'x': 'b8303a'})
@icon
def throw(c): c.at(14, 9, 25); c.poly([(-6, -6), (6, -6), (6, 6), (-6, 6)], R['wood'], bevel=1.6); c.cap(-5, -5, 5, 5, .9, .9, R['fur']); c.cap(5, -5, -5, 5, .9, .9, R['fur']); c.reset(); c.cap(2, 21, 6, 17, .8, .8, R['white']); c.cap(2, 15, 5, 12, .8, .8, R['white']); c.cap(8, 22, 11, 19, .8, .8, R['white'])
@icon
def clock_out(c): c.ell(12, 13, 9.4, 9.4, R['iron']); c.ell(12, 13, 7.4, 7.4, R['white'], flat=3); c.cap(12, 13, 12, 8, .9, .8, R['black'], flat=0); c.cap(12, 13, 16, 14.6, .9, .8, R['red']); c.cap(8, 3, 16, 3, 1.4, 1.4, R['red']); c.ell(12, 13, 1.3, 1.3, R['red'])


# --- statuses
ICONS['hidden'] = ICONS['vanish']
ICONS['inspired'] = ICONS['ballad']
ICONS['mocked'] = ICONS['heckle']


# --- relics
@icon
def snacks(c):
    for x, y in ((7, 9), (11, 6), (15, 7), (18, 10), (12, 10)): c.ell(x, y, 3, 2.4, R['blond'])
    c.poly([(2, 11), (22, 11), (18, 21), (6, 21)], R['blue'], bevel=3); c.cap(3, 11, 21, 11, 1, 1, R['steel'])
def die(c, x, y, a, pips, ramp):
    c.at(x, y, a); c.poly([(-5, -5), (5, -5), (5, 5), (-5, 5)], R[ramp], bevel=1.6)
    for dx, dy in {1: [(0, 0)], 2: [(-2, -2), (2, 2)], 3: [(-3, -3), (0, 0), (3, 3)], 5: [(-3, -3), (3, -3), (0, 0), (-3, 3), (3, 3)]}[pips]: c.ell(dx, dy, .9, .9, R['black' if ramp != 'black' else 'white'])
    c.reset()
@icon
def own_dice(c): die(c, 8, 9, -14, 5, 'magic'); die(c, 16, 15, 18, 3, 'magic')
@icon
def spare_dice(c): c.poly([(1, 14), (23, 14), (22, 22), (2, 22)], R['green'], bevel=3); die(c, 13, 9, 24, 2, 'white'); c.line(4, 18, 20, 18, '2a4a22')
def tome(c, ramp, mark=None):
    c.poly([(4, 3), (18, 2), (20, 4), (20, 21), (6, 22), (4, 20)], R[ramp], bevel=2); c.poly([(6, 20), (19, 19), (19, 21), (6, 22)], R['bone'], bevel=.6); c.cap(5, 3, 5, 20, 1, 1, R['gold'])
@icon
def rulebook(c): tome(c, 'crimson'); c.art(9, 7, ['yyyyyy', '....y.', '..yy..', '.y....', 'yyyyyy'], {'y': 'ffd968'}); c.px(17, 2, 'f27aa8', None, 2, 6); c.px(14, 2, 'a4f0c8', None, 2, 4)
@icon
def egg_timer(c): c.ell(12, 13, 8.4, 9.6, R['white']); c.cap(4, 13.6, 20, 13.6, .7, .7, R['red']); c.px(11, 13, 'b8303a', None, 2, 5); [c.px(x, 15, '3f3d4d', None, 1, 2) for x in (6, 8, 16, 18)]; c.ell(12, 3, 2, 1.6, R['red'])
@icon
def magnet(c):
    import math
    for i in range(19):
        a = math.radians(i * 10); c.ell(12 + math.cos(a) * 7, 13 + math.sin(a) * 6.6, 2.5, 2.5, R['red'])
    c.cap(19, 5, 19, 12, 2.4, 2.4, R['red']); c.cap(5, 5, 5, 12, 2.4, 2.4, R['red']); c.cap(19, 4, 19, 6, 2.4, 2.4, R['steel']); c.cap(5, 4, 5, 6, 2.4, 2.4, R['steel']); c.ell(12, 6, 2.6, 2.6, R['gold'])
@icon
def insurance(c): c.poly([(4, 2), (17, 2), (20, 5), (20, 22), (4, 22)], R['white'], bevel=1); [c.px(7, y, '8f98b5', None, 9 - y % 3, 1) for y in (6, 8, 10, 12)]; c.poly([(8, 14), (16, 14), (16, 18), (12, 22), (8, 18)], R['blue'], bevel=1.4); c.px(11, 16, 'ffffff', None, 2, 3)
@icon
def wellies(c):
    for x in (0, 8): c.poly([(3 + x, 3), (9 + x, 3), (9 + x, 14), (14 + x, 17), (14 + x, 21), (3 + x, 21)], R['poison'], bevel=2.6); c.px(3 + x, 20, '16302b', None, 11, 1); c.px(4 + x, 5, 'e0ff9a', None, 1, 6)
@icon
def oven_gloves(c): c.poly([(4, 3), (15, 3), (17, 8), (17, 15), (21, 12), (22, 15), (16, 22), (5, 22), (3, 14)], R['green'], bevel=3); c.cap(5, 21, 16, 21, 1.4, 1.4, R['white']); c.ell(8, 7, 2.2, 2.2, R['white']); c.px(8, 7, '09080f', None, 1, 2); [c.px(x, 12, 'ffffff', None, 1, 2) for x in (6, 8, 10, 12, 14)]
@icon
def tally(c): c.poly([(2, 4), (22, 3), (22, 21), (2, 20)], R['wood'], bevel=2); [c.line(x, 7, x, 17, 'ffe7b0') for x in (6, 9, 12, 15)]; c.line(4, 16, 18, 8, 'ffe7b0'); c.line(19, 7, 19, 17, 'ffe7b0')
@icon
def megaphone(c): c.poly([(3, 10), (7, 9), (18, 3), (18, 18), (7, 14), (3, 13)], R['white'], bevel=3); c.ell(18, 10.5, 2.6, 7.6, R['red']); c.cap(8, 14, 10, 20, 1.6, 1.6, R['red']); [c.line(21, 10 + d, 23, 10 + d * 2, 'ffd968') for d in (-3, 0, 3)]
@icon
def paraffin(c): c.poly([(4, 7), (20, 7), (20, 22), (4, 22)], R['red'], bevel=2.4); c.cap(15, 6, 21, 2, 1.4, 1.1, R['iron']); c.cap(6, 4, 12, 4, 1, 1, R['iron']); c.poly([(9, 19), (8, 14), (12, 9), (13, 13), (16, 15), (15, 19)], R['fire'], bevel=1.6, glow=.5)
@icon
def party_hat(c): c.poly([(12, 3), (20, 21), (4, 21)], R['pink'], bevel=3); c.line(9, 11, 15, 8, 'fff0a0'); c.line(7, 16, 17, 12, 'a8e6ff'); c.line(6, 20, 19, 16, 'fff0a0'); c.ell(12, 3, 2.6, 2.4, R['gold'])
@icon
def plaster(c): c.at(12, 12, -45); c.cap(-7, 0, 7, 0, 4, 4, R['skin']); c.poly([(-3.4, -3.6), (3.4, -3.6), (3.4, 3.6), (-3.4, 3.6)], R['bone'], bevel=1); [c.px(x, y, '8a5a3a') for x in (-7, 6) for y in (-1, 1)]; c.art(-3, -2, ['.gg..', 'ggggg', '.g.g.'], {'g': '3f8f4a'}); c.reset()
@icon
def coffee(c): c.poly([(5, 8), (18, 8), (17, 22), (6, 22)], R['steel'], bevel=2.6); c.ell(11.5, 8, 6.4, 2, R['leather'], flat=1); c.cap(18, 11, 21, 13, 1.1, 1.1, R['steel']); c.cap(21, 13, 17.4, 18, 1.1, 1.1, R['steel']); c.art(8, 12, ['xxxxxxx', '.......', 'xxxxx..'], {'x': '3e4763'}); c.line(9, 5, 10, 2, 'c3cbdc'); c.line(14, 5, 13, 1, 'c3cbdc')
@icon
def whetstone(c): c.poly([(2, 14), (16, 9), (22, 12), (22, 17), (8, 22), (2, 19)], R['stone'], bevel=2.4); c.px(17, 3, 'fff0a0', 1, 2, 5); c.px(15, 5, 'fff0a0', 1, 6, 1); c.px(9, 6, 'ffd968', 1, 1, 3); c.px(8, 7, 'ffd968', 1, 3, 1)
@icon
def coupons(c): c.at(12, 13, -14); c.poly([(-10, -5), (10, -5), (10, 6), (-10, 6)], R['blond'], bevel=1.2); c.art(-7, -3, ['xx..x', 'xx.x.', '..x..', '.x.xx', 'x..xx'], {'x': 'b8303a'}); [c.px(2, y, '8f4d16') for y in (-4, -2, 0, 2, 4)]; [c.px(4, y, '8f4d16', None, 4, 1) for y in (-2, 0, 2)]; c.reset()
@icon
def doorbell(c): c.poly([(5, 2), (19, 2), (19, 22), (5, 22)], R['gold'], bevel=2.6); c.ell(12, 13, 4.8, 4.8, R['iron']); c.ell(12, 13, 3.2, 3.2, R['red'], glow=.4); c.px(8, 5, '4f2413', None, 8, 2)
@icon
def blueprints(c): c.poly([(3, 4), (20, 4), (20, 20), (3, 20)], R['blue'], bevel=1); [c.line(*l, 'dff0ff') for l in ((6, 7, 17, 7), (6, 7, 6, 17), (6, 17, 12, 17), (17, 7, 17, 12), (12, 12, 17, 12), (12, 12, 12, 14))]; c.cap(3, 4, 3, 20, 1.6, 1.6, R['ice']); c.cap(21, 4, 21, 20, 1.6, 1.6, R['ice'])
@icon
def cactus(c): c.cap(12, 14, 12, 5, 3.6, 3.4, R['green']); c.cap(7, 9, 7, 11, 1.8, 1.8, R['green']); c.cap(7, 11, 12, 12.5, 1.6, 1.6, R['green']); c.cap(17, 6, 17, 9, 1.8, 1.8, R['green']); c.cap(17, 9, 12, 10.5, 1.6, 1.6, R['green']); c.poly([(6, 15), (18, 15), (16, 22), (8, 22)], R['ginger'], bevel=2.4); c.ell(13, 2.6, 2, 1.6, R['pink']); [c.px(x, y, 'e6ffd0') for x, y in ((11, 6), (13, 9), (11, 11), (7, 8), (17, 5))]
@icon
def piggy(c): c.ell(11, 13, 8.6, 6.6, R['rose']); c.ell(19, 13, 2.6, 2.8, R['rose'], lift=.1); [c.cap(x, 17, x, 21, 1.7, 1.7, R['rose']) for x in (7, 14)]; c.poly([(13, 7), (17, 3), (18, 9)], R['rose'], bevel=1.4); c.px(15, 11, '1a1020', None, 2, 2); c.px(8, 7, '5a1c34', None, 5, 1); c.ell(10, 3.4, 2.6, 2.4, R['gold'])
@icon
def ham(c): c.ell(10, 13, 8, 7.4, R['rose']); c.ell(9, 14, 4.8, 4.4, R['pink'], lift=.12); c.cap(16, 8, 20, 4, 1.4, 1.4, R['bone']); c.ell(20, 3, 1.7, 1.7, R['bone']); c.ell(21.6, 5, 1.7, 1.7, R['bone']); c.ell(9, 14, 1.6, 1.4, R['bone'])
@icon
def trophy(c): c.poly([(6, 3), (18, 3), (16, 12), (13, 15), (11, 15), (8, 12)], R['gold'], bevel=2.6); [c.cap(12 + s * 6, 5, 12 + s * 9, 7, .9, .9, R['gold']) for s in (-1, 1)]; [c.cap(12 + s * 9, 7, 12 + s * 5, 11, .9, .9, R['gold']) for s in (-1, 1)]; c.cap(12, 14, 12, 18, 1.3, 1.3, R['gold']); c.poly([(6, 18), (18, 18), (18, 22), (6, 22)], R['wood'], bevel=1.4); c.art(10, 5, ['.xx', 'x.x', '..x', '..x'], {'x': '8f4d16'})
@icon
def dominoes(c):
    for x, a in ((5, 0), (11, 14), (18, 32)):
        c.at(x, 13, a); c.poly([(-2.6, -8), (2.6, -8), (2.6, 8), (-2.6, 8)], R['white'], bevel=1.2); c.px(-2, 0, '3f3d4d', None, 5, 1); c.px(0, -4, '1a1020', None, 1, 2); c.px(-1, 4, '1a1020'); c.px(1, 6, '1a1020'); c.reset()
@icon
def gavel(c): c.at(11, 9, -35); c.poly([(-7, -4), (7, -4), (7, 4), (-7, 4)], R['wood'], bevel=2.4); c.cap(-4, -4, -4, 4, .8, .8, R['gold']); c.cap(4, -4, 4, 4, .8, .8, R['gold']); c.cap(0, 5, 0, 15, 1.3, 1.5, R['wood']); c.reset(); c.cap(4, 21, 13, 21, 1.7, 1.7, R['leather'])
@icon
def sock(c):
    c.poly([(7, 2), (15, 2), (15, 12), (21, 16), (21, 20), (17, 22), (11, 20), (7, 15)], R['white'], bevel=3); c.poly([(16, 14), (21, 16), (21, 20), (17, 22), (15, 21)], R['red'], bevel=1.6)
    for y in (4, 7, 10): c.px(7, y, 'b8303a', None, 8, 1)


# --- goals, routes and rewards
@icon
def stairs(c):
    for i in range(4): c.poly([(3 + i * 4.6, 19 - i * 4.6), (21.5, 19 - i * 4.6), (21.5, 23 - i * 4.6), (3 + i * 4.6, 23 - i * 4.6)], R['stone'], bevel=1.4, lift=i * .06)
@icon
def seal(c): c.ell(12, 12, 10, 10, R['red']); c.ell(12, 12, 7, 7, R['red'], lift=.15); c.art(8, 8, ['yyyyyyyy', '.....yy.', '....yy..', '..yy....', '.yy.....', 'yyyyyyyy'], {'y': ('fff0a0', 1)})
@icon
def idol(c): c.poly([(4, 4), (8, 8), (12, 2), (16, 8), (20, 4), (19, 13), (15, 19), (9, 19), (5, 13)], R['gold'], bevel=3); c.px(8, 11, 'b8303a', 1, 3, 2); c.px(14, 11, 'b8303a', 1, 3, 2); c.px(9, 15, '4f2413', None, 7, 1); c.poly([(6, 20), (18, 20), (18, 23), (6, 23)], R['stone'], bevel=1)
@icon
def relic(c): c.poly([(12, 1.5), (21, 8), (18, 21), (6, 21), (3, 8)], R['gold'], bevel=3); c.poly([(12, 5.5), (17, 10), (15, 17), (9, 17), (7, 10)], R['ice'], bevel=2, glow=.5); c.px(9, 9, 'ffffff', 1, 2, 2)
@icon
def boon(c): c.poly([(12, 1), (22, 11), (16.5, 11), (16.5, 16), (7.5, 16), (7.5, 11), (2, 11)], R['gold'], bevel=2.4); c.poly([(7.5, 18), (16.5, 18), (16.5, 22), (7.5, 22)], R['gold'], bevel=1.4)
@icon
def gear(c): c.poly([(3, 8), (21, 8), (21, 21), (3, 21)], R['wood'], bevel=2); c.poly([(3, 9), (5, 3), (19, 3), (21, 9)], R['wood'], bevel=2, lift=.1); c.cap(3, 11, 21, 11, 1.1, 1.1, R['gold']); c.poly([(10, 9), (14, 9), (14, 15), (10, 15)], R['gold'], bevel=1.2); c.px(11, 11, '240a1c', None, 2, 3)
@icon
def rest(c): c.cap(2, 4, 2, 21, 1.2, 1.2, R['wood']); c.cap(22, 12, 22, 21, 1.2, 1.2, R['wood']); c.poly([(3, 13), (21, 13), (21, 19), (3, 19)], R['blue'], bevel=2); c.ell(7, 11.5, 4, 2.6, R['white']); c.art(13, 1, ['xxxx', '..x.', '.x..', 'xxxx'], {'x': 'c9d8ff'}); c.art(18, 5, ['xxx', '.x.', 'xxx'], {'x': 'c9d8ff'})
@icon
def boss(c): skull(c); c.poly([(3, 7), (4, 0), (8, 4), (12, 0), (16, 4), (20, 0), (21, 7)], R['gold'], bevel=1.6)
@icon
def warning(c): c.poly([(12, 1.5), (23, 21.5), (1, 21.5)], R['gold'], bevel=2.4); c.px(11, 8, '240a1c', None, 2, 7); c.px(11, 17, '240a1c', None, 2, 2)
@icon
def lock(c):
    import math
    for i in range(10):
        a = math.radians(180 + i * 20); c.ell(12 + math.cos(a) * 5, 9 + math.sin(a) * 6, 1.4, 1.4, R['steel'])
    c.poly([(4, 10), (20, 10), (20, 22), (4, 22)], R['gold'], bevel=2.4); c.ell(12, 15, 1.8, 1.8, R['black'], flat=0); c.px(11, 16, '240a1c', None, 2, 4)
@icon
def feat(c): c.poly([(7, 13), (11, 13), (9, 23), (6, 20), (3, 22)], R['red'], bevel=1.2); c.poly([(13, 13), (17, 13), (21, 22), (18, 20), (15, 23)], R['red'], bevel=1.2); c.ell(12, 9, 8, 8, R['gold']); c.ell(12, 9, 5.4, 5.4, R['gold'], lift=.18); c.art(9, 6, ['..x...', '.xxx..', 'xxxxx.', '.xxx..', '.x.x..'], {'x': '8f4d16'})
@icon
def undo(c):
    import math
    for i in range(12):
        a = math.radians(-120 + i * 22); c.ell(13 + math.cos(a) * 7, 13 + math.sin(a) * 7, 1.7, 1.7, R['ice'])
    c.poly([(12, 1), (12, 13), (2, 7)], R['ice'], bevel=1.8)
@icon
def threat(c): c.ell(12, 12, 11, 7.6, R['red']); c.ell(12, 12, 8.4, 5.4, R['bone'], lift=-.1); c.ell(12, 12, 3.8, 4.4, R['fire'], glow=.8); c.px(11, 9, '09080f', None, 2, 6)
@icon
def daily(c): c.poly([(3, 4), (21, 4), (21, 22), (3, 22)], R['white'], bevel=1.4); c.poly([(3, 4), (21, 4), (21, 10), (3, 10)], R['red'], bevel=1.4); c.cap(7, 2, 7, 6, 1, 1, R['iron']); c.cap(17, 2, 17, 6, 1, 1, R['iron']); c.art(8, 12, ['.xxxxxx', '.....x.', '....x..', '...x...', '..x....', '..x....', '.x.....'], {'x': '3f3d4d'})


# --- the second kits
@icon
def throw_out(c):
    c.poly([(2, 2), (13, 2), (13, 22), (2, 22)], R['wood'], bevel=1.6); c.poly([(4, 4), (11, 4), (11, 21), (4, 21)], R['black'], bevel=1, flat=0); c.poly([(9, 9), (16, 9), (16, 5), (23, 12), (16, 19), (16, 15), (9, 15)], R['red'], bevel=1.6)
@icon
def plant(c):
    c.poly([(5, 8), (19, 8), (20.5, 14), (19, 20), (5, 20), (3.5, 14)], R['red'], bevel=3); c.cap(5, 10, 19, 10, 1, 1, R['iron']); c.cap(5, 18, 19, 18, 1, 1, R['iron']); c.cap(12, 8, 15, 4, .8, .8, R['fur']); c.ell(16.4, 3, 2.2, 2.2, R['fire'], glow=1); c.cap(1, 22, 23, 22, 1.2, 1.2, R['leather'])
@icon
def flurry(c):
    for y, x in ((5, 3), (12, 7), (19, 3)): c.cap(x, y, x + 13, y, .9, .5, R['steel'], lift=.1); c.ell(x + 1, y, 1.4, 2.4, R['gold']); c.px(x + 14, y - 1, 'ffffff', 1, 2, 2)
@icon
def leap(c):
    for i in range(8):
        t = i / 9; c.ell(3 + t * 17, 18 - 60 * t * (1 - t) * .95, 1.1, 1.1, R['green'], glow=.4)
    c.poly([(12, 11), (23, 11), (17.5, 20)], R['green'], bevel=1.6, glow=.3); c.cap(1, 22, 6, 22, 1, 1, R['stone']); c.cap(15, 22.5, 23, 22.5, 1, 1, R['stone'])
@icon
def freeze(c):
    c.poly([(2, 3), (22, 3), (22, 12), (2, 12)], R['white'], bevel=2); [c.px(4, y, '8f98b5', None, 16, 1) for y in (8, 10)]; c.px(18, 5, '79b84a', 1, 2, 1)
    for x, y in ((5, 15), (12, 17), (19, 15)): c.cap(x, y - 1, x, y + 4, 1.1, .7, R['ice'], glow=.6); c.cap(x - 2, y + 1.5, x + 2, y + 1.5, .7, .7, R['ice'], glow=.6)
@icon
def gust(c):
    import math
    for y, n, r in ((7, 15, 3), (13, 18, 3.2), (18, 11, 2.4)):
        c.cap(1, y, n, y, 1.1, 1.1, R['ghost'], glow=.3)
        for i in range(8): a = math.radians(90 - i * 32); c.ell(n + math.cos(a) * r, y - r + math.sin(a) * r, 1.1, 1.1, R['ghost'], glow=.3)
@icon
def knives(c):
    for a, x, y in ((-28, 6, 19), (0, 12, 20), (28, 18, 19)): c.at(x, y, a); c.cap(0, 2, 0, -2, 1.3, 1.3, R['leather']); c.poly([(-1.8, -3), (1.8, -3), (0, -15)], R['steel'], bevel=1.2); c.reset()
@icon
def rob(c): c.poly([(6, 8), (16, 8), (20, 15), (18, 21), (4, 21), (2, 15)], R['fur'], bevel=3.4); c.cap(6, 8, 16, 8, 1.2, 1.2, R['red']); c.art(8, 12, ['.xx.', 'x...', '.xx.', '...x', 'xxx.'], {'x': 'f5c542'}); c.cap(23, 2, 17, 6, 2.2, 1.9, R['black']); [c.cap(17, 5 + i * 1.5, 13.5, 6 + i * 1.7, .9, .8, R['black']) for i in range(3)]
@icon
def march(c):
    for x, y in ((2, 11), (12, 5)): c.poly([(x, y), (x + 4, y), (x + 4, y + 7), (x + 9, y + 9), (x + 9, y + 11.6), (x, y + 11.6)], R['black'], bevel=2, lift=.08); c.cap(x, y, x + 4, y, 1, 1, R['white']); c.px(x, y + 11, 'f5c542', None, 9, 1)
@icon
def crescendo(c):
    for i, h in enumerate((4, 8, 13, 19)): c.poly([(2 + i * 5.4, 22), (2 + i * 5.4, 22 - h), (6 + i * 5.4, 22 - h - 1.4), (6 + i * 5.4, 22)], R[('blue', 'purple', 'rose', 'fire')[i]], bevel=1.2, glow=.1 + i * .25)
@icon
def meeting(c):
    c.ell(12, 14, 10.4, 5, R['wood']); c.ell(12, 13, 8.4, 3.4, R['wood'], lift=.14)
    for x, y, k in ((5, 6, 'green'), (12, 4, 'blue'), (19, 6, 'red')): c.ell(x, y, 2.5, 2.5, R['skin']); c.poly([(x - 3, y + 6), (x - 2.4, y + 2.6), (x + 2.4, y + 2.6), (x + 3, y + 6)], R[k], bevel=1.2)
    c.px(8, 12, 'ffffff', None, 3, 2); c.px(14, 13, 'ffffff', None, 3, 2); c.px(10, 19, '4d2a22', None, 4, 3)

# --- gear for them
@icon
def umbrella(c): c.at(12, 12, 35); c.poly([(-9, 0), (-6, -7), (0, -10), (6, -7), (9, 0), (6, -1.6), (3, 0), (0, -1.6), (-3, 0), (-6, -1.6)], R['red'], bevel=2.4); c.line(0, -10, 0, -2, '7a1b2b'); c.cap(0, 0, 0, 9, .8, .8, R['iron']); c.cap(0, 9, -3, 9.6, 1, 1, R['wood']); c.reset()
@icon
def keyboard(c):
    c.at(12, 12, -24); c.poly([(-11, -5), (11, -5), (11, 5.4), (-11, 5.4)], R['iron'], bevel=1.4)
    for r in range(3):
        for k in range(7): c.px(-9.4 + k * 2.8, -3.4 + r * 2.8, ('e8edf4', 'c3cbdc')[(k + r) % 2] if not (r == 0 and k == 0) else 'e5594a', None, 2, 2)
    c.reset()
@icon
def pyjamas(c):
    vest(c, R['shirt'], '6d7390')
    for y in range(6, 21, 4): c.line(6, y, 18, y, '5298ea')
    for x in (8, 16): c.line(x, 5, x, 20, 'b8303a')
@icon
def mascot(c):
    c.ell(5, 6, 3, 3, R['black']); c.ell(19, 6, 3, 3, R['black']); c.ell(12, 13, 9.6, 9.4, R['white']); c.poly([(5, 6), (9, 4), (10, 14), (7, 19), (3, 15)], R['black'], bevel=2); c.poly([(19, 6), (15, 4), (14, 14), (17, 19), (21, 15)], R['black'], bevel=2)
    c.ell(7.6, 11, 1.8, 2, R['white'], flat=4); c.ell(16.4, 11, 1.8, 2, R['white'], flat=4); c.px(7, 11, '09080f', None, 2, 2); c.px(16, 11, '09080f', None, 2, 2); c.ell(12, 16, 2.6, 1.8, R['black']); c.line(9, 20, 15, 20, '3f3d4d')
@icon
def skates(c): c.poly([(5, 2), (12, 2), (12, 10), (20, 13), (20, 17), (4, 17)], R['blue'], bevel=2.6); c.cap(5, 3.4, 12, 3.4, 1, 1, R['white']); c.line(9, 6, 13, 7, 'ffffff'); c.line(9, 9, 13, 10, 'ffffff'); [c.ell(x, 20, 2.6, 2.6, R['ginger']) for x in (6, 12, 18)]; [c.px(x, 20, 'fff3ab', None, 1, 1) for x in (6, 12, 18)]
@icon
def laptop(c): c.poly([(4, 3), (20, 3), (20, 15), (4, 15)], R['iron'], bevel=1.4); c.poly([(5.6, 4.6), (18.4, 4.6), (18.4, 13.4), (5.6, 13.4)], R['black'], flat=0, bevel=.6); c.art(7, 6, ['ggg.gg...', '.........', 'g.gggg...', '..gg.g...', 'gg.......', 'g........'], {'g': ('6bff8a', 1)}); c.poly([(4, 16), (20, 16), (23, 21), (1, 21)], R['iron'], bevel=1.2); [c.px(5 - i, 17 + i, 'b5b4ba', None, 14 + i * 2, 1) for i in (0, 2)]

# --- relics for them
@icon
def whiteboard(c): c.poly([(2, 3), (22, 3), (22, 18), (2, 18)], R['white'], bevel=1.4); c.line(5, 7, 14, 7, '2f63c4'); c.line(5, 10, 11, 10, 'b8303a'); c.line(13, 14, 16, 11, '3f8a3f'); c.line(16, 11, 19, 14, '3f8a3f'); c.cap(6, 19, 4, 23, .9, .9, R['iron']); c.cap(18, 19, 20, 23, .9, .9, R['iron']); c.cap(9, 18.6, 14, 18.6, .8, .8, R['red'])
@icon
def loaded_die(c):
    die(c, 12, 11, 10, 5, 'white'); c.at(12, 11, 10); c.poly([(-7.4, -7.4), (7.4, -7.4), (7.4, 7.4), (-7.4, 7.4)], R['red'], bevel=2.6)
    for dx, dy in ((-3.6, -3.6), (3.6, -3.6), (0, 0), (-3.6, 3.6), (3.6, 3.6)): c.ell(dx, dy, 1.4, 1.4, R['white'])
    c.reset(); c.cap(5, 22, 19, 22, 1.4, 1.4, R['iron'])
@icon
def bubble_wrap(c):
    c.poly([(3, 3), (21, 2), (21, 21), (3, 22)], R['ice'], bevel=1, lift=-.2)
    for y in range(4):
        for x in range(4): c.ell(5.6 + x * 4.4, 5.4 + y * 4.6, 1.9, 1.9, R['ice'], lift=.14 if (x, y) != (2, 1) else -.5)
@icon
def energy(c): c.poly([(7, 3), (17, 3), (18, 6), (18, 20), (16.4, 22), (7.6, 22), (6, 20), (6, 6)], R['black'], bevel=2.6, lift=.06); c.ell(12, 3.4, 4.8, 1.4, R['steel'], lift=.1); c.poly([(13.6, 6), (8, 14), (11.4, 14), (10, 20), (16, 11.4), (12.6, 11.4)], R['poison'], bevel=1.2, glow=.9)
@icon
def receipt(c): c.poly([(7, 1), (17, 1), (17, 15), (15, 17), (18, 20), (16, 23), (13, 21), (10, 23), (8, 20), (7, 16)], R['white'], bevel=1.2); [c.px(9, y, '8f98b5', None, 3 + y % 3, 1) for y in (4, 6, 8, 10, 12)]; [c.px(15, y, '3f3d4d') for y in (4, 6, 8, 10, 12)]; c.px(9, 15, 'b8303a', None, 7, 1)
@icon
def bowling(c): c.ell(12, 13, 9.6, 9.4, R['blue']); c.ell(10, 9, 1.2, 1.4, R['black'], flat=0); c.ell(14, 8, 1.2, 1.4, R['black'], flat=0); c.ell(13, 12, 1.2, 1.4, R['black'], flat=0); c.px(6, 9, '9fd4ff', None, 2, 3)
@icon
def matches(c): c.poly([(3, 10), (19, 10), (19, 21), (3, 21)], R['red'], bevel=1.4); c.poly([(5, 13), (17, 13), (17, 18), (5, 18)], R['blond'], bevel=.8); c.px(3, 20, '4b332d', None, 16, 1); [c.cap(x, 11, x + 2, 5, .7, .7, R['bone']) for x in (6, 10, 14)]; c.ell(8.2, 4.4, 1.5, 1.7, R['red']); c.ell(12.2, 4.4, 1.5, 1.7, R['red']); c.poly([(15, 5), (17, 0), (19, 5), (17, 7)], R['fire'], bevel=1.4, glow=1)
@icon
def doormat(c):
    c.poly([(4, 7), (20, 7), (23, 19), (1, 19)], R['fur'], bevel=1.6); c.poly([(6, 9), (18, 9), (20.4, 17), (3.6, 17)], R['leather'], bevel=1)
    for x in range(2, 23, 2): c.px(x, 19, 'd0ae84', None, 1, 2)
    c.art(6, 11, ['x.x.x..x', 'xxx.x..x', 'xxx.xx.x'], {'x': 'ffe7b0'}); c.px(15, 11, 'ffe7b0', None, 3, 3); c.px(16, 12, '743f31')
@icon
def first_aid(c): c.cap(8, 5, 16, 5, 1.1, 1.1, R['iron']); c.cap(8, 5, 8, 8, 1.1, 1.1, R['iron']); c.cap(16, 5, 16, 8, 1.1, 1.1, R['iron']); c.poly([(2, 8), (22, 8), (22, 21), (2, 21)], R['white'], bevel=2.4); c.px(11, 10, 'b8303a', None, 3, 9); c.px(8, 13, 'b8303a', None, 9, 3)
@icon
def calculator(c):
    c.poly([(5, 1), (19, 1), (19, 23), (5, 23)], R['dark'], bevel=1.6, lift=.06); c.poly([(7, 4), (17, 4), (17, 9), (7, 9)], R['poison'], bevel=.8, lift=-.1); c.art(9, 5, ['xxx.xxx', 'x.x.x.x', 'xxx.xxx'], {'x': '16302b'})
    for r in range(4):
        for k in range(3): c.px(7 + k * 4, 11 + r * 3, 'e8edf4' if (k, r) != (2, 3) else 'ff7a14', None, 2, 2)
@icon
def mulligan(c):
    import math
    c.cap(9, 22, 9, 3, .9, .9, R['white']); c.poly([(9, 2), (20, 5.4), (9, 9)], R['red'], bevel=1.4); c.ell(12, 21, 10, 2.6, R['green']); c.ell(9, 20.6, 2.2, .9, R['black'], flat=0); c.ell(17, 18, 2.6, 2.6, R['white']); c.px(17, 18, '8f98b5')
@icon
def pathfinding(c):
    for y in range(6):
        for x in range(6): c.px(1 + x * 4, 1 + y * 4, '2d3148' if (x, y) not in ((2, 1), (2, 2), (2, 3), (4, 4), (4, 3), (4, 5)) else '7f7e88', None, 3, 3)
    path = ((0, 5), (1, 5), (2, 5), (3, 5), (3, 4), (3, 3), (3, 2), (4, 2), (5, 2), (5, 1), (5, 0))
    for i, (x, y) in enumerate(path): c.px(1 + x * 4, 1 + y * 4, '74cc2a' if i < len(path) - 1 else 'f5c542', 1, 3, 3)
@icon
def reset(c): c.poly([(3, 9), (21, 9), (22, 21), (2, 21)], R['stone'], bevel=2.4); c.ell(12, 13, 7.4, 4.4, R['iron']); c.ell(12, 9.6, 6.4, 4.2, R['red']); c.ell(12, 8.6, 5, 3, R['red'], lift=.16, glow=.3); c.px(8, 6, 'ffc9c4', None, 3, 1); [c.px(4 + i * 4, 19, 'f5c542', None, 2, 1) for i in range(4)]

# --- achievements
@icon
def grave_feat(c): c.poly([(5, 21), (5, 8), (8, 3), (16, 3), (19, 8), (19, 21)], R['stone'], bevel=2.6); c.cap(12, 6, 12, 14, 1, 1, R['dark']); c.cap(9, 9, 15, 9, 1, 1, R['dark']); c.ell(12, 21.4, 11, 2.2, R['moss']); c.px(4, 18, 'e5594a', None, 2, 2); c.px(5, 20, '3f8a3f', None, 1, 2)
@icon
def chest_feat(c): c.poly([(2, 11), (22, 11), (22, 21), (2, 21)], R['wood'], bevel=2); c.poly([(3, 9), (5, 2), (19, 2), (21, 9)], R['wood'], bevel=2); [c.ell(x, y, 2.6, 1.9, R['gold'], glow=.4) for x, y in ((6, 10), (12, 9), (17, 10), (9, 8), (14, 8))]; c.cap(2, 12.6, 22, 12.6, 1, 1, R['gold']); c.poly([(10, 12), (14, 12), (14, 17), (10, 17)], R['gold'], bevel=1.2)
@icon
def original(c): c.poly([(2, 2), (22, 2), (22, 18), (2, 18)], R['bone'], bevel=2.4); c.poly([(4.6, 4.4), (19.4, 4.4), (19.4, 15.4), (4.6, 15.4)], R['black'], flat=0, bevel=.6); c.art(6, 6, ['#####.####', '#...#.#..#', '#.b...#.3#', '#####.####'.replace('.', '#')], {'#': ('a86bff', 1), 'b': ('6bff8a', 1), '3': ('ff5a4a', 1)}); c.art(6, 12, ['gg.g.gg'], {'g': ('6bff8a', 1)}); c.poly([(7, 18), (17, 18), (20, 22), (4, 22)], R['bone'], bevel=1.4)
@icon
def grudge(c): c.poly([(4, 3), (9, 6), (15, 6), (20, 3), (20, 13), (15, 20), (9, 20), (4, 13)], R['crimson'], bevel=3); c.px(6, 10, 'ffc233', 1, 4, 2); c.px(14, 10, 'ffc233', 1, 4, 2); c.line(5, 7, 10, 10, '240a1c'); c.line(18, 7, 13, 10, '240a1c'); c.px(8, 16, 'ff7a14', 1, 8, 1); c.px(9, 17, 'ff7a14', 1, 1, 1); c.px(12, 17, 'ff7a14', 1, 1, 1)


ICONS['guard'] = ICONS['taunt']


def portrait(mood):
    """Zargon, seen over the top of his screen."""
    c = Canvas(72)
    x, y = 36, 34
    c.poly([(4, 72), (8, 50), (20, 42), (52, 42), (64, 50), (68, 72)], R['violet'], bevel=6)
    for s in (-1, 1):
        c.poly([(x + s * 14, 44), (x + s * 34, 26), (x + s * 30, 56)], R['crimson'], bevel=4)
    c.poly([(16, 58), (13, 34), (18, 17), (30, 8), (43, 8), (54, 17), (59, 34), (56, 58), (36, 66)], R['crimson'], bevel=7)
    c.poly([(23, 50), (20, 34), (25, 21), (36, 16), (47, 21), (52, 34), (49, 50), (36, 58)], R['black'], bevel=4, flat=0)
    for s in (-1, 1):
        c.cap(x + s * 18, 18, x + s * 28, 14, 5, 4, R['bone'])
        c.cap(x + s * 28, 14, x + s * 28, 2, 4, 1.4, R['bone'])
    c.poly([(20, 18), (19, 5), (27, 12), (31, 1), (36, 10), (41, 1), (45, 12), (53, 5), (52, 18), (36, 22)], R['gold'], bevel=3)
    c.ell(36, 15, 3, 3, R['red'], glow=.8)
    hot, mid, red = ('ffe27a', 1.0), ('ff9a1f', 1.0), ('e0480f', .9)
    lx, rx, ey = 25, 40, 30
    if mood == 'neutral':
        for e in (lx, rx):
            c.px(e, ey, *hot, 8, 2); c.px(e + 1, ey + 2, *mid, 6, 2)
            c.px(e + 3, ey + 1, 'ffffff', 1.0, 2, 2)
        c.px(29, 44, *mid, 15, 2); c.px(43, 42, *mid, 3, 2)
    elif mood == 'laugh':
        for e in (lx, rx):
            c.line(e, ey + 4, e + 4, ey, *hot); c.line(e + 4, ey, e + 8, ey + 4, *hot)
            c.line(e, ey + 5, e + 4, ey + 1, *mid); c.line(e + 4, ey + 1, e + 8, ey + 5, *mid)
        c.poly([(26, 40), (47, 40), (44, 50), (36, 54), (29, 50)], R['fire'], bevel=2, glow=1)
        for i in range(5): c.px(28 + i * 4, 40, '09080f', None, 2, 3)
        c.px(31, 48, '09080f', None, 2, 3); c.px(39, 48, '09080f', None, 2, 3)
    elif mood == 'angry':
        for e, d in ((lx, 1), (rx, -1)):
            for i in range(9):
                t = i if d > 0 else 8 - i
                c.px(e + i, ey - 3 + t // 2, *red, 1, 2); c.px(e + i, ey - 1 + t // 2, *hot, 1, max(1, 4 - t // 3))
        c.poly([(27, 49), (30, 42), (42, 42), (46, 49)], R['fire'], bevel=2, glow=1)
        for i in range(4): c.px(30 + i * 4, 44, '09080f', None, 2, 4)
    elif mood == 'shock':
        for e in (lx, rx):
            c.ell(e + 4, ey + 1, 5.4, 6, R['blond'], glow=1); c.px(e + 3, ey, '09080f', None, 2, 3)
        c.ell(36, 47, 4, 5.4, R['fire'], glow=1); c.ell(36, 47, 2.2, 3.4, R['black'], flat=0)
    elif mood == 'smug':
        for e in (lx, rx):
            c.px(e, ey + 1, *red, 9, 1); c.px(e + 1, ey + 2, *hot, 7, 2); c.px(e + 5, ey + 2, 'ffffff', 1.0, 2, 2)
        c.line(40, 22, 49, 25, *red)
        for i in range(12): c.px(31 + i, 46 - max(0, i - 6) // 2, *mid, 2, 2)
    c.outline()
    return c


def main(out):
    os.makedirs(out, exist_ok=True)
    for name, draw in ICONS.items():
        c = Canvas(24)
        draw(c)
        c.outline()
        c.images()[0].save(f'{out}/{name}.png')
    for mood in ('neutral', 'laugh', 'angry', 'shock', 'smug'):
        portrait(mood).images()[0].save(f'{out}/zargon_{mood}.png')
    big = portrait('laugh').images()[0]
    from PIL import Image, ImageDraw, ImageFont
    app = Image.new('RGBA', (1024, 1024), (0, 0, 0, 255))
    app.alpha_composite(big.resize((936, 936), 0), (44, 60))
    app.resize((256, 256), Image.LANCZOS).save(f'{out}/../icon.png')
    # Android cuts its own shape out of the middle of a bigger picture.
    phone = f'{out}/../../tools/package/android'
    os.makedirs(phone, exist_ok=True)
    app.resize((192, 192), Image.LANCZOS).save(f'{phone}/icon.png')
    front = Image.new('RGBA', (432, 432), (0, 0, 0, 255))
    front.paste(app.resize((256, 256), Image.LANCZOS), (88, 88))
    front.save(f'{phone}/front.png')
    Image.new('RGBA', (432, 432), (0, 0, 0, 255)).save(f'{phone}/back.png')
    # What the window shows while the first start compiles shaders.
    splash = Image.new('RGB', (900, 420))
    splash.paste(big.resize((big.width * 4, big.height * 4), 0), ((900 - big.width * 4) // 2, 0), big.resize((big.width * 4, big.height * 4), 0))
    pen = ImageDraw.Draw(splash)
    pen.fontmode = '1'
    pen.text((450, 350), 'HeroQuest', 'white', ImageFont.truetype(f'{out}/../fonts/Jacquard24.ttf', 129), 'mm')
    splash.save(f'{out}/../splash.png')


if __name__ == '__main__':
    main(sys.argv[1])
