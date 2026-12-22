"""Job uniforms for Sculpted people. Each job has its own silhouette, built for both sexes.

A design function receives a Rig (body.py) and dresses it joint by joint. Pieces named
"<joint>/<slot>" are hidden while that equipment slot is filled ("<joint>/<slot>.<field>" when
the worn item's recipe has that field), so gear replaces them instead of clipping through.
"""

from math import cos, pi, radians, sin

import numpy as np
from body import Body, Rig, at_t, cut, fist, foot, grow
from heads import bangs, cap, curtain, ears, eyes, face, hat_hair, locks, ponytail, skull
from mesh import (
    BOOT,
    CLOTH,
    EDGE,
    G2,
    GLOVE,
    HAIR,
    IRIS,
    JEWEL,
    L2,
    LEG,
    METAL,
    SKIN,
    TEAM,
    TRIM,
    Aq,
    B,
    Black,
    Br,
    D,
    Fy,
    G,
    I,
    Ir,
    L,
    Mar,
    O,
    R,
    Red,
    Ry,
    S,
    Si,
    St,
    V,
    W,
    X,
    Y,
    Z,
    mix,
    side,
    tint,
    unit,
)

# Enemy colours: uniform, facing, hair, skin, iris. Allied colours live in outfit.gd.
palettes = {
    "squire": [Red, W, "4d2726", "e99a6a", "62bdbag"],
    "knight": [Red, Br, "4b2730", "bd714b", "ffae4fg"],
    "chemist": ["df8226", "c31732", "331f3e", "b36244", "ffb333g"],
    "fletcher": ["a50d26", "f93930", "e26221", "bf7a50", "a4ff6ag"],
    "brawler": ["c42522", "262238", "972619", "904839", "ffb33fg"],
    "wizard": ["4b2679", "a52647", "d5b58f", "a55d40", "ffa93dg"],
    "priest": ["f6d9a1", "a50f25", "302638", "eba875", "77c0efg"],
    "time_caster": ["116571", "be152c", "f0e9ed", "824233", Aq],
    "white_mage": ["f9efdb", "d61832", "e48c96", "ffd1ab", "19afccg"],
    "white_knight": ["eceaf2", "b3263a", "5a3a2a", "d39a6e", "6fb6ffg"],
    "black_knight": ["2a2234", "a8213a", "1c1824", "b47b57", "ff3a3ag"],
    "lancer": ["7d1c2a", "d8b04a", "3a2a2a", "c98a5c", "ffd25ag"],
    "warden": ["5b4636", "a3272f", "40302a", "a56b4b", "ffb347g"],
    "samurai": ["8e1f2c", "1f1d2e", "1b1720", "d09a6c", "ff9f45g"],
    "archer": ["6b4a2e", "a3262f", "6a3d23", "c8885e", "9cff6ag"],
    "ranger": ["4d5a2e", "8a2c24", "3e2c1c", "b47552", "b9ff7ag"],
    "thief": ["6c2a30", "d6a447", "2e2121", "c58a5f", "ffc845g"],
    "ninja": ["2b2233", "b3203a", "141018", "c8946a", "ff5a5ag"],
    "assassin": ["3a1f2b", "9a1b33", "1e1418", "b88466", "ff2b55g"],
    "gunslinger": ["6e4a32", "a8302a", "3b2a24", "c48a5e", "ffd36ag"],
    "warlock": ["2b1838", "b52455", "d8d0e6", "a87a96", "ff4fb5g"],
    "saint": ["fbf3e4", "c0263c", "e9d6a8", "eab08a", "ffe07ag"],
    "monk": ["c9581f", "7a1f2a", "2a1c1c", "b9784e", "ffb84ag"],
    "elf": ["126b53", "afc946", "abdf9f", "d1804b", "55fcacg"],
    "vampire": ["291639", "a3102a", "1c1426", "c1b1ce", Ry],
    "zombie": ["504155", "8e522e", "294841", "99a868", "eefa63g"],
    "brigand": ["791d32", "2e2837", "522b25", "c87649", Fy],
    "brigand_archer": ["583341", "a51b32", "222137", "b96037", "ffad38g"],
    "hedge_mage": ["392458", "951436", "b2a395", "bb835d", "ff66a3g"],
    "goblin": ["692834", "86634d", "12676b", "97a943", "ffbf19g"],
}

# Designs with only one look: monsters with a person's body.
SEXLESS = ("vampire", "zombie", "goblin")
BUILDS = {"brawler": "broad", "monk": "broad", "warden": "broad", "thief": "slim", "ninja": "slim", "assassin": "slim", "goblin": "slim"}
STANCES = {
    "brawler": "wide", "monk": "wide", "warden": "wide", "knight": "wide", "black_knight": "wide", "samurai": "wide",
    "wizard": "narrow", "priest": "narrow", "white_mage": "narrow", "time_caster": "narrow", "warlock": "narrow",
    "saint": "narrow", "hedge_mage": "narrow", "vampire": "narrow", "goblin": "squat", "zombie": "squat",
}


