"""Small modelling kit. Y up, face +Z. Author dimensions in centimetres."""

from collections import defaultdict
from contextlib import contextmanager
from functools import lru_cache
from math import pi, radians, sqrt

import numpy as np

V = lambda *x: np.array(x, float)
O = V(0, 0, 0)
X, Y, Z = I = np.eye(3)
S = (-1, 1)


def unit(a):
    return a / np.maximum(1.0e-9, np.linalg.norm(a, axis=-1, keepdims=True))


def mix(a, b, t):
    return np.array(a) * (1 - t) + np.array(b) * t


def R(a=0, b=0, c=0):
    s, t, u = np.sin(np.radians([a, b, c]))
    h, k, m = np.cos(np.radians([a, b, c]))
    return (
        np.array([[k, 0, t], [0, 1, 0], [-t, 0, k]])
        @ np.array([[1, 0, 0], [0, h, -s], [0, s, h]])
        @ np.array([[m, -u, 0], [u, m, 0], [0, 0, 1]])
    )


def color(c):
    if not isinstance(c, str):
        return c
    return V(*bytes.fromhex(c[:6]), 0, {"g": 2, "m": 1}.get(c[6:], 0))


def tint(c, t):
    d = color(c).copy()
    d[:3] = np.clip(d[:3] * t, 0, 255)
    return d


G = "edae50m"
G2 = "ffe19bm"
Br = "ab6336m"
Ir = "404758m"
St = "8797a7m"
Si = "dadfdem"
D = "1a1926"
Black = "0f0e17"
B = "462733"
L = "784131"
L2 = "ae6145"
W = "f6e6c6"
Red = "bd1832"
H = "fe3e3b"
Mar = "69142b"
Aq = "50ffffg"
Fy = "ff5820g"
Ry = "ff1937g"


