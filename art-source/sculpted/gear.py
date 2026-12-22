"""Named character details and interchangeable pieces in local socket space."""

from math import cos, pi, sin

import numpy as np
from body import ENVELOPE, Body

from mesh import (
    D,
    Fy,
    LEG,
    BOOT,
    GLOVE,
    CLOTH,
    EDGE,
    G2,
    HAIR,
    JEWEL,
    L2,
    METAL,
    TEAM,
    TRIM,
    Aq,
    B,
    Black,
    Br,
    G,
    Ir,
    L,
    Mar,
    O,
    R,
    Red,
    S,
    Si,
    V,
    W,
    X,
    Y,
    Z,
    mix,
    tint,
)


def braid(m):
    b = m.ball
    w = m.path
    rod = m.rod
    hair = HAIR
    m.part = "Braid"
    for direction in S:
        nape = V(
            (direction * 6, -7, -9),
            (direction * 7, -9, -15),
            (direction * 8, -13, -21),
            (direction * 10, -18, -25),
            (direction * 12, -23, -28),
            (direction * 14, -28, -30),
        )
        w(nape, [2.3, 2.8, 2.8, 2.7, 2.4, 1.8], hair, n=7)
        for i, p0 in enumerate(nape[1:]):
            b(
                p0 + X * direction * (-1) ** i,
                (2.76, 3.2, 3.5),
                tint(hair, 1 + 0.17 * (i % 2)),
                R(-14, 0, direction * 31 * (-1) ** i),
                n=7,
            )
        rod((direction * 14, -28, -30), (direction * 15, -31, -31), 2.6, G)
        w(
            [(direction * 15, -31, -31), (direction * 16, -34, -32), (direction * 17, -42, -33)],
            [1.8, 3, 0.1],
            hair,
        )


def helmet(m, crest=True):
    lo = m.loft
    pl = m.plate
    w = m.path
    rod = m.rod
    b = m.ball
    co = METAL
    if crest:
        lo(
            [
                (-12, 9, 10, -0.5),
                (-8, 11.5, 12.5),
                (1, 12.1, 13.4),
                (5, 12, 13.1),
                (11, 10.1, 11.2),
                (15, 4, 5),
            ],
            Ir,
            12,
            sharp=0.77,
        )
    lo([(3, 13.35, 15), (5, 14, 15), (11, 12.7, 13.5), (16, 8, 9), (19, 0.35, 0.5)], co, 12, sharp=0.92)
    lo([(2.9, 14, 15.8), (4, 14.9, 16.4), (5.7, 14.5, 16.2)], TRIM, 12)
    if crest:
        lo([(-12, 9.8, 11, 1), (-9, 12, 13, 1), (-2, 13.2, 15, 2), (-1.1, 13.4, 15.3, 2)], co, 10)
        for s in S:
            pl([(0, 3, 16), (s * 11, 4.3, 10), (s * 10, -1, 12), (0, -1.8, 17.4)], Black, 1, 0.1)
            pl([(s * 0.6, -1.6, 17.8), (s * 10.5, -0.4, 12), (s * 8, -10.7, 10), (0, -14, 13)], co, 2, 0.65)
            for i in range(3):
                x = 2.4 + i * 2.6
                w(
                    [(s * x, -3, 18 - 0.53 * x), (s * (x - 0.3), -10 + i, 15.55 - 0.52 * x)],
                    [0.71, 0.4],
                    Black,
                    1,
                    5,
                )
            w([(s * 1.4, 0.3, 17), (s * 6, 1.3, 14.9), (s * 10, 2, 12)], [0.26, 0.55, 0.15], Fy, n=5, axis=Y)
    else:
        lo([(-12, 10, 6, -6), (-4, 13, 9, -5), (5, 13, 10, -4)], Ir, 12)
        for s in S:
            w(
                [(s * 11, 4, 4), (s * 12, -2, 3), (s * 10, -9, 5), (s * 9, -13, 8)],
                [4, 4, 3.5, 0.3],
                co,
                1.2,
                6,
                axis=Z,
            )
            w([(s * 11, 3, 9), (s * 11, -6, 8), (s * 9, -12, 8)], [0.72, 1.26, 0.09], TRIM, n=5)
        m.gem((0, 6, 16.4), 2.1, 3, TEAM)
    if crest:
        w(
            [(0, 16, -8), (0, 19, 0.2), (0, 14, 11), (0, 4, 16.5), (0, -4, 18), (0, -12, 13)],
            [1.5, 1.9, 1.6, 1.9, 1.3, 0.1],
            TRIM,
            0.78,
            5,
        )
    for s in S:
        with m.at((s * 13, 0, 0), R(0, s * 90, 0)):
            b(O, (4.5, 4.5, 1.8), TRIM)
            m.gem((0, 0, 1.4), 2, 3, TEAM)
            for i in range(3):
                w(
                    [(0, 0 - i * 3, 0), (6, 2 - i * 4, 1), (14 - i * 1.5, 5 - i * 5, 2)],
                    [2, 3, 0.08],
                    TRIM if i == 0 else co,
                    0.5,
                    4,
                    Y,
                )
    if crest:
        rod((0, 15, -2), (0, 24, -2), 3.8, TRIM)
        for i in range(9):
            x = (i - 4) * 0.9
            h = i * 0.8
            w(
                [
                    (0, 21, -2),
                    (x, 28 + h, -4),
                    (x * 1.5, 27 + h, -15),
                    (x * 1.6, 20 + h, -26),
                    (x * 1.5, 1 + 1.7 * h, -30 - h),
                    (x, 3 * h - 16, -26 - 2 * h),
                ],
                [2, 3.5, 4.8, 3.6, 2.6, 0.1],
                tint(TEAM, 0.64 + i * 0.073),
                0.85,
                6,
            )
        m.gem((0, 7, 16.3), 2.4, 3.7, TEAM)


