"""The man himself, his hand, his screen and the other things lying on the table."""
import os
import sys
import numpy as np
from pixel import Canvas, R, rgb

MOODS = ('neutral', 'laugh', 'angry', 'shock', 'smug')


def claw(c, x, y, s, spread=1.0):
    """Four knuckles hooked over an edge, seen from the front."""
    c.poly([(x - 13 * s, y - 12), (x + 11 * s, y - 14), (x + 13 * s, y + 1), (x - 14 * s, y + 2)], R['stone'], bevel=5, lift=-.05)
    for i in range(4):
        fx = x + (-10 + i * 7) * s * spread
        c.cap(fx, y - 4, fx + s, y + 8 + (i % 3), 3.6, 3.0, R['stone'])
        c.poly([(fx - 2.2, y + 9 + i % 3), (fx + 2.6, y + 9 + i % 3), (fx + .6, y + 17 + i % 3)], R['bone'], bevel=1.4)
    c.ell(x + 2 * s, y - 2, 3.4, 2.6, R['gold'])
    c.ell(x + 2 * s, y - 3, 1.8, 1.6, R['red'], glow=.7)


def giant(mood):
    c = Canvas(208, 176)
    x = 104
    lean = {'laugh': -4, 'smug': 3, 'angry': 5, 'shock': -7}.get(mood, 0)
    # cloak and shoulders
    c.poly([(8, 176), (16, 116), (46, 92), (162, 92), (192, 116), (200, 176)], R['violet'], bevel=16)
    for s in (-1, 1):
        c.poly([(x + s * 40, 92), (x + s * 92, 112), (x + s * 98, 176), (x + s * 58, 176)], R['purple'], bevel=10, lift=-.05)
        for k in range(3):
            c.poly([(x + s * (70 + k * 9), 100 + k * 6), (x + s * (82 + k * 9), 92 + k * 8), (x + s * (80 + k * 8), 112 + k * 7)], R['iron'], bevel=3)
        # collar
        c.poly([(x + s * 24, 104), (x + s * 78, 44), (x + s * 74, 104), (x + s * 40, 126)], R['crimson'], bevel=9)
        c.cap(x + s * 78, 44, x + s * 74, 104, 1.6, 1.6, R['gold'])
    c.poly([(74, 110), (134, 110), (126, 176), (82, 176)], R['black'], bevel=8)
    for k in range(4):
        c.cap(84 + k * 2, 126 + k * 14, 124 - k * 2, 126 + k * 14, 1.6, 1.6, R['gold'])
    c.poly([(x, 128), (x + 11, 138), (x, 150), (x - 11, 138)], R['gold'], bevel=3)
    c.poly([(x, 132), (x + 6, 138), (x, 145), (x - 6, 138)], R['ice'], bevel=2, glow=.6)
    # hood
    y = lean
    c.poly([(62, 112 + y), (54, 76 + y), (62, 46 + y), (84, 28 + y), (124, 28 + y), (146, 46 + y), (154, 76 + y), (146, 112 + y), (104, 128 + y)], R['crimson'], bevel=15)
    c.poly([(76, 102 + y), (70, 76 + y), (78, 54 + y), (104, 44 + y), (130, 54 + y), (138, 76 + y), (132, 102 + y), (104, 118 + y)], R['black'], bevel=8, flat=0)
    for s in (-1, 1):
        c.cap(x + s * 40, 50 + y, x + s * 62, 42 + y, 10, 8, R['bone'])
        c.cap(x + s * 62, 42 + y, x + s * 66, 22 + y, 8, 5, R['bone'])
        c.cap(x + s * 66, 22 + y, x + s * 58, 6 + y, 5, 1.4, R['bone'])
        for k in range(3):
            c.cap(x + s * (46 + k * 7), 41 + y - k, x + s * (47 + k * 7), 54 + y - k * 3, .9, .9, R['fur'])
    c.poly([(68, 52 + y), (64, 22 + y), (80, 36 + y), (90, 12 + y), (104, 32 + y), (118, 12 + y), (128, 36 + y), (144, 22 + y), (140, 52 + y), (104, 62 + y)], R['gold'], bevel=6)
    c.ell(x, 44 + y, 6, 7, R['red'], glow=.9)
    for s in (-1, 1):
        c.ell(x + s * 22, 45 + y, 3.4, 4, R['ice'], glow=.6)
        c.ell(x + s * (14 if s > 0 else 14), 13 + y, 2.6, 2.6, R['gold'])
    hot, mid, red = ('fff0a0', 1.0), ('ff9a1f', 1.0), ('e0480f', .95)
    ey = 74 + y
    if mood == 'neutral':
        for s in (-1, 1):
            ex = x + s * 17
            c.poly([(ex - 9, ey - 2), (ex + 9, ey - 2), (ex + 7, ey + 5), (ex - 7, ey + 5)], R['fire'], bevel=2, glow=1)
            c.px(ex - 2, ey - 1, 'ffffff', 1.0, 4, 4)
        c.px(88, 100 + y, *mid, 32, 3)
        c.px(118, 97 + y, *mid, 5, 3)
    elif mood == 'laugh':
        for s in (-1, 1):
            ex = x + s * 17
            for t in range(3):
                c.line(ex - 9, ey + 6 + t, ex, ey - 2 + t, *(hot if t == 1 else mid))
                c.line(ex, ey - 2 + t, ex + 9, ey + 6 + t, *(hot if t == 1 else mid))
        c.poly([(82, 90 + y), (126, 90 + y), (118, 110 + y), (104, 115 + y), (90, 110 + y)], R['fire'], bevel=5, glow=1)
        for i in range(6):
            c.poly([(85 + i * 7, 90 + y), (91 + i * 7, 90 + y), (88 + i * 7, 98 + y)], R['black'], flat=0, bevel=1)
        for i in range(3):
            c.poly([(94 + i * 8, 112 + y), (100 + i * 8, 112 + y), (97 + i * 8, 104 + y)], R['black'], flat=0, bevel=1)
    elif mood == 'angry':
        for s in (-1, 1):
            ex = x + s * 17
            c.poly([(ex - s * 11, ey + 4), (ex + s * 11, ey - 7), (ex + s * 9, ey + 6), (ex - s * 5, ey + 8)], R['fire'], bevel=2, glow=1)
            c.ell(ex, ey + 2, 2.4, 2.4, R['white'], glow=1)
        c.poly([(82, 111 + y), (90, 94 + y), (118, 94 + y), (126, 111 + y)], R['fire'], bevel=4, glow=1)
        for i in range(5):
            c.px(89 + i * 7, 97 + y, '09080f', None, 3, 12)
    elif mood == 'shock':
        for s in (-1, 1):
            c.ell(x + s * 17, ey + 2, 11, 12, R['blond'], glow=1)
            c.ell(x + s * 17, ey + 3, 3, 4, R['black'], flat=0)
        c.ell(x, 104 + y, 8, 10, R['fire'], glow=1)
        c.ell(x, 104 + y, 4.6, 6.6, R['black'], flat=0)
    else:
        for s in (-1, 1):
            ex = x + s * 17
            c.poly([(ex - 9, ey + 1), (ex + 9, ey + 1), (ex + 6, ey + 6), (ex - 6, ey + 6)], R['fire'], bevel=2, glow=1)
            c.px(ex + 2, ey + 2, 'ffffff', 1.0, 4, 3)
            c.px(ex - 9, ey - 1 - (3 if s > 0 else 0), *red, 18, 2)
        for i in range(30):
            c.px(90 + i, 102 + y - max(0, i - 14) // 2, *mid, 2, 3)
    # sleeves and hands on top of the screen
    for s in (-1, 1):
        c.poly([(x + s * 100, 176), (x + s * 84, 120), (x + s * 56, 130), (x + s * 50, 152), (x + s * 78, 158), (x + s * 84, 176)], R['violet'], bevel=8, lift=.04)
        c.cap(x + s * 51, 150, x + s * 79, 157, 2.4, 2.4, R['gold'])
        claw(c, x + s * 60, 156, s)
    c.rim()
    c.outline()
    return c


def hand(open_):
    """Reaching in from above with something between two claws."""
    c = Canvas(72, 112)
    c.poly([(8, 0), (64, 0), (58, 44), (14, 44)], R['violet'], bevel=9)
    c.poly([(10, 36), (62, 36), (64, 48), (8, 48)], R['crimson'], bevel=4)
    c.cap(9, 47, 63, 47, 2, 2, R['gold'])
    c.poly([(20, 48), (52, 48), (56, 66), (48, 78), (24, 78), (16, 66)], R['stone'], bevel=8)
    out = 7 if open_ else 0
    for dx, ex, long in ((-16, -12 - out * 1.4, 26), (16, 12 + out * 1.4, 26)):
        c.cap(36 + dx, 68, 36 + ex * 1.15, 68 + long * .55, 5, 4.4, R['stone'])
        c.cap(36 + ex * 1.15, 68 + long * .55, 36 + ex * .5, 68 + long, 4.4, 3.2, R['stone'])
        c.poly([(36 + ex * .5 - 3, 66 + long), (36 + ex * .5 + 3, 66 + long), (36 + ex * .22, 78 + long)], R['bone'], bevel=1.6)
    for dx in (-7, 3):
        c.cap(36 + dx + 2, 70, 36 + dx * 1.3 + 2, 84 + (4 if open_ else 0), 4.6, 3.8, R['stone'])
        c.poly([(36 + dx * 1.3 - 1, 84 + (4 if open_ else 0)), (36 + dx * 1.3 + 5, 84 + (4 if open_ else 0)), (36 + dx * 1.3 + 2, 95 + (3 if open_ else 0))], R['bone'], bevel=1.6)
    c.ell(29, 72, 4, 3, R['gold'])
    c.ell(29, 71, 2.2, 2, R['red'], glow=.8)
    c.rim()
    c.outline()
    return c


def screen():
    """The side of his screen that faces the players."""
    w, h = 256, 72
    ys, xs = np.mgrid[0:h, 0:w]
    rng = np.random.default_rng(9)
    top, low = np.array(rgb('14102e'), float), np.array(rgb('8a2f4e'), float)
    steps = np.floor(ys / h * 9)[..., None] / 9
    col = top + (low - top) * steps ** 1.5
    for i in range(60):
        x, y = rng.integers(4, w - 4), rng.integers(4, 36)
        col[y, x] = rgb('fff0c0') if i % 3 else rgb('a8a4d0')
    moon = np.hypot(xs - 128, ys - 25)
    col[moon < 16] = rgb('ffe7b0')
    col[(moon < 16) & (np.hypot(xs - 134, ys - 21) > 14)] = rgb('e0a860')
    def ridge(base, rough, seed, colour):
        r = np.random.default_rng(seed)
        line = base + np.interp(np.arange(w), np.arange(0, w + 12, 12), r.uniform(-rough, rough, len(np.arange(0, w + 12, 12))))
        col[ys > line[None, :]] = rgb(colour)
    ridge(48, 9, 1, '3a1d44')
    ridge(57, 6, 5, '22122e')
    c = Canvas(w, h)
    dark = '0f0818'
    # his castle, with the lights on
    for x, y, ww in ((112, 34, 8), (122, 26, 12), (136, 38, 9), (104, 44, 44)):
        c.px(x, y, dark, None, ww, 72 - y)
        for k in range(0, ww, 4):
            c.px(x + k, y - 2, dark, None, 2, 2)
    for x, y in ((115, 40), (127, 32), (127, 42), (139, 44), (110, 52), (120, 54), (134, 52)):
        c.px(x, y, 'ffc233', None, 2, 3)
    # a dragon that oversells Brenda
    c.poly([(48, 30), (60, 16), (66, 26), (78, 20), (72, 34), (60, 38)], R['black'], flat=0, bevel=1)
    c.poly([(60, 34), (86, 30), (94, 24), (98, 28), (92, 34), (76, 42), (58, 46), (40, 58), (52, 42)], R['black'], flat=0, bevel=1)
    c.px(93, 27, 'ff5030', None, 2, 1)
    c.poly([(98, 29), (112, 28), (106, 33)], R['fire'], flat=2, bevel=1)
    # four idiots on a hill
    for i, (x, tall) in enumerate(((196, 9), (203, 7), (210, 9), (217, 11))):
        c.px(x, 58 - tall, dark, None, 4, tall + 14)
        c.px(x + 1, 55 - tall, dark, None, 3, 3)
    c.line(195, 50, 191, 42, dark)
    c.line(222, 57, 222, 42, dark)
    c.px(221, 41, '6cb8ff', None, 3, 3)
    col[c.a] = c.col[c.a]
    edge = np.minimum(np.minimum(xs, w - 1 - xs), np.minimum(ys, h - 1 - ys))
    col[edge < 3] = rgb('3a1d10')
    col[edge == 3] = rgb('f5c542')
    for x in (64, 192):
        col[:, x - 1:x + 1] *= .45
    from PIL import Image
    return Image.fromarray(np.dstack([np.clip(col, 0, 255), np.full((h, w), 255.0)]).astype(np.uint8), 'RGBA')


def globe():
    from tiles import noise
    land = np.kron(noise(700, 2.6), np.ones((1, 2)))
    col = np.where((land > .56)[..., None], np.array(rgb('6a9a4a'), float), np.array(rgb('3a6ea0'), float))
    col[(land > .56) & (land < .61)] = rgb('d9c080')
    col[::8] *= .82
    from PIL import Image
    return Image.fromarray(np.dstack([col, np.full(land.shape, 255.0)]).astype(np.uint8), 'RGBA')


def main(out):
    from PIL import Image
    def strip(name, frames):
        for suffix, i in (('', 0), ('_n', 1)):
            ims = [f.images()[i] for f in frames]
            sheet = Image.new(ims[0].mode, (sum(i.width for i in ims), ims[0].height))
            x = 0
            for im in ims:
                sheet.paste(im, (x, 0))
                x += im.width
            sheet.save(f'{out}/{name}{suffix}.png')
    os.makedirs(out, exist_ok=True)
    strip('giant', [giant(m) for m in MOODS])
    strip('hand', [hand(False), hand(True)])
    screen().save(f'{out}/screen.png')
    globe().save(f'{out}/globe.png')


if __name__ == '__main__':
    main(sys.argv[1])
