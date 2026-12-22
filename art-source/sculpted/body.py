"""Bodies for Sculpted people: proportions by sex and build, and garment layers that nest.

Every layer of a limb runs on the same centre line (Model.tube), and every torso layer reads
the same rows (Body.torso), so a sleeve, boot or plate only has to be a little wider than what
it covers. Parts that equipment replaces (fists and feet) are separate pieces, and the frames
recorded here let the game fit gear to each body without poking through it.
"""

from math import radians

import numpy as np
from mesh import BOOT, GLOVE, SKIN, Black, I, O, R, S, V, X, Y, Z, mix, side, tint, unit

# Reference envelopes for gear that wraps the torso and hips (Coat, Breastplate, Belt).
# The game scales each piece by the kit's "Chest" or "Hips" frame, measured against these.
CHEST_BAND = (100.0, 134.0)
HIP_BAND = (87.5, 98.0)
# The garment thickness gear assumes under it, over the bare torso and hips.
ENVELOPE = 1.3


class Body:
    """Bind-pose measurements in centimetres for one sex and build.

    build: "std", "broad" (Brawler, Monk, Warden) or "slim" (Thief, Ninja, mages).
    stance: "std", "wide" (fighters) or "narrow" (long robes).
    """

    def __init__(self, sex="m", build="std", stance="std"):
        f = sex == "f"
        self.f = f
        self.sex = sex
        self.build = build
        self.g = {"broad": 1.13, "slim": 0.95}.get(build, 1.0)
        g = self.g
        self.ankle_y = 9.4 if f else 10.0
        self.knee_y = 49.5 if f else 51.0
        self.hip_y = 87.0 if f else 88.0
        self.shoulder_y = 127.0 if f else 129.0
        self.head_y = 153.0 if f else 157.0
        self.sx = (18.8 if f else 22.4) + (2.6 if build == "broad" else -0.7 if build == "slim" else 0)
        self.hx = 8.8 if f else 9.0
        self.fist = (5.0 if f else 6.0) * (1.08 if build == "broad" else 1.0)
        self.foot = 0.86 if f else 1.0  # foot length and width scale
        self.toe = radians(9 if f else 13)  # toes turn out
        self.stance = stance
        self.mantle = V(0, self.shoulder_y + (4 if f else 5), -9 if not f else -8)

    # --- rows -------------------------------------------------------------

    def torso(self, add=0.0, front=0.0, back=0.0, lo=None, hi=None):
        """Torso rings (y, half width, front, back) grown by `add` cm. Optional y cut."""
        g = self.g
        if self.f:
            rows = [
                (82, 18.6, 12.6, 12.8),
                (90, 17.0, 11.8, 12.0),
                (96, 15.0, 10.9, 11.0),
                (101, 13.8, 10.4, 10.7),
                (108, 15.0, 10.9, 11.0),
                (114, 16.4, 11.4, 11.2),
                (120, 17.2, 11.4, 11.0),
                (126, 18.0, 11.0, 10.6),
                (131, 18.6, 10.4, 10.0),
                (135, 16.4, 9.2, 9.0),
                (138.5, 11.0, 8.0, 7.8),
                (141, 6.4, 6.0, 6.0),
            ]
        else:
            rows = [
                (82, 17.6, 12.4, 12.6),
                (90, 17.3, 12.3, 12.4),
                (98, 17.0, 12.4, 12.2),
                (104, 17.4, 12.6, 12.0),
                (112, 19.6, 13.5, 12.0),
                (120, 22.2, 14.4, 12.4),
                (127, 23.4, 14.0, 12.2),
                (132, 23.2, 12.6, 11.4),
                (136.5, 20.0, 10.6, 10.0),
                (140, 13.2, 9.0, 8.6),
                (143, 8.0, 7.4, 7.4),
            ]
        out = []
        for y, w, df, db in rows:
            if (lo is not None and y < lo) or (hi is not None and y > hi):
                continue
            # Broad builds widen the chest more than the waist.
            k = 1 + (g - 1) * min(1.0, max(0.25, (y - 96) / 26))
            out.append((y, w * k + add, df * (1 + (g - 1) * 0.6) + add + front, db * (1 + (g - 1) * 0.6) + add + back))
        return out

    def bust(self, add=0.0):
        """The two soft forms on a woman's chest, as Model.shell's bust argument."""
        if not self.f:
            return None
        return (118.5, 5.2, 3.6 - add * 0.2, 5.4 + add * 0.15, 4.6 + add * 0.3)

    def hips(self, add=0.0, front=0.0, back=0.0):
        if self.f:
            rows = [(73, 18.6, 12.2, 13.6), (79, 19.8, 12.8, 14.2), (85, 19.6, 12.8, 13.8), (91, 17.6, 12.0, 12.6), (97, 15.4, 11.0, 11.4), (102, 14.0, 10.5, 10.8)]
        else:
            rows = [(74, 17.6, 12.4, 13.2), (80, 18.8, 12.8, 13.6), (86, 19.2, 13.0, 13.4), (92, 18.0, 12.6, 12.8), (98, 17.4, 12.4, 12.4), (104, 17.6, 12.7, 12.1)]
        g = 1 + (self.g - 1) * 0.6
        return [(y, w * g + add, df * g + add + front, db * g + add + back) for y, w, df, db in rows]

    def girth_at(self, y, add=0.0):
        """Largest torso or hip ring at height y: (half width, front, back)."""
        best = [0.0, 0.0, 0.0]
        for rows in (self.torso(), self.hips()):
            ys = [r[0] for r in rows]
            if ys[0] <= y <= ys[-1]:
                for k in range(3):
                    best[k] = max(best[k], float(np.interp(y, ys, [r[k + 1] for r in rows])))
        return [v + add for v in best]

    def band(self, lo, hi, add=1.0, steps=4):
        """Rings for a belt or waistband that covers both torso and hips between lo and hi."""
        return [(y, *self.girth_at(y, add)) for y in np.linspace(lo, hi, steps)]

    # --- limbs -------------------------------------------------------------

    def leg(self, s):
        """Hip joint, knee and ankle for side s (+1 left, -1 right)."""
        f = self.f
        hip = V(s * self.hx, self.hip_y, 0)
        spread = {"wide": 1.25, "narrow": 0.72}.get(self.stance, 1.0)
        if self.stance == "squat":
            # Knees out and forward over planted feet: goblins and the shambling dead.
            return hip, V(s * 17.0, self.knee_y + 1, 7.0), V(s * 15.5, self.ankle_y, 3.0 if s < 0 else -2.0)
        if f:
            knee = V(s * 9.8 * spread, self.knee_y, 3.0 if s < 0 else 1.5)
            ankle = V(s * 11.2 * spread, self.ankle_y, 4.0 if s < 0 else -3.0)
        else:
            knee = V(s * 12.2 * spread, self.knee_y, 3.5 if s < 0 else 1.5)
            ankle = V(s * 15.0 * spread, self.ankle_y, 5.0 if s < 0 else -4.0)
        return hip, knee, ankle

    def thigh(self, add=0.0):
        g = 1 + (self.g - 1) * 0.7
        p = [(-0.24, 10.2), (0.0, 10.4), (0.3, 9.7), (0.7, 8.0), (1.0, 6.9), (1.07, 6.8)]
        if self.f:
            p = [(-0.24, 10.0), (0.0, 10.4), (0.3, 9.6), (0.7, 7.4), (1.0, 5.9), (1.07, 5.8)]
        return [(t, r * g + add) for t, r in p]

    def shin(self, add=0.0):
        g = 1 + (self.g - 1) * 0.7
        p = [(-0.09, 6.9), (0.0, 7.0), (0.22, 7.3), (0.5, 6.3), (0.8, 5.1), (1.0, 4.6), (1.1, 4.5)]
        if self.f:
            p = [(-0.09, 5.9), (0.0, 6.0), (0.22, 6.3), (0.5, 5.3), (0.8, 4.2), (1.0, 3.8), (1.1, 3.7)]
        return [(t, r * g + add) for t, r in p]

    def upper(self, add=0.0):
        g = self.g
        p = [(-0.28, 7.0), (-0.05, 8.1), (0.2, 7.9), (0.6, 6.8), (1.0, 6.0), (1.12, 5.8)]
        if self.f:
            p = [(-0.28, 5.6), (-0.05, 6.4), (0.2, 6.1), (0.6, 5.2), (1.0, 4.6), (1.12, 4.4)]
        return [(t, r * g + add) for t, r in p]

    def fore(self, add=0.0):
        g = self.g
        p = [(-0.12, 5.9), (0.25, 6.4), (0.8, 5.0), (1.0, 4.6)]
        if self.f:
            p = [(-0.12, 4.5), (0.25, 4.9), (0.8, 3.8), (1.0, 3.5)]
        return [(t, r * g + add) for t, r in p]