def weapon(m, j, s):
    w = m.path
    rod = m.rod
    b = m.ball
    tor = m.tor
    gem = m.gem
    pl = m.plate
    box = m.box
    if s > 0:
        if j == "knight":
            with m.at((3, -6, 9), R(-8, 7, -9)):
                for i, co in enumerate([B, G, METAL, Mar, TEAM]):
                    with m.at((0, 0, i * 1.7), scale=1 - i * 0.048):
                        pl(
                            [
                                (-22, 26, -3),
                                (0, 34, 0),
                                (22, 26, -3),
                                (20, -7, -3),
                                (15, -22, -2),
                                (0, -38, 0),
                                (-15, -22, -2),
                                (-20, -7, -3),
                            ],
                            co,
                            2.5,
                            4,
                        )
                for t in S:
                    for k in range(2):
                        pl(
                            [
                                (0, -10 + k * 9, 12),
                                (t * 13, 4 + k * 9, 8),
                                (t * 16, 12 + k * 9, 7),
                                (0, 0 + k * 9, 11),
                            ],
                            TRIM,
                            1,
                            1,
                        )
                    for y in [21, 0, -10]:
                        b((t * (16 if y != -10 else 14), y, 7.4), 1.45, G2, n=6)
                gem((0, 2, 14), 6, 20, Ir, TRIM)
        if j == "hedge_mage":
            with m.at((0, 0, 5), R(28, 22, 12)):
                box(O, (9, 12, 2.6), W)
                for t in S:
                    box((0, 0, 3 * t), (10, 13, 0.6), METAL)
                box((-9, 0, 0), (1, 13, 3.9), Br)
                gem((0, 0, 4.2), 4, 8, JEWEL)
                for y in [-10, 10]:
                    box((0, y, 4), (10, 0.66, 0.7), G)
        return
    if j in ("squire", "knight", "brigand", "goblin", "elf", "great_sword"):
        l = {"squire": 53, "knight": 72, "brigand": 62, "goblin": 31, "elf": 36, "great_sword": 88}[j]
        with m.at(r=R(-20, 10, 126 if j == "elf" else 140 if j == "great_sword" else 151)):
            rod((0, -13, 0), (0, 12, 0), 2.4, L)
            b((0, -12, 0), (3.5, 5, 3.5), G)
            w(
                [(-13, 7, 0), (-7, 10, 0), (0, 9, 0), (7, 10, 0), (13, 7, 0)],
                [0.6, 2.2, 3.4, 2.2, 0.6],
                TRIM,
                1,
                6,
                Y,
            )
            gem((0, 9, 3), 2.3, 3.3, JEWEL)
            col = METAL
            w(
                [
                    (0, 10, 0),
                    (0, 14, 0),
                    (0, 22, 0),
                    (0, l + 1, 0),
                    (5 if j in ("elf", "goblin") else 0, l + 11, 0),
                ],
                [3, 5.4, 4, 3.3, 0.04],
                col,
                0.38,
                4,
                sm=0,
            )
            if j != "squire":
                w([(0, 14, 1.9), (0, 22, 1.5), (0, l - 7, 1.2)], [0.1, 1, 0.01], TRIM, 0.34, 4)
            return
    if j in ("fletcher", "brigand_archer"):
        with m.at(r=R(5, 14, 10)):
            for t in S:
                pts = V(
                    (0, 0, 0),
                    (-3, t * 16, 3),
                    (-9, t * 32, 9),
                    (-11, t * 48, 10),
                    (-10, t * 56, 7),
                    (-13, t * 64, 11),
                )
                w(pts, [2.1, 3.3, 2.5, 1.8, 2, 0.08], METAL)
                w(pts[:-1] + V(-1.3, 0, 1.5), [0.8, 1.3, 1, 0.7, 0.05], G, n=5)
                rod(pts[-2], V(0, 0, -6), 0.41, W, n=4)
                rod(pts[1] - Y * 3 * t, pts[1] + Y * 2 * t, 3.6, G)
                w([pts[1], pts[1] + V(-6, t * 3, 3), pts[1] + V(-11, t * 11, 7)], [1, 2.8, 0.1], TEAM, 0.3, 5)
            rod((0, -9, 0), (0, 9, 0), 2.6, B)
    if j == "chemist":
        with m.at((0, 6, 0), R(-9, -64, 0)):
            box((0, 0, 6), (2.8, 3.1, 14), L, bev=1)
            rod((0, 1, 7), (0, 1, 32), 2.8, METAL, 10)
            rod((0, 1, 28), (0, 1, 32), 3.3, G)
            rod((0, 1, 32), (0, 1, 32.5), 2, Black)
            box((0, 0, 5), (3.1, 3.8, 5), Br, bev=0.8)
            box((0, 4, -4), (1.3, 3, 1.9), Ir)
            rod((0, -1, 0), (0, -15, -4), 2.4, B)
            tor((0, -5, 7), 3.3, 0.72, G, R(0, 90, 0))
    if j in ("wizard", "time_caster", "white_mage", "priest", "hedge_mage"):
        with m.at(r=R(-7, 12, 5)):
            q = 74 if j != "hedge_mage" else 36
            rod((0, -107 if q == 74 else -10, 0), (0, q, 0), 2.15 if q == 74 else 1.35, METAL)
            for y in [-103 if q == 74 else -9, 9, q - 14, q - 11, q - 4]:
                rod((0, y - 1.5, 0), (0, y + 1, 0), 2.8, G)
            with m.at((0, q + 7, 0)):
                if j == "priest":
                    tor(O, 10, 2, TRIM)
                    for i in range(8):
                        with m.at(r=R(0, 0, 45 * i)):
                            w(
                                [(0, 9, 0), (0, 12, 0), (0, 20 if i % 2 == 0 else 16, 0)],
                                [2, 3, 0.05],
                                G,
                                0.84,
                                5,
                            )
                    gem(O, 5, 7, JEWEL)
                if j in ("wizard", "hedge_mage"):
                    if j == "wizard":
                        tor(O, 11, 1.5, G, R(-26, 0, 0))
                        tor(O, 13, 1.2, G, R(55, 0, -32))
                    b(O, 7 if j == "wizard" else 4, JEWEL, n=7)
                    for s in S:
                        w([(0, -10, 0), (s * 5, -6, 0), (s * 10, 6, 1)], [2, 2.5, 0.1], G)
                if j == "time_caster":
                    for t in S:
                        rod((-9, t * 12, 0), (9, t * 12, 0), 1.9, G)
                        w([(0, 0, 0), (0, t * 8, 0), (0, t * 11, 0)], [0.78, 5.5, 5.7], Aq, 0.88, 6)
                        rod((t * 8, -12, 0), (t * 8, 12, 0), 1, G)
                    tor(O, 15, 0.83, G)
                if j == "white_mage":
                    for k in range(6):
                        with m.at(r=R(0, 60 * k, 0)):
                            w([(0, -9, 0), (0, -1, 6), (0, 11, 11)], [1, 4.4, 0.1], W, 0.5, 5)
                    gem((0, 4, 0), 4.9, 11, JEWEL)


