"""Job headwear in head space: origin at the head socket, +Z forward. The skull is about 10.5 cm
across, the face front at z 10.5, the eyes at y 0.2 and the crown at y 14. Hair caps reach
about 12.5 cm out, so bands and brims start there."""

from math import cos, pi, sin

from heads import cap
from mesh import CLOTH, EDGE, G2, HAIR, JEWEL, METAL, TEAM, TRIM, Aq, B, Black, Fy, G, Ir, L, L2, Mar, O, R, S, Si, V, W, X, Y, Z, mix, tint


def side_plate(m, s, x, outline, col, deep=1.2, ridge=0.8):
    """A flat plate on the side of the head (cheek guards, ear flaps). outline holds (z, y)."""
    with m.at((s * x, 0, 0), R(0, s * 90, 0)):
        m.plate([(-s * z, y) for z, y in outline], col, deep, ridge)


def back_guard(m, col, y=-2.0, h=5.5, r=13.8, spread=11.6, flare=0.0, d=0.16):
    """A curved plate or flap around the back of the head (neck guards, hood backs)."""
    pts = [V(cos(a) * spread, y, -abs(sin(a)) * r) for a in [pi * (i / 6.0) for i in range(7)]]
    m.path(pts, [h] * 7, col, d, 4, axis=Y)