def at_t(prof, t):
    """Radius of a (t, r) profile at t."""
    ts = [p[0] for p in prof]
    return float(np.interp(t, ts, [p[1] for p in prof]))


def cut(prof, t0, t1):
    """The part of a profile between t0 and t1, with interpolated ends."""
    inner = [(t, r) for t, r in prof if t0 < t < t1]
    return [(t0, at_t(prof, t0)), *inner, (t1, at_t(prof, t1))]


def grow(prof, add):
    return [(t, r + add) for t, r in prof]


def perp(ref, axis, fallback=-Y):
    """ref with its component along axis removed, normalised (fallback when parallel)."""
    v = ref - axis * float(ref @ axis)
    if np.linalg.norm(v) < 0.3:
        v = fallback - axis * float(fallback @ axis)
    return unit(v)


def axes(x, y, z, k=1.0):
    return np.column_stack([x * k, y * k, z * k])


def leg_frames(m, b, s, hip, knee, ankle):
    """Sockets and frames for the boots and greaves on one leg. Right-side frames are mirror
    images of the left (negative determinant), because gear is modelled on the left."""
    c, n = np.cos(b.toe), np.sin(b.toe)
    k = b.foot
    m.socket("Foot" + side(s), ankle)
    m.frame("Foot" + side(s), ankle, axes(V(s * c, 0, -n), Y, V(s * n, 0, c), k))
    up = unit(knee - ankle)
    fwd = perp(Z, up)
    lat = unit(np.cross(up, fwd)) * s
    shin = at_t(b.shin(), 0.22) / 7.3
    m.frame("Shin" + side(s), knee, axes(lat, up, fwd, shin))
    m.frame("Ankle" + side(s), ankle, axes(lat, up, fwd, k))