def heroes(m):
    w = m.path
    b = m.ball
    # Lincs's upswept indigo locks, ivory cowlick and divided red scarf.
    m.part = "Lincs"
    with m.at((0, 3, -3), R(-22, 0, 0)):
        m.loft([(-13, 6, 5), (-7, 10, 9), (1, 12.5, 13), (10, 11, 11), (15, 6, 6)], HAIR)
    for i in range(-3, 4):
        x = i * 3
        t = tint(HAIR, 1.65 - 0.19 * (i % 4))
        w(
            [(x, 8, 7 - abs(i)), (x + 2, 14, 6), (x + 4, 19 - i * i * 0.6, -1), (x + 5, 24 - i * i, -10)],
            [3, 4.6, 4.5, 0.12],
            t,
            0.82,
            7,
        )
        w(
            [(x, 12, 0), (x + 1, 10, -10), (x + 4, 5, -16), (x + 5, 4 - i * i * 0.6, -23)],
            [2.5, 4.4, 3, 0.02],
            t,
            0.81,
            6,
        )
    for s in S:
        for k in range(4):
            w(
                [(6 * s, 9, 7 - 3 * k), (10 * s, 6, 5 - 3 * k), (s * (10 + 2 * k), -5 + k, 6 - 5 * k)],
                [3, 4, 0.1],
                tint(HAIR, 1.67 - 0.14 * k),
                0.89,
                6,
                Z,
            )
        w([(s * 5, 12, 6), (s * 7, 8, 10), (s * 9, 1, 7)], [3.7, 4, 0.1], tint(HAIR, 1.5), 0.75, 6)
    for i in range(3):
        w(
            [
                (4 + i * 2, 18 - i, 1),
                (2 + i * 2, 14, 9),
                (-3 + i * 2, 9, 12),
                (-8 + i * 3, 2 + i, 11 + i * 0.5),
            ],
            [0.2, 3.1, 2.5, 0.05],
            ["ffecc2", "fff9ef", "e6bb96"][i],
            0.62,
            7,
        )
    m.part = "Forelock"
    for i in range(3):
        w(
            [(4 + i * 2, 8, 10), (i, 6, 14.5), (-7 + i * 2, 1.8 + i, 12)],
            [0.6, 1.75, 0.05],
            ["ffecc2", "fff9ef", "e6bb96"][i],
            0.7,
            6,
        )
    m.part = "Scarf"
    for i in range(3):
        with m.at((0, 132 + 3.5 * i, 1), R(-3, 0, (-1) ** i * 7)):
            m.loft(
                [(-5, 16, 13), (-3, 22 - i, 18), (2, 22 - i, 17), (5, 14, 12)],
                tint("ec1639", 0.73 + i * 0.155),
                14,
                fold=0.05,
            )
    for s in S:
        w(
            [
                (13, 139, -6),
                (23, 144, -13),
                (33 + s * 6, 138, -20),
                (46 + s * 9, 124 + s * 6, -31),
                (51 + s * 11, 121 + s * 11, -45),
            ],
            [3, 6, 6, 5, 0.08],
            Red if s < 0 else "f22d41",
            0.35,
            6,
            Y,
        )
    m.gem((9, 132, 17), 3, 4, "68e6da")
    # Small identity features sit below the hat line.
    for s in S:
        m.part = "Pip"
        for i in range(4):
            b((s * (3.4 + i * 1.4), -3.2 + 0.72 * (i % 2), 10.45 - i * 0.55), 0.43, "ac4023", n=6)
        m.part = "Imani"
        m.tor((11 * s, -6, 1), 2.9, 0.64, G)
        for i in range(5):
            b((s * (11.6 + sin(i)), 2 - 2 * i, 5.5), (1.7, 2.7, 2), tint(HAIR, 1 + 0.18 * (i % 3)), n=7)
        m.part = "Lys"
        for k in range(4):
            w(
                [(8 * s, 3, 3 - k * 3), (11 * s, -7, 3 - k * 4), (s * (10 + k), -15 + k, 4 - k * 4)],
                [3, 3.8, 0.5],
                tint(HAIR, 0.9 + 0.08 * (k % 3)),
                n=7,
                axis=Z,
            )
        w([(s * 9, 3, 5), (s * 11, -3, 6), (s * 12, -13, 7), (s * 9, -18, 10)], [1.5, 3.5, 3, 0.1], HAIR, n=7)
        if s > 0:
            for h in (0, 2.3):
                m.rod((9, h, 8), (12, h + 1.8, 6), 0.65, G2)
        m.part = "Odran"
        w([(s * 10, 5, 4), (s * 10.6, -2, 5), (s * 9, -8, 6)], [2.2, 2.5, 0.3], Si)
        w([(0, -5, 11), (s * 4, -6, 12), (s * 8, -10, 9)], [1.3, 2, 0.15], HAIR, n=7, axis=Y)
    for i in range(-3, 4):
        w(
            [
                (i * 2.7, -6, 8 - i * i * 0.4),
                (i * 2.5, -10, 10 - i * i * 0.35),
                (i * 1.4, -17 + i * i * 0.65, 12 - i * i * 0.34),
            ],
            [1.6, 3.4, 0.03],
            tint(HAIR, 1 + 0.22 * (i % 3)),
            n=6,
        )
    m.part = "Puff"
    m.rod((0, 8, -8), (0, 17, -16), 6, G)
    for i in range(11):
        a = 2 * pi * i / 11
        b((sin(a) * 8, 18 + cos(a) * 8, -18), (6, 6, 9), tint(HAIR, 1.59 - 0.16 * (i % 4)), n=9)
    # Pip's fringe spills over the band of a cap or goggles but stays above the brows.
    m.part = "Curls"
    for i in range(9):
        k = i - 4
        big = i % 2
        b(
            (k * 2.35, 4.8 + 0.35 * (i % 3) + 0.25 * big, 12.2 - 0.25 * k * k - 0.5 * big),
            (2.7 + 0.4 * big, 1.65 + 0.35 * big, 2.5),
            tint(HAIR, 1 + 0.15 * (i % 3)),
            n=9,
        )