class Look(Rig):
    """Garment helpers shared by the designs."""

    def __init__(self, m, b, job):
        super().__init__(m, b)
        self.job = job
        self.meta = {}
        self.skirts = False

    # --- legs ---------------------------------------------------------------

    def trousers(self, col, shin_end=0.6, add=0.5, thigh_add=None, sharp=1.0, flare=0.0, gather=None):
        """Trouser legs. flare widens them toward the ankle (wide hakama or sailor cut);
        gather closes a flared leg into a cuff of that colour just above shin_end."""
        b = self.b
        for s in S:
            self.thigh_tube(s, grow(b.thigh(), add if thigh_add is None else thigh_add), col, sharp=sharp)
            if shin_end > 0:
                prof = cut(grow(b.shin(), add), -0.09, shin_end)
                if flare:
                    prof = [(t, r + flare * max(0.0, t) ** 0.8) for t, r in prof]
                if gather is not None:
                    r = at_t(b.shin(), shin_end) + add + 1.0
                    prof = [(t, q) for t, q in prof if t < shin_end - 0.12] + [(shin_end - 0.12, at_t(prof, shin_end - 0.12)), (shin_end - 0.03, r - 0.3)]
                    self.shin_tube(s, [(shin_end - 0.07, r - 0.5), (shin_end - 0.06, r), (shin_end, r), (shin_end + 0.01, r - 0.6)], gather)
                self.shin_tube(s, prof, col, sharp=sharp)

    def boots(self, col, top=0.3, add=1.5, cuff=None, cuff_add=2.3, flare=0.0, sharp=0.92):
        """Boot shafts from `top` (0 knee, 1 ankle) into the foot, with an optional cuff."""
        b = self.b
        for s in S:
            prof = grow(cut(b.shin(), top, 1.1), add)
            if flare:
                prof = [(t, r + flare * max(0.0, 1 - (t - top) / 0.25)) for t, r in prof]
            self.shin_tube(s, prof, col, sharp=sharp)
            if cuff is not None:
                r = at_t(b.shin(), top) + cuff_add + flare
                self.shin_tube(s, [(top - 0.035, r - 0.5), (top - 0.02, r), (top + 0.05, r), (top + 0.065, r - 0.7)], cuff, sharp=sharp)

    def shin_band(self, s, t0, t1, add, col, part=None, sharp=0.92):
        b = self.b
        with self.m.at(part=part or "Shin" + side(s)):
            r0, r1 = at_t(b.shin(), t0) + add, at_t(b.shin(), t1) + add
            self.m.tube(self.legs[s][1], self.legs[s][2], [(t0, r0 - 0.4), (t0 + 0.01, r0), (t1 - 0.01, r1), (t1, r1 - 0.4)], col, sharp=sharp)

    def feet(self, style, col, sole=Black, trim=None):
        for s in S:
            foot(self.m, self.b, s, self.legs[s][2], style, col, sole, trim)

    def knee_cop(self, col, trim=None, part="legs", size=1.0):
        """A rounded knee guard over the joint, hidden by greaves."""
        b = self.b
        for s in S:
            lat, down, fwd = self.shin_basis(s)
            r = at_t(b.shin(), 0.0)
            p = self.on_shin(s, 0.03) + fwd * (r - 0.6)
            with self.m.at(part="Shin" + side(s) + ("/" + part if part else "")):
                self.m.ball(p, (r * 0.8 * size, r * 0.72 * size, r * 0.48 * size), col, sm=0.5)
                if trim is not None:
                    self.m.ball(p + fwd * r * 0.32 * size, (r * 0.36 * size, r * 0.34 * size, r * 0.26 * size), trim, n=8, sm=0.3)

    def shin_plate(self, col, trim=None, t0=0.08, t1=0.82, part="legs"):
        """A plate on the front of the shin that follows it, hidden by greaves."""
        b = self.b
        for s in S:
            lat, down, fwd = self.shin_basis(s)
            with self.m.at(part="Shin" + side(s) + ("/" + part if part else "")):
                pts = []
                for t, w in ((t0, 0.55), (t0 + 0.12, 0.95), ((t0 + t1) / 2, 0.85), (t1, 0.42)):
                    r = at_t(b.shin(), t) + 1.6
                    pts.append((t, r, w))
                for i in range(len(pts) - 1):
                    pass
                prof = [(t, r) for t, r, _ in pts]
                c0 = self.on_shin(s, t0)
                c1 = self.on_shin(s, t1)
                self.m.path(
                    [self.on_shin(s, t) + fwd * (r * 0.62) for t, r, _ in pts],
                    [r * w for _, r, w in pts],
                    col,
                    0.34,
                    6,
                    axis=lat,
                    sharp=0.7,
                )
                if trim is not None:
                    self.m.path(
                        [self.on_shin(s, t) + fwd * (r * 0.62 + r * 0.3) for t, r, _ in pts[:3]],
                        [0.6, 0.9, 0.5],
                        trim,
                        1,
                        5,
                    )

    # --- waist --------------------------------------------------------------

    def hips(self, col, add=0.4):
        with self.m.at(part="Waist"):
            self.m.shell(self.b.hips(add), col, n=24, sharp=0.9)

    def belt(self, col, buckle=G, lo=None, hi=None, add=1.0, jewel=None, studs=None, part="Waist/belt"):
        b = self.b
        lo = b.hip_y - 1 if lo is None else lo
        hi = lo + 8.5 if hi is None else hi
        rows = b.band(lo, hi, add)
        with self.m.at(part=part):
            r0 = rows[0]
            r1 = rows[-1]
            self.m.shell([(r0[0], r0[1] - 0.6, r0[2] - 0.6, r0[3] - 0.6), *[(y, w, f, k) for y, w, f, k in rows], (r1[0], r1[1] - 0.6, r1[2] - 0.6, r1[3] - 0.6)], col, n=24, sharp=0.85)
            mid = (lo + hi) / 2
            front = b.girth_at(mid, add)[1]
            if buckle is not None:
                self.m.box((0, mid, front + 0.6), (4.2, (hi - lo) * 0.42, 1.0), buckle, bev=0.6)
                self.m.box((0, mid, front + 1.4), (2.8, (hi - lo) * 0.26, 0.6), tint(col, 0.6))
            if jewel is not None:
                self.m.gem((0, mid, front + 1.9), 1.6, 2.4, jewel)
            if studs is not None:
                w, f, k = b.girth_at(mid, add)
                for a in range(-150, 180, 30):
                    if abs(a) < 20:
                        continue
                    t = radians(a)
                    self.m.ball((sin(t) * (w + 0.3), mid, cos(t) * ((f if cos(t) > 0 else k) + 0.3)), 0.8, studs, n=5)

    def skirt(self, col, length=26, flare=1.0, panels=12, alt=None, top=None, edge=None, sides=None, add=1.2, part=None, tip=0.1, depth=0.25, start=0):
        """Pleated panels from the waist on two hinged halves that follow the thighs."""
        b = self.b
        top = b.hip_y + 1.5 if top is None else top
        self._skirt_joints()
        for k in range(panels):
            a = (k + 0.5) * 360 / panels + start
            t = radians(a)
            u = V(sin(t), 0, cos(t))
            s = 1 if sin(t) >= 0 else -1
            ln = length * (sides if sides is not None and abs(cos(t)) < 0.5 else 1.0)
            pts = []
            widths = []
            for i, y in enumerate(np.linspace(top, top - ln, 5)):
                w, f, kk = b.girth_at(min(y, b.hip_y + 10), 0.6 if i == 0 else add)
                rad = max(w * abs(sin(t)), (f if cos(t) > 0 else kk) * abs(cos(t)))
                if i:
                    rad = self._clear(y, u, rad) + flare * (top - y) * 0.12
                pts.append(u * rad + Y * y)
            seg = 2 * pi * np.linalg.norm(pts[0][[0, 2]]) / panels * 0.62
            widths = [seg, seg * 1.18, seg * 1.25, seg * 1.2, tip]
            c = col if k % 2 == 0 or alt is None else alt
            with self.m.at(part=(part or "Skirt") + side(s)):
                self.m.path(pts, widths, c if k % 2 == 0 else tint(c, 0.86), depth, 4, axis=V(cos(t), 0, -sin(t)))
                if edge is not None:
                    e = [p + u * 0.5 for p in pts[2:]]
                    self.m.path(e, [seg * 1.27, seg * 1.22, tip * 1.2], edge, depth, 4, axis=V(cos(t), 0, -sin(t)))

    def _skirt_joints(self):
        if self.skirts:
            return
        self.skirts = True
        for s in S:
            self.m.joint("Skirt" + side(s), self.legs[s][0], "Waist")
        self.m.part = "Waist"

    def _clear(self, y, u, r):
        """Push a skirt radius out until it clears both thighs at height y."""
        b = self.b
        need = r
        for s in S:
            hip, knee, _ = self.legs[s]
            if y > hip[1] - 2 or y < knee[1] - 4:
                continue
            t = (hip[1] - y) / (hip[1] - knee[1])
            c = hip + (knee - hip) * t
            rr = at_t(b.thigh(), t) + 2.2
            # Distance along u that clears the thigh circle around c.
            cu = c[0] * u[0] + c[2] * u[2]
            perp = abs(c[0] * u[2] - c[2] * u[0])
            if perp < rr:
                need = max(need, cu + np.sqrt(rr * rr - perp * perp))
        return need

    # --- torso --------------------------------------------------------------

    def torso_shell(self, col, add=1.0, lo=None, hi=None, front=0.0, back=0.0, sharp=0.9, part="Torso"):
        b = self.b
        with self.m.at(part=part):
            self.m.shell(b.torso(add, front, back, lo, hi), col, n=28, sharp=sharp, bust=b.bust(add))

    def front_at(self, y, add=1.0, x=0.0):
        """z of the torso's front surface at height y (and x across)."""
        b = self.b
        rows = b.torso(add)
        ys = [r[0] for r in rows]
        w = float(np.interp(y, ys, [r[1] for r in rows]))
        f = float(np.interp(y, ys, [r[2] for r in rows]))
        z = f * max(0.0, 1 - (abs(x) / max(w, 1)) ** 2.2) ** (1 / 2.2)
        bust = b.bust(add)
        if bust:
            by, spread, height, bx, bw = bust
            k = height * np.exp(-(((y - by) / spread) ** 2))
            z += k * (np.exp(-(((x - bx) / bw) ** 2)) + np.exp(-(((x + bx) / bw) ** 2)))
        return z

    def back_at(self, y, add=1.0):
        rows = self.b.torso(add)
        return float(np.interp(y, [r[0] for r in rows], [r[3] for r in rows]))

    def width_at(self, y, add=1.0):
        rows = self.b.torso(add)
        return float(np.interp(y, [r[0] for r in rows], [r[1] for r in rows]))

    def rings(self, col, ys, add=1.35, part="Torso/armor", h=0.7):
        """Thin bands around the torso: quilting, lames or lacing rows."""
        b = self.b
        with self.m.at(part=part):
            for y in ys:
                rows = b.torso(add)
                yy = [r[0] for r in rows]
                w, f, k = (float(np.interp(y, yy, [r[i] for r in rows])) for i in (1, 2, 3))
                self.m.shell([(y - h, w - 0.3, f - 0.3, k - 0.3), (y - h * 0.4, w, f, k), (y + h * 0.4, w, f, k), (y + h, w - 0.3, f - 0.3, k - 0.3)], col, n=28, sharp=0.9, bust=b.bust(add) if b.f else None)

    def strap(self, col, a, c, add=1.6, w=1.6, part="Torso/armor", d=0.4):
        """A strap across the chest from point a to c (x, y) hugging the front surface."""
        pts = []
        for t in np.linspace(0, 1, 7):
            x = a[0] + (c[0] - a[0]) * t
            y = a[1] + (c[1] - a[1]) * t
            pts.append(V(x, y, self.front_at(y, add, x)))
        with self.m.at(part=part):
            self.m.path(pts, [w] * len(pts), col, d, 5, axis=Z)
        return pts

    def neck(self, col=SKIN):
        super().neck(col)

    # --- arms ----------------------------------------------------------------

    def sleeve(self, s, sh, el, wr, col, add=0.8, fore_to=1.0, upper=True, fore=True, sharp=1.0):
        b = self.b
        if upper:
            self.upper_tube(s, sh, el, grow(b.upper(), add), col, sharp=sharp)
        if fore:
            self.fore_tube(s, el, wr, cut(grow(b.fore(), add), -0.12, fore_to), col, sharp=sharp)

    def cuff(self, s, el, wr, col, t0=0.72, t1=1.0, add=1.8, sharp=1.0):
        b = self.b
        r0, r1 = at_t(b.fore(), t0) + add, at_t(b.fore(), t1) + add
        self.fore_tube(s, el, wr, [(t0 - 0.02, r0 - 0.4), (t0, r0), (t1, r1), (t1 + 0.02, r1 - 0.5)], col, sharp=sharp)

    def bell(self, s, el, wr, col, edge=None, flare=6.5, trim=None):
        """A wide sleeve that opens from the elbow."""
        b = self.b
        r = at_t(b.fore(), 0.0) + 1.5
        prof = [(-0.15, r), (0.2, r + flare * 0.25), (0.7, r + flare * 0.8), (0.92, r + flare), (0.96, r + flare * 0.92)]
        self.fore_tube(s, el, wr, prof, col, n=16)
        if edge is not None:
            self.fore_tube(s, el, wr, [(0.8, r + flare * 0.9 + 0.3), (0.82, r + flare * 0.95 + 0.4), (0.96, r + flare + 0.4), (0.98, r + flare)], edge, n=16)
        if trim is not None:
            self.fore_tube(s, el, wr, [(0.78, r + flare * 0.86 + 0.5), (0.785, r + flare * 0.9 + 0.65), (0.81, r + flare * 0.92 + 0.65), (0.815, r + flare * 0.92 + 0.5)], trim, n=16)

    def pauldron(self, s, sh, col, trim=None, layers=3, size=1.0, part=None, gem=None, spikes=None, tilt=10):
        b = self.b
        k = b.sx / 22.4 * size
        with self.m.at(part=part or "Arm" + side(s) + "/armor.shoulder"):
            for i in range(layers):
                y = sh[1] - 5 + i * 5.5 * k
                rx = (11 + i * 1.4) * k
                with self.m.at((s * (b.sx + 3 - i * 1.0) * (1 if i else 1), y, 0), R(0, 0, s * tilt)):
                    self.m.loft([(-3 * k, rx, 12.5 * k), (0, rx + 0.5, 13.2 * k), (6 * k, rx * 0.8, 9.5 * k), (9 * k, rx * 0.25, 4 * k)], tint(col, 1 + 0.08 * i), sharp=0.83)
                    if trim is not None:
                        self.m.loft([(-4 * k, rx + 0.2, 12.7 * k), (-3 * k, rx + 1, 13.6 * k), (-1.6 * k, rx + 0.9, 13.4 * k)], trim, sharp=0.83)
                    if gem is not None and i == layers - 1:
                        self.m.gem((0, 3 * k, 12 * k), 1.6, 2.8, gem)
            if spikes is not None:
                for i in range(3):
                    p = V(s * (b.sx + 6 - i), sh[1] + 6 * k + i, 2 - i * 5)
                    self.m.path([p, p + V(s * 5, 9 - i * 2, -2)], [2.4 * k, 0.05], spikes, n=6)

    def gloves(self, col, cuff=None, knuckle=None):
        for s in S:
            fist(self.m, self.b, s, self.grips[s], col, knuckle=knuckle)

    def hands(self, col=SKIN):
        for s in S:
            fist(self.m, self.b, s, self.grips[s], col)

    def set_arms(self, poses):
        """poses: {s: (elbow, grip)}. Declares joints; returns {s: (shoulder, elbow, wrist)}."""
        self.grips = {}
        out = {}
        for s in S:
            el, gr = poses[s]
            sh, el, wr, gr = self.arm(s, V(*el), V(*gr))
            self.grips[s] = gr
            out[s] = (sh, el, wr)
        return out

    def default_arms(self, right=None, left=None):
        """Relaxed arms, scaled to the body; right/left override (elbow, grip) per side."""
        b = self.b
        poses = {}
        for s in S:
            x = b.sx
            el = (s * (x + 5.5), b.shoulder_y - 23, -2)
            gr = (s * (x + 8.2), b.shoulder_y - 43, 8)
            poses[s] = (el, gr)
        if right:
            poses[-1] = right
        if left:
            poses[1] = left
        return self.set_arms(poses)

    # --- cape, collar --------------------------------------------------------

    def cape(self, col, length=78, width=1.0, edge=None, panels=7, hem=None, tattered=False, z=None, leafy=False):
        b = self.b
        m = self.m
        m.joint("Mantle", b.mantle)
        top_y = b.shoulder_y + 7
        back = self.back_at(top_y - 8, 1.0)
        half = (panels - 1) / 2
        for k in range(panels):
            i = k - half
            x = i * 6 * (b.sx / 22.4) * width
            a = V(x, top_y - abs(i), -back * 0.55 - 5 * (1 - abs(i) / (half + 1)))
            c = V(x * 1.32, top_y - 25, -self.back_at(top_y - 25, 1.0) - 6 + 0.024 * x * x)
            drop = length + abs(i) * 2 - (k % 2) * (9 if tattered else 6 if leafy else 4)
            bot = V(x * 1.63 + 0.0, drop, -32 + 0.023 * x * x - (6 if tattered else 0))
            m.path(
                [a, c, mix(c, bot, 0.7), bot + Y * 7, bot],
                [5.5, 6.9, 8 * width, 7 * width * (0.7 if leafy else 1), 0.15 if not tattered else 2.5],
                tint(col, 1 - 0.14 * (k % 2)),
                0.33,
                6,
            )
            if edge is not None and abs(i) == half:
                m.path([a, c, bot], [1, 1.9, 0.3], edge, n=6)

    def collar(self, col, edge=None, gem=JEWEL, high=0.0, add=1.4):
        """A standing collar on the Insignia joint, grown from the torso rows so it stays outside."""
        b = self.b
        m = self.m
        m.joint("Insignia", (0, b.shoulder_y + 4, 0))
        y0 = b.shoulder_y
        neck = (5.6 if b.f else 7.0) * (1 + (b.g - 1) * 0.6) + 1.6
        rows = []
        for y in (y0 + 3, y0 + 4, y0 + 7, y0 + 10, y0 + 12.5 + high, y0 + 13 + high):
            w = max(self.width_at(y, 1.0) + add, neck)
            f = max(self.front_at(y, 1.0) + add, neck)
            bk = max(self.back_at(y, 1.0) + add, neck)
            rows.append((y, w, f, bk))
        rows[0] = (rows[0][0], rows[0][1] - 1.0, rows[0][2] - 1.0, rows[0][3] - 1.0)
        rows[-1] = (rows[-1][0], rows[-2][1] - 1.0, rows[-2][2] - 1.0, rows[-2][3] - 1.0)
        m.shell(rows, col, n=24, sharp=0.85)
        if edge is not None:
            for s in S:
                pts = []
                for y, x in ((y0 + 10, rows[3][1] * 0.8), (y0 + 6, rows[2][1] * 0.5), (y0 + 3.5, 0)):
                    pts.append(V(s * x, y, self.front_at(y, 1.0, s * x) + add + 0.7))
                m.path(pts, [1.8, 2.2, 1.4], edge, 0.6, 6)
        if gem is not None:
            m.gem((0, y0 + 4, self.front_at(y0 + 4, 1.0) + add + 1.2), 2.6, 3.8, gem)


    def clasp(self):
        """The team jewel at the throat, on the Insignia joint where amulets hang, so every
        uniform shows its side in battle and in dialogue. It sits on whatever is worn there."""
        b = self.b
        m = self.m
        y = b.shoulder_y + 1.5
        z = self.front_at(y, 1.0)
        for part, items in m.geom.items():
            if part.split("/")[0] in ("Torso", "Mantle"):
                for vs, *_ in items:
                    near = vs[(np.abs(vs[:, 0]) < 1.5) & (np.abs(vs[:, 1] - y) < 1.5)]
                    if len(near):
                        z = max(z, float(near[:, 2].max()))
        m.joint("Insignia", (0, b.shoulder_y + 4, 0))
        m.gem((0, y, z + 0.5), 1.7, 2.4, JEWEL)

    # --- long garments ------------------------------------------------------

    def robe(self, col, hem=12.0, flare=1.0, top=None, n=28, part="Waist", sharp=0.95, add=0.0):
        """A long skirt on one rigid joint, from the waist to the hem. The legs take short steps
        inside it (meta step), so it only has to clear their swing. Returns its rows."""
        b = self.b
        top = b.hip_y + 7 if top is None else top
        w0, f0, k0 = b.girth_at(top, 1.6)
        y1 = b.hip_y - 4
        wh, fh, kh = b.girth_at(y1, 2.2)
        ankle = abs(self.legs[1][2][0])
        wb = (ankle + 13) * flare
        db = 25 * flare
        rows = [(top + 0.8, w0 - 0.7, f0 - 0.7, k0 - 0.7), (top, w0, f0, k0), (y1, wh, fh, kh)]
        for t in (0.3, 0.62, 0.9, 1.0):
            y = y1 + (b.ankle_y + 2 - y1) * t
            e = t**0.85
            rows.append((y, wh + (wb - wh) * e, fh + (db - fh) * e, kh + (db - kh) * e))
        # A shorter layer keeps the same flare, so an overskirt always lies outside the robe.
        full = sorted(rows)
        ys = [q[0] for q in full]
        cut_rows = [q for q in rows if q[0] > hem]
        cut_rows.append((hem, *(float(np.interp(hem, ys, [q[i] for q in full])) for i in (1, 2, 3))))
        rows = [(y, w + add, f + add, k + add) for y, w, f, k in cut_rows]
        with self.m.at(part=part):
            self.m.shell(rows, col, n=n, sharp=sharp)
        self.robe_rows = rows
        self.robe_sharp = sharp
        return rows

    def surface(self, rows, y, x=0.0, sharp=0.95, back=False):
        """z of a shell's front (or back) at height y and x across."""
        r = sorted(rows)
        ys = [q[0] for q in r]
        w = float(np.interp(y, ys, [q[1] for q in r]))
        d = float(np.interp(y, ys, [q[3] if back else q[2] for q in r]))
        k = max(0.0, 1 - (abs(x) / max(w, 0.1)) ** (2 / sharp)) ** (sharp / 2)
        return -d * k if back else d * k

    def ring(self, rows, y, col, h=1.0, add=0.5, part="Waist", sharp=0.95, n=28):
        """A band around a shell at height y (hems, sashes, trims)."""
        r = sorted(rows)
        ys = [q[0] for q in r]
        w, f, k = (float(np.interp(y, ys, [q[i] for q in r])) for i in (1, 2, 3))
        with self.m.at(part=part):
            self.m.shell([(y - h, w + add - 0.4, f + add - 0.4, k + add - 0.4), (y - h * 0.5, w + add, f + add, k + add), (y + h * 0.5, w + add, f + add, k + add), (y + h, w + add - 0.4, f + add - 0.4, k + add - 0.4)], col, n=n, sharp=sharp)

    def robe_band(self, col, x, width=2.2, add=0.5, y0=None, y1=None, part="Waist", d=0.3):
        """A vertical band down the robe's front at x (front edges, stoles)."""
        rows = self.robe_rows
        y0 = rows[1][0] if y0 is None else y0
        y1 = rows[-1][0] + 0.5 if y1 is None else y1
        pts = [V(x, y, self.surface(rows, y, x, self.robe_sharp) + add) for y in np.linspace(y0, y1, 7)]
        with self.m.at(part=part):
            self.m.path(pts, [width] * len(pts), col, d, 4, axis=X)

    def hem_points(self, col, count=12, depth=7.0, width=None, alt=None, add=0.3, part="Waist", round_tip=False):
        """Petals or jagged points hanging from the robe's hem."""
        rows = self.robe_rows
        y = rows[-1][0]
        r = sorted(rows)
        ys = [q[0] for q in r]
        w, f, k = (float(np.interp(y + 1, ys, [q[i] for q in r])) for i in (1, 2, 3))
        with self.m.at(part=part):
            for i in range(count):
                a = 2 * pi * (i + 0.5) / count
                u = V(sin(a), 0, cos(a))
                rad = 1 / np.sqrt((sin(a) / (w + add)) ** 2 + (cos(a) / ((f if cos(a) > 0 else k) + add)) ** 2)
                p = u * rad + Y * (y + 2.5)
                q = u * (rad + 1.6) + Y * (y - depth)
                seg = width or 2 * pi * rad / count * 0.62
                c = col if alt is None or i % 2 == 0 else alt
                self.m.path([p, mix(p, q, 0.55), q], [seg, seg * (1.0 if round_tip else 0.8), seg * 0.5 if round_tip else 0.1], c, 0.2, 4, axis=V(cos(a), 0, -sin(a)))

    def coat(self, col, length=40, panels=10, edge=None, flare=1.2, gap=1, vent=True, add=1.6, top=None, alt=None, back=1.0):
        """Long coat skirts on the two thigh-following halves, open at the front (and a back vent)."""
        b = self.b
        top = b.hip_y + 3 if top is None else top
        self._skirt_joints()
        for k in range(panels):
            a = (k + 0.5) * 360 / panels
            if gap and (a < 360 / panels * gap * 0.75 or a > 360 - 360 / panels * gap * 0.75):
                continue
            t = radians(a)
            u = V(sin(t), 0, cos(t))
            s = 1 if sin(t) >= 0 else -1
            pts = []
            ln = length * (1 + (back - 1) * max(0.0, -cos(t)))
            for i, y in enumerate(np.linspace(top, top - ln, 6)):
                w, f, kk = b.girth_at(min(y, b.hip_y + 10), add if i == 0 else add + 0.6)
                rad = max(w * abs(sin(t)), (f if cos(t) > 0 else kk) * abs(cos(t)))
                if i:
                    rad = self._clear(y, u, rad) + flare * (top - y) * 0.13
                pts.append(u * rad + Y * y)
            seg = 2 * pi * np.linalg.norm(pts[0][[0, 2]]) / panels * 0.6
            c = col if alt is None or k % 2 == 0 else alt
            with self.m.at(part="Skirt" + side(s)):
                self.m.path(pts, [seg, seg * 1.15, seg * 1.22, seg * 1.25, seg * 1.25, seg * 1.2], c if k % 2 == 0 else tint(c, 0.92), 0.22, 4, axis=V(cos(t), 0, -sin(t)))
                if edge is not None:
                    self.m.path([p + u * 0.4 for p in pts[-2:]], [seg * 1.27, seg * 1.22], edge, 0.24, 4, axis=V(cos(t), 0, -sin(t)))

    def flaps(self, col, length=34, width=9.0, edge=None, back=True, front=True, emblem=None, top=None, add=2.0):
        """Front and back cloth panels (tabards, aprons, loincloths) on the Front and Back joints,
        which swing out with whichever thigh leads, so the legs never pass through them."""
        b = self.b
        m = self.m
        top = b.hip_y + 4 if top is None else top
        for name, sgn, on in (("Front", 1, front), ("Back", -1, back)):
            if not on:
                continue
            w0, f0, k0 = b.girth_at(top, add)
            z0 = sgn * (f0 if sgn > 0 else k0)
            m.joint(name, (0, b.hip_y + 2, z0), "Waist")
            pts = []
            for i, y in enumerate(np.linspace(top, top - length, 5)):
                ht = b.hip_y - y
                z = z0 + sgn * (max(0.0, ht) * 0.18 + 1.2 * (i > 0))
                pts.append(V(0, y, z))
            ws = [width, width * 1.04, width * 1.06, width * 1.08, width * 1.04]
            m.path(pts, ws, col, 0.08, 4, axis=X)
            if edge is not None:
                m.path([p + V(0, 0, sgn * 0.35) for p in pts[-2:]], [ws[-2] + 0.3, ws[-1] + 0.3], edge, 0.12, 4, axis=X)
            if emblem is not None and sgn > 0:
                m.gem(pts[1] + V(0, 0, 0.9), 2.6, 3.4, emblem)

    def chest_panel(self, col, y0, y1, w=10.0, add=2.2, back=False, part="Torso/armor", d=0.12):
        """A stiff cloth panel over the chest or back (the top of a tabard or apron bib)."""
        pts = []
        for y in np.linspace(y0, y1, 6):
            z = (-(self.back_at(y, add)) if back else self.front_at(y, add, 0.0))
            pts.append(V(0, y, z))
        ws = [w * (0.9 if i in (0, 5) else 1.0) for i in range(6)]
        with self.m.at(part=part):
            self.m.path(pts, ws, col, d, 4, axis=X)
        return pts

    # --- accessories ----------------------------------------------------------

    def quiver(self, col, fletch=W, alt=TEAM, x=10.0, tilt=-22.0, y=120.0):
        b = self.b
        z = -self.back_at(y, 1.0) - 4.6
        with self.m.at((x, y, z), R(-10, 0, tilt), part="Torso/prop"):
            self.m.rod((0, -34, 0), (0, 13, 0), 6.4, col, n=10)
            self.m.rod((0, 12, 0), (0, 16, 0), 7.0, G, n=10)
            self.m.rod((0, -30, 0), (0, -27, 0), 6.8, G, n=10)
            for k in range(4):
                a = V(-4.5 + 3 * k, 14, (-1) ** k * 2.6)
                u = a + V(k * 2.6 - 3.9, 22 + 3 * (k % 2), 0)
                self.m.rod(a, u, 0.7, B, n=4)
                self.m.path([u - Y * 9, u - Y * 5, u + Y * 2], [0.5, 2.3, 0.1], alt if k % 2 else fletch, 0.5, 4)
        self.strap(L, (12 + x * 0.3, b.shoulder_y + 3), (-b.sx * 0.55, b.hip_y + 10), w=1.4, part="Torso/prop")

    def satchel(self, col, s=-1, flap=None):
        b = self.b
        y = b.hip_y - 2
        w, f, k = b.girth_at(y, 2.4)
        with self.m.at((s * (w + 1.5), y, 2.0), R(0, s * 80, 0), part="Waist/prop"):
            self.m.box(O, (5.5, 5.0, 2.4), col, bev=1.0)
            self.m.box((0, 2.4, 1.2), (5.8, 2.8, 1.8), flap if flap is not None else tint(col, 0.8), bev=0.6)
            self.m.ball((0, 1.2, 3.0), 0.8, G, n=6)
        self.strap(tint(col, 0.85), (-s * 15, b.shoulder_y + 2), (s * (w - 2), b.hip_y + 6), w=1.3, part="Torso/prop")

    def vials(self, s=1, colors=(Aq, JEWEL)):
        b = self.b
        y = b.hip_y + 1
        w, f, k = b.girth_at(y, 2.0)
        for i, c in enumerate(colors):
            a = radians(30 + i * 22) * s
            p = V(sin(a) * (w + 0.8), y, cos(a) * (f + 0.8))
            with self.m.at(p, R(0, np.degrees(a), 0), part="Waist/prop"):
                self.m.loft([(-7, 0, 0), (-5.6, 2.3, 2.3), (-1, 2.4, 2.4), (0.6, 1.3, 1.3), (3, 1.3, 1.3)], c, 8)
                self.m.rod((0, 2.6, 0), (0, 4.4, 0), 1.6, Br, n=6)

    def scarf(self, col, tails=2, length=48.0, wrap=True, edge=None, width=4.6):
        """A scarf wound at the throat with tails streaming behind on the Mantle joint."""
        b = self.b
        m = self.m
        y0 = b.shoulder_y + 6
        if wrap:
            neck = (5.6 if b.f else 7.0) * (1 + (b.g - 1) * 0.6)
            with m.at(part="Torso"):
                for i in range(2):
                    y = y0 + i * 3.2 - 1
                    r = neck + 2.6 - i * 0.4
                    m.shell([(y - 1.8, r - 0.6, r - 0.6, r - 0.6, 0.4), (y - 1.2, r, r, r, 0.4), (y + 1.2, r, r, r, 0.4), (y + 1.8, r - 0.6, r - 0.6, r - 0.6, 0.4)], tint(col, 1 - 0.1 * i), n=16, sharp=0.9)
        if "Mantle" not in m.pivots:
            m.joint("Mantle", b.mantle)
        for i in range(tails):
            x = (i - (tails - 1) / 2) * 6
            a = V(x * 0.6, y0, -6)
            c = V(x * 1.2 + 3, y0 - length * 0.35, -20 - i * 2)
            e = V(x * 1.6 + 6, y0 - length, -24 - i * 3)
            m.path([a, c, e], [width, width * 1.08, width * 0.9], tint(col, 1 - 0.12 * i), 0.3, 6, axis=X)
            if edge is not None:
                m.path([mix(c, e, 0.8), e + V(0, -1.5, -0.3)], [width * 0.98, width * 0.92], edge, 0.34, 6, axis=X)

    def sash(self, col, y=None, tails=True, s=1, h=3.2, add=1.8):
        """A wide cloth sash around the waist with knotted tails on one hip."""
        b = self.b
        y = b.hip_y + 4 if y is None else y
        rows = b.band(y - h, y + h, add)
        with self.m.at(part="Waist/belt"):
            r0, r1 = rows[0], rows[-1]
            self.m.shell([(r0[0], r0[1] - 0.6, r0[2] - 0.6, r0[3] - 0.6), *rows, (r1[0], r1[1] - 0.6, r1[2] - 0.6, r1[3] - 0.6)], col, n=24, sharp=0.88)
            if tails:
                w, f, k = b.girth_at(y, add)
                a = radians(52) * s
                p = V(sin(a) * (w + 0.6), y, cos(a) * (f + 0.6))
                self.m.ball(p, (2.6, 2.4, 1.6), tint(col, 1.1))
        if tails:
            with self.m.at(part="Waist/belt"):
                for i in range(2):
                    q = p + V(s * (1.5 + i * 1.6), -1.5, 1.2 - i * 0.8)
                    self.m.path([q, q + V(s * (2 + i), -9, 1), q + V(s * (2.5 + i * 2), -19 - i * 4, 0)], [2.3, 2.6, 1.6], tint(col, 1 - 0.1 * i), 0.3, 4, axis=V(1, 0, 0))

    def bandolier(self, col, ammo=G, s=-1):
        b = self.b
        pts = self.strap(col, (s * 15, b.shoulder_y + 2), (-s * (b.sx * 0.62), b.hip_y + 9), w=2.2)
        with self.m.at(part="Torso/armor"):
            for p in pts[1:-1]:
                self.m.box(p + V(0, 0, 0.9), (1.0, 1.8, 0.9), ammo, bev=0.3)

    def beads(self, col, big=None, count=16):
        """A string of prayer beads hanging around the neck."""
        b = self.b
        with self.m.at(part="Torso/armor"):
            for i in range(count):
                a = (i / (count - 1) - 0.5) * 2.3
                x = sin(a) * (b.sx * 0.55)
                y = b.shoulder_y + 6 - (1 - cos(a)) * 0 - abs(sin(a * 0.5)) * 0 - (1 - abs(a) / 1.15) * 14
                z = self.front_at(y, 2.0, x) + 0.8 if y < b.shoulder_y + 2 else 6.5
                self.m.ball((x, y, z), 1.2 if i != count // 2 else 2.2, big if (big is not None and i == count // 2) else col, n=6)


    def band(self, col, lo, hi, add=0.9, part="Torso"):
        """A torso band (wrap top, cummerbund) that tapers into the body at both edges."""
        rows = self.b.torso(add, lo=lo, hi=hi)
        if len(rows) < 2:
            rows = [(y, *self.b.girth_at(y, add)) for y in np.linspace(lo, hi, 4)]
        r0, r1 = rows[0], rows[-1]
        with self.m.at(part=part):
            self.m.shell([(r0[0] - 0.4, r0[1] - 0.7, r0[2] - 0.7, r0[3] - 0.7), *rows, (r1[0] + 0.4, r1[1] - 0.7, r1[2] - 0.7, r1[3] - 0.7)], col, n=28, sharp=0.9, bust=self.b.bust(add))

    def waist_belt(self):
        """Belt placement for tunics: on the hips for men, cinched at the natural waist for
        women, outside a worn coat so it still reads."""
        if not self.b.f:
            return {}
        return dict(lo=96.5, hi=103.0, add=2.7)

    def hat(self, fn, *args, hair="under", women=None, men=None, **kw):
        """Headwear in head space on the kit's Hat piece. hair: "base" (the unit's usual cut
        under it), "short" (the short cut), "under" (only HatHair) or "none". HatHair, in the
        given style for each sex, goes on unnamed units."""
        with self.m.at(part="Hat"):
            fn(self.m, *args, **kw)
        self.meta["hair"] = hair
        style = women if self.b.f else men
        if style:
            hat_hair(self.m, style)


# --- designs ----------------------------------------------------------------------


def people(m, sex):
    from foes import FOES
    from jobs import DESIGNS

    j = m.id.split("~")[0]
    b = Body(sex, BUILDS.get(j, "std"), STANCES.get(j, "std"))
    look = Look(m, b, j)
    look.start()
    design = DESIGNS.get(j) or FOES.get(j) or DESIGNS["squire"]
    design(look)
    if "Insignia" not in m.pivots and j != "zombie":
        look.clasp()
    look.meta.setdefault("mantle", [float(v) for v in b.mantle])
    m.meta = look.meta
