"""Dungeon textures: 32 pixels per tile, each with a normal map built from a height field."""
import os
import sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from pixel import Canvas, R, rgb

N = 32


def noise(seed, sigma, w=N, h=N):
    g = np.random.default_rng(seed).normal(size=(h, w))
    n = gaussian_filter(g, sigma, mode='wrap')
    return (n - n.min()) / (n.max() - n.min())


def paint(height, colours, tint=None, seed=0, grain=0.12):
    """Shade a height field like the sprites: light from the top left, snapped to a ramp."""
    gx = np.roll(height, -1, 1) - np.roll(height, 1, 1)
    gy = np.roll(height, -1, 0) - np.roll(height, 1, 0)
    n = np.stack([-gx, -gy, np.ones_like(height) * 1.4], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    shade = 0.46 + 0.5 * (-0.5 * n[..., 0] - 0.65 * n[..., 1]) + (height - height.mean()) * 0.10
    shade += (noise(seed + 99, 0.7, height.shape[1], height.shape[0]) - 0.5) * grain * 2
    idx = np.digitize(shade, [0.22, 0.38, 0.56, 0.78])
    col = colours[idx]
    if tint is not None:
        mask, other = tint
        col = np.where(mask[..., None], other[idx], col)
    nm = np.stack([n[..., 0] * 0.5 + 0.5, -n[..., 1] * 0.5 + 0.5, n[..., 2] * 0.5 + 0.5], -1)
    return col, nm


def save(out, name, col, nm=None, alpha=None):
    h, w = col.shape[:2]
    img = np.zeros((h, w, 4), np.uint8)
    img[..., :3] = np.clip(col, 0, 255)
    img[..., 3] = 255 if alpha is None else np.where(alpha, 255, 0)
    Image.fromarray(img).save(f'{out}/{name}.png')
    if nm is not None:
        Image.fromarray((np.clip(nm, 0, 1) * 255).astype(np.uint8)).save(f'{out}/{name}_n.png')


def slabs(rects, w=N, h=N, seed=0, rough=1.2, gap=1):
    """Bevelled stones with grout between them. Rects wrap around the edges."""
    out = np.zeros((h, w))
    ys, xs = np.mgrid[0:h, 0:w]
    rng = np.random.default_rng(seed)
    for (x, y, rw, rh) in rects:
        u, v = (xs - x) % w, (ys - y) % h
        inside = (u >= gap) & (u < rw) & (v >= gap) & (v < rh)
        d = np.minimum(np.minimum(u - gap + 1, rw - u), np.minimum(v - gap + 1, rh - v))
        corner = (np.minimum(u - gap, rw - 1 - u) + np.minimum(v - gap, rh - 1 - v)) < 1
        lift = np.minimum(d, 2) * 0.9 + rng.uniform(0, 0.6)
        out = np.where(inside & ~corner, lift, out)
    return out + (out > 0) * noise(seed + 5, 1.6, w, h) * rough


def crack(height, seed, steps=26):
    rng = np.random.default_rng(seed)
    x, y = rng.integers(6, 26), rng.integers(4, 10)
    for i in range(steps):
        height[y % N, x % N] -= 1.6
        x += rng.integers(-1, 2)
        y += rng.integers(0, 2)
    return height


# --- Places. Each has four floors, two walls and a wall top. ------------------------------

def grid():
    ys, xs = np.mgrid[0:N, 0:N]
    return xs, ys


def cellar(out):
    warm = np.array([1.06, 1.0, 0.92])
    layouts = [
        [(0, 0, 18, 15), (18, 0, 14, 11), (0, 15, 12, 17), (12, 15, 20, 17), (18, 11, 14, 4)],
        [(0, 0, 32, 16), (0, 16, 15, 16), (15, 16, 17, 16)],
        [(0, 0, 14, 20), (14, 0, 18, 13), (14, 13, 18, 19), (0, 20, 14, 12)],
        [(0, 0, 32, 32)],
    ]
    for i, rects in enumerate(layouts):
        h = slabs(rects, seed=i * 7 + 1, rough=0.9)
        if i == 3:
            h = crack(crack(h, 4), 9, 18)
        moss = (noise(i + 40, 2.2) > 0.84) & (h < 1.5)
        col, nm = paint(h, R['stone'], (moss, R['moss']), seed=i, grain=0.05)
        save(out, f'cellar_floor{i}', col * warm, nm)
    xs, ys = grid()
    for i in range(2):
        rects = [(0, 0, 13, 9), (13, 0, 19, 9), (0, 9, 20, 8), (20, 9, 12, 8), (0, 17, 9, 8), (9, 17, 23, 8), (0, 25, 16, 7), (16, 25, 16, 7)]
        if i:
            rects = [((x + 7) % N, y, w, h) for x, y, w, h in rects]
        h = slabs(rects, seed=20 + i, rough=1.2)
        beam = (ys < 5) | ((xs < 5) if i else np.zeros((N, N), bool))
        h = np.where(beam, 3.6 + planks(6, i == 1, 6) * 0.4, h)
        col, nm = paint(h, R['stone'], (beam, R['wood']), seed=30 + i, grain=0.05)
        save(out, f'cellar_wall{i}', col * warm, nm)
    col, nm = paint(planks(77, count=3), R['wood'], seed=78, grain=0.05)
    save(out, 'cellar_top', col * 0.62, nm)


def sewer(out):
    wet = np.array([0.82, 1.02, 0.96])
    for i in range(4):
        rects = []
        for row in range(4):
            off = 8 if (row + i) % 2 else 0
            rects += [(off + 16 * k, row * 8, 16, 8) for k in range(2)]
        h = slabs(rects, seed=100 + i, rough=0.7)
        damp = noise(i + 140, 3.0)
        col, nm = paint(h, R['stone'], (damp > (0.86 if i != 2 else 0.74), R['moss']), seed=i + 100, grain=0.04)
        col = col * wet * np.where(damp[..., None] < 0.35, 0.74, 1.0)
        if i == 3:
            # a drain with a mind of its own
            xs, ys = grid()
            r = np.hypot(xs - 15.5, ys - 15.5)
            col = np.where((r < 11)[..., None], np.array(rgb('34323f')), col)
            slot = (r < 9) & (xs % 4 < 2)
            col = np.where(slot[..., None], np.array(rgb('06080c')), col)
            col = np.where(((r > 9.5) & (r < 11) & (ys < 14))[..., None], np.array(rgb('7f7e88')), col)
        save(out, f'sewer_floor{i}', col, nm)
    xs, ys = grid()
    for i in range(2):
        rects = []
        for row in range(6):
            off = 6 if row % 2 else 0
            rects += [(off + 11 * k, row * 5 + 2, 10, 5) for k in range(3)]
        h = slabs(rects, seed=120 + i, rough=0.8)
        pipe = (ys > 8) & (ys < 15)
        bulge = np.sqrt(np.clip(9 - (ys - 11.5) ** 2, 0, None))
        h = np.where(pipe, 2 + bulge * 1.5, h)
        clamp = pipe & (np.abs(xs - (8 + i * 16)) < 2)
        h = np.where(clamp, h + 1.2, h)
        slime = np.zeros((N, N), bool)
        rng = np.random.default_rng(130 + i)
        for k in range(5):
            x, long = rng.integers(0, 32), rng.integers(6, 17)
            slime |= (np.abs((xs - x + 16) % 32 - 16) < 2) & (ys >= 14) & (ys < 14 + long)
        col, nm = paint(h, R['stone'], (slime, R['slime']), seed=126 + i, grain=0.04)
        metal, _ = paint(h, R['ginger'] if i else R['iron'], seed=127, grain=0.05)
        col = np.where(pipe[..., None], metal, col * wet)
        save(out, f'sewer_wall{i}', col, nm)
    h = slabs([(0, 0, 16, 16), (16, 0, 16, 16), (8, 16, 16, 16), (24, 16, 16, 16)], seed=133, rough=0.6)
    col, nm = paint(h, R['stone'], seed=134, grain=0.04)
    save(out, 'sewer_top', col * wet * 0.5, nm)


SKULL = ['..#####..', '.#######.', '.#..#..#.', '.#..#..#.', '.#######.', '..##.##..', '..#.#.#..']


def crypt(out):
    cold = np.array([0.98, 0.95, 1.1])
    xs, ys = grid()
    for i in range(4):
        h = slabs([(0, 0, 32, 32)] if i != 1 else [(0, 0, 16, 32), (16, 0, 16, 32)], seed=200 + i, rough=0.5)
        edge = np.minimum(np.minimum(xs, 31 - xs), np.minimum(ys, 31 - ys))
        if i in (0, 2):
            h = np.where(edge == 4, h - 1.6, h)
        if i == 2:
            for j, row in enumerate(SKULL):
                for k, ch in enumerate(row):
                    if ch == '#':
                        h[12 + j, 11 + k] += 1.8
        if i == 3:
            h = crack(crack(crack(h, 12), 19, 22), 3, 14)
        col, nm = paint(h, R['stone'], seed=200 + i, grain=0.04)
        save(out, f'crypt_floor{i}', col * cold * 1.12, nm)
    for i in range(2):
        h = slabs([(0, 0, 32, 7), (0, 25, 32, 7), (0, 7, 5, 18), (27, 7, 5, 18)], seed=220 + i, rough=0.6)
        niche = (xs >= 5) & (xs < 27) & (ys >= 7) & (ys < 25)
        arch = niche & ~(((ys < 13) & (np.hypot(xs - 15.5, (ys - 14) * 1.5) > 11)))
        h = np.where(niche & ~arch, 2.4, np.where(arch, 0.0, h))
        col, nm = paint(h, R['stone'], seed=222, grain=0.04)
        col *= cold
        col[arch] = np.array(rgb('0d0b16'))
        c = Canvas(N)
        if i == 0:
            for x, y in ((10, 20), (16, 21), (22, 20), (13, 15), (19, 15)):
                c.ell(x, y, 3.2, 3.0, R['bone'], lift=-0.12)
                c.px(x - 2, y, '09080f', None, 1, 2)
                c.px(x + 1, y, '09080f', None, 1, 2)
                c.px(x - 1, y + 2, '86756f', None, 2, 1)
        else:
            c.ell(16, 20, 4.4, 5, R['violet'])
            c.ell(16, 14.4, 2.6, 1.4, R['gold'])
            c.cap(8, 23, 8, 18, 1.2, 1.2, R['bone'])
            c.px(8, 15, 'ffc233', None, 1, 2)
            c.cap(24, 23, 24, 19, 1.2, 1.2, R['bone'])
            c.px(24, 16, 'ffc233', None, 1, 2)
        col[c.a] = c.col[c.a]
        save(out, f'crypt_wall{i}', col, nm)
    h = slabs([(0, 0, 32, 32)], seed=233, rough=0.5)
    col, nm = paint(h, R['stone'], seed=234, grain=0.04)
    save(out, 'crypt_top', col * cold * 0.5, nm)


def forge(out):
    xs, ys = grid()
    for i in range(4):
        rng = np.random.default_rng(300 + i)
        pts = rng.uniform(0, 32, (7, 2))
        d = np.stack([np.hypot((xs - x + 16) % 32 - 16, (ys - y + 16) % 32 - 16) for x, y in pts])
        order = np.sort(d, 0)
        gap = order[1] - order[0]
        h = np.minimum(gap, 3) * 0.8 + noise(310 + i, 1.8) * 0.8
        col, nm = paint(h, R['black'], seed=300 + i, grain=0.05)
        col = col * np.array([1.35, 1.2, 1.25]) + 8
        hot = (gap < 1.0) & (noise(320 + i, 4.0) > (0.9 if i != 2 else 0.8))
        glow = (gap < 0.5) & hot
        col[hot] = rgb('d23a0c')
        col[glow] = rgb('ffc233')
        if i == 3:
            grate = (np.abs(xs - 15.5) < 11) & (np.abs(ys - 15.5) < 11)
            bars = grate & ((xs % 5 < 2) | (ys % 11 < 2))
            col[grate] = rgb('d23a0c')
            col[grate & (noise(5, 2) > 0.5)] = rgb('ff7a14')
            col[bars] = rgb('2d3148')
            col[bars & (xs % 5 == 0)] = rgb('4a5170')
        save(out, f'forge_floor{i}', col, nm)
    for i in range(2):
        rects = [(0, 0, 32, 11), (0, 11, 16, 12), (16, 11, 16, 12), (0, 23, 32, 9)] if i else [(0, 0, 16, 11), (16, 0, 16, 11), (0, 11, 32, 12), (8, 23, 16, 9), (24, 23, 16, 9)]
        h = slabs(rects, seed=330 + i, rough=0.9)
        band = (ys > 20) & (ys < 26)
        h = np.where(band, 3.4, h)
        col, nm = paint(h, R['black'], (band, R['iron']), seed=331 + i, grain=0.05)
        col = np.where(band[..., None], col, col * np.array([1.4, 1.2, 1.25]) + 6)
        for x in (4, 12, 20, 28):
            col[22:24, x:x + 2] = rgb('b5b4ba')
        if i:
            slit = (np.abs(ys - 6) < 2) & (np.abs(xs - 15.5) < 8) & (xs % 4 < 3)
            col[slit] = rgb('ff7a14')
        save(out, f'forge_wall{i}', col, nm)
    h = slabs([(0, 0, 32, 32)], seed=340, rough=0.6)
    col, nm = paint(h, R['iron'], seed=341, grain=0.04)
    save(out, 'forge_top', col * 0.42, nm)


def library(out):
    xs, ys = grid()
    for i in range(4):
        # parquet: blocks of four slats, turned a quarter each time
        turned = ((xs // 16 + ys // 16 + i) % 2) == 1
        along, across = np.where(turned, ys, xs) % 16, np.where(turned, xs, ys) % 16
        edge = np.minimum(np.minimum(along, 15 - along), np.minimum(across % 4, 3 - across % 4))
        h = np.minimum(edge, 1) * 0.7 + 1.0
        slat = xs // 16 * 4 + ys // 16 * 8 + across // 4
        shade = np.random.default_rng(400 + i).uniform(0, 1, 16)[slat % 16]
        h += noise(410 + i, (0.5)) * 0.4
        col, nm = paint(h, R['wood'], seed=400 + i, grain=0.04)
        col = col * (0.7 + shade[..., None] * 0.16)
        if i == 3:
            ink = noise(431, 2.2) > 0.8
            col[ink] = col[ink] * 0.35 + np.array([10, 10, 30])
        save(out, f'library_floor{i}', col, nm)
    for i in range(2):
        panel = (ys > 12) & (ys < 29)
        inner = panel & (np.abs((xs % 16) - 7.5) < 5) & (ys > 15) & (ys < 26)
        rail = ((ys >= 9) & (ys <= 12)) | (ys >= 29)
        h = np.where(inner, 1.4, np.where(panel, 2.6, np.where(rail, 3.8, 1.0)))
        h = h + planks(440 + i, True, 4) * 0.12
        paper = ys < 9
        col, nm = paint(h, R['wood'], (paper, R['crimson'] if i == 0 else R['teal']), seed=441, grain=0.05)
        col[paper & (((xs + ys) % 8 == 0) | ((xs - ys) % 8 == 0))] = rgb('8f4d16')
        save(out, f'library_wall{i}', np.where(paper[..., None], col * 0.8, col * 0.86), nm)
    col, nm = paint(planks(450, count=2), R['leather'], seed=451, grain=0.05)
    save(out, 'library_top', col * 0.6, nm)


def paper(out):
    """The last floor is drawn on graph paper, with walls made from the box it came in."""
    xs, ys = grid()
    cream, line, bold = np.array(rgb('efe6cf'), float), np.array(rgb('b5cbd6'), float), np.array(rgb('86a9c2'), float)
    for i in range(4):
        fibre = noise(500 + i, 0.8)[..., None]
        col = np.ones((N, N, 3)) * cream * (0.95 + fibre * 0.07)
        col[(xs % 8 == 0) | (ys % 8 == 0)] = line
        col[(xs == 0) | (ys == 0)] = bold
        c = Canvas(N)
        ink = '5f6b8a'
        if i == 1:
            for k in range(3):
                c.line(6 + k * 3, 24, 14 + k * 3, 9, ink)
            c.line(5, 26, 26, 24, ink)
        elif i == 2:
            c.line(9, 9, 23, 23, 'b8303a')
            c.line(23, 9, 9, 23, 'b8303a')
        elif i == 3:
            for t in range(40):
                a = t / 40 * 2 * np.pi
                c.px(16 + np.cos(a) * 9, 16 + np.sin(a) * 8, 'a98c6a')
                if t % 3:
                    c.px(16 + np.cos(a) * 8, 16 + np.sin(a) * 7.2, 'c9b088')
        col[c.a] = c.col[c.a]
        h = noise(510 + i, 3) * 0.5
        _, nm = paint(h, R['stone'], seed=1)
        save(out, f'paper_floor{i}', col, nm)
    for i in range(2):
        flute = (np.sin(xs / 32 * 2 * np.pi * 8) * 0.5 + 0.5)
        base = np.array(rgb('c29a66'), float) * (0.8 + 0.2 * flute[..., None]) * (0.94 + noise(520 + i, 1.0)[..., None] * 0.1)
        edge = (ys < 2) | (ys > 29)
        base[edge] *= 0.72
        tape = (np.abs(ys - 16 - (xs - 16) * (0.2 if i else -0.12)) < 4)
        if i:
            base[tape] = base[tape] * 0.35 + np.array(rgb('e8dcb0')) * 0.62
        else:
            c = Canvas(N)
            for x0 in (6, 18):
                c.line(x0, 11, x0 + 6, 11, '7a4a2e')
                c.line(x0, 11, x0, 21, '7a4a2e')
                c.line(x0 + 6, 11, x0 + 6, 21, '7a4a2e')
                c.line(x0, 21, x0 + 6, 21, '7a4a2e')
                c.line(x0 + 3, 13, x0 + 3, 19, '7a4a2e')
                c.line(x0 + 1, 15, x0 + 3, 13, '7a4a2e')
                c.line(x0 + 5, 15, x0 + 3, 13, '7a4a2e')
            base[c.a] = c.col[c.a]
        _, nm = paint(flute * 1.2, R['stone'], seed=2)
        save(out, f'paper_wall{i}', base, nm)
    wave = np.abs(((xs / 32 * 8) % 1) * 2 - 1)
    col = np.array(rgb('d9b27c'), float) * (0.62 + 0.38 * wave[..., None])
    col[(ys < 4) | (ys > 27)] = rgb('e2bf8b')
    _, nm = paint(wave * 2, R['stone'], seed=3)
    save(out, 'paper_top', col * 0.85, nm)


def places(out):
    for build in (cellar, sewer, crypt, forge, library, paper):
        build(out)
    # A wall that isn't quite a wall.
    c = Canvas(N)
    for a, b in (((15, 2), (12, 9)), ((12, 9), (17, 15)), ((17, 15), (13, 22)), ((13, 22), (16, 30)), ((12, 9), (6, 12)), ((17, 15), (25, 18)), ((13, 22), (7, 26))):
        c.line(*a, *b, '08070c')
        c.line(a[0] + 1, a[1], b[0] + 1, b[1], '3a3648')
    c.images()[0].save(f'{out}/loose.png')


def planks(seed, vertical=False, count=4, w=N, h=N, colours=R['wood']):
    size = h // count
    ys, xs = np.mgrid[0:h, 0:w]
    if vertical:
        size = w // count
        xs, ys = ys, xs
    v = ys % size
    height = np.minimum(np.minimum(v, size - 1 - v), 1.5) * 1.0
    g = np.random.default_rng(seed).normal(size=(h, w))
    grain = gaussian_filter(g, (0.4, 4) if not vertical else (4, 0.4), mode='wrap')
    grain = (grain - grain.min()) / (grain.max() - grain.min())
    height = height + grain * 1.2
    return height


def table(out, size=256, boards=4):
    """The kitchen table everything stands on: long boards with rings, knots and joints."""
    tall = size // boards
    ys, xs = np.mgrid[0:size, 0:size].astype(float)
    rng = np.random.default_rng(61)
    col = np.zeros((size, size, 3))
    height = np.zeros((size, size))
    # Dark, low in contrast and slightly red, so nothing on it has to fight for attention.
    steps = np.array([rgb(c) for c in ('2a1614', '3a201a', '482a20', '553326', '633d2c')], float)
    for b in range(boards):
        row = (ys // tall) == b
        v = ys - b * tall
        joint = int(rng.integers(30, size - 30))
        u = (xs - joint) % size
        warp = noise(70 + b, (5, 34), size, size) * 26 + noise(80 + b, (2, 60), size, size) * 10
        bend = v + warp
        for _ in range(2):
            kx, ky, r = rng.uniform(30, size - 30), rng.uniform(16, tall - 16), rng.uniform(5, 8)
            dx, dy = (u - kx) / 2.4, v - ky
            near = np.sqrt(dx * dx + dy * dy)
            bend = bend + np.sign(dy) * 9 * np.exp(-(near / r) ** 2)
            knot = near < r * 0.45
            height = np.where(row & knot, -0.8, height)
        rings = 0.5 + 0.5 * np.sin(bend * 0.75)
        fibre = noise(90 + b, (0.5, 7), size, size)
        shade = 1.5 + rng.uniform(-0.5, 0.5) + rings * 1.1 + fibre * 1.5
        shade = np.where(height < -0.5, shade - 1.4, shade)
        lip = np.minimum(np.minimum(v, tall - 1 - v), np.minimum(u, size - 1 - u))
        shade = np.where(lip < 1, -1, np.where(lip < 2, shade + 0.8, shade))
        height = np.where(row, height + rings * 0.35 + fibre * 0.5 + np.minimum(lip, 2) * 0.9, height)
        idx = np.clip(np.round(shade), 0, 4).astype(int)
        board = np.where((lip < 1)[..., None], np.array(rgb('120a0c'), float), steps[idx])
        col = np.where(row[..., None], board, col)
    _, nm = paint(height, R['wood'], seed=62)
    save(out, 'table', col, nm)


def props(out):
    table(out)
    col, nm = paint(planks(1), R['wood'], seed=1)
    save(out, 'planks', col, nm)
    # crate: planks in a frame with a cross beam
    h = planks(2)
    ys, xs = np.mgrid[0:N, 0:N]
    frame = (xs < 5) | (xs > 26) | (ys < 5) | (ys > 26)
    beam = np.abs(xs - ys) < 3
    h = np.where(beam, 3.4, h)
    h = np.where(frame, 4.2 + noise(3, 1.4) * 0.6, h)
    edge = ((xs == 4) | (xs == 27) | (ys == 4) | (ys == 27)) & ~((xs < 4) | (xs > 27) | (ys < 4) | (ys > 27))
    h = np.where(edge, 2.4, h)
    col, nm = paint(h, R['wood'], seed=2)
    for x, y in ((2, 2), (29, 2), (2, 29), (29, 29)):
        col[y, x] = rgb('b5b4ba')
    save(out, 'crate', col, nm)
    # barrels wrap 32 pixels around a quarter turn
    for name, colours, bands in (('barrel', R['wood'], R['iron']), ('keg', R['red'], R['iron'])):
        h = planks(4, True, 4)
        ring = ((ys >= 4) & (ys < 8)) | ((ys >= 24) & (ys < 28))
        h = np.where(ring, 3.6, h)
        col, nm = paint(h, colours, (ring, bands), seed=4)
        if name == 'keg':
            skull = ['..wwwww..', '.wwwwwww.', '.w..w..w.', '.w..w..w.', '.wwwwwww.', '..ww.ww..', '..w.w.w..']
            for j, row in enumerate(skull):
                for i, ch in enumerate(row):
                    if ch == 'w':
                        col[12 + j, 12 + i] = rgb('fff2e0')
        save(out, name, col, nm)
    h = planks(5, True, 5)
    r = np.hypot(xs - 15.5, ys - 15.5)
    h = np.where(r > 13, 4.0, h)
    for name, colours in (('barrel_top', R['wood']), ('keg_top', R['red'])):
        col, nm = paint(h, colours, (r > 13, R['iron']), seed=5)
        save(out, name, col, nm, alpha=r < 15.8)
    # bookcase front, 32 wide by 48 tall
    c = Canvas(32, 48)
    c.poly([(0, 0), (32, 0), (32, 48), (0, 48)], R['wood'], bevel=2)
    rng = np.random.default_rng(8)
    keys = ['red', 'blue', 'green', 'purple', 'gold', 'teal', 'leather', 'crimson']
    for shelf in range(4):
        y = 3 + shelf * 11
        c.poly([(3, y), (29, y), (29, y + 9), (3, y + 9)], R['black'], bevel=1, flat=0)
        x = 3.0
        while x < 27:
            w = float(rng.integers(2, 5))
            tall = float(rng.integers(5, 9))
            if rng.random() < 0.14:
                x += w
                continue
            w = min(w, 29 - x)
            k = R[keys[rng.integers(0, len(keys))]]
            c.poly([(x, y + 9 - tall), (x + w, y + 9 - tall), (x + w, y + 9), (x, y + 9)], k, bevel=1)
            if w >= 3:
                c.px(x + 1, y + 11 - tall, 'f5c542')
            x += w
    c.ell(24, 21, 2.6, 2.4, R['bone'])
    a, n = c.images()
    a.save(f'{out}/bookcase.png')
    # tomb lid, 32 by 48
    c = Canvas(32, 48)
    c.poly([(0, 0), (32, 0), (32, 48), (0, 48)], R['stone'], bevel=3)
    c.poly([(5, 6), (27, 6), (27, 43), (5, 43)], R['stone'], bevel=2, lift=-0.1)
    c.ell(16, 13, 4.4, 5, R['stone'], lift=0.1)
    c.poly([(9, 20), (23, 20), (21, 40), (11, 40)], R['stone'], bevel=3, lift=0.08)
    c.cap(16, 18, 16, 36, 1.2, 1.0, R['iron'])
    c.cap(12, 23, 20, 23, 1.0, 1.0, R['iron'])
    c.images()[0].save(f'{out}/tomb.png')
    # chest
    for name, open_ in (('chest', False),):
        c = Canvas(32, 32)
        c.poly([(0, 0), (32, 0), (32, 32), (0, 32)], R['wood'], bevel=2)
        for x in (2, 25):
            c.poly([(x, 0), (x + 5, 0), (x + 5, 32), (x, 32)], R['gold'], bevel=1.4)
        c.poly([(0, 0), (32, 0), (32, 3), (0, 3)], R['gold'], bevel=1.4)
        c.images()[0].save(f'{out}/{name}.png')
    c = Canvas(16, 16)
    c.poly([(2, 2), (14, 2), (14, 11), (8, 15), (2, 11)], R['gold'], bevel=2)
    c.px(7, 6, '240a1c', None, 2, 4)
    c.images()[0].save(f'{out}/lock.png')
    # door, one tile wide
    h = planks(9, True, 5)
    band = ((ys > 4) & (ys < 9)) | ((ys > 22) & (ys < 27))
    h = np.where(band, 4.0, h)
    col, nm = paint(h, R['wood'], (band, R['iron']), seed=9)
    for y in (6, 24):
        for x in (3, 9, 15, 21, 28):
            col[y, x] = rgb('e3edf5')
    rr = np.hypot(xs - 25, ys - 16)
    col[(rr < 3.4) & (rr > 1.8)] = rgb('f5c542')
    save(out, 'door', col, nm)
    h = slabs([(0, 0, 32, 32)], seed=88, rough=0.8)
    col, nm = paint(h, R['iron'], seed=88)
    save(out, 'metal', col, nm)
    col, nm = paint(slabs([(0, 0, 32, 32)], seed=90, rough=1.8), R['stone'], seed=90)
    save(out, 'stone', col * 1.1, nm)
    # rug for the start room and Gary's office
    c = Canvas(32, 32)
    c.poly([(0, 0), (32, 0), (32, 32), (0, 32)], R['crimson'], bevel=1)
    for i in range(0, 32, 8):
        c.poly([(i + 4, 0), (i + 8, 4), (i + 4, 8), (i, 4)], R['gold'], bevel=1.4)
        c.poly([(i + 4, 24), (i + 8, 28), (i + 4, 32), (i, 28)], R['gold'], bevel=1.4)
    c.poly([(0, 11), (32, 11), (32, 21), (0, 21)], R['purple'], bevel=1.4)
    c.images()[0].save(f'{out}/rug.png')


def decals(out):
    def put(name, c, edge=True):
        if edge:
            c.outline()
        c.images()[0].save(f'{out}/{name}.png')
    c = Canvas(32)
    c.cap(6, 20, 18, 25, 1.6, 1.6, R['bone'])
    for x, y in ((5, 18.6), (5.4, 21.6), (18.6, 23.6), (18.4, 26.6)):
        c.ell(x, y, 1.8, 1.8, R['bone'])
    c.cap(12, 26, 24, 18, 1.4, 1.4, R['bone'])
    c.ell(22, 12, 5, 4.6, R['bone'])
    c.poly([(19, 14), (25, 14), (24.5, 18), (19.5, 18)], R['bone'], bevel=1.4)
    c.px(20, 11, '09080f', None, 2, 2)
    c.px(23, 11, '09080f', None, 2, 2)
    put('bones', c)
    c = Canvas(32)
    for a, b in (((0, 0), (30, 12)), ((0, 0), (22, 22)), ((0, 0), (12, 30)), ((0, 0), (31, 2)), ((0, 0), (2, 31))):
        c.line(*a, *b, 'a3a0b8')
    for r in (8, 15, 22, 28):
        pts = [(r, r * 0.05), (r * 0.86, r * 0.34), (r * 0.66, r * 0.66), (r * 0.36, r * 0.88), (r * 0.05, r)]
        for a, b in zip(pts, pts[1:]):
            c.line(*a, *b, '7f7c96')
    put('cobweb', c, False)
    c = Canvas(32)
    for seed, (x, y) in enumerate(((16, 4), (8, 14))):
        rng = np.random.default_rng(seed + 2)
        for i in range(22):
            c.px(x, y, '1a1822')
            if i % 6 == 3:
                c.px(x + 1, y, '1a1822')
            x += rng.integers(-1, 3)
            y += rng.integers(0, 2)
    put('cracks', c, False)
    # spike trap, seen and sprung
    for name, tall in (('trap', 3), ('trap_out', 9)):
        c = Canvas(32)
        c.poly([(3, 3), (29, 3), (29, 29), (3, 29)], R['iron'], bevel=2)
        for y in (9, 17, 25):
            for x in (8, 16, 24):
                c.ell(x, y, 2.6, 2.0, R['black'], flat=0)
                c.poly([(x - 1.8, y), (x + 1.8, y), (x, y - tall)], R['steel'], bevel=1.2)
                if tall > 5:
                    c.px(x, y - tall + 1, 'e5594a', None, 1, 2)
        put(name, c)
    # tombstone left by fallen heroes
    c = Canvas(32)
    c.poly([(7, 30), (7, 12), (10, 6), (16, 4), (22, 6), (25, 12), (25, 30)], R['stone'], bevel=3)
    c.px(11, 13, '3f3d4d', None, 10, 1)
    c.px(15, 9, '3f3d4d', None, 2, 10)
    c.px(12, 22, '3f3d4d', None, 8, 1)
    c.ell(16, 30, 11, 2.4, R['moss'])
    put('grave', c)
    # a gargoyle statue
    c = Canvas(32, 48)
    s = R['stone']
    c.poly([(4, 38), (28, 38), (30, 47), (2, 47)], s, bevel=2)
    for d in (-1, 1):
        c.poly([(16 + d * 4, 18), (16 + d * 14, 6), (16 + d * 13, 22), (16 + d * 9, 28), (16 + d * 5, 26)], s, bevel=2)
        c.cap(16 + d * 4, 30, 16 + d * 6, 37, 3, 3, s)
        c.cap(16 + d * 5, 22, 16 + d * 5, 34, 2, 2, s)
        c.poly([(16 + d * 2, 8), (16 + d * 7, 1), (16 + d * 5.5, 10)], s, bevel=1.4)
    c.ell(16, 26, 6.4, 8, s)
    c.ell(16, 13, 6, 5.6, s)
    c.px(13, 12, 'ff7a14', 1.0, 2, 1)
    c.px(18, 12, 'ff7a14', 1.0, 2, 1)
    c.px(14, 16, '24222f', None, 5, 1)
    c.outline()
    a, n = c.images()
    a.save(f'{out}/statue.png')
    n.save(f'{out}/statue_n.png')
    # weapon rack
    c = Canvas(32, 48, )
    c.cap(3, 46, 3, 14, 1.6, 1.6, R['wood'])
    c.cap(29, 46, 29, 14, 1.6, 1.6, R['wood'])
    c.cap(2, 40, 30, 40, 1.6, 1.6, R['wood'])
    for i, k in enumerate(('steel', 'gold', 'iron')):
        x = 9 + i * 7
        c.cap(x, 44, x, 20, 0.9, 0.9, R['wood'])
        if i == 1:
            c.poly([(x, 10), (x + 6, 8), (x + 6, 18), (x, 16)], R['steel'], bevel=1.6)
            c.poly([(x, 10), (x - 5, 9), (x - 5, 17), (x, 16)], R['steel'], bevel=1.6)
        else:
            c.poly([(x - 2, 22), (x + 2, 22), (x + 2, 9), (x, 4), (x - 2, 9)], R[k], bevel=1.4)
    c.cap(2, 20, 30, 20, 1.6, 1.6, R['wood'])
    c.outline()
    a, n = c.images()
    a.save(f'{out}/rack.png')
    n.save(f'{out}/rack_n.png')


def furniture(out):
    def put(name, c, edge=True):
        if edge:
            c.rim()
            c.outline()
        a, n = c.images()
        a.save(f'{out}/{name}.png')
        n.save(f'{out}/{name}_n.png')

    # mushrooms that light up the sewer
    c = Canvas(32, 32)
    for x, y, s in ((10, 29, 0.8), (22, 30, 1.0), (15, 30, 1.5)):
        c.cap(x, y, x, y - 9 * s, 2.0 * s, 1.5 * s, R['bone'])
        c.poly([(x - 7 * s, y - 8 * s), (x - 5 * s, y - 12.5 * s), (x, y - 14.5 * s), (x + 5 * s, y - 12.5 * s), (x + 7 * s, y - 8 * s)], R['teal'], bevel=3, glow=0.12)
        for dx, dy in ((-3, -10), (2, -12), (4, -9.6)):
            c.px(x + dx * s, y + dy * s, 'a4f0c8', 0.9, 2, 1)
    put('mushroom', c)
    # an urn, reportedly empty
    c = Canvas(32, 32)
    c.ell(16, 21, 8, 9, R['plum'])
    c.poly([(11, 5), (21, 5), (19, 13), (13, 13)], R['plum'], bevel=2)
    c.cap(10, 5, 22, 5, 1.4, 1.4, R['gold'])
    c.cap(9, 19, 23, 19, 1.0, 1.0, R['gold'])
    c.cap(11, 29, 21, 29, 1.4, 1.4, R['gold'])
    for x in (12, 16, 20):
        c.px(x, 22, 'f5c542', None, 1, 2)
    put('urn', c)
    # a pile of petty cash
    c = Canvas(40, 32)
    c.ell(20, 27, 18, 6, R['gold'])
    c.ell(18, 21, 12, 7, R['gold'])
    c.ell(22, 16, 6, 5, R['gold'])
    rng = np.random.default_rng(3)
    for i in range(34):
        x, y = rng.uniform(4, 36), rng.uniform(14, 30)
        if c.a[int(y), int(x)]:
            c.ell(x, y, 1.9, 1.3, R['gold'], lift=0.14)
    c.poly([(10, 12), (15, 12), (15, 18), (12.5, 20), (10, 18)], R['steel'], bevel=1.4)
    c.ell(27, 20, 2.2, 2.4, R['red'])
    c.ell(14, 24, 2.0, 2.0, R['ice'])
    c.poly([(23, 6), (30, 6), (28.6, 13), (24.4, 13)], R['gold'], bevel=1.6)
    c.cap(26.5, 13, 26.5, 16, 1, 1.6, R['gold'])
    put('hoard', c)
    # a relic in a case
    c = Canvas(32, 44)
    c.poly([(5, 30), (27, 30), (29, 42), (3, 42)], R['stone'], bevel=2)
    c.poly([(8, 33), (24, 33), (25, 40), (7, 40)], R['crimson'], bevel=1.6)
    c.poly([(7, 10), (16, 3), (25, 10), (25, 30), (7, 30)], R['ice'], bevel=2, lift=-0.3, contrast=0.4)
    c.cap(6, 30, 26, 30, 1.3, 1.3, R['gold'])
    c.cap(7, 29, 7, 10, 1.0, 1.0, R['gold'])
    c.cap(25, 29, 25, 10, 1.0, 1.0, R['gold'])
    c.cap(7, 10, 16, 3, 1.0, 1.0, R['gold'])
    c.cap(25, 10, 16, 3, 1.0, 1.0, R['gold'])
    c.ell(16, 19, 4.6, 4.6, R['gold'], glow=0.6)
    c.px(13, 15, 'ffffff', 1.0, 2, 2)
    put('reliquary', c)
    c = Canvas(32, 44)
    c.poly([(5, 30), (27, 30), (29, 42), (3, 42)], R['stone'], bevel=2)
    c.poly([(8, 33), (24, 33), (25, 40), (7, 40)], R['crimson'], bevel=1.6)
    c.cap(6, 30, 26, 30, 1.3, 1.3, R['gold'])
    c.poly([(6, 29), (9, 22), (11, 29)], R['ice'], bevel=1, lift=-0.2)
    c.poly([(22, 29), (25, 20), (26, 29)], R['ice'], bevel=1, lift=-0.2)
    put('reliquary_empty', c)
    # wax seal on a chained stone
    c = Canvas(32, 48)
    c.poly([(5, 46), (7, 16), (12, 8), (20, 8), (25, 16), (27, 46)], R['dark'], bevel=3)
    c.poly([(9, 43), (10, 18), (14, 12), (18, 12), (22, 18), (23, 43)], R['stone'], bevel=1.6, lift=-0.14)
    for y in (22, 40):
        for x in range(5, 28, 4):
            c.ell(x, y + (x % 8) * 0.2, 2.2, 1.6, R['iron'])
    c.ell(16, 30, 7, 7, R['red'], glow=0.35)
    c.ell(16, 30, 4.8, 4.8, R['red'], glow=0.7, lift=0.1)
    c.art(12, 27, ['yyyyyyyy', '.....yy.', '....yy..', '..yy....', '.yy.....', 'yyyyyyyy'], {'y': ('fff0a0', 1.0)})
    put('seal', c)
    # a server, one flat-pack rack of it
    c = Canvas(32, 48)
    c.poly([(5, 4), (27, 4), (27, 46), (5, 46)], R['dark'], bevel=2, lift=0.05)
    for i in range(6):
        y = 7 + i * 6
        c.poly([(7, y), (25, y), (25, y + 5), (7, y + 5)], R['iron'], bevel=1)
        c.px(9, y + 2, ('6bff8a', '62bdf0', '6bff8a', 'ffc233', '62bdf0', 'ff5a4a')[i], 1.0, 2, 1)
        c.px(12, y + 2, '62bdf0', 1.0 if i % 2 else 0.4, 1, 1)
        for x in range(15, 24, 2):
            c.px(x, y + 1, '09080f', None, 1, 3)
    c.cap(25, 40, 30, 45, 1.0, 1.0, R['blue'])
    c.cap(7, 42, 2, 46, 1.0, 1.0, R['gold'])
    put('server', c)
    # the golden idol: a small and flattering likeness
    c = Canvas(32, 48)
    c.poly([(4, 36), (28, 36), (30, 46), (2, 46)], R['stone'], bevel=2)
    c.cap(4, 36, 28, 36, 1.4, 1.4, R['violet'])
    c.poly([(9, 35), (10, 22), (22, 22), (23, 35)], R['gold'], bevel=3, glow=0.12)
    c.ell(16, 16, 7, 6.6, R['gold'], glow=0.12)
    for s_ in (-1, 1):
        c.cap(16 + s_ * 5, 12, 16 + s_ * 9, 7, 1.6, 0.7, R['gold'], glow=0.12)
        c.cap(16 + s_ * 7, 25, 16 + s_ * 3, 31, 1.6, 1.6, R['gold'], glow=0.12)
    c.poly([(11, 11), (12, 6), (14, 9), (16, 4), (18, 9), (20, 6), (21, 11)], R['gold'], bevel=1.4, glow=0.12)
    c.px(12, 15, 'b8303a', 1.0, 3, 2)
    c.px(18, 15, 'b8303a', 1.0, 3, 2)
    c.px(13, 19, '4f2413', None, 7, 1)
    c.px(12, 18, '4f2413')
    c.px(20, 18, '4f2413')
    put('idol', c)

    # flat things on the floor
    def flat(name, c):
        c.images()[0].save(f'{out}/{name}.png')
    rng = np.random.default_rng(11)
    c = Canvas(32)
    for i in range(26):
        x, y = 16 + rng.normal() * 6, 16 + rng.normal() * 6
        c.ell(x, y, rng.uniform(1.4, 3.4), rng.uniform(1.0, 2.4), R['moss'], lift=0.04)
    for i in range(5):
        c.px(16 + rng.normal() * 6, 16 + rng.normal() * 6, 'f27aa8')
    flat('moss', c)
    c = Canvas(32)
    for i in range(170):
        r, a = abs(rng.normal()) * 6, rng.uniform(0, 6.3)
        c.px(16 + np.cos(a) * r, 16 + np.sin(a) * r, '0a090d')
    flat('soot', c)
    c = Canvas(32)
    for x, y, a in ((11, 12, -20), (20, 18, 30), (12, 23, 8)):
        c.at(x, y, a)
        c.poly([(-4, -5.5), (4, -5.5), (4, 5.5), (-4, 5.5)], R['shirt'], bevel=0.6, lift=-0.1)
        for k in range(4):
            c.line(-2.4, -3 + k * 2, 2 - k % 2, -3 + k * 2, '8f98b5')
        c.reset()
    c.outline()
    flat('papers', c)
    c = Canvas(32)
    for x, y, a, k in ((11, 20, -24, 'blue'), (20, 13, 14, 'red'), (21, 23, 50, 'green')):
        c.at(x, y, a)
        c.poly([(-4.6, -5.6), (4.6, -5.6), (4.6, 5.6), (-4.6, 5.6)], R[k], bevel=1.4)
        c.px(-2, -3, 'f5c542', None, 4, 1)
        c.px(-1, 0, 'f5c542', None, 2, 2)
        c.reset()
    c.outline()
    flat('books', c)
    # a web that fills its square
    c = Canvas(32)
    spokes = [np.radians(a) for a in (8, 52, 98, 141, 188, 232, 275, 318)]
    for a in spokes:
        c.line(16, 16, 16 + np.cos(a) * 17, 16 + np.sin(a) * 17, 'dfe4f2')
    for r in (4, 8, 12, 15.5):
        for i, a in enumerate(spokes):
            b = spokes[(i + 1) % 8]
            m = (a + (b if b > a else b + 2 * np.pi)) / 2
            mid = (16 + np.cos(m) * r * .78, 16 + np.sin(m) * r * .78)
            c.line(16 + np.cos(a) * r, 16 + np.sin(a) * r, *mid, 'b9c0d6')
            c.line(*mid, 16 + np.cos(b) * r, 16 + np.sin(b) * r, 'b9c0d6')
    flat('web', c)
    c = Canvas(32)
    ink = '3a4a7a'
    # a stick figure being eaten by a triangle
    for t in range(16):
        a = t / 16 * 6.283
        c.px(9 + np.cos(a) * 3, 10 + np.sin(a) * 3, ink)
    for a, b in (((9, 13), (9, 21)), ((5, 16), (13, 15)), ((9, 21), (6, 27)), ((9, 21), (12, 27)), ((16, 26), (28, 26)), ((28, 26), (24, 8)), ((24, 8), (16, 26)), ((18, 22), (20, 24)), ((20, 24), (22, 22)), ((22, 22), (24, 24)), ((24, 24), (26, 22))):
        c.line(*a, *b, ink)
    c.px(23, 15, 'b8303a', None, 2, 2)
    flat('doodle', c)
    c = Canvas(32)
    for i in range(24):
        c.ell(16 + rng.normal() * 7, 16 + rng.normal() * 7, rng.uniform(0.8, 1.9), rng.uniform(0.8, 1.6), R['ginger'], lift=0.1)
    c.outline()
    flat('crumbs', c)


# --- The rooms where something talks. 64 by 60, feet on row 57 -------------------------------

def encounters(out):
    import characters as C
    from characters import Pose, eyes

    def stand(name, x, y, c, pose=None):
        """Drops a finished character into a scene."""
        figure = C.ALL[name](pose or Pose())
        ys, xs = np.nonzero(figure.a)
        x0, y1 = xs.min(), ys.max() + 1
        x, y = int(x), int(y)
        for yy, xx in zip(ys, xs):
            ty, tx = y - y1 + yy, x + xx - x0
            if 0 <= ty < c.h and 0 <= tx < c.w:
                c.col[ty, tx] = figure.col[yy, xx]
                c.n[ty, tx] = figure.n[yy, xx]
                c.glow[ty, tx] = figure.glow[yy, xx]
                c.dark[ty, tx] = figure.dark[yy, xx]
                c.a[ty, tx] = True

    def put(name, c):
        c.rim()
        c.outline()
        a, n = c.images()
        a.save(f'{out}/event_{name}.png')
        n.save(f'{out}/event_{name}_n.png')

    def table(c, x0, x1, y, top=R['wood'], cloth=None):
        for x in (x0 + 3, x1 - 3):
            c.cap(x, y, x, 56, 1.8, 1.8, R['wood'])
        if cloth is not None:
            c.poly([(x0, y), (x1, y), (x1 - 1, y + 9), (x0 + 1, y + 9)], cloth, bevel=2)
        c.poly([(x0 - 1, y - 3), (x1 + 1, y - 3), (x1 + 1, y + 1), (x0 - 1, y + 1)], top, bevel=1.6)

    c = Canvas(64, 60)
    stand('skeleton', 22, 50, c)
    c.poly([(24, 13), (42, 13), (44, 17), (22, 17)], R['green'], bevel=1.4)
    table(c, 10, 54, 41, cloth=R['green'])
    for x in (20, 30):
        c.poly([(x - 3, 38), (x - 2, 31), (x + 2, 31), (x + 3, 38)], R['leather'], bevel=1.4)
    c.poly([(40, 32), (46, 32), (46, 38), (40, 38)], R['bone'], bevel=1.2)
    c.px(42, 34, '09080f', None, 2, 2)
    for i in range(4):
        c.ell(50, 37 - i * 1.6, 2.6, 1.2, R['gold'])
    put('gambler', c)

    c = Canvas(64, 60)
    c.poly([(10, 30), (54, 30), (58, 56), (6, 56)], R['stone'], bevel=3)
    c.poly([(5, 25), (59, 25), (61, 32), (3, 32)], R['stone'], bevel=2, lift=0.08)
    c.poly([(17, 32), (47, 32), (45, 48), (40, 44), (32, 50), (24, 44), (19, 48)], R['crimson'], bevel=2)
    c.px(28, 36, 'f5c542', None, 8, 2)
    c.px(31, 33, 'f5c542', None, 2, 10)
    c.ell(32, 23, 6, 2.6, R['gold'])
    c.ell(32, 22.6, 4.4, 1.4, R['red'], glow=0.3)
    for x, tall in ((12, 9), (18, 6), (52, 10), (46, 6)):
        c.cap(x, 25, x, 25 - tall, 1.6, 1.4, R['bone'])
        c.px(x - 1, 21 - tall, 'ffc233', 1.0, 2, 3)
        c.px(x, 20 - tall, 'fff6b0', 1.0)
    c.at(49, 44, 8)
    c.poly([(-7, -5), (7, -5), (7, 5), (-7, 5)], R['white'], bevel=0.8)
    c.line(-5, -2, 4, -2, '5a5f80')
    c.line(-5, 1, 2, 1, '5a5f80')
    c.reset()
    put('altar', c)

    c = Canvas(64, 60)
    stand('kevin', 20, 54, c)
    c.poly([(12, 8), (52, 8), (54, 13), (10, 13)], R['iron'], bevel=1.8)
    c.poly([(10, 53), (54, 53), (54, 57), (10, 57)], R['iron'], bevel=1.6)
    for x in range(13, 53, 6):
        c.cap(x, 12, x, 54, 1.0, 1.0, R['iron'])
    c.ell(32, 5, 3, 3, R['iron'])
    c.poly([(44, 30), (50, 30), (50, 37), (44, 37)], R['gold'], bevel=1.4)
    c.px(46, 33, '240a1c', None, 2, 2)
    put('cage', c)

    c = Canvas(64, 60)
    c.poly([(15, 3), (50, 3), (50, 57), (15, 57)], R['red'], bevel=2.4)
    c.poly([(18, 7), (39, 7), (39, 43), (18, 43)], R['black'], bevel=1.4)
    keys = ['red', 'poison', 'ice', 'magic', 'fire', 'teal', 'gold', 'pink', 'blue']
    for j in range(3):
        c.line(19, 18 + j * 12, 38, 18 + j * 12, '7f7e88')
        for i in range(3):
            if (i, j) == (1, 2):
                c.poly([(26, 38), (32, 38), (32, 41.6), (26, 41.6)], R['bone'], bevel=1)
                continue
            x, y = 22 + i * 6.4, 14 + j * 12
            c.ell(x, y + 1, 2.2, 2.6, R[keys[j * 3 + i]], glow=0.35)
            c.px(x - 1, y - 3, 'e3edf5', None, 2, 2)
    c.poly([(42, 10), (48, 10), (48, 16), (42, 16)], R['poison'], bevel=1, glow=0.5)
    for y in (20, 24, 28):
        for x in (42, 45):
            c.px(x, y, 'f1f4fb', None, 2, 2)
    c.px(43, 34, '09080f', None, 4, 1)
    c.poly([(20, 47), (38, 47), (38, 53), (20, 53)], R['black'], bevel=1)
    c.poly([(16, 4), (49, 4), (49, 6), (16, 6)], R['gold'], bevel=1)
    put('vending', c)

    c = Canvas(64, 60)
    c.poly([(5, 28), (28, 28), (30, 57), (3, 57)], R['stone'], bevel=2.6)
    c.poly([(9, 38), (24, 38), (24, 52), (9, 52)], R['black'], bevel=1.4)
    c.ell(16.5, 49, 7, 4, R['fire'], glow=1.0)
    c.poly([(12, 48), (14, 40), (17, 44), (20, 39), (21, 48)], R['fire'], bevel=1.4, glow=1.0)
    c.poly([(10, 28), (14, 10), (20, 10), (23, 28)], R['stone'], bevel=2)
    c.poly([(40, 46), (54, 46), (56, 57), (38, 57)], R['wood'], bevel=2)
    c.poly([(34, 38), (60, 36), (60, 41), (54, 43), (52, 46), (42, 46), (40, 43)], R['iron'], bevel=2)
    c.at(50, 34, 62)
    c.cap(0, 6, 0, -8, 1.1, 1.1, R['wood'])
    c.poly([(-4, -11), (4, -11), (4, -6), (-4, -6)], R['steel'], bevel=1.4)
    c.reset()
    c.poly([(9, 30), (24, 30), (24, 36), (9, 36)], R['white'], bevel=0.8)
    c.line(11, 32, 21, 32, '5a5f80')
    c.line(11, 34, 18, 34, '5a5f80')
    put('anvil', c)

    c = Canvas(64, 60)
    stand('necromancer', 6, 46, c)
    c.poly([(3, 36), (61, 36), (61, 57), (3, 57)], R['wood'], bevel=2)
    c.poly([(1, 33), (63, 33), (63, 38), (1, 38)], R['wood'], bevel=1.6, lift=0.12)
    c.poly([(33, 20), (56, 20), (58, 34), (31, 34)], R['ginger'], bevel=1.6)
    c.cap(37, 21, 34, 10, 1.4, 1.0, R['wood'])
    c.poly([(42, 20), (44, 9), (48, 9), (48, 20)], R['steel'], bevel=1.4)
    c.ell(53, 17, 4, 4, R['rose'])
    c.px(39, 25, '5a1c14', None, 10, 1)
    c.px(39, 28, '5a1c14', None, 8, 1)
    c.poly([(12, 43), (52, 43), (52, 51), (12, 51)], R['shirt'], bevel=1)
    for x in range(16, 48, 5):
        c.px(x, 46, '3f3d4d', None, 3, 2)
    put('lost', c)

    c = Canvas(64, 60)
    c.poly([(26, 38), (38, 38), (42, 57), (22, 57)], R['wood'], bevel=2)
    c.poly([(12, 32), (52, 28), (54, 34), (13, 40)], R['wood'], bevel=2)
    c.poly([(16, 6), (48, 3), (50, 30), (17, 34)], R['blond'], bevel=1.4, contrast=0.5, lift=0.1)
    c.cap(15, 6, 49, 3, 2.2, 2.2, R['bone'])
    for i in range(7):
        c.line(20, 11 + i * 2.6, 45 - (i % 3) * 5, 9 + i * 2.6, '8a6a3a')
    c.line(20, 30, 36, 28.6, '4a2526')
    c.ell(43, 27, 3.8, 3.8, R['red'], glow=0.2)
    c.at(54, 22, 28)
    c.poly([(-1.6, 2), (-3.6, -8), (0, -18), (3, -8), (1.2, 2)], R['violet'], bevel=1.4)
    c.cap(0, 2, 0, 7, 0.8, 0.5, R['gold'])
    c.reset()
    put('contract', c)

    c = Canvas(64, 60)
    stand('goblin', 34, 55, c, Pose(fa=40))
    c.poly([(43, 26), (55, 26), (56, 17), (52, 13), (46, 13), (42, 17)], R['white'], bevel=2)
    c.poly([(5, 56), (12, 50), (20, 54), (28, 50), (34, 56)], R['fire'], bevel=1.6, glow=1.0)
    c.ell(20, 42, 15, 12, R['iron'])
    c.ell(20, 32, 13.4, 4, R['iron'], lift=0.1)
    c.ell(20, 32, 11.4, 2.8, R['poison'], glow=0.35)
    for x, y, r in ((14, 31, 1.6), (22, 32, 2.0), (27, 31, 1.2)):
        c.ell(x, y, r, r * 0.8, R['poison'], glow=0.8, lift=0.2)
    c.cap(26, 32, 36, 14, 1.0, 1.0, R['wood'])
    put('stew', c)

    c = Canvas(64, 60)
    c.poly([(12, 54), (52, 54), (56, 58), (8, 58)], R['wood'], bevel=1.6)
    c.ell(32, 30, 20, 27, R['gold'])
    c.ell(32, 30, 16, 23, R['ice'], contrast=0.4, lift=-0.28)
    stand('barbarian', 21, 52, c)
    c.poly([(22, 47), (18, 38), (26, 41)], R['purple'], bevel=1.4)
    c.line(20, 16, 27, 9, 'f0ffff')
    c.line(22, 20, 33, 9, 'a8e6ff')
    c.ell(32, 4, 4, 3, R['red'])
    put('mirror', c)

    c = Canvas(64, 60)
    c.poly([(4, 4), (60, 4), (60, 57), (4, 57)], R['wood'], bevel=2.4)
    c.poly([(10, 15), (54, 15), (54, 40), (10, 40)], R['black'], bevel=1.4)
    stand('ghost', 14, 43, c)
    c.poly([(4, 39), (60, 39), (60, 57), (4, 57)], R['wood'], bevel=2)
    c.poly([(2, 37), (62, 37), (62, 42), (2, 42)], R['wood'], bevel=1.6, lift=0.12)
    c.poly([(8, 6), (56, 6), (56, 13), (8, 13)], R['shirt'], bevel=1)
    for x in range(12, 52, 5):
        c.px(x, 9, '3f3d4d', None, 3, 2)
    for i in range(6):
        c.poly([(44, 36 - i * 1.6), (54, 36 - i * 1.6), (54, 38 - i * 1.6), (44, 38 - i * 1.6)], R['shirt'], bevel=0.6, lift=-0.1 * (i % 2))
    c.poly([(37, 34), (42, 34), (42, 37), (37, 37)], R['red'], bevel=1)
    c.cap(39.5, 33, 39.5, 30, 1.2, 1.6, R['wood'])
    for x in range(14, 54, 8):
        c.line(x, 15, x, 36, '7f7e88')
    put('complaints', c)

    # the two people who wrote the first version, the night before it was due
    def student(top, hair, curly, glasses):
        r = C.Rig(leg=6, body=(5.2, 6.0), head=(6.6, 6.2), arm=1.9, legw=2.1, skin=R['skin'], top=R[top], legs=R['blue'], boots=R['white'], sleeve=R[top], stance=2.8, neck=0.6)

        def face(c, p, a):
            x, y = a['hx'], a['hy']
            c.poly([(x - 7, y + 1), (x - 7, y - 4), (x - 3, y - 8), (x + 3, y - 8), (x + 7, y - 4), (x + 5.4, y - 2), (x + 1, y - 4), (x - 4, y - 2), (x - 5, y + 2)], R[hair], bevel=2.6)
            if curly:
                for dx, dy in ((-6, -4), (-3, -8), (1, -9), (5, -7), (7, -4)):
                    c.ell(x + dx, y + dy, 2.4, 2.2, R[hair])
            eyes(c, x + 0.8, y - 1, p, gap=5, white='ffffff')
            if glasses:
                for dx in (-0.6, 4.4):
                    c.line(x + dx - 1, y + 2, x + dx + 2, y + 2, '231f30')
                c.px(x + 3, y - 1, '231f30')
            c.px(x + 2, y + 3.6, '7a3b2e', None, 3, 1)

        def torso(c, p, a):
            c.line(a['cx'] + 1, a['chest'] - 5, a['cx'] - 1, a['chest'] - 1, 'e8edf4')
            c.line(a['cx'] + 4, a['chest'] - 5, a['cx'] + 4, a['chest'] - 1, 'e8edf4')
        return C.humanoid(r, Pose(fa=34, ba=20), None, torso, face)

    c = Canvas(64, 60)
    c.poly([(6, 2), (58, 2), (58, 20), (6, 20)], R['dark'], bevel=1.6)
    c.art(12, 5, ['rrr.rrr...rrr.rrr', 'r.r.r.r.r...r.r.r', 'r.r.r.r...rrr.rrr', 'r.r.r.r.r...r...r', 'rrr.rrr...rrr.rrr'], {'r': ('ff5a4a', 1.0)})
    c.px(12, 13, '5b556e', None, 24, 1)
    c.px(12, 15, '5b556e', None, 16, 1)
    C.ALL['_one'], C.ALL['_two'] = (lambda p: student('crimson', 'black', False, False)), (lambda p: student('teal', 'fur', True, True))
    stand('_one', 7, 52, c)
    stand('_two', 24, 54, c)
    del C.ALL['_one'], C.ALL['_two']
    table(c, 4, 60, 46)
    c.poly([(43, 27), (59, 27), (57, 41), (41, 41)], R['iron'], bevel=1.2)
    c.poly([(45, 29), (57, 29), (55.4, 39), (43.4, 39)], R['black'], flat=0, bevel=0.6)
    for i, w in enumerate((8, 5, 9, 6)):
        c.px(46 - i * 0.3, 30 + i * 2, '6bff8a', 1.0, w, 1)
    c.poly([(36, 42), (57, 42), (59, 44), (34, 44)], R['iron'], bevel=0.8)
    c.poly([(6, 37), (11, 37), (10, 43), (7, 43)], R['red'], bevel=1)
    c.poly([(14, 39), (18, 39), (18, 43), (14, 43)], R['poison'], bevel=1)
    put('authors', c)

    c = Canvas(64, 60)
    c.poly([(2, 4), (30, 4), (30, 20), (23, 20), (24, 26), (17, 20), (2, 20)], R['white'], bevel=1.4)
    c.art(6, 8, ['xx.x..x.xx.xx.x', 'x.xx.xx.x..x.xx', '...............', 'x.xx.x.xxx.x...'], {'x': '3f3d4d'})
    # the same armour as the knights further down, polished
    held = {k: R[k] for k in ('dark', 'crimson', 'red')}
    R.update(dark=R['steel'], crimson=R['blue'], red=R['blond'])
    stand('knight', 12, 56, c, Pose(fa=20, ba=-60, wa=-10))
    R.update(held)
    c.col[(c.col == rgb('ff3a2a')).all(-1)] = rgb('1f3585')
    c.poly([(52, 24), (62, 24), (62, 36), (52, 36)], R['wood'], bevel=1.4)
    c.cap(57, 36, 57, 57, 1.3, 1.3, R['wood'])
    c.poly([(54, 29), (58, 29), (58, 26.6), (61, 30), (58, 33.4), (58, 31), (54, 31)], R['gold'], bevel=0.8)
    put('tutorial', c)

    c = Canvas(64, 60)
    girl = C.Rig(leg=4.6, body=(4.8, 5.2), head=(7.2, 6.6), arm=1.6, legw=1.7, skin=R['skin'], top=R['pink'], legs=R['pink'], boots=R['red'], sleeve=R['pink'], stance=2.4)

    def girl_face(c, p, a):
        x, y = a['hx'], a['hy']
        for s_ in (-1, 1):
            c.ell(x + s_ * 9, y - 3, 3.6, 3.6, R['fur'])
            c.px(x + s_ * 7 - 1, y - 4, 'f5c542', None, 2, 2)
        c.poly([(x - 7.4, y + 1), (x - 7.4, y - 4), (x - 3, y - 8.4), (x + 3, y - 8.4), (x + 7.4, y - 4), (x + 6, y - 2), (x, y - 4), (x - 5, y - 2)], R['fur'], bevel=2.6)
        eyes(c, x - 1, y - 1, p, gap=6, white='ffffff', h=3)
        c.px(x - 3, y + 3, 'f08fa0', None, 2, 1)
        c.px(x + 6, y + 3, 'f08fa0', None, 2, 1)
        c.px(x + 1, y + 4, '7a1b2b', None, 3, 2)

    def dress(c, p, a):
        c.poly([(a['cx'] - 4, a['chest']), (a['cx'] + 4, a['chest']), (a['cx'] + 8, a['hip'] + 3), (a['cx'] - 8, a['hip'] + 3)], R['pink'], bevel=2.4)
    C.ALL['_girl'] = lambda p: C.humanoid(girl, Pose(fa=70, ba=20), None, dress, girl_face)
    stand('_girl', 20, 54, c)
    del C.ALL['_girl']
    c.poly([(8, 44), (15, 44), (15, 55), (8, 55)], R['ginger'], bevel=1.2)
    c.px(9, 48, 'fff3ab', None, 5, 3)
    c.cap(13, 44, 15, 38, 0.7, 0.7, R['white'])
    for x, k in ((46, 'red'), (53, 'blue'), (59, 'green')):
        c.ell(x, 55.6, 3, 1.4, R['black'])
        c.poly([(x - 2, 55), (x + 2, 55), (x + 1.4, 49), (x - 1.4, 49)], R[k], bevel=1)
        c.ell(x, 47.6, 1.8, 1.8, R['skin'])
    c.at(50, 34, 16)
    c.poly([(-5, -5), (5, -5), (5, 5), (-5, 5)], R['bone'], bevel=1.4)
    c.px(-1, -1, '09080f', None, 2, 2)
    c.reset()
    put('sister', c)

    c = Canvas(64, 60)
    c.poly([(8, 24), (52, 24), (52, 57), (8, 57)], R['bone'], bevel=2.4)
    c.poly([(5, 17), (55, 17), (55, 25), (5, 25)], R['iron'], bevel=1.6)
    c.at(8, 17, -16)
    c.poly([(0, -5), (44, -5), (44, 0), (0, 0)], R['bone'], bevel=1.6)
    c.reset()
    c.px(10, 18, 'b8f05a', 1.0, 40, 2)
    c.poly([(42, 20), (52, 20), (52, 23), (42, 23)], R['poison'], bevel=0.6, glow=0.6)
    for y in (33, 43):
        c.poly([(12, y), (40, y), (40, y + 8), (12, y + 8)], R['white'], bevel=1.4)
        c.px(22, y + 3, '5a5f80', None, 8, 2)
    c.poly([(48, 34), (62, 32), (63, 38), (49, 40)], R['white'], bevel=0.8)
    c.poly([(47, 38), (61, 38), (62, 43), (48, 43)], R['shirt'], bevel=0.8)
    c.at(28, 7, -14)
    c.poly([(-13, -5), (13, -5), (13, 5), (-13, 5)], R['blond'], bevel=1)
    c.art(-11, -3, ['xxx.xxx..x..xxx', 'x....x..x.x.x..', 'xxx..x..xxx.xx.', '..x..x..x.x.x..', 'xxx..x..x.x.x..'], {'x': '4b332d'})
    c.line(-12, 1, 6, -1, 'b8303a')
    c.reset()
    put('copier', c)

    c = Canvas(64, 60)
    c.cap(12, 44, 12, 10, 1.8, 1.8, R['wood'])
    c.cap(52, 44, 52, 10, 1.8, 1.8, R['wood'])
    c.poly([(4, 15), (32, 1), (60, 15), (56, 18), (8, 18)], R['wood'], bevel=2.2, lift=0.06)
    c.cap(12, 24, 52, 24, 1.4, 1.4, R['wood'])
    c.line(32, 24, 32, 33, 'd0ae84')
    c.poly([(28, 32), (36, 32), (35, 38), (29, 38)], R['iron'], bevel=1.2)
    c.ell(32, 42, 25, 5.4, R['stone'], lift=0.08)
    c.ell(32, 42, 20, 3.6, R['black'], flat=0)
    c.px(25, 41, 'b8f05a', 1.0, 3, 2)
    c.px(33, 41, 'b8f05a', 1.0, 3, 2)
    for x in (18, 41, 46):
        c.px(x, 42, 'ffc233', 0.8, 2, 1)
    c.poly([(7, 43), (16, 47), (32, 48.4), (48, 47), (57, 43), (54, 57), (10, 57)], R['stone'], bevel=3)
    for x, y in ((14, 51), (24, 53), (35, 52), (46, 51), (19, 55), (41, 55)):
        c.px(x, y, '3f3d4d', None, 5, 1)
    c.ell(12, 55, 5, 2, R['moss'])
    c.ell(52, 56, 4, 1.6, R['moss'])
    put('well', c)


def dice(out):
    """Dice faces are smooth on purpose: they sit on the table, not in the dungeon."""
    S = 256
    ys, xs = np.mgrid[0:S, 0:S].astype(float)
    x, y = (xs - 127.5) / 128, (ys - 127.5) / 128

    def soft(d):
        return np.clip(0.5 - d * 128 / 1.6, 0, 1)

    def ell(cx, cy, rx, ry):
        return (np.hypot((x - cx) / rx, (y - cy) / ry) - 1) * min(rx, ry)

    def box(cx, cy, w, h, r):
        qx, qy = np.abs(x - cx) - w + r, np.abs(y - cy) - h + r
        return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r

    skull = np.minimum(ell(0, -0.14, 0.52, 0.46), box(0, 0.32, 0.27, 0.2, 0.08))
    holes = np.minimum(np.minimum(ell(-0.2, -0.1, 0.145, 0.16), ell(0.2, -0.1, 0.145, 0.16)), ell(0, 0.13, 0.05, 0.075))
    for tx in (-0.09, 0.09):
        holes = np.minimum(holes, box(tx, 0.42, 0.018, 0.12, 0.01))
    skull = np.maximum(skull, -holes)
    top = np.maximum(np.abs(x) - 0.46, -(y + 0.52))
    body = np.maximum(top, np.hypot(np.maximum(np.abs(x) + 0.32, 0) , np.maximum(y + 0.02, 0)) - 0.79)
    shield = np.maximum(body, y - 0.62)
    inner = shield + 0.09
    for name, d in (('skull', skull), ('white', shield), ('black', shield)):
        base = np.array(rgb('f3ead6'), float)
        ink = np.array(rgb('16121f'), float)
        k = soft(d)[..., None]
        img = base * (1 - k) + ink * k
        if name == 'white':
            k2 = soft(inner)[..., None]
            img = img * (1 - k2) + np.array(rgb('fffdf6'), float) * k2
            cross = np.maximum(np.minimum(np.abs(x) - 0.05, np.abs(y + 0.05) - 0.05), inner + 0.05)
            k3 = soft(cross)[..., None]
            img = img * (1 - k3) + np.array(rgb('b8303a'), float) * k3
        edge = np.clip((np.maximum(np.abs(x), np.abs(y)) - 0.86) / 0.14, 0, 1)[..., None]
        img = img * (1 - edge * 0.18)
        Image.fromarray(img.astype(np.uint8)).save(f'{out}/die_{name}.png')


def crt(out):
    """The screen of the laptop on the table: the first room of the original game."""
    rows = ['###############', '#.....#.......#', '#.B...#..2....#', '#.....#.......#', '#..D......1...#',
            '#.....#....@..#', '#.@...#.......#', '#.....#..3....#', '###############']
    inks = {'#': (120, 128, 124), '.': (44, 70, 52), '@': (232, 192, 74), 'B': (95, 230, 240), 'D': (95, 230, 240)}
    img = Image.new('RGB', (96, 64), (3, 9, 6))
    for y, row in enumerate(rows):
        for x, mark in enumerate(row):
            ink = inks.get(mark, (255, 106, 90))
            at = (4 + x * 6, 5 + y * 5)
            size = (1, 1) if mark == '.' else (3, 3)
            img.paste(ink, (at[0], at[1], at[0] + size[0], at[1] + size[1]))
    img.paste((76, 240, 122), (4, 54, 60, 56))
    img.paste((76, 240, 122), (64, 53, 67, 57))
    img.save(f'{out}/crt.png')


def main(out):
    os.makedirs(out, exist_ok=True)
    places(out)
    props(out)
    decals(out)
    furniture(out)
    encounters(out)
    dice(out)
    crt(out)


if __name__ == '__main__':
    main(sys.argv[1])