def arm_frames(m, b, s, shoulder, elbow, grip):
    k = b.fist / 6.0
    m.socket("Grip" + side(s), grip)
    m.frame("Grip" + side(s), grip, axes(V(s, 0, 0), Y, Z, k))
    along = unit(elbow - grip)
    fwd = perp(Z, along)
    lat = unit(np.cross(along, fwd)) * s
    wrist = grip + along * b.fist * 0.9
    m.frame("Wrist" + side(s), wrist, axes(lat, along, fwd, k))
    sh = b.sx / 22.4
    m.frame("Shoulder" + side(s), shoulder, axes(V(s, 0, 0), Y, Z, sh))


def fist(m, b, s, grip, col, part=None, knuckle=None):
    """A closed hand around a vertical grip, its own piece so gloves can replace it."""
    f = b.fist
    with m.at(grip, part=part or "Hand" + side(s) + "/hands"):
        m.ball(O, (f * 0.96, f * 1.02, f * 1.0), col)
        for k in range(4):
            m.ball((s * 1.1, (k - 1.5) * f * 0.42, f * 0.6), (f * 0.62, f * 0.24, f * 0.46), knuckle if knuckle is not None else tint(col, 1.1), n=6)
        m.ball((-s * f * 0.62, f * 0.2, f * 0.36), (f * 0.38, f * 0.66, f * 0.5), col, R(20, 0, -s * 18))