def accessories(m):
    w = m.path
    b = m.ball
    rod = m.rod
    pl = m.plate
    box = m.box
    lo = m.loft
    gem = m.gem
    braid(m)
    m.part = "OpenHelm"
    helmet(m, False)
    m.part = "Visor"
    helmet(m, True)
    m.part = "Leather"
    lo([(4, 12.5, 13), (6, 13, 13.5), (9, 12, 13)], METAL)
    for i in range(-2, 3):
        b((i * 4, 6, 13.4 - 0.6 * i * i), 0.72, G, n=6)
    m.part = "Nape"
    with m.at((0, 1, -4), R(-23, 0, 0)):
        lo([(-12, 6, 6), (-8, 10, 10), (3, 11.7, 12), (9, 9, 9)], HAIR, 14)
    for s in S:
        for i in range(4):
            w(
                [(s * 8, 4, 6 - i * 3), (s * 11, -1, 6 - i * 3), (s * (10 + i * 1.2), -6 - i, 6 - i * 4)],
                [2.5, 2.6, 0.1],
                tint(HAIR, 1.3 - 0.09 * i),
                n=6,
                axis=Z,
            )
    m.part = "Cap"
    lo([(5, 12.7, 13), (9, 12.8, 13), (14, 11, 11), (17, 6, 7), (18, 1, 2)], METAL, 14)
    lo([(4, 13, 14), (5.6, 13.4, 14), (6.5, 13, 14)], TRIM, 14)
    for s in S:
        w([(s * 8, 5, 11), (s * 7, 13, 9), (0, 18, 1)], [0.56, 0.83, 0.62], TRIM, n=6)
    m.part = "Diadem"
    for i in range(-2, 3):
        x = i * 4.8
        w(
            [(x, 5, 16 - i * i * 0.8), (x, 11, 15 - i * i * 0.7), (x * 1.6, 23 - abs(i) * 2, 14 - i * i)],
            [1.5, 3, 0.05],
            TRIM,
            0.6,
            5,
        )
    gem((0, 10, 16.7), 3.6, 6, JEWEL)
    m.part = "Ring"
    # Modelled on the left hand: the right hand's grip frame mirrors it.
    m.tor((1.8, 1.4, 5), 3, 0.85, METAL, R(90))
    gem((1.8, 1.5, 8), 1.7, 1.9, JEWEL, METAL)
    torso_gear(m)
    m.part = "Boot"
    lo([(-6, 8.4, 15, 5), (-2, 8.6, 15, 5), (2, 7.6, 10, 2), (7, 6.5, 8)], METAL, sharp=0.64)
    for y in (2, 6):
        lo([(y, 7.6, 9, 1), (y + 1.6, 7.5, 9, 1)], TRIM, sharp=0.75)
    m.part = "BootWing"
    for i in range(3):
        w(
            [(6, 2, 1), (9, 6 + i * 2, -1), (13 + i * 2, 11 + i * 4, -7 - i * 4)],
            [1.8, 3, 0.1],
            TRIM,
            0.47,
            5,
            Y,
        )
    m.part = "Glove"
    b(O, (6.8, 6.9, 6.7), METAL, n=10)
    for i in range(4):
        b((1, (i - 1.5) * 3, 4.2), (5, 1.8, 3.3), tint(METAL, 1.32), n=7)
    for i in (-1, 1):
        rod((i * 3, -4, 6), (i * 3, 4, 6), 0.6, TRIM)
    m.part = "Greave"
    pl([(-8, 1, 7), (0, 9, 9), (8, 1, 7), (6, -13, 7), (0, -28, 9), (-6, -13, 7)], METAL, 4, 5)
    pl([(-8, 2, 10), (0, 10, 11), (8, 2, 10), (0, -5, 14)], TRIM, 2, 3)
    gem((0, 1, 15), 1.8, 3, JEWEL)
    m.part = "Shoulder"
    for i in range(2):
        with m.at((3 - i * 1.5, i * 7, 0), R(0, 0, 11)):
            lo([(-7, 14, 15), (-1, 15, 16), (6, 13, 13), (10, 6, 8)], tint(METAL, 1 + 0.24 * i), sharp=0.75)
            lo([(-7, 15, 16), (-5, 15, 17), (-4, 15, 16)], TRIM)
    gem((5, 6, 17), 3.1, 6, JEWEL, TRIM)
    for tier in (1, 2):
        m.part = "Wings" + str(tier)
        for i in range(3 + tier):
            start = V(9, 1, 9 - i * 4)
            end = V(21 + tier * 9 - i * 2, 6 + i * 5, -5 - i * 4)
            w([start, mix(start, end, 0.5), end], [2.2, 5, 0.1], TRIM, 0.5, 5, Y)
            w([start + Z * 3, mix(start, end, 0.5) + Z * 2, end], [1, 2, 0.1], JEWEL, 0.5, 5, Y)
    # Distinct crests, plates and half masks for the later job families.
    m.part = "Horns"
    for s in S:
        w([(12 * s, 2, 0), (18 * s, 10, -2), (19 * s, 20, -6), (15 * s, 30, -9)], [4.3, 4, 2, 0.1], TRIM, n=7)
    m.part = "Crescent"
    for s in S:
        w([(0, 7, 16), (10 * s, 9, 15), (20 * s, 15, 12), (24 * s, 27, 9)], [2, 4, 2.8, 0.1], G, 0.49, 6, Y)
    m.part = "Veil"
    lo([(-15, 7, 7, 3), (-10, 11, 11, 3), (-3.5, 12, 13, 2)], CLOTH, sharp=0.64)
    for s in S:
        rod((0, -10, 14), (10 * s, -5, 11), 0.68, EDGE)
    m.part = "Laurel"
    for s in S:
        for i in range(4):
            w(
                [(s * 10, 6, -i * 4), (s * 15, 12, -i * 5), (s * 19, 18 + i * 2, -3 - i * 6)],
                [2, 3.5, 0.1],
                W,
                0.47,
                5,
            )
    m.part = "Hip"
    for s in S:
        with m.at((s * 19, 87, 4), R(-9, s * 38, s * 14)):
            for i in range(3):
                with m.at((0, -7 * i, 4 + i * 2)):
                    pl([(-7, 3), (7, 3), (8, -5), (0, -10), (-8, -5)], METAL, 2.5, 3)
                    w([(-7, -4, 2), (0, -9, 2), (7, -4, 2)], [0.65, 1, 0.65], TRIM, n=5, axis=Y)
                    gem((0, -3, 4), 2.4, 4, JEWEL)
    for m.part, length in (("Sheath", 83), ("PracticeSheath", 64)):
        with m.at(r=R(-20, 10, 151)):
            rod((0, 11, 0), (0, length, 0), 5.5, B, n=8, d=0.59)
            for i in [12, 18, length - 6, length - 2]:
                rod((0, i, 0), (0, i + 2, 0), 5.8, TRIM, n=8, d=0.66)
    m.part = "Heirloom"
    with m.at(r=R(-20, 10, 151)):
        for i in range(5):
            rod((0, -10 + i * 3, 0), (0, -8 + i * 3, 0), 2.9, "3da1e8")
        gem((0, 9, 4), 3, 4, Aq)
        for s in S:
            w([(s * 4, 9, 0), (s * 9, 10, 1), (s * 16, 16, 0)], [2, 3, 0.1], Si, 0.6, 5, Y)
    m.part = "rifle"
    with m.at(r=R(-9, 0, 14)):
        box((0, -8, 0), (3, 24, 4), L, bev=1)
        box((0, -28, -2), (3.7, 11, 6), B, bev=1)
        rod((0, 5, 3), (0, 70, 3), 2.65, METAL, 10)
        for i in [6, 11, 34, 65]:
            rod((0, i, 3), (0, i + 3, 3), 3.35, TRIM)
        box((0, 8, -5), (2, 5, 3), Br, bev=1)
        m.tor((0, -2, 6), 4, 0.85, G, R(0, 90, 0))
    m.part = "crossbow"
    with m.at(r=R(15, -17, 0)):
        box((0, 2, 8), (3, 4, 24), L, bev=1)
        for s in S:
            w([(0, 3, 25), (s * 16, 3, 29), (s * 34, 3, 14)], [3, 2.8, 0.3], METAL, 0.7, 7, Y)
            rod((s * 34, 3, 14), (0, 4, -5), 0.6, W)
        rod((0, 6, 0), (0, 6, 38), 0.9, L2)
        w([(0, 6, 37), (0, 6, 44)], [3, 0.1], Si, n=5)
    for axe in (False, True):
        m.part = "great_axe" if axe else "polearm"
        with m.at(r=R(-5, 0, 12)):
            rod((0, -70, 0), (0, 80, 0), 2.4, L)
            for y in (-68, 8, 60, 68, 78):
                rod((0, y, 0), (0, y + 3, 0), 3.1, TRIM)
            if axe:
                for s in S:
                    pl(
                        [
                            (0, 65),
                            (s * 17, 76),
                            (s * 26, 82),
                            (s * 28, 60),
                            (s * 20, 42),
                            (s * 13, 58),
                            (0, 56),
                        ],
                        METAL,
                        5,
                        4,
                    )
                gem((0, 65, 4), 5, 8, JEWEL)
            else:
                w([(0, 72, 0), (0, 84, 0), (0, 108, 0)], [1, 6, 0.1], METAL, 0.57, 5)
    m.part = "tome"
    with m.at(r=R(-20, 0, 0), scale=1.5):
        weapon(m, "hedge_mage", 1)


