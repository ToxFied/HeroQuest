"""A small pixel-art renderer.

Parts are simple solids (ellipses, capsules, bevelled polygons) drawn in painter's order.
Each one is lit from the top left, snapped to a five-colour ramp and outlined, which gives
hand-placed looking sprites that can still be posed. It also writes a second image with the
surface normal in red and green and glow in blue, so 3D lights can shade the sprites.
"""
import math
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt

LIGHT = np.array([-0.45, -0.7, 0.62])
LIGHT = LIGHT / np.linalg.norm(LIGHT)
STEPS = [0.30, 0.52, 0.74, 0.92]


def rgb(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def ramp(*hexes):
    assert len(hexes) == 5
    return np.array([rgb(h) for h in hexes], float)


R = dict(
    skin=ramp('7a3b2e', 'b0603f', 'd98d5b', 'f0b57c', 'fbd9a5'),
    tan=ramp('5e2a22', '8f4630', 'c06f43', 'dc9a60', 'f3c68c'),
    pale=ramp('8a5a5a', 'c08d7c', 'e6bd9c', 'f7dcc0', 'fff2e0'),
    green=ramp('16302b', '23583a', '3f8a3f', '79b84a', 'b8dd6b'),
    goblin=ramp('1f3a22', '37662c', '5f9a35', '92c447', 'cbe876'),
    orc=ramp('1b2f33', '2c4f48', '4a7a5c', '77a26c', 'aac98a'),
    red=ramp('3d0f1f', '7a1b2b', 'b8303a', 'e5594a', 'f79a72'),
    crimson=ramp('240a1c', '4c1029', '861c35', 'c23a44', 'ef7a5f'),
    blue=ramp('141a48', '1f3585', '2f63c4', '5298ea', '9fd4ff'),
    purple=ramp('1d1033', '3b1d5e', '66348f', '9a56bf', 'd592e6'),
    violet=ramp('160c28', '2a1746', '46286e', '6b4299', '9c74c8'),
    teal=ramp('0d2b33', '15555a', '218b7f', '4cc4a0', 'a4f0c8'),
    slime=ramp('0f3a3a', '17705c', '2fae73', '74e08a', 'd0ffc0'),
    steel=ramp('20243a', '3e4763', '6b7a99', 'a3b3c9', 'e3edf5'),
    dark=ramp('0c0d18', '1a1c2e', '2d3148', '4a5170', '7f8aa8'),
    iron=ramp('1c1a22', '34323f', '55545f', '7f7e88', 'b5b4ba'),
    gold=ramp('4f2413', '8f4d16', 'd08a22', 'f5c542', 'fff0a0'),
    wood=ramp('2b1518', '4d2a22', '7a4a2e', 'a87043', 'd39c62'),
    leather=ramp('28141a', '4a2526', '743f31', '9d6242', 'c98f5f'),
    fur=ramp('2a1a1c', '4b332d', '775441', 'a37d5c', 'd0ae84'),
    bone=ramp('4a3b46', '86756f', 'bfb19a', 'e6dcc0', 'fffbe8'),
    white=ramp('5a5f80', '8f98b5', 'c3cbdc', 'e8edf4', 'ffffff'),
    ginger=ramp('5a1c14', '94361a', 'cc5f22', 'ef9138', 'ffc76a'),
    blond=ramp('6b3d1a', 'a86d25', 'dda23a', 'f7d263', 'fff3ab'),
    black=ramp('09080f', '14121d', '231f30', '393449', '5b556e'),
    pink=ramp('5a1a3a', '96305a', 'd0567c', 'f08fa0', 'ffc9c4'),
    ogre=ramp('54302f', '87504a', 'b87d66', 'dba88a', 'f3d2ae'),
    stone=ramp('24222f', '3f3d4d', '615f70', '8a8896', 'b9b7c0'),
    moss=ramp('1b2a22', '30472e', '4f6b3a', '7a954d', 'aabf70'),
    fire=ramp('7a1408', 'd23a0c', 'ff7a14', 'ffc233', 'fff6b0'),
    ice=ramp('1c4a7a', '2f86c4', '62bdf0', 'a8e6ff', 'f0ffff'),
    magic=ramp('4a1a8a', '7a35d6', 'a86bff', 'd3a8ff', 'fbf0ff'),
    shirt=ramp('6d7390', 'a3abc4', 'd3d9e8', 'f1f4fb', 'ffffff'),
    rose=ramp('4a1038', '8a1f5c', 'cf3f84', 'f27aa8', 'ffc2d8'),
    plum=ramp('150e26', '2b1c48', '4b3378', '7656ad', 'b194e0'),
    imp=ramp('3a0c1e', '7a1a2a', 'c23a34', 'ee6f4c', 'ffb184'),
    dragon=ramp('1a2416', '2f4a24', '4f7d34', '86b24c', 'cfe486'),
    belly=ramp('6a4a2a', 'a67c43', 'd9b368', 'f4dc97', 'fff6cf'),
    ghost=ramp('2a4a6a', '4f86a8', '8fc6da', 'c8eef2', 'ffffff'),
    poison=ramp('1e4a12', '3f8a18', '74cc2a', 'b8f05a', 'f2ffc0'),
)


class Canvas:
    def __init__(self, w, h=None, pad=(0, 0)):
        """Drawing uses coordinates inside w by h. `pad` adds room on the left, right and top."""
        self.ox, self.oy = pad
        self.w, self.h = w + pad[0] * 2, (h or w) + pad[1]
        s = (self.h, self.w)
        self.col = np.zeros(s + (3,))
        self.a = np.zeros(s, bool)
        self.n = np.zeros(s + (3,))
        self.n[..., 2] = 1
        self.glow = np.zeros(s)
        self.part = np.full(s, -1)
        self.dark = np.zeros(s + (3,))
        self.count = 0
        ys, xs = np.mgrid[0:self.h, 0:self.w]
        self.x, self.y = xs + 0.5, ys + 0.5
        self.t = (0.0, 0.0, 0.0, 1.0)  # translate x, y, rotate, scale

    # --- transform used for weapons and limbs
    def at(self, x, y, angle=0.0, scale=1.0):
        self.t = (x, y, math.radians(angle), scale)
        return self

    def reset(self):
        self.t = (0.0, 0.0, 0.0, 1.0)

    def p(self, x, y):
        tx, ty, r, s = self.t
        c, n = math.cos(r), math.sin(r)
        return self.ox + tx + (x * c - y * n) * s, self.oy + ty + (x * n + y * c) * s

    # --- compositing
    def _put(self, mask, height, colours, glow=0.0, lift=0.0, contrast=1.0, flat=None):
        if not mask.any():
            return
        gy, gx = np.gradient(np.where(mask, height, 0))
        # Clamp the cliff at the edge so outlines stay readable.
        nx, ny = -np.clip(gx, -1.6, 1.6), -np.clip(gy, -1.6, 1.6)
        nz = np.ones_like(nx)
        length = np.sqrt(nx ** 2 + ny ** 2 + nz ** 2)
        n = np.stack([nx / length, ny / length, nz / length], -1)
        shade = np.clip((n @ LIGHT) * contrast + (1 - contrast) * 0.6 + lift, 0, 1)
        idx = np.digitize(shade, STEPS) if flat is None else np.full(mask.shape, flat)
        self.col[mask] = colours[idx][mask]
        self.dark[mask] = colours[0] * 0.55
        self.n[mask] = n[mask]
        self.a |= mask
        self.glow[mask] = glow
        # Darken what sits just behind this part, so overlaps read as separate shapes.
        edge = np.zeros_like(mask)
        edge[1:] |= mask[:-1]
        edge[:-1] |= mask[1:]
        edge[:, 1:] |= mask[:, :-1]
        edge[:, :-1] |= mask[:, 1:]
        edge &= ~mask & self.a & (self.glow < 0.5)
        self.col[edge] = self.dark[edge] * 0.6 + self.col[edge] * 0.22
        self.part[mask] = self.count
        self.count += 1

    def ell(self, cx, cy, rx, ry, colours, **k):
        cx, cy = self.p(cx, cy)
        s = self.t[3]
        rx, ry = rx * s, ry * s
        dx, dy = (self.x - cx), (self.y - cy)
        r = -self.t[2]
        u = (dx * math.cos(r) - dy * math.sin(r)) / rx
        v = (dx * math.sin(r) + dy * math.cos(r)) / ry
        d = u * u + v * v
        self._put(d <= 1, np.sqrt(np.clip(1 - d, 0, 1)) * min(rx, ry), colours, **k)

    def cap(self, x0, y0, x1, y1, r0, r1, colours, **k):
        x0, y0 = self.p(x0, y0)
        x1, y1 = self.p(x1, y1)
        s = self.t[3]
        r0, r1 = r0 * s, r1 * s
        vx, vy = x1 - x0, y1 - y0
        length = vx * vx + vy * vy or 1e-6
        t = np.clip(((self.x - x0) * vx + (self.y - y0) * vy) / length, 0, 1)
        d = np.hypot(self.x - x0 - vx * t, self.y - y0 - vy * t)
        r = r0 + (r1 - r0) * t
        self._put(d <= r, np.sqrt(np.clip(r * r - d * d, 0, None)), colours, **k)

    def poly(self, pts, colours, bevel=2.0, dome=0.8, **k):
        pts = [self.p(*q) for q in pts]
        inside = np.zeros((self.h, self.w), bool)
        j = len(pts) - 1
        for i in range(len(pts)):
            xi, yi = pts[i]
            xj, yj = pts[j]
            cross = (yi > self.y) != (yj > self.y)
            with np.errstate(divide='ignore', invalid='ignore'):
                cut = (xj - xi) * (self.y - yi) / ((yj - yi) or 1e-9) + xi
            inside ^= cross & (self.x < cut)
            j = i
        if not inside.any():
            return
        d = np.minimum(distance_transform_edt(np.pad(inside, 1))[1:-1, 1:-1], bevel * 1.0)
        self._put(inside, d * dome, colours, **k)

    def px(self, x, y, colour, glow=None, w=1, h=1):
        x, y = self.p(x, y)
        x, y = int(math.floor(x)), int(math.floor(y))
        c = rgb(colour) if isinstance(colour, str) else colour
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                if 0 <= xx < self.w and 0 <= yy < self.h:
                    self.col[yy, xx] = c
                    self.a[yy, xx] = True
                    self.glow[yy, xx] = glow or 0.0
                    if self.part[yy, xx] < 0:
                        self.part[yy, xx] = 0

    def line(self, x0, y0, x1, y1, colour, glow=None):
        x0, y0 = self.p(x0, y0)
        x1, y1 = self.p(x1, y1)
        held, self.t = self.t, (-self.ox, -self.oy, 0.0, 1.0)
        steps = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
        for i in range(steps + 1):
            t = i / steps
            self.px(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, colour, glow)
        self.t = held

    def art(self, x, y, rows, key):
        """Stamp literal pixels. '.' is transparent."""
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch in key:
                    v = key[ch]
                    g = None
                    if isinstance(v, tuple) and len(v) == 2:
                        v, g = v
                    self.px(x + i, y + j, v, g)

    def arc(self, cx, cy, r0, r1, a0, a1, colours):
        """The streak a fast weapon leaves behind. Angles in degrees, clockwise from up."""
        cx, cy = self.p(cx, cy)
        dx, dy = self.x - cx, self.y - cy
        r = np.hypot(dx, dy)
        a = np.degrees(np.arctan2(dx, -dy))
        t = np.clip((a - a0) / (a1 - a0), 0, 1)
        on = (a >= min(a0, a1)) & (a <= max(a0, a1)) & (r <= r1) & (r >= r1 - (r1 - r0) * t) & ~self.a
        for i, c in enumerate(colours):
            band = on & (t >= i / len(colours))
            self.col[band] = rgb(c)
            self.glow[band] = 0.55
        self.a |= on
        self.dark[on] = rgb(colours[0])
        self.streak = getattr(self, 'streak', np.zeros_like(self.a)) | on

    def rim(self, colour='9cc4ff', strength=0.34):
        """A cool light from behind, on every edge that faces right."""
        a = self.a
        open_right = np.zeros_like(a)
        open_right[:, :-1] = a[:, :-1] & ~a[:, 1:]
        open_right[:, -1] = a[:, -1]
        edge = open_right & (self.glow < 0.5)
        self.col[edge] = self.col[edge] * (1 - strength) + np.array(rgb(colour)) * strength

    # --- output
    def lie_down(self, ground):
        """Tips the whole figure onto its back."""
        ys, xs = np.nonzero(self.a)
        if not len(ys):
            return self
        y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        cut = {k: np.rot90(getattr(self, k)[y0:y1, x0:x1]).copy() for k in ('col', 'a', 'n', 'glow', 'dark')}
        n = cut['n'].copy()
        cut['n'][..., 0], cut['n'][..., 1] = n[..., 1], -n[..., 0]
        h, w = cut['a'].shape
        top = int(self.oy + ground - h)
        left = int(max(0, min(self.w - w, self.ox + self.w / 2 - self.ox - w / 2)))
        self.col[:] = 0
        self.a[:] = False
        self.glow[:] = 0
        self.n[:] = (0, 0, 1)
        for k, v in cut.items():
            getattr(self, k)[top:top + h, left:left + min(w, self.w)] = v[:, :self.w]
        return self

    def outline(self, colour=None, glow_safe=True):
        a = self.a & ~getattr(self, 'streak', np.zeros_like(self.a))
        near = np.zeros_like(a)
        near[1:] |= a[:-1]
        near[:-1] |= a[1:]
        near[:, 1:] |= a[:, :-1]
        near[:, :-1] |= a[:, 1:]
        ring = near & ~a
        if colour:
            self.col[ring] = rgb(colour)
        else:
            # Outlines borrow a little of the colour they surround.
            tint = np.zeros_like(self.col)
            for axis, step in ((0, 1), (0, -1), (1, 1), (1, -1)):
                tint = np.maximum(tint, np.roll(self.dark * a[..., None], step, axis))
            self.col[ring] = np.array(rgb('0b0812')) * 0.62 + tint[ring] * 0.42
        self.a = self.a | ring
        self.glow[ring] = 0

    def images(self):
        out = np.zeros((self.h, self.w, 4), np.uint8)
        out[..., :3] = np.clip(self.col, 0, 255)
        out[..., 3] = np.where(self.a, 255, 0)
        nm = np.zeros((self.h, self.w, 4), np.uint8)
        nm[..., 0] = np.clip((self.n[..., 0] * 0.5 + 0.5) * 255, 0, 255)
        nm[..., 1] = np.clip((-self.n[..., 1] * 0.5 + 0.5) * 255, 0, 255)
        nm[..., 2] = np.clip(self.glow * 255, 0, 255)
        nm[..., 3] = 255
        return Image.fromarray(out), Image.fromarray(nm)


def sheet(frames):
    pics = [f.images() for f in frames]
    w, h = pics[0][0].size
    a = Image.new('RGBA', (w * len(pics), h))
    n = Image.new('RGBA', (w * len(pics), h), (128, 128, 0, 255))
    for i, (x, y) in enumerate(pics):
        a.paste(x, (i * w, 0))
        n.paste(y, (i * w, 0))
    return a, n