def foot(m, b, s, ankle, style, col, sole=Black, trim=None, part=None):
    """Footwear on the ground, in the foot frame (toes out). Its own piece for boot gear."""
    k = b.foot
    a = b.toe * s
    with m.at(ankle, R(0, np.degrees(a), 0), scale=1, part=part or "Shin" + side(s) + "/feet"):
        h = ankle[1]
        if style == "sandal":
            m.loft([(-h, 6.2 * k, 12.6 * k, 4.2 * k), (-h + 1.6, 6.4 * k, 12.8 * k, 4.2 * k)], sole, sharp=0.6)
            m.loft([(-h + 1.4, 5.0 * k, 11 * k, 4.6 * k), (-h + 4.5, 5.4 * k, 10.4 * k, 4.0 * k), (-h + 7.5, 4.6 * k, 6.5 * k, 0.8 * k), (2, 4.2 * k, 4.6 * k, 0)], SKIN, sharp=0.7)
            for z in (2.5, 9):
                m.loft([(-h + 3.2, 5.6 * k, 6.2 * k, z * k), (-h + 4.6, 5.7 * k, 6.0 * k, z * k)], col, sharp=0.6)
            m.tube((0, -2, 0), (0, 3, 0), [(0, 4.6 * k), (1, 4.6 * k)], col)
            return
        if style == "wrap":
            m.loft([(-h, 6.0 * k, 12.4 * k, 4.4 * k), (-h + 1.6, 6.2 * k, 12.6 * k, 4.4 * k)], sole, sharp=0.6)
            m.loft([(-h + 1.2, 5.6 * k, 11.8 * k, 4.6 * k), (-h + 5, 6.0 * k, 11.2 * k, 4.2 * k), (-h + 8, 5.4 * k, 7.0 * k, 1.0 * k), (3, 5.2 * k, 5.4 * k, 0)], col, sharp=0.7)
            for i in range(3):
                m.loft([(-h + 2.6 + i * 2.5, 6.3 * k, 11.0 * k - i, (4.0 - i) * k), (-h + 3.6 + i * 2.5, 6.3 * k, 10.6 * k - i, (4.0 - i) * k)], tint(col, 0.82), sharp=0.7)
            return
        # Boots, shoes and sabatons share one last.
        m.loft([(-h, 7.2 * k, 14.2 * k, 4.6 * k), (-h + 2.2, 7.5 * k, 14.6 * k, 4.6 * k)], sole, sharp=0.55)
        m.loft(
            [
                (-h + 1.8, 7.0 * k, 13.6 * k, 4.8 * k),
                (-h + 5.5, 7.3 * k, 13.2 * k, 4.5 * k),
                (-h + 9.0, 6.8 * k, 9.0 * k, 1.4 * k),
                (2.0, 6.5 * k, 6.8 * k, 0.2 * k),
                (6.5, 6.1 * k, 6.2 * k, 0),
            ],
            col,
            sharp=0.66,
        )
        m.ball((0, -h + 4.6, 11.5 * k), (6.6 * k, 4.2 * k, 6.2 * k), tint(col, 1.06), R(8, 0, 0), sm=0.6)
        if style == "sabaton":
            for i in range(3):
                m.loft([(-h + 4.2 + i * 1.6, 7.6 * k, (13.8 - i * 1.2) * k, (4.6 + i * 0.4) * k), (-h + 5.8 + i * 1.6, 7.0 * k, (12.4 - i * 1.6) * k, (4.6 + i * 0.4) * k)], tint(col, 1.0 + 0.1 * i), sharp=0.6)
        if trim is not None:
            m.loft([(4.2, 6.9 * k, 7.1 * k, 0), (6.4, 6.9 * k, 7.1 * k, 0)], trim, sharp=0.66)