def torso_gear(m):
    """Coat, Breastplate, Pendant and Belt in bind space, cut for each sex from the reference
    body ("~F" for women). The kit's Chest and Hips frames widen them to clear its garments."""
    gem, b, box = m.gem, m.ball, m.box
    for sex, suffix in (("m", ""), ("f", "~F")):
        ref = Body(sex)
        sy = ref.shoulder_y
        add = ENVELOPE + 0.7
        bust = ref.bust(add)

        def front(y, x=0.0, extra=0.0):
            rows = ref.torso(add + extra)
            ys = [r[0] for r in rows]
            wd = float(np.interp(y, ys, [r[1] for r in rows]))
            d = float(np.interp(y, ys, [r[2] for r in rows]))
            z = d * max(0.0, 1 - (abs(x) / wd) ** 2.2) ** (1 / 2.2)
            if bust:
                by, spread, height, bx, bw = bust
                z += height * np.exp(-(((y - by) / spread) ** 2)) * (np.exp(-(((x - bx) / bw) ** 2)) + np.exp(-(((x + bx) / bw) ** 2)))
            return z

        m.part = "Coat" + suffix
        m.shell(ref.torso(add, lo=96), METAL, n=28, sharp=0.9, bust=bust)
        for k in S:
            m.path([V(k * 1.6, y, front(y, k * 1.6, 0.4)) for y in np.linspace(sy + 3, 98, 6)], [0.9] * 6, TRIM, 0.6, 5, axis=X)
        for i in range(3):
            y = 102 + i * 5
            m.path([V(x, y, front(y, x, 0.5)) for x in np.linspace(-7, 7, 5)], [0.8] * 5, TRIM, 1, 5, axis=Y)
        m.part = "Breastplate" + suffix
        m.shell(ref.torso(add + 0.9, lo=98), METAL, n=28, sharp=0.86, bust=ref.bust(add + 0.9))
        m.shell([(y, w + 0.5, f + 0.5, k + 0.5) for y, w, f, k in ref.torso(add + 0.9, lo=97, hi=104)], tint(METAL, 1.12), n=28, sharp=0.86)
        for k in S:
            for i in range(3):
                pts = [V(k * x, y, front(y, k * x, 1.4)) for x, y in ((2 + i * 2, 110 + i * 1.5), (8 + i * 2.6, 117 + i * 3.6), (13 + i * 2, sy - 3 - i))]
                m.path(pts, [0.2, 1.1, 0.2], TRIM, 0.66, 5, Y)
        gem((0, sy - 6, front(sy - 6, 0, 1.4) + 0.6), 3.2, 5.0, JEWEL, TRIM)
        m.part = "Pendant" + suffix
        neck = 5.6 if sex == "f" else 7.0
        gy = sy - (5 if sex == "f" else 9)
        for k in S:
            pts = [V(k * (neck + 2.2), sy + 9, 1.5), V(k * (neck + 3.2), sy + 3, front(sy + 3, k * (neck + 3.2), 0.6)), V(k * 3.4, gy + 4, front(gy + 4, k * 3.4, 0.6)), V(0, gy + 2.6, front(gy + 2.6, 0, 0.6))]
            m.path(pts, [0.55] * 4, METAL, n=6, axis=Y)
        gem((0, gy, front(gy, 0, 0.6) + 1.0), 2.6, 3.8, JEWEL, METAL)
        m.part = "Belt" + suffix
        rows = ref.band(88.0, 95.5, ENVELOPE + 1.4, steps=4)
        r0, r1 = rows[0], rows[-1]
        m.shell([(r0[0], r0[1] - 0.6, r0[2] - 0.6, r0[3] - 0.6), *rows, (r1[0], r1[1] - 0.6, r1[2] - 0.6, r1[3] - 0.6)], METAL, n=24, sharp=0.8)
        w_, f_, k_ = ref.girth_at(91.75, ENVELOPE + 1.4)
        for i in range(-3, 4):
            if i == 0:
                continue
            a = i * 0.42
            b((np.sin(a) * (w_ + 0.3), 91.75, np.cos(a) * (f_ + 0.3)), 1.1, TRIM, n=6)
        box((0, 91.75, f_ + 0.7), (5.6, 3.4, 1.2), TRIM, bev=0.8)
        gem((0, 91.75, f_ + 2.2), 2.2, 3.0, JEWEL)