class Model:
    """Rigid parts and sockets in a shared bind pose. Each joint owns its pivot."""

    def __init__(self, id):
        self.id = id
        self.t = O
        self.r = I
        self.part = "Torso"
        self.geom = defaultdict(list)
        self.pivots = {}
        self.parents = {}
        self.sockets = {}
        self.frames = {}
        self.feature = 0
        # The eyes' horizontal span in head space: lids, irises and brows store their position
        # across it (0 inner corner, 1 outer corner) for the dialogue expressions.
        self.eye_span = (1.3, 8.3)
        self.eye_spans = {}

    def joint(self, name, pivot, parent="Torso"):
        self.part = name
        self.pivots[name] = self.r @ pivot + self.t
        self.parents[name] = parent

    def socket(self, name, p):
        self.sockets[name] = self.r @ p + self.t

    def frame(self, name, origin, basis=I):
        """A placement for fitted gear: origin plus axes (columns may carry scale or a mirror)."""
        self.frames[name] = (self.r @ origin + self.t, self.r @ np.array(basis, float))

    @contextmanager
    def at(self, p=O, r=I, scale=1, part=None):
        t0, r0, g0 = self.t, self.r, self.part
        self.t = self.r @ p + self.t
        self.r = self.r @ (r * scale)
        if part:
            self.part = part
        yield
        self.t, self.r, self.part = t0, r0, g0

    def add(self, vs, fs, col, smooth=None, flat=False):
        vs = np.array(vs).reshape(-1, 3) @ self.r.T + self.t
        fs = np.asarray(fs, dtype=int).reshape(-1, 3)
        if np.linalg.det(self.r) < 0:
            fs = fs[:, ::-1]
        if smooth is None:
            smooth = 1
        if flat:
            smooth = 0
        self.geom[self.part].append((vs, fs, color(col), smooth, self.feature))

    def rings(self, pts, col, sm=None, close=True, flip=False):
        k, n, _ = pts.shape
        f = indices(k, n, close)
        self.add(pts, f[:, ::-1] if flip else f, col, sm)

    def loop(self, n=0, sharp=1, ph=0):
        n = n or 16
        a = np.arange(n) * 2 * pi / n + radians(ph)
        power = sharp
        x, z = np.sin(a), np.cos(a)
        return np.sign(x) * abs(x) ** power, np.sign(z) * abs(z) ** power

    def loft(self, rows, col, n=0, sm=None, sharp=1, ph=0, fold=0):
        x, z = self.loop(n, sharp, ph)
        if fold:
            f = 1 + fold * (-1.0) ** np.arange(len(x))
            x *= f
            z *= f
        a = np.array([[y, w, d, *([*q, 0, 0][:2])] for y, w, d, *q in rows])[:, :, None]
        pts = np.stack([a[:, 4] + x * a[:, 1], a[:, 0] + x * 0, a[:, 3] + z * a[:, 2]], axis=2)
        self.rings(pts, col, sm, flip=rows[0][0] > rows[-1][0])

    def ball(self, p, h, col, r=I, n=0, sm=None):
        n = n or 16
        lat = 8 if n > 8 else 4 if n <= 6 else 5
        a = np.linspace(-pi / 2, pi / 2, lat + 1)[:, None]
        x, z = self.loop(n)
        y, k = np.sin(a), np.cos(a)
        pts = np.stack([k * x, y + x * 0, k * z], 2) * h
        self.rings(pts @ r.T + p, col, sm)

    def path(self, points, width, col, d=1, n=0, axis=X, sm=None, sharp=1, ph=0):
        p = np.array(points, float)
        tn = unit(np.diff(np.concatenate([p[:1], p, p[-1:]]), axis=0))
        tn = unit(tn[1:] + tn[:-1])
        axis = np.array(axis, float)
        if abs(tn[0] @ axis) > 0.98:
            axis = Z if abs(tn[0, 2]) < 0.8 else Y
        axes = []
        for t in tn:
            f = axis - t * float(t @ axis)
            axis = f / max(1e-6, sqrt(float(f @ f)))
            axes.append(axis)
        a = np.array(axes)
        b = np.cross(a, tn)
        x, z = self.loop(n, sharp, ph)
        wt = np.array(width).reshape(-1, 1, 1)
        dep = np.array(d).reshape(-1, 1, 1)
        pts = p[:, None, :] + wt * (x[None, :, None] * a[:, None, :] + dep * z[None, :, None] * b[:, None, :])
        self.rings(pts, col, sm)

    def rod(self, a, b, w, col, n=0, d=1, axis=X, sm=None):
        self.path([a, b], w, col, d, n or 12, axis, sm)

    def tor(self, p, rad, tube, col, r=I, k=0, n=0, arc=(0, 360)):
        k = k or 32
        a = np.linspace(*np.radians(arc), k + 1)
        self.path(
            np.stack([np.sin(a), np.cos(a), a * 0], 1) * rad @ r.T + p, tube, col, n=n or 8, axis=r[:, 2]
        )

    def box(self, p, h, col, r=I, bev=0):
        with self.at(p, r):
            w, y, d = h
            v = bev
            if v:
                self.loft(
                    [(-y, w - v, d - v), (-y + v, w, d), (y - v, w, d), (y, w - v, d - v)],
                    col,
                    8,
                    0,
                    0.26,
                    22.5,
                )
            else:
                self.loft([(-y, w * sqrt(2), d * sqrt(2)), (y, w * sqrt(2), d * sqrt(2))], col, 4, 0, 1, 45)

    def plate(self, pts, col, deep=1, ridge=1, mid=None):
        p = np.array(pts, float)
        if p.shape[1] == 2:
            p = np.column_stack((p, np.zeros(len(p))))
        c = p.mean(0) if mid is None else np.array(mid)
        if np.sum(p[:, 0] * np.roll(p[:, 1], -1) - np.roll(p[:, 0], -1) * p[:, 1]) < 0:
            p = p[::-1]
        k = len(p)
        f = []
        for i in range(k):
            j = (i + 1) % k
            f.extend([[i, j, 2 * k], [k + j, k + i, 2 * k + 1], [i, k + i, j], [j, k + i, k + j]])
        self.add(np.vstack((p, p - Z * deep, c + Z * ridge, c - Z * deep)), f, col, 0)

    def gem(self, p, w, h, col=Ry, frame=G, r=I):
        with self.at(p, r):
            if frame is not None:
                self.ball(O, (w * 1.36, h * 1.3, w * 0.51), frame, n=4, sm=0)
            self.ball(Z * w * 0.32, (w, h, w * 0.65), col, n=5, sm=0)

    def tube(self, a, b, prof, col, d=1, n=0, axis=X, sm=None, sharp=1, ph=0):
        """A tube on the straight line a -> b. prof holds (t, radius) with t = 0 at a and 1 at b;
        t may run past either end. Every layer of a limb uses the same a and b, so sleeves,
        boots and plates stay concentric and only the radii decide what covers what."""
        a = np.array(a, float)
        b = np.array(b, float)
        pts = [a + (b - a) * t for t, _ in prof]
        self.path(pts, [r for _, r in prof], col, d, n or 14, axis, sm, sharp, ph)

    def shell(self, rows, col, n=28, sm=None, sharp=0.9, bust=None, flip=False):
        """A horizontal-ring loft for torsos and skirts. Each row is (y, half width, front depth,
        back depth[, z offset[, x offset]]). bust = (y, spread, height, x, width) raises two
        soft forms on the front of the rings near that height."""
        a = np.arange(n) * 2 * pi / n
        x, z = np.sin(a), np.cos(a)
        sx = np.sign(x) * np.abs(x) ** sharp
        sz = np.sign(z) * np.abs(z) ** sharp
        pts = []
        for row in rows:
            y, w, df, db = row[:4]
            zc = row[4] if len(row) > 4 else 0
            xc = row[5] if len(row) > 5 else 0
            px = xc + sx * w
            pz = zc + np.where(sz > 0, sz * df, sz * db)
            if bust:
                by, spread, height, bx, bw = bust
                k = height * np.exp(-(((y - by) / spread) ** 2))
                lift = k * (np.exp(-(((px - bx) / bw) ** 2)) + np.exp(-(((px + bx) / bw) ** 2)))
                pz = pz + lift * np.clip(sz, 0, 1) ** 1.5
            pts.append(np.stack([px, np.full(n, float(y)), pz], 1))
        pts = np.array(pts)
        self.rings(pts, col, sm, flip=(rows[0][0] > rows[-1][0]) != flip)

    def mesh(self):
        out = {}
        for name, parts in self.geom.items():
            pos = []
            faces = []
            smooth = []
            cs = []
            k = 0
            tags = []
            for v, f, c, s, feature in parts:
                tags.extend([feature] * len(f))
                pos.append(v)
                faces.append(f + k)
                cs.append(np.tile(c, (len(f), 1)))
                smooth.extend([s] * len(f))
                k += len(v)
            vs = np.vstack(pos)
            f = np.vstack(faces)
            cs = np.vstack(cs)
            s = np.array(smooth)
            p = vs[f]
            normal = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
            ok = (normal**2).sum(1) > 1.0e-12
            f = f[ok]
            norm = unit(normal[ok])
            cs = cs[ok]
            s = s[ok, None, None]
            vn = np.zeros_like(vs)
            for i in range(3):
                np.add.at(vn, f[:, i], norm)
            ns = unit(norm[:, None, :] * (1 - s) + unit(vn)[f] * s)
            ns = np.where((ns**2).sum(2, keepdims=True) < 0.5, norm[:, None, :], ns)
            vs = vs[f].reshape(-1, 3)
            ns = ns.reshape(-1, 3)
            cs = cs.repeat(3, 0)
            control = np.array(tags)[ok].repeat(3)
            inner, outer = self.eye_spans.get(name, self.eye_span)
            corner = np.where(control > 0, np.clip((np.abs(vs[:, 0]) - inner) / (outer - inner), 0, 1), 0)
            # Godot uses clockwise triangle winding. Preserve hard edges and UV seams.
            rows = np.column_stack([vs, ns, cs, control, corner]).astype("<f4")
            packed, idx = np.unique(rows, axis=0, return_inverse=True)
            out[name] = packed, idx.reshape(-1, 3)[:, ::-1].astype("<i4")
        return out


@lru_cache(None)
def indices(k, n, closed):
    i = np.arange((k - 1) * n)
    j = (i + 1) % n + i // n * n
    a = np.stack((i, j, i + n, j, j + n, i + n), 1).reshape(-1, 3)
    if closed:
        i = np.arange(1, n - 1)
        a = np.vstack([a, np.stack([i * 0, i + 1, i], 1), np.stack([i * 0, i, i + 1], 1) + (k - 1) * n])
    return a


def side(s):
    return "R" if s < 0 else "L"


# The fourth component identifies a tint on the assembled outfit.
# RGB 128 means the original pigment. Lighter/darker shades survive the dye.
def pigment(index):
    return V(128, 128, 128, index, 2 if index in (3, 7) else 1 if index in (8, 9) else 0)


SKIN, HAIR, IRIS, CLOTH, EDGE, TEAM, JEWEL, METAL, TRIM, GLOVE, BOOT, LEG = map(pigment, range(1, 13))