def plume(m, col, base=(0, 18, -2), strands=9, spread=0.9, length=1.0):
    m.rod(V(*base) - Y * 3, V(*base) + Y * 5, 3.6, TRIM)
    for i in range(strands):
        x = (i - strands // 2) * spread
        h = i * 0.8
        q = V(*base)
        m.path(
            [q + Y * 4, q + V(x, 11 + h, -2), q + V(x * 1.5, 10 + h, -13 * length), q + V(x * 1.6, 3 + h, -24 * length), q + V(x * 1.5, (-16 + 1.7 * h) * length, -28 * length - h), q + V(x, (3 * h - 33) * length, -24 * length - 2 * h)],
            [2, 3.5, 4.6, 3.4, 2.4, 0.1],
            tint(col, 0.64 + i * 0.073),
            0.85,
            6,
        )


# --- the first jobs ---------------------------------------------------------------


def beret(m):
    cap(m)
    m.loft([(4, 11, 12), (6, 12.6, 13), (9, 12, 13)], B, 12)
    m.loft([(6, 12.6, 13), (9, 17, 14, -1, 2), (13, 17, 14, -2, 4), (16, 10, 10, -1, 3), (17, 1, 2, 0, 4)], CLOTH, 12)
    m.path([(-8, 7, 11), (-14, 14, 7), (-22, 23, -2)], [1, 3.4, 0.01], W, 0.4, 4, axis=Y)
    m.gem((-8, 8, 11), 2.6, 3.6, TEAM)


def knight_helm(m):
    """An open bascinet with cheek guards, a nasal and a plume: the face stays visible."""
    m.loft([(1.5, 12.6, 13.2), (5, 13.4, 14.0), (10, 12.6, 13.1), (14.5, 9.4, 9.8), (17.5, 4.2, 4.6), (18.8, 0.4, 0.4)], METAL, 16, sharp=0.92)
    m.loft([(1.2, 13.1, 13.7), (2.4, 13.8, 14.4), (3.8, 13.7, 14.3)], TRIM, 16)
    m.path([(0, 3.2, 14.2), (0, 0.5, 13.6), (0, -2.6, 13.0)], [1.2, 1.0, 0.7], METAL, 0.6, 5)
    for s in S:
        side_plate(m, s, 11.8, [(10.2, 2.4), (1.0, 2.6), (0.4, -6.8), (4.6, -12.0), (9.0, -8.6)], METAL)
        m.ball((s * 12.6, -1.5, 5.0), 1.0, TRIM, n=6)
    back_guard(m, METAL, y=-2.5, h=5.2, r=14.2, spread=12.2)
    plume(m, TEAM)
    m.gem((0, 7.5, 14.2), 2.0, 3.0, TEAM)


def goggles(m):
    m.loft([(4.6, 12.5, 13.3), (5.6, 12.9, 13.7), (7.6, 12.6, 13.4), (8.4, 12.1, 12.9)], TEAM, 16)
    for s in S:
        with m.at((s * 5.4, 10.6, 11.6), R(-30, 22 * s, 0)):
            m.rod((0, 0, -2.5), (0, 0, 2.6), 4.4, Ir, 12)
            m.tor((0, 0, 2.6), 4.1, 0.9, G)
            m.ball((0, 0, 2.6), (3.7, 3.7, 1.4), "147d89m", n=12)
            m.rod((-1.6, 2.0, 3.9), (-2.4, 0.8, 3.9), 0.45, Aq)
    m.rod((-1.6, 11.2, 14.6), (1.6, 11.2, 14.6), 0.9, Ir)


def fletcher_hood(m, col=CLOTH, edge=EDGE, feather=True, mask=False):
    m.loft([(-11, 13, 9, -6), (2, 15, 11, -5), (10, 14, 13, -4), (17, 9, 9, -5), (20, 1, 1, -12)], col, 12)
    for s in S:
        m.path([(0, 7, 15), (s * 9, 7, 11), (s * 13, 1, 6), (s * 14, -9, 2), (s * 16, -21, 4)], [2, 4.4, 5.6, 6, 9], col, 0.93, 7)
        m.path([(0, 6, 15), (s * 9, 5, 14), (s * 12, 0, 10), (s * 12, -12, 10), (s * 16, -18, 12)], [0.24, 1.1, 0.96, 1.3, 0.2], edge, n=6)
    m.plate([(-14, 7, 8), (0, 5, 16), (14, 7, 8), (8, 15, 5), (0, 20, -4), (-8, 15, 5)], col, 4, 4, (0, 13, 10))
    if feather:
        m.path([(10, 8, 9), (16, 16, 2), (24, 28, -4)], [0.7, 4, 0.02], W, 0.33, 4, Y)
    m.gem((0, 9, 16), 1.9, 3, G2)
    if mask:
        # A bandit's scarf over the nose and mouth.
        m.path([(-10, -3, 6), (0, -6, 11), (10, -3, 6)], [3, 6, 3], Mar, 0.58, 7, Y)
    else:
        m.path([(-9.5, -11.5, 2.5), (0, -14.5, 9.6), (9.5, -11.5, 2.5)], [2.6, 3.4, 2.6], Mar, 0.6, 7, Y)


def high_tail(m, band=TEAM):
    """A high ponytail through a gold ring, with a headband."""
    m.rod((0, 12, -4), (0, 19, -6), 4.5, G)
    for i in range(5):
        m.path([(0, 18, -6), (i - 2, 25, -9 - i), (i * 2 - 4, 25, -20), (i * 2 - 5, 6 - i * 2, -34)], [3, 4, 5, 0.02], tint(HAIR, 1.32 - 0.11 * i), 0.91, 7)


def headband(m, col, y=6.0, tails=True, knot=-1):
    m.loft([(y - 1.5, 12.2, 12.9), (y - 0.7, 12.6, 13.3), (y + 0.7, 12.6, 13.3), (y + 1.5, 12.2, 12.9)], col, 16)
    if tails:
        q = V(knot * 3, y, -13.2)
        m.ball(q, (1.8, 1.6, 1.4), tint(col, 1.1), n=6)
        for i in range(2):
            m.path([q, q + V(knot * (2 + i * 2), -6, -3), q + V(knot * (3 + i * 4), -15 - i * 3, -5)], [1.4, 1.6, 0.9], tint(col, 1 - 0.1 * i), 0.3, 4, axis=X)


def wizard_hat(m, droop=0.0, patch=None):
    m.loft([(5, 25, 23), (6, 28, 25), (8, 24, 22), (10, 14, 15)], CLOTH, 16, fold=0.046)
    m.loft([(5, 27, 24), (6.3, 28.6, 25.7), (7, 28, 25)], G, 16, fold=0.046)
    m.loft([(6, 15, 16), (17, 12, 12, -2), (30, 7, 8, -6, 2 + droop), (36 - droop * 0.8, 4, 4, -9 - droop, 7 + droop * 2.5), (33 - droop * 1.6, 0.1, 0.1, -14 - droop, 17 + droop * 3.5)], CLOTH, 10)
    m.loft([(8, 15.3, 16.3), (13, 13.7, 14.7, -0.8)], EDGE, 14)
    m.gem((0, 11, 15.6), 3, 5, "cd67ffg")
    if patch is not None:
        m.box((7, 20, 9), (3.2, 3.2, 0.8), patch, R(-15, 30, 10), bev=0.4)
    else:
        for s in S:
            for i in range(3):
                m.gem((s * (i * 3 + 1), 24 - i * 3, 5 + i * 1.2), 0.72, 1.8, G2, None)


def mitre(m):
    m.loft([(4, 12, 13), (9, 14, 14), (20, 13, 11), (30, 1.5, 6)], W, 8)
    for s in S:
        m.plate([(0, 5, 15), (s * 13, 9, 9), (s * 12, 23, 6), (0, 32, 8)], W, 2, 1.1)
        m.path([(0, 4, 16), (s * 12, 11, 10), (s * 17, 25, 3)], [1.6, 2.4, 0.15], G, 0.77, 5, Y)
        m.path([(s * 10, 8, -7), (s * 15, -4, -10), (s * 19, -32, -14), (s * 27, -46, -12)], [3, 4.5, 4, 0.02], EDGE, 0.35, 5)
    m.gem((0, 16, 14), 4, 7, JEWEL)


def clock_cap(m):
    m.loft([(4, 12, 14), (8, 14, 15), (14, 13, 13), (18, 9, 10), (19, 0, 0)], CLOTH)
    m.tor((0, 10, 1), 18, 1.15, G, R(64, 0, -30))
    m.rod((0, 9, 10), (0, 9, 15), 8, EDGE, 20)
    m.tor((0, 9, 15), 8, 1, G2)
    for i in range(12):
        a = V(sin(i * pi / 6), cos(i * pi / 6), 0)
        m.rod((0, 9, 15) + a * 5.8, (0, 9, 15) + a * 7, 0.43, G2, n=4)
    for t in [(-3, 11, 16), (2, 14, 16)]:
        m.rod((0, 9, 16), t, 0.55, W)
    m.gem((0, 9, 16), 1, 1, Aq)


def petal_crown(m):
    m.loft([(4.4, 12.3, 13.0), (5.6, 12.7, 13.4), (6.8, 12.3, 13.0)], EDGE, 16)
    for i in range(9):
        with m.at(r=R(0, 40 * i, 0)):
            ln = 21 if i % 3 == 0 else 14
            m.path([(0, 6, 11.5), (0, 13, 12.6), (0, ln + 3, 15)], [2.8, 5.5, 0.02], CLOTH, 0.51, 5)
            m.path([(0, 7, 12.4), (0, 12, 15.2), (0, ln, 15.8)], [0.7, 1, 0.01], G, 0.7, 4)
    m.gem((0, 8, 15.3), 3, 5, JEWEL)


# --- advanced jobs ----------------------------------------------------------------


def winged_circlet(m):
    m.loft([(5.0, 12.3, 13.0), (6.0, 12.6, 13.3), (7.0, 12.3, 13.0)], G, 18)
    m.gem((0, 6.4, 13.6), 1.8, 2.8, TEAM)
    for s in S:
        for i in range(3):
            a = V(s * 12.2, 7 - i * 0.6, 3 - i * 2.2)
            e = a + V(s * (6 + i * 2.2), 9 + i * 3.5 - i * i * 0.6, -4 - i * 2.5)
            m.path([a, mix(a, e, 0.5) + V(s * 1.2, 0.5, 0), e], [1.8, 2.8, 0.1], W if i else G2, 0.45, 5, Y)


def horned_helm(m):
    """A closed helm with horns. A T-shaped opening keeps the eyes visible."""
    m.loft([(2.4, 12.8, 13.4), (6, 13.5, 14.0), (11, 12.6, 12.9), (15, 9.0, 9.4), (18, 3.0, 3.4), (18.8, 0.3, 0.3)], METAL, 16, sharp=0.88)
    m.loft([(-13.5, 9.0, 9.8, 1.5), (-9, 12.2, 13.3, 0.8), (-2.6, 13.2, 14.0, 0.2), (-2.4, 12.6, 13.4, 0.2)], METAL, 16, sharp=0.88)
    for s in S:
        side_plate(m, s, 12.4, [(12.6, 3.2), (4, 3.4), (3.6, -3.0), (12.8, -3.0)], METAL, 1.6, 0.6)
        m.path([(s * 3.2, 3.0, 14.2), (s * 6.4, 2.6, 13.3), (s * 9.6, 2.0, 11.6)], [1.0, 1.2, 0.9], METAL, 0.8, 5)
        m.path([(s * 12, 8, 2), (s * 19, 13, -1), (s * 24, 22, -5), (s * 22, 33, -9), (s * 17, 40, -10)], [3.8, 3.6, 2.8, 1.6, 0.1], TRIM, n=8)
        for i in range(3):
            m.rod((s * (4 + i * 2.2), -5.5 - i * 1.2, 13.6 - i * 0.8), (s * (4 + i * 2.2), -7.5 - i * 1.2, 13.4 - i * 0.8), 0.5, Black, n=4)
    m.path([(0, 18.6, 0), (0, 15, 9), (0, 8, 13.6), (0, 3.0, 14.4)], [1.4, 1.4, 1.2, 1.0], TRIM, 0.7, 5)
    m.gem((0, 9, 14.2), 1.7, 2.6, JEWEL)


def fin_helm(m):
    """A sallet with a tall fin crest and a long, swept neck guard."""
    m.loft([(2.0, 12.6, 13.6, -0.6), (6, 13.2, 14.2, -0.8), (11, 12.2, 13.0, -1), (15, 8.6, 9.6, -1.4), (17.6, 2.6, 3.4, -2), (18.2, 0.3, 0.4, -2)], METAL, 16, sharp=0.9)
    m.loft([(1.6, 13.1, 14.1, -0.6), (2.8, 13.7, 14.7, -0.6), (4.0, 13.6, 14.6, -0.6)], TRIM, 16)
    with m.at((0, 0, 0), R(0, 90, 0)):
        m.plate([(-12, 14), (-2, 20), (8, 27), (20, 25), (24, 18), (16, 12), (4, 13)], TRIM, 0.8, 0.5)
    for s in S:
        side_plate(m, s, 12.0, [(9.6, 2.0), (0.6, 2.2), (0.0, -5.6), (6.4, -8.6), (9.0, -6.2)], METAL)
        m.path([(s * 12.6, 2, -3), (s * 15, -4, -12), (s * 13, -9, -21)], [3.6, 3.0, 0.3], METAL, 0.3, 5, axis=Z)
    back_guard(m, METAL, y=-3.5, h=5.5, r=15.2, spread=12.6)
    m.path([(0, 1.5, -15), (0, -5, -21), (0, -10, -25)], [8.5, 7.5, 2.0], METAL, 0.12, 4, axis=X)
    m.gem((0, 7, 14.6), 2.2, 3.2, TEAM)


def barrel_helm(m):
    """A flat-topped great helm with an eye slit and breathing holes."""
    m.loft([(2.8, 13.0, 13.6), (8, 13.4, 14.0), (14, 13.2, 13.8), (16.5, 12.6, 13.2), (17.4, 9.0, 9.6), (17.8, 0.3, 0.3)], METAL, 16, sharp=0.72)
    m.loft([(-15.5, 12.6, 13.0, 0.8), (-10, 13.6, 14.0, 0.6), (-3.0, 13.8, 14.2, 0.4), (-2.6, 13.2, 13.6, 0.4)], METAL, 16, sharp=0.72)
    for s in S:
        side_plate(m, s, 13.2, [(12.6, 3.2), (6.4, 3.4), (6.0, -3.2), (12.8, -3.2)], METAL, 2.0, 0.6)
        for i in range(4):
            m.ball((s * (3 + (i % 2) * 2.2), -7 - (i // 2) * 2.6, 14.0), 0.55, Black, n=4)
    m.path([(0, 17.8, 0), (0, 16, 10), (0, 9, 14.2), (0, 3.2, 14.6)], [1.6, 1.6, 1.4, 1.2], TRIM, 0.6, 5)
    m.path([(0, -3.2, 14.6), (0, -9, 14.6), (0, -15, 13.8)], [1.4, 1.4, 1.2], TRIM, 0.6, 5)
    m.loft([(2.4, 13.4, 14.0), (3.4, 13.9, 14.5), (4.4, 13.8, 14.4)], TRIM, 16, sharp=0.72)
    m.loft([(-4.0, 14.1, 14.5), (-3.0, 14.3, 14.7), (-2.0, 14.0, 14.4)], TRIM, 16, sharp=0.72)


def kabuto(m):
    """A low lacquered bowl with a flared neck guard, turned-back wings and a crescent."""
    m.loft([(3.0, 12.8, 13.4), (7, 13.4, 13.9), (12, 12.0, 12.4), (15.5, 7.0, 7.4), (17, 0.5, 0.5)], METAL, 16, sharp=0.9)
    for i in range(10):
        a = 2 * pi * i / 10
        m.path([(sin(a) * 12.8, 4, cos(a) * 13.3), (sin(a) * 11.0, 13, cos(a) * 11.4), (sin(a) * 3, 17, cos(a) * 3)], [0.45, 0.45, 0.3], tint(METAL, 1.2), n=4)
    m.loft([(2.4, 13.2, 13.8), (3.4, 14.2, 14.8), (4.2, 13.9, 14.5)], TRIM, 16)
    for k in range(3):
        y = 2 - k * 3.6
        r = 14.2 + k * 2.6
        pts = [V(cos(a) * r, y, -abs(sin(a)) * r * 0.98) for a in [pi * (i / 8.0) for i in range(9)]]
        m.path(pts, [2.0] * 9, tint(METAL, 1 - 0.07 * k), 0.24, 4, axis=Y)
        m.path([p + V(0, -1.6, 0) for p in pts], [0.45] * 9, TEAM, 1, 4)
    for s in S:
        with m.at((s * 13.2, 2.4, 9.0), R(0, s * 35, s * 8)):
            m.plate([(0, 2.5), (s * 5.5, 3.5), (s * 6, -3.0), (0, -3.5)], METAL, 1.0, 0.5)
        m.path([(0, 7, 14.6), (s * 9, 9, 14.0), (s * 18, 16, 11.6), (s * 21, 27, 9.0)], [1.6, 3.4, 2.4, 0.1], G, 0.45, 6, Y)
    m.gem((0, 7.4, 14.6), 2.0, 2.6, JEWEL)


def plume_hat(m):
    """A broad hat with one side turned up and a long feather."""
    m.loft([(4.4, 21, 21, -1), (5.4, 22, 22, -1), (6.4, 20.5, 20.5, -1), (7.0, 13.4, 14.2)], CLOTH, 18, sharp=0.94)
    m.loft([(6, 13.2, 14), (13, 12.8, 13.4, -0.5), (16.5, 9.5, 10, -1.0), (18, 0.5, 0.5, -1.2)], CLOTH, 14)
    m.loft([(6.2, 13.6, 14.4), (8.0, 13.6, 14.4, -0.1), (8.8, 13.3, 14.1, -0.1)], EDGE, 14)
    with m.at((13.5, 7.5, -1), R(0, 0, 58)):
        m.loft([(-1.2, 8.5, 13, 0), (0.5, 9.5, 14, 0), (1.6, 8.5, 13, 0)], CLOTH, 14, sharp=0.9)
    m.gem((12.2, 9.4, 4.4), 2.2, 3.0, TEAM)
    m.path([(11, 10, 4), (15, 19, -4), (17, 27, -16), (14, 29, -27)], [0.8, 3.6, 3.8, 0.1], W, 0.3, 6, Y)
    m.path([(10.5, 10, 4), (12, 16, 0), (12, 22, -9)], [0.6, 2.4, 0.1], TEAM, 0.3, 5, Y)


def ranger_hood(m, col=CLOTH):
    """A deep hood with a long point that falls down the back."""
    m.loft([(-12, 13.4, 9.6, -6), (2, 15.4, 11.6, -5), (10, 14.6, 13.4, -4.6), (16, 10, 10, -6), (19, 3, 4, -11)], col, 14)
    for s in S:
        m.path([(0, 8, 15.4), (s * 9.5, 7, 11.6), (s * 13.6, 0, 6.4), (s * 14.4, -10, 2.4), (s * 16, -22, 4)], [2, 4.4, 5.6, 6, 8], col, 0.9, 7)
        m.path([(0, 7.4, 16.4), (s * 9, 6, 14.6), (s * 12.4, 0, 10.2), (s * 12.6, -12, 9.8)], [0.4, 0.8, 0.8, 0.4], tint(col, 0.7), n=5)
    m.path([(0, 18, -10), (0, 12, -20), (0, 0, -24), (0, -14, -24)], [5, 4.2, 2.4, 0.2], col, 0.5, 6, X)
    for i in range(3):
        m.path([(-3 + i * 3, 19 - i, -8), (-5 + i * 5, 24 - i * 2, -6 - i)], [1.2, 0.1], tint(col, 1.2), 0.3, 4, Y)


def bandana(m, col=CLOTH):
    """A cloth cap knotted at the back with two tails. The fringe shows in front."""
    with m.at((0, 3, -3), R(-24, 0, 0)):
        m.loft([(-9.5, 9, 8.6), (-4, 12.3, 12.2), (4, 12.9, 13.4), (10.5, 10.8, 10.6), (14, 5.4, 5.8), (15, 0.5, 0.5)], col, 14)
    q = V(0, 2.5, -13.5)
    m.ball(q, (2.4, 2.0, 1.6), tint(col, 1.1), n=6)
    for i, s in enumerate((-1, 1)):
        m.path([q, q + V(s * 2.5, -6, -3), q + V(s * 3.5, -15, -5)], [1.8, 2.0, 1.0], tint(col, 1 - 0.1 * i), 0.3, 4, axis=X)
    for i in range(4):
        m.ball((-6 + i * 4, 7.8, 12.2 - abs(i - 1.5) * 0.6), 0.6, G, n=4)


def cowl(m, col=CLOTH, mask=None):
    """A ninja's cowl and mask: only the eyes show."""
    mask = col if mask is None else mask
    with m.at((0, 3, -3), R(-24, 0, 0)):
        m.loft([(-9.5, 9.4, 9.0), (-4, 12.4, 12.4), (4, 13.0, 13.5), (10.5, 10.9, 10.7), (14, 5.5, 5.9), (15, 0.5, 0.5)], col, 14)
    m.loft([(2.2, 11.6, 12.0, -0.6), (3.0, 12.2, 12.6, -0.6)], col, 16)
    m.loft([(-13, 7.0, 8.6, 3.0), (-10, 10.0, 11.2, 1.8), (-6, 11.2, 12.3, 1.2), (-2.4, 11.4, 12.6, 0.8), (-1.6, 10.8, 12.0, 0.8)], mask, 16, sharp=0.9)
    m.loft([(-17, 9.0, 10.0, -1.0), (-13, 9.4, 10.0, 1.0), (-11, 9.0, 9.6, 1.4)], col, 16)
    m.path([(-11.6, -1.6, 2.0), (-11.8, -1.8, -6), (0, -1.4, -13.4), (11.8, -1.8, -6), (11.6, -1.6, 2.0)], [0.7] * 5, col, 1, 4)


def peaked_hood(m, col=CLOTH):
    """An assassin's hood with a sharp brim that shades the eyes and a stiff peak behind."""
    m.loft([(-12, 13, 9.4, -6), (2, 15, 11.4, -5), (10, 14.4, 13.4, -4.4), (17, 9.4, 9.6, -6), (21, 2.4, 2.4, -12)], col, 14)
    m.path([(0, 21, -10), (0, 27, -15), (0, 31, -21), (0, 33, -27)], [3.2, 2.4, 1.4, 0.1], col, 0.9, 6)
    for s in S:
        m.path([(0, 9.6, 16.6), (s * 8, 9.0, 14.2), (s * 13.4, 2, 7), (s * 14.4, -10, 2.6), (s * 15.6, -21, 4.2)], [1.6, 4.0, 5.6, 6, 8.4], col, 0.92, 7)
        m.path([(0, 9.0, 17.4), (s * 8, 8.4, 15.0), (s * 12.6, 2, 9.4), (s * 12.8, -11, 9.6)], [0.5, 0.7, 0.7, 0.4], TRIM, n=5)
    m.plate([(-12, 8.4, 9), (0, 9.4, 18.6), (12, 8.4, 9), (0, 14, 8)], col, 2.4, 1.2)


def wide_brim(m):
    """A gunslinger's hat: a broad brim curled at the sides and a pinched crown."""
    m.loft([(4.6, 22, 22, -0.5), (5.6, 23, 23, -0.5), (6.4, 21.4, 21.4, -0.5), (7.0, 13.4, 14.0)], CLOTH, 20, sharp=0.92)
    for s in S:
        m.path([(s * 20.5, 5.4, 6), (s * 22.6, 8.2, 0), (s * 20.5, 5.4, -7)], [1.5, 1.8, 1.5], CLOTH, 0.7, 5)
    m.loft([(6, 13.2, 14.2), (12, 12.6, 13.4, -0.3), (16.5, 11.4, 12.0, -0.6), (17.4, 9.0, 9.0, -0.6), (17.8, 0.5, 0.5, -0.6)], CLOTH, 14, sharp=0.9)
    m.path([(0, 17.8, 9), (0, 15.6, 2), (0, 16.4, -6)], [2.6, 3.4, 2.6], tint(CLOTH, 0.8), 0.25, 4, axis=X)
    m.loft([(6.2, 13.5, 14.5), (8.4, 13.4, 14.3, -0.1), (9.2, 13.1, 14.0, -0.1)], EDGE, 14)
    m.gem((11.0, 7.8, 9.6), 1.6, 1.6, G, None)


def spiked_circlet(m):
    m.loft([(5.0, 12.5, 13.2), (6.2, 12.9, 13.6), (7.4, 12.5, 13.2)], Ir, 18)
    for i in range(9):
        a = (i - 4) * 0.36
        x, z = sin(a) * 12.9, cos(a) * 13.6
        h = 10 - abs(i - 4) * 1.6
        m.path([(x, 6.5, z), (x * 1.05, 6.5 + h * 0.6, z * 1.02), (x * 1.12, 6.5 + h, z * 1.0)], [1.6, 0.9, 0.05], Ir, 0.7, 5)
    m.gem((0, 7.6, 14.0), 2.0, 3.6, JEWEL)
    for s in S:
        m.gem((s * 7.6, 6.6, 11.4), 1.0, 1.6, JEWEL, None)


def halo(m):
    m.tor((0, 8, -13), 12.5, 0.9, "ffe28ag", R(-14, 0, 0), k=40)
    m.tor((0, 8, -13.2), 10.5, 0.35, "fff4c4g", R(-14, 0, 0), k=40)


def veil(m, col=CLOTH, edge=TRIM):
    """A veil over the hair, falling behind the shoulders, with a circlet."""
    m.loft([(-4, 12.6, 9.8, -3.6), (4, 13.4, 12.2, -2.6), (11, 12.0, 10.6, -2.6), (15, 6.0, 6.0, -3.0), (16, 0.5, 0.5, -3.0)], col, 16)
    for i in range(9):
        a = (i - 4) / 4.0
        x = a * 12.6
        z = -4 - 8 * (1 - abs(a))
        m.path([(x * 0.9, 10, z * 0.7), (x * 1.08, 0, z - 1.6), (x * 1.2, -14, z - 3.2), (x * 1.26, -24 - abs(a) * 2, z - 3.6)], [3.6, 4.4, 4.6, 4.2], tint(col, 1 - 0.06 * (i % 2)), 0.3, 5, X)
    m.loft([(4.6, 13.0, 12.6, -2.6), (5.6, 13.5, 13.1, -2.6), (6.6, 13.0, 12.6, -2.6)], edge, 16)
    m.gem((0, 5.6, 10.8), 1.6, 2.6, JEWEL)


def leaf_circlet(m):
    m.loft([(5.2, 12.3, 13.0), (6.0, 12.6, 13.3), (6.8, 12.3, 13.0)], "6b4a2e", 18)
    for i in range(11):
        a = (i - 5) * 0.3
        x, z = sin(a) * 12.8, cos(a) * 13.4
        c = EDGE if i % 2 else CLOTH
        m.path([(x, 6, z), (x * 1.06, 9 + (i % 3), z * 1.04), (x * 1.1, 12 + (i % 3) * 1.5, z * 0.98)], [1.0, 1.9, 0.05], c, 0.35, 5, axis=V(cos(a), 0, -sin(a)))
    m.gem((0, 6.8, 13.8), 1.6, 2.4, JEWEL)


def slick(m):
    """Hair combed straight back with a widow's peak."""
    with m.at((0, 3, -3), R(-22, 0, 0)):
        m.loft([(-10, 8, 7.6), (-4, 11.6, 11.4), (4, 12.0, 12.6), (11, 10.4, 10.2), (14.6, 4, 5)], HAIR, 14)
    m.path([(0, 11, 11.6), (0, 7.5, 12.0), (0, 5.4, 11.4)], [2.4, 1.4, 0.2], HAIR, 0.6, 5)
    for k in range(5):
        x = (k - 2) * 4
        m.path([(x, 12, 9), (x * 1.1, 15, -2), (x * 1.05, 10, -12), (x, 2, -14)], [2.2, 2.8, 2.4, 0.4], tint(HAIR, 1.15 - 0.06 * k), 0.6, 5)


def crest(m, col=HAIR):
    """A tall mohawk crest of spikes."""
    for i in range(7):
        z = 8 - i * 3.4
        h = 9 + (3 - abs(i - 3)) * 1.6
        y0 = 12.5 - (i - 2) ** 2 * 0.25
        m.path([(0, y0, z), (0, y0 + h * 0.55, z - 1.6), (0, y0 + h, z - 4.6)], [2.8, 2.4, 0.05], tint(col, 1 + 0.12 * (i % 2)), 0.6, 5, X)


def floppy_hat(m):
    wizard_hat(m, droop=6.0, patch="8a6a4a")