def glory(m):
    """The complete set adds a split, gilded train under the short Squire cape."""
    m.part = "lincs_glory"
    for s in S:
        for i in range(4):
            top = V(s * (3 + i * 5), 0, -6)
            fold = V(s * (5 + i * 7), -43, -23 + 3 * (i % 2))
            hem = V(s * (10 + i * 10), -110 + 6 * i, -32 + 5 * (i % 2))
            m.path([top, fold, hem, hem - Y * 8], [4, 7, 7, 0.1], tint(Red, 0.78 + 0.22 * (i % 2)), 0.34, 6)
            m.path([fold, hem + Y * 17, hem - Y * 6], [0.1, 2.7, 0.1], TRIM, 0.8, 5)
            if i == 3:
                edge = X * s * 5
                m.path([top, fold + edge, hem + edge], [0.8, 2, 1], G, n=6)
        m.gem((s * 18, -3, 24), 3.1, 5, JEWEL, TRIM)


def gear(m):
    for name, design in dict(
        long_sword="knight",
        practice="squire",
        short_sword="brigand",
        great_sword="great_sword",
        dagger="elf",
        shield="knight",
        book="hedge_mage",
        pistol="chemist",
        short_bow="fletcher",
        long_bow="fletcher",
        staff="wizard",
        clock="time_caster",
        lily="white_mage",
        scepter="priest",
        wand="hedge_mage",
    ).items():
        with m.at(part=name, scale=1.18 if name == "long_bow" else 1):
            weapon(m, design, 1 if name in ("shield", "book") else -1)
    heroes(m)
    accessories(m)
    glory(m)