class Rig:
    """Builds the joints of one figure in order, so subclasses only describe the clothes."""

    def __init__(self, m, b):
        self.m = m
        self.b = b
        self.legs = {s: b.leg(s) for s in S}

    def start(self):
        m, b = self.m, self.b
        m.joint("Torso", (0, 90, 0), "")
        m.socket("Head", (0, b.head_y, 2.0))
        m.frame("Head", V(0, b.head_y, 2.0))
        for s in S:
            hip, knee, ankle = self.legs[s]
            m.joint("Thigh" + side(s), hip, "")
            m.joint("Shin" + side(s), knee, "Thigh" + side(s))
            leg_frames(m, b, s, hip, knee, ankle)
        m.joint("Waist", (0, 90, 0), "")
        m.part = "Torso"

    def thigh_tube(self, s, prof, col, d=1.0, sharp=1.0, n=14):
        hip, knee, _ = self.legs[s]
        with self.m.at(part="Thigh" + side(s)):
            self.m.tube(hip, knee, prof, col, d=d, sharp=sharp, n=n)

    def shin_tube(self, s, prof, col, d=1.0, sharp=1.0, n=14):
        _, knee, ankle = self.legs[s]
        with self.m.at(part="Shin" + side(s)):
            self.m.tube(knee, ankle, prof, col, d=d, sharp=sharp, n=n)

    def on_thigh(self, s, t):
        hip, knee, _ = self.legs[s]
        return hip + (knee - hip) * t

    def on_shin(self, s, t):
        _, knee, ankle = self.legs[s]
        return knee + (ankle - knee) * t

    def shin_basis(self, s):
        """Axes on the shin: lateral (out), down the shin, forward."""
        _, knee, ankle = self.legs[s]
        down = unit(ankle - knee)
        fwd = unit(Z - down * float(Z @ down))
        lat = unit(np.cross(fwd, down)) * -s
        return lat, down, fwd

    def thigh_basis(self, s):
        hip, knee, _ = self.legs[s]
        down = unit(knee - hip)
        fwd = unit(Z - down * float(Z @ down))
        lat = unit(np.cross(fwd, down)) * -s
        return lat, down, fwd

    def arm(self, s, elbow, grip):
        """Declare the arm joints for side s and record grips and frames."""
        m, b = self.m, self.b
        shoulder = V(s * b.sx, b.shoulder_y, 0)
        m.joint("Arm" + side(s), shoulder)
        m.joint("Hand" + side(s), elbow, "Arm" + side(s))
        arm_frames(m, b, s, shoulder, elbow, grip)
        wrist = grip + unit(elbow - grip) * b.fist * 0.9
        return shoulder, elbow, wrist, grip

    def upper_tube(self, s, shoulder, elbow, prof, col, d=1.0, n=14, sharp=1.0):
        with self.m.at(part="Arm" + side(s)):
            self.m.tube(shoulder, elbow, prof, col, d=d, n=n, sharp=sharp)

    def fore_tube(self, s, elbow, wrist, prof, col, d=1.0, n=14, sharp=1.0):
        with self.m.at(part="Hand" + side(s)):
            self.m.tube(elbow, wrist, prof, col, d=d, n=n, sharp=sharp)

    def neck(self, col):
        b = self.b
        r = (5.6 if b.f else 7.0) * (1 + (b.g - 1) * 0.6)
        with self.m.at(part="Torso"):
            self.m.tube((0, b.shoulder_y + 1, 0.4), (0, b.head_y - 1.5, 1.6), [(0, r), (0.6, r * 0.96), (1, r * 0.94)], col)
