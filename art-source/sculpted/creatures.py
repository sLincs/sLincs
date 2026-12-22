"""Creature sculpts and joint anchors, from Ashfang to the rock crab."""

from math import cos, pi, sin

import numpy as np
from mesh import (
    L2,
    Aq,
    B,
    Black,
    Br,
    D,
    Fy,
    G,
    H,
    I,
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
    side,
    tint,
    unit,
)

bone = "e6c994"
bone2 = "987153"
stone = "55526b"
vio = "312b46"
jade = "24dcbc"
cyan = "45cbeb"
blue = "216887"
M = "647f32"
Ac = "c1ff42g"
sun = "ffbe27g"


def monster(m):
    j = m.id
    m.joint(
        "Torso",
        (
            0,
            dict(
                wolf=49,
                ashfang=49,
                bat=78,
                big_parrot=78,
                ghost=80,
                fire_bomb=67,
                water_bomb=67,
                rock_crab=34,
                earthworm=14,
                water_creature=16,
            ).get(j, 80),
            0,
        ),
        "",
    )
    if j in ("wolf", "ashfang"):
        wolf(m, j == "ashfang")
    if j in ("bat", "big_parrot"):
        flyer(m, j == "bat")
    if j in ("demon", "swamp_monster", "rock_monster", "skeletal_remains"):
        brute(m, j)
    if j in ("fire_bomb", "water_bomb"):
        bomb(m, j == "fire_bomb")
    if j in ("earthworm", "water_creature"):
        serpent(m, j == "earthworm")
    if j == "ghost":
        ghost(m)
    if j == "rock_crab":
        crab(m)


def eye(m, p, s, size, c, r=I):
    with m.at(p, r @ R(0, s * 18, s * 19), size):
        m.ball(O, (1.25, 0.59, 0.47), Black, n=7)
        m.ball(Z * 0.35, (0.92, 0.38, 0.26), c, n=6)
        m.ball(Z * 0.54, (0.106, 0.35, 0.14), D, n=5)


def shard(m, a, b, w, c, fac=5):
    a = np.array(a)
    b = np.array(b)
    m.path([a, mix(a, b, 0.63), b], [w * 0.86, w, 0.05], c, 0.81, fac, sm=0)


def claws(m, p, s, c, t, scale=1):
    with m.at(p, R(0, 12 * s, -12 * s), scale):
        m.ball(O, (10, 10, 8), c)
        for k in range(4):
            q = V((k - 1.5) * 4.6, -4, 2.5)
            m.path([q, q - Y * 6 + Z * 3, q - Y * 12 + Z * 4], [3.5, 3.1, 2.2], c)
            m.path([q - Y * 10 + Z * 4, q - Y * 15 + Z * 3, q - Y * 18 + Z * 9], [2.35, 2, 0.04], t, n=5)
        m.path([(-s * 6, 2, 3), (-s * 14, -5, 8), (-s * 13, -10, 12)], [4, 3, 0.1], c)


def wing(m, s, p, scale, skin, web):
    w = m.path
    with m.at(p, R(0, 14 * s, -6 * s), V(s * scale, scale, scale)):
        m.joint("Wing" + side(s), O)
        q = V(38, 43, -11)
        w([O, (18, 15, -14), q, (51, 49, -7)], [6, 5.6, 4, 0.12], skin)
        if m.id == "bat":
            m.joint("Tip" + side(s), q, "Wing" + side(s))
        tip = V(95, 24, 2)
        w([q, (76, 44, -6), tip], [4, 3, 0.02], skin)
        w([q, (33, 51, -12), (37, 59, -10)], [3, 2, 0.08], bone, n=5)
        rays = [V(3, -17, -4), V(27, -35, -11), V(54, -30, -10), V(79, -10, -5), tip, V(76, 44, -6)]
        for k, (a, b) in enumerate(zip(rays, rays[1:])):
            if m.id == "bat":
                m.part = ("Wing" if k < 1 else "Tip") + side(s)
            z = mix(a, b, 0.5) + Y * (10 if k != 4 else 2)
            for u, v in [(a, z), (z, b)]:
                m.plate([q, u, v], tint(web, 1.1 - 0.15 * (k % 2)), 1.3, 2)
            w([q, mix(q, a, 0.5) + V(2, 2, 1.7), a], [2.9, 1.8, 0.4], skin, n=6, axis=Z)
            if k in [1, 2, 3]:
                shard(m, a + Y * 3, a + V(2, -8, 0), 1.23, bone)


def wolf(m, ash):
    w = m.path
    b = m.ball
    co = "472d36" if ash else "404b64"
    dark = "241825" if ash else "202940"
    light = "c15236" if ash else "94a2b7"
    tip = "f98f40" if ash else W
    w(
        [(0, 49, -58), (0, 51, -42), (0, 48, -9), (0, 52, 19), (0, 57, 38), (0, 73, 46), (0, 82, 47)],
        [6, 17, 12, 19, 19, 15, 11],
        co,
        1.1,
    )
    for s in S:
        for fore in (0, 1):
            z = 28 if fore else -39
            k = s * (8 if fore else -10)
            p = V(13 * s, 52, z)
            knee = V(13 * s, 28, z + (-4 if fore else 9) + k * 0.42)
            hock = V(14 * s, 15, z + (-1 if fore else -8) + k)
            paw = V(s * 15, 6, z + 5 + k)
            upper = ("Arm" if fore else "Thigh") + side(s)
            m.joint(upper, p, "")
            w(
                [p + Y * 8, p, mix(p, knee, 0.62), knee - Y * 2],
                [8, 11.8, 11 if not fore else 7.4, 5.7],
                co,
                1.35,
            )
            m.joint(("Hand" if fore else "Shin") + side(s), knee, upper)
            w([knee, hock, paw], [5, 4.85, 4.4], light if not fore else tip)
            b(paw, (7, 5, 10), dark)
            for n in range(-1, 2):
                u = paw + V(n * 4, -1, 6 - 1.4 * abs(n))
                b(u, (3.1, 4.8, 6), tip)
                shard(m, u + Z * 3, u + V(0, -3, 10), 1.7, dark)
        m.part = "Torso"
        for i in range(6):
            q = V(s * 12, 82 - i * 5, 49 - i * 3)
            w(
                [q, q + V(s * 8, 0, -7), q + V(s * (12 + i), 4, -24 - 2 * i)],
                [7.5, 10, 0.01],
                light if i % 2 else co,
                0.65,
                5,
                Y,
            )
        for i in range(4):
            q = V(s * (i * 4 + 2), 64 + i, 64 - i * 3)
            w(
                [q, q + V(s * 3, -12, -2), q + V(s * 5, -28, -15)],
                [6, 6, 0.01],
                tip if i < 2 else light,
                0.57,
                5,
            )
    for k in range(7):
        w(
            [(0, 75, 31 - 10 * k), (0, 84 - k * 2, 23 - 10 * k), (0, 92 - k * 3, 9 - 10 * k)],
            [6.7, 7, 0.02],
            light if k % 3 == 1 else co,
            0.66,
            5,
        )
    m.joint("Head", (0, 82, 50))
    with m.at((0, 82, 50), R(4, 10, 0), 1):
        b(O, (19, 17, 18), co)
        for s in S:
            w([(s * 9, 9, -4), (s * 14, 16, -5), (s * 21, 35, -11)], [9, 8, 0.3], dark, 0.7, 5)
            w([(s * 11, 10, 2), (s * 14, 17, 0), (s * 20, 30, -7)], [4, 5, 0.05], L2, 0.37, 4)
            w([(s * 5, 6, 13), (s * 13, 10, 10), (s * 19, 12, 3)], [2, 3, 0.1], light, 0.69, 6, Y)
            for i in range(3):
                w(
                    [(s * 10, -5, 9 - i * 4), (s * 16, -5, 9 - i * 5), (s * 26, 2 - i * 6, -6 - i * 5)],
                    [6, 6, 0.01],
                    tip if i != 1 else light,
                    0.82,
                    5,
                    Y,
                )
            eye(m, (s * 9, 3, 14.3), s, 4.8, Fy if ash else Aq)
        w([(0, -2, 9), (0, -1, 17), (0, -3, 28)], [11, 9, 6], co, 0.63)
        w([(0, -9, 10), (0, -11, 18), (0, -11, 27)], [11, 8, 5], Black, 0.57)
        w([(0, -13, 8), (0, -16, 19), (0, -15, 27)], [9, 7, 4], tip, 0.52)
        for s in S:
            b((s * 4, -6, 21), (5, 4, 7), tip)
            for k in range(4):
                a = V(s * (8 - k * 0.5), -8, 14 + k * 3.6)
                w([a, a + V(0, -4, 0), a + V(-s, -(10 if k == 2 else 6), 1)], [1.9, 1.25, 0.02], W, n=5)
        b((0, -2, 28), (6.5, 4.3, 4.4), Black, sm=0)
    m.part = "Torso"
    if not ash:
        for s in S:
            w([(0, 49, 60), (s * 16, 53, 55), (s * 22, 61, 39)], [1.7, 2, 1.8], blue)
        m.gem((0, 47, 61), 4.5, 8, Aq, G)
    else:
        for s in S:
            for i in range(3):
                shard(m, (s * 11, 68 - i * 2, 32 - i * 10), (s * 27, 92 - i * 3, 16 - i * 12), 6, tip)
        for i in range(3):
            w([(0, 65, 26 - i * 13), (0, 80, 12 - i * 13), (0, 99, i * -12)], [5, 4, 0.01], Fy)
    m.joint("Tail", (0, 54, -48))
    with m.at():
        pts = V((0, 54, -48), (0, 63, -65), (7, 71, -83), (15, 83, -92), (16, 101, -95), (9, 113, -90))
        w(pts, [6, 9, 13, 11, 6, 0.02], co)
        w(pts[-3:], [11.3, 7, 0.05], tip)
        for i in range(3):
            w([pts[i + 1], pts[i + 2] - Y * 4, pts[i + 2] - Z * 21], [8, 7, 0.08], light)


def flyer(m, bat):
    w = m.path
    b = m.ball
    co = "392747" if bat else "b61e25"
    dark = "180f27" if bat else "1b345e"
    light = "9a4477" if bat else "007989"
    with m.at((0, 78, 0)):
        w([(0, -24, -9), (0, -14, -5), (0, 6, 0), (0, 17, 5), (0, 23, 8)], [6, 14, 20, 16, 10], co, 1.12)
        for i in range(-2, 3):
            w(
                [(i * 6, 10, 16), (i * 6, 0, 18 - i * i), (i * 7, -19 + i * i, 15 - i * i)],
                [5, 5, 0.04],
                light if bat else G,
                0.54,
                5,
            )
        for s in S:
            m.joint("Foot" + side(s), (s * 8, -16, 2))
            for i in range(3):
                p = V(s * (6 + i * 3), -17, 2)
                w(
                    [p, p + V(s, -10, 6), p + V(s, -13, 13), p + V(s, -18, 11)],
                    [2.85, 2.3, 1.7, 0.01],
                    bone if bat else G,
                    n=5,
                )
            if bat:
                wing(m, s, V(s * 12, 7, 0), 0.95, dark, light)
            else:
                with m.at((s * 11, 6, -1), R(0, s * 17, s * 8), V(s, 1, 1)):
                    m.joint("Wing" + side(s), O)
                    m.joint("Tip" + side(s), (31, 21, -7), "Wing" + side(s))
                    m.part = "Wing" + side(s)
                    w([O, (34, 24, -8), (58, 26, -10), (87, 43, -15)], [11, 14, 10, 0.1], Red, 1.12, axis=Y)
                    for layer in range(3):
                        for k in range(11):
                            m.part = ("Tip" if k >= 6 else "Wing") + side(s)
                            q = V(k * 5, 9 + 1.93 * k + layer * 3, -7 + layer * 5)
                            p = q + V(12 + k * 5, -44 + 6 * k, -12) * (1 - layer * 0.23)
                            w(
                                [q, mix(q, p, 0.36) + Y * 4, mix(q, p, 0.83), p],
                                [4, 7 - layer * 0.4, 4, 0.04],
                                [blue if k % 2 else dark, light if k % 2 else cyan, Red if k % 2 else H][
                                    layer
                                ],
                                0.42,
                                5,
                                axis=unit(V(44 - 6 * k, 12 + k * 5, 0)),
                            )
                    for k in range(7):
                        m.part = ("Tip" if k >= 4 else "Wing") + side(s)
                        w(
                            [(k * 7, 17 + k * 2, 4), (k * 7 + 5, 10 + k * 3, 9), (k * 8 + 9, -3 + k * 4, 7)],
                            [4, 5, 0.1],
                            G,
                            0.44,
                            5,
                        )
                m.joint("Tail", (0, -7, -11))
                for k in range(4):
                    w(
                        [(0, -5, -12), (s * 6, -21, -24), (s * (13 + k * 7), -81 + k * 11, -63)],
                        [6, 8, 0.1],
                        [Red, blue, G, light][k],
                        0.52,
                    )
    m.joint("Head", (0, 98, 13))
    with m.at((0, 98, 13), R(0, -13, 0), 1):
        b(O, (19, 18, 17), co)
        if bat:
            for s in S:
                w([(s * 8, 7, -1), (s * 19, 20, -2), (s * 26, 43, -4)], [8, 12, 0.1], dark, 0.55, 5)
                w([(s * 10, 12, 3), (s * 19, 21, 3), (s * 25, 39, -1)], [4, 7, 0.09], light, 0.46, 5)
                for k in range(3):
                    w(
                        [(s * 10, -5, 1), (s * 18, -6 - k * 2, 4), (s * (28 - k * 3), 1 - k * 9, -5)],
                        [6, 5, 0.01],
                        co if not k else dark,
                        0.7,
                        6,
                        Y,
                    )
                eye(m, (s * 7.7, 3, 14.4), s, 5.8, sun)
                w([(s * 4, 6, 16), (s * 10, 9, 13), (s * 18, 14, 5)], [2.7, 4.4, 0.05], dark, 0.6, 6, Y)
            b((0, -9, 12), (12, 9, 7), Black)
            b((0, -3, 18), (6, 4, 3), Mar)
            for i in range(-3, 4):
                a = V(i * 3, -6, 18 - abs(i) * 0.36)
                w([a, a - Y * (13 if abs(i) == 2 else 6)], [1.8, 0.03], W, n=5)
        else:
            for i in range(5):
                w(
                    [(0, 9, 6 - i * 5), (0, 21, 1 - i * 5), (0, 31 - i * 4, -17 - i * 6)],
                    [4, 4, 0.01],
                    Red if i % 2 == 0 else G,
                    0.81,
                    6,
                )
            for s in S:
                b((s * 13, -1, 7), (8, 12, 10), W)
                eye(m, (s * 14, 3, 14), s, 4.7, sun)
                for i in range(3):
                    w([(s * 17, -2 - i * 2, 14), (s * 22, -3 - i * 2, 5)], [0.95, 0.1], D, n=5)
            w([(0, -7, 9), (0, -14, 19), (0, -11, 28)], [10, 9, 3], D, 0.66)
            w([(0, 2, 12), (0, 3, 23), (0, -2, 32), (0, -18, 31)], [10, 11, 7, 0.2], G)


def brute(m, j):
    w = m.path
    rod = m.rod
    b = m.ball
    lo = m.loft
    gem = m.gem
    box = m.box
    sk = j == "skeletal_remains"
    de = j == "demon"
    sw = j == "swamp_monster"
    rk = j == "rock_monster"
    co = bone if sk else "9c1e33" if de else "60402c" if sw else stone
    accent = bone2 if sk else "421f32" if de else M if sw else vio

    def rock(p, r, rot=I, c=stone):
        with m.at(p, rot, r):
            lo(
                [(-1, 0.54, 0.58), (-0.58, 0.93, 0.95), (0.34, 1, 1), (0.83, 0.81, 0.91), (0.97, 0.5, 0.59)],
                c,
                6,
                sm=0,
                sharp=0.52,
            )

    def bonearm(a, t, r):
        w([a, mix(a, t, 0.12), mix(a, t, 0.5), mix(a, t, 0.83), t], [r * 1.36, r, r * 0.7, r, r * 1.3], co)
        for q in [a, t]:
            for s in S:
                b(q + X * s * r * 0.56, (r * 0.94, r * 1.33, r * 0.95), bone)

    for s in S:
        hip = V((10 if sk else 14 if de else 19) * s, 85 if sk or de else 67, 0)
        knee = V(hip[0] * 1.31, 46 if sk or de else 33, 10 + 6 * s)
        heel = V(hip[0] * 1.57, 10, s * 7 - 3)
        with m.at():
            upper = "Thigh" + side(s)
            m.joint(upper, hip, "")
            if sk:
                bonearm(hip, knee, 3.9)
                m.joint("Shin" + side(s), knee, upper)
                for t in S:
                    bonearm(knee + X * t * 2, heel + X * t * 2, 2 if t < 0 else 1.45)
                for i in range(-2, 3):
                    bonearm(heel + V(i * 1.6, 0, -2), heel + V(i * 3, -6, 12 - abs(i)), 1.8)
            if de:
                hk = mix(knee, heel, 0.63) - Z * 13
                w([hip + Y * 7, hip, knee + Y * 12, knee - Y * 3], [9, 14, 10, 8], co, 1.21)
                m.joint("Shin" + side(s), knee, upper)
                w([knee + Y * 7, knee, hk, heel], [9, 10, 7, 7], accent)
                shard(m, knee, knee + V(s * 3, 14, 14), 5, G)
                for t in S:
                    with m.at(heel + V(t * 4, -3, 2), R(0, s * 10 + t * 8, 0)):
                        lo([(-7, 5, 12, 4), (0, 5, 10, 3), (6, 4, 7)], D, 6, sharp=0.65)
            if rk:
                rock((hip + knee) / 2, (16, 25, 17), R(-14, 0, s * 17), vio)
                m.joint("Shin" + side(s), knee, upper)
                rock(knee, (16, 16, 17), c="726d87")
                rock(heel + Y * 12, (13, 16, 13), c=vio)
                for k in range(-1, 2):
                    rock(heel + V(k * 10, 0, 4), (6.8, 10, 17), R(0, s * 12, 0))
            if sw:
                for k in range(-2, 3):
                    p = heel + V(k * 5, -7, 16 - 1.4 * k * k)
                    m.part = upper
                    w(
                        [hip + V(k * 4, 9, 0), knee + V(k * 5, 0, 0), knee + V(k * 5, -4, 0)],
                        [6, 5, 5],
                        tint(co, 0.9 + 0.06 * k),
                        n=6,
                    )
                    m.joint("Shin" + side(s), knee, upper)
                    w(
                        [knee + V(k * 5, 0, 0), heel + V(k * 4, 0, 0), p, p + V(4 * s, 0, 10)],
                        [5, 6, 3, 0.06],
                        tint(co, 0.9 + 0.06 * k),
                        n=6,
                    )
                    w(
                        [knee + V(k * 3, 10, 4), knee + V(k * 4, 0, 8), heel + V(k * 4, 2, 9)],
                        [5, 4, 0.1],
                        M,
                        n=5,
                    )
        shoulder = V((24 if sk else 33 if de else 44) * s, 130 if sk or de else 118, 0)
        elbow = shoulder + V(s * (5 if sk else 17), -31, -3)
        hand = elbow + V(s * (8 if not sk else 1), -30, 21)
        upper = "Arm" + side(s)
        m.joint(upper, shoulder)
        if sk:
            hand = elbow + V(4 * s, -21 if s < 0 else 8, 24)
            bonearm(shoulder, elbow, 3)
            m.joint("Hand" + side(s), elbow, upper)
            for t in S:
                bonearm(elbow + X * t * 2.45, hand + X * t * 2.4, 1.65)
            for k in range(-2, 3):
                p = hand + V(k * 2.45, -8, 3)
                bonearm(hand + X * k, p, 1.13)
                bonearm(p, p + V(k * 0.64, -7, 3), 0.93)
        elif de:
            w([shoulder, elbow + Y * 13, elbow - Y * 2], [13, 12, 8], co)
            m.joint("Hand" + side(s), elbow, upper)
            w([elbow + V(s * 4, 12, -5), elbow, mix(elbow, hand, 0.6), hand], [0.1, 14, 12, 8], accent)
            for k in range(3):
                shard(m, elbow + V(s * 7, -k * 8, 5 * k), elbow + V(s * 20, 13 - k * 10, k * 7), 5, Red)
            m.part = upper
            b(shoulder, (17, 16, 16), accent)
            for i in range(3):
                p = shoulder + V(s * (5 - i * 5), 6, 7 - i * 6)
                shard(m, p, p + V(s * 16, 19 + 5 * i, -8), 6, accent)
            m.part = "Hand" + side(s)
            claws(m, hand, s, co, bone)
            wing(m, s, shoulder + V(-s * 14, 1, -15), 0.75, accent, "900f2e")
        elif rk:
            rock(shoulder, (26, 24, 26), R(8, 7, s * 25), c="77728c")
            for k in range(4):
                p = shoulder + V(s * (14 - k * 6), 13, 10 - 5 * k)
                shard(m, p, p + V(s * (25 - 5 * k), 21 + 6 * k, -9), 5.5, jade)
            rock(elbow + Y * 8, (14, 20, 18), c=vio)
            m.joint("Hand" + side(s), elbow, upper)
            rock(mix(elbow, hand, 0.6), (20, 24, 23), R(-22, 0, 13 * s))
            rock(hand - Y * 6, (17, 13, 16), c=vio)
            for k in range(4):
                p = hand + V(k * 8.6 - 13, -13, 11)
                rock(p, (5.1, 13, 10), R(12, 0, 0), c=stone)
        else:
            for k in range(-1, 2):
                p = V(7 * k, 0, k % 2 * 6)
                m.part = upper
                w([shoulder + X * k * 9, elbow + p - Y * 3], [10, 8], tint(co, 1.05 + k * 0.13), n=6)
                m.joint("Hand" + side(s), elbow, upper)
                w([elbow + p, hand + p], [8, 6], tint(co, 1.05 + k * 0.13), n=6)
                w(
                    [
                        shoulder + p + Y * 8,
                        shoulder + p + Z * 13,
                        elbow + p + Z * 11,
                        hand + p + Z * 8 - Y * (14 * k % 3),
                    ],
                    [7, 7, 4, 0.1],
                    M,
                    n=6,
                )
            claws(m, hand, s, co, Ac, 1.43)
            m.part = upper
            for k in range(3):
                p = shoulder + V(s * k * 4, 6, 10 - k * 6)
                w([p, p + V(s * 9, 16, 0), p + V(s * 19, 30 + k * 6, -7)], [5, 3, 0.04], co, n=6)
                shard(m, p + V(s * 7, 13, 0), p + V(s * 25, 19, 1), 5, M)
    m.part = "Torso"
    if sk:
        for s in S:
            w([(0, 78, 7), (s * 10, 81, 5), (s * 15, 89, 0), (s * 17, 95, -4)], [3, 6, 6, 0.25], bone)
            w(
                [(0, 91, -3), (s * 13, 92, -2), (s * 16, 92, 7), (s * 3, 87, 10)],
                [5, 4, 3, 1.5],
                tint(bone, 0.9),
            )
            b((s * 10, 80, 10), (4, 3, 1.2), B)
        for i in range(14):
            v = V(0, 89 + i * 4, -4 + 3 * cos(i * 0.53))
            b(v, (5, 2.3, 4), bone)
        for i in range(6):
            p = V(0, 104 + i * 5, -4)
            r = 17 + 4 * sin(i * 0.58)
            for s in S:
                w(
                    [
                        p,
                        p + V(s * r * 0.84, 2, 3),
                        p + V(s * r, -1, 10),
                        p + V(s * r * 0.76, -4, 17),
                        p + V(s * 2, -6, 19),
                    ],
                    [2.3, 2.4, 2.5, 2, 1.5],
                    bone,
                    n=6,
                )
        rod((0, 97, 14), (0, 129, 15), 2.7, bone)
        for s in S:
            bonearm((0, 132, 8), (23 * s, 130, 0), 2)
        lo([(128, 16, 14), (133, 17, 15), (139, 11, 12)], Red)
        for k in range(3):
            w(
                [(4, 136, 0), (23, 131, -17), (39, 123 - k * 6, -20), (55 + k * 5, 134 - k * 9, -33)],
                [4, 5, 4, 0.04],
                Red,
                0.44,
                5,
                Y,
            )
        m.joint("Head", (0, 151, 3))
        with m.at((0, 151, 3), R(4, -11, -8), 1):
            lo([(-8, 9, 9, 3), (-4, 13, 14), (5, 15, 14), (11, 13, 12), (15, 7, 8)], bone, 12, sharp=0.79)
            lo([(-16, 8, 8, 4), (-13, 9, 10, 4), (-8, 7, 8, 4)], bone2, 10)
            for s in S:
                b((s * 6, 0, 12.7), (5.4, 5, 2.2), Black)
                b((s * 6, 0, 14.9), (1.8, 2, 0.75), Aq)
                w([(s * 1, 3, 14), (s * 9, 6, 13), (s * 14, 5, 5)], [1.5, 2.7, 0.01], bone, 0.92, 5, Y)
                b((s * 10, -5, 10), (3.4, 2.5, 3), bone)
            for i in range(-3, 4):
                box((i * 2.25, -9, 13 - 0.25 * i * i), (0.99, 2.5, 1.34), W, bev=0.4)
            w([(0, -1, 14), (0, -6, 14)], [0.01, 2.5], D, n=4)
            w([(6, 15, 4), (2, 10, 12), (4, 9, 12.6), (2, 6, 14)], [0.5, 0.58, 0.64, 0.01], B, n=4)
    if de:
        lo([(65, 11, 8), (80, 20, 14), (99, 16, 13), (123, 33, 17), (133, 32, 16), (143, 15, 12)], co)
        for s in S:
            b((s * 15, 124, 11), (18, 11, 9), co, R(0, 0, 14 * s))
            for k in range(4):
                a = V(s * (21 - 2 * k), 115 - 8 * k, 9)
                w(
                    [a + V(s * 8, 5, -6), a - V(s * 2, 1, -4), V(0, 106 - 8 * k, 17 - k)],
                    [1, 6, 2],
                    accent,
                    0.63,
                    5,
                    Y,
                )
            for k in range(3):
                q = V(s * (10 + k * 6), 88, -3)
                w([q, q + V(s * 1, -12, 4), q + V(s * 5, -30, 2)], [5, 6, 0.09], Mar, 0.62, 5)
        gem((0, 122, 20), 5, 10, Fy, accent)
        m.joint("Tail", (0, 77, -7))
        w(
            [(0, 77, -7), (-21, 66, -37), (-46, 42, -41), (-79, 45, -29), (-88, 71, -14)],
            [8, 7, 5, 3.2, 2],
            co,
        )
        shard(m, (-88, 67, -14), (-84, 88, -13), 6, accent)
        m.joint("Head", (0, 148, 11))
        with m.at((0, 148, 11), scale=1):
            lo([(-15, 0.2, 0.2, 10), (-8, 11, 11, 5), (-1, 15, 14), (11, 14, 11), (20, 4, 4)], co, 10)
            for s in S:
                p = V((10 * s, 8, 1), (21 * s, 13, 0), (29 * s, 26, -5), (26 * s, 39, -11), (16 * s, 49, -13))
                w(p, [9, 9, 6, 3, 0.07], accent, 1, 7)
                for a, t in [(1, 9.6), (2, 6.8)]:
                    rod(mix(p[a], p[a + 1], 0.02), mix(p[a], p[a + 1], 0.18), t, G)
                eye(m, (s * 7, 1, 12.7), s, 6, sun)
                w([(0, 5, 13), (s * 11, 8, 12), (s * 18, 13, 2)], [2.6, 5, 0.04], accent, 0.84, 5, Y)
                w([(s * 9, -10, 10), (s * 10, -7, 15), (s * 11, 0, 17)], [3, 2, 0.1], bone, n=6)
                w([(s * 9, -1, 0), (s * 16, 0, 0), (s * 25, 8, -5)], [5, 5, 0.06], co, 0.6, 6, Y)
            gem((0, 11, 13), 3.3, 9, Fy, accent)
    if rk:
        rock((0, 68, 0), (32, 23, 21), c=vio)
        rock((0, 93, 0), (41, 25, 25))
        rock((0, 118, -3), (44, 21, 26), c="78758b")
        for y in [73, 91, 110]:
            for s in S:
                rock((s * (y * 0.19), y, 15), (y * 0.18, 10, 12), R(0, 14 * s, s * 11), c=stone)
        gem((0, 98, 28), 12, 21, Aq, vio)
        m.joint("Head", (0, 139, 6))
        with m.at((0, 139, 6), scale=1):
            rock(O, (22, 19, 19), c=vio)
            rock((0, -10, 10), (18, 10, 15))
            for s in S:
                b((s * 9, 0, 19), (8, 2.2, 3), Aq, R(0, 10 * s, s * 16), n=5)
                rock((s * 10, 9, 10), (13, 9, 14), R(0, 10 * s, s * 17), c="76748d")
                shard(m, (s * 8, 12, -8), (s * 13, 34, -9), 6, jade)
            gem((0, 12, 23), 4, 9, Aq)
            shard(m, (0, 12, -6), (0, 44, -15), 8, Aq)
    if sw:
        lo([(31, 24, 20), (53, 34, 25), (103, 41, 27), (128, 36, 24), (143, 10, 13)], co, 13, fold=0.16)
        for i in range(17):
            with m.at(r=R(0, i * 360 / 17, 0)):
                w(
                    [(0, 125, 17), (3, 109, 27), (0, 75, 31), (4, 44 - i % 3 * 12, 24)],
                    [8, 9, 7, 0.01],
                    tint(co, 0.8 + i % 4 * 0.13),
                    0.81,
                    5,
                )
                w(
                    [(0, 126, 19), (3, 111, 30), (0, 92, 36), (4, 65 - i % 4 * 9, 33)],
                    [10, 12, 7, 0.01],
                    tint(M, 0.75 + i % 4 * 0.13),
                    0.73,
                    6,
                )
        m.joint("Head", (0, 136, 14))
        with m.at((0, 136, 14), scale=1):
            b(O, (32, 21, 24), M)
            for s in S:
                eye(m, (s * 14, 2, 22), s, 10, sun)
                w([(0, 9, 18), (s * 16, 12, 21), (s * 38, 27, 0)], [5, 9, 0.2], M, 0.73, 6, Y)
                for k in range(3):
                    w(
                        [(s * 13, 11, 3), (s * 23, 19 + k * 4, -5), (s * (36 + k * 3), 46 - k * 6, -13)],
                        [5, 6, 0.01],
                        tint(M, 1.2),
                        0.52,
                        5,
                    )
            for k in range(-4, 5):
                w(
                    [
                        (k * 6, -6, 19 - 0.41 * k * k),
                        (k * 6, -12, 26 - 0.57 * k * k),
                        (k * 7, -41 + k * k, 30 - 0.81 * k * k),
                    ],
                    [5, 6, 0.02],
                    tint(M, 1.1 + 0.09 * (k % 3)),
                    0.8,
                    5,
                )
            b((0, 18, 0), (26, 3, 22), "305837")
            for i in range(12):
                with m.at(r=R(0, 30 * i, 0)):
                    w(
                        [(0, 18, 0), (0, 22, 7), (0, 28 + 9 * (i % 2), 14)],
                        [4, 6, 0.2],
                        "e26985" if i % 2 == 0 else "ffb798",
                        0.62,
                        5,
                    )
            b((0, 24, 0), 7, sun)


def bomb(m, fire):
    w = m.path
    b = m.ball
    lo = m.loft
    tor = m.tor
    gem = m.gem
    c = "483343m" if fire else "213968m"
    e = Br if fire else "36a9bcm"
    hot = Fy if fire else Aq
    with m.at((0, 67, 0)):
        lo([(-43, 11, 11), (-29, 34, 34), (0, 41, 41), (16, 34, 34), (30, 15, 15)], c, 12, sharp=0.85)
        for i in range(10):
            with m.at(r=R(0, 36 * i, 0)):
                w(
                    [(0, -37, 16), (0, -22, 36), (0, 1, 40), (0, 17, 32)],
                    [6, 11, 12, 8],
                    tint(c, 1.15),
                    0.51,
                    5,
                )
                w([(0, -32, 25), (0, -18, 42), (0, -5, 45)], [0.4, 2.7, 2], hot, 0.59, 6)
                b((0, -5, 45), 2.4, G if fire else W, n=7)
                if not fire or i % 2 == 0:
                    w([(0, -19, 40), (0, -5, 46), (0, 7, 48)], [3, 4, 0.01], c, 0.68, 5)
                if i in (2, 8, 4, 6):
                    shard(m, (0, -8, 37), (0, 5, 58), 7, e)
        for y, r, t in [(-35, 25, 3), (18, 35, 4), (30, 19, 3), (39, 16, 3)]:
            tor((0, y, 0), r, t, e, R(90), k=24)
        lo([(24, 21, 21), (35, 13, 13), (41, 16, 16)], c, 12)
        m.joint("Crown", (0, 37, 0))
        if fire:
            w([(0, 39, 0), (0, 50, 0), (12, 62, -2), (11, 74, -4)], [5, 5, 4, 3], L2)
            for k in range(8):
                a = V(sin(pi * k * 0.25), 0, cos(pi * k * 0.25))
                w(
                    [
                        (11, 68, -4),
                        V(11, 78, -4) + a * 8,
                        V(6, 90, -2) + a * 7,
                        V(11, 102 - 10 * (k % 3), -4) + a * 13,
                    ],
                    [3, 6, 4, 0.04],
                    Fy if k % 2 == 0 else sun,
                    n=6,
                )
            b((11, 80, 0), 8, "ffdf55g")
            for i in range(6):
                shard(m, (24 - i * 5, 80 + 13 * sin(i), 14), (30 - 6 * i, 86 + 16 * sin(i), 15), 1.78, sun)
        else:
            w([(0, 40, 0), (0, 57, 0), (6, 69, -4), (11, 85, -6)], [12, 16, 10, 0.04], cyan, 1, 7)
            for k in range(6):
                with m.at(r=R(0, k * 60, 0)):
                    w([(0, 43, 1), (0, 57, 11), (0, 65, 23), (0, 55, 35)], [6, 6, 5, 0.3], jade, 0.79, 6)
                    b((0, 52, 36), 3.5, W)
                    shard(m, (0, 65, 21), (0, 76, 25), 3.2, Aq)
        for s in S:
            m.joint("Head", (0, 4, 40))
            with m.at((s * 15, 5, 40), R(0, s * 21, s * 9)):
                eye(m, O, s, 9, hot)
                w([(-s * 11, 7, -2), (s * 2, 11, 0), (s * 19, 26, -1)], [3, 6, 0.06], e, 0.64, 6, Y)
            m.joint("Fin" + side(s), (s * 41, 0, 0))
            with m.at((s * 41, 0, 0), R(0, s * 80, 0)):
                tor(O, 12, 3, e)
                b(O, (10, 10, 6), c)
                for k in range(3):
                    w(
                        [(0, 0, 4), (k * 4, 7 - k * 6, 16), (k * 9, 30 - k * 8, 27)],
                        [5, 8, 0.05],
                        G if fire else cyan,
                        0.77,
                        5,
                        Y,
                    )
        m.part = "Torso"
        gem((0, -14, 44), 5, 11, hot, e)


def ghost(m):
    w = m.path
    lo = m.loft
    b = m.ball
    gem = m.gem
    co = "a2e8df"
    shade = "4885a0"
    w(
        [(41, 12, -42), (11, 15, -45), (-11, 33, -34), (-6, 56, -12), (0, 85, 0), (0, 114, 0), (0, 130, 0)],
        [0.1, 6, 16, 22, 16, 29, 10],
        blue,
        0.82,
    )
    for k in range(13):
        a = 2 * pi * k / 13
        d = V(cos(a), 0, sin(a))
        w(
            [
                V(0, 118, 0) + d * 12,
                V(0, 104, 0) + d * 22,
                V(0, 72, 0) + d * 17,
                V(-6, 45, -16) + d * 24,
                V(16 + 12 * sin(a), 14 + k % 3 * 12, -32) + d * 27,
            ],
            [8, 9, 7, 6, 0.03],
            shade if k % 3 else co,
            0.6,
            5,
        )
    m.joint("Head", (0, 134, 0))
    with m.at((0, 134, 0), R(8, -9, 0), 1):
        lo([(-19, 20, 16), (-1, 24, 19), (12, 21, 18, -4), (25, 14, 12, -10), (38, 1, 1, -17)], shade, 12)
        b((0, 0, 9), (16, 20, 14), Black)
        for s in S:
            w(
                [
                    (0, 27, -6),
                    (0, 19, 12),
                    (s * 15, 7, 17),
                    (s * 18, -5, 17),
                    (s * 29, -23, 8),
                    (s * 30, -63, 4),
                ],
                [4, 6, 6, 7, 8, 0.01],
                co,
                0.77,
                6,
            )
            b((s * 7, 1, 22), (2.3, 6.5, 1.4), Aq, R(0, s * 17, s * -19), n=5)
        gem((0, 18, 19), 3, 10, Aq, Si)
    for s in S:
        m.joint("Arm" + side(s), (s * 17, 110, 0))
        p = V(57 * s, 103 + 12 * s, 38)
        w([(s * 17, 110, 0), (s * 38, 103, 6), (s * 47, 82, 12), (s * 60, 37, 5)], [14, 16, 12, 0.1], shade)
        w([(s * 22, 101, 5), (s * 40, 93, 13), p], [13, 9, 4], co)
        with m.at(p, R(-44, s * 31, s * 23)):
            b(O, (10, 10, 4.5), blue)
            for k in range(5):
                a = V((k - 2) * 4, 1, 1)
                w(
                    [a, a + V((k - 2) * 2, 13, 3), a + V((k - 2) * 2.6, 18, 11), a + V((k - 2) * 3, 16, 17)],
                    [2.6, 2.36, 1.6, 0.08],
                    Aq,
                    n=5,
                )
        for k in range(3):
            a = V(s * (28 + k * 9), 44 + k * 13, 16)
            w([a, a + Y * 6, a + Y * 14 + X * 5], [1, 4, 0.04], Aq, n=6)
    m.part = "Torso"
    gem((0, 106, 23), 9, 14, Aq, Si)


def crab(m):
    b = m.ball
    lo = m.loft
    w = m.path
    rod = m.rod
    rust = "bd412c"
    light = "f08142"
    lo(
        [(24, 30, 23), (36, 53, 34), (50, 52, 34), (68, 39, 28, -3), (76, 23, 19, -8)],
        stone,
        9,
        sm=0,
        sharp=0.69,
    )
    for i in range(7):
        with m.at((0, 69, -5), R(0, 53 * i, 0)):
            b((0, -8, 23), (16, 14, 12), "787185", n=5, sm=0)
            shard(m, (0, -3, 23), (0, 8, 37), 7, stone)
    for s in S:
        for k in range(4):
            a = V(32 * s, 32, 18 - k * 13)
            q = a + V(s * (28 + k * 4), 16, 8 - k * 6)
            t = q + V(s * 15, -18, -6)
            u = V(t[0] + s * 8, 0, t[2] + 4)
            m.joint("Leg" + side(s) + str(k), a, "")
            w([a, q, t, u], [9, 8, 5, 0.2], rust, 0.78, 6)
            w([q - X * s * 7, q + Y * 2, t], [9, 11, 6], stone, 0.96, 5)
            shard(m, q, q + V(s * 10, 15, -3), 6, vio)
        p = V(s * 53, 43, 56)
        m.joint("Claw" + side(s), (s * 27, 34, 15))
        w([(s * 27, 34, 15), (s * 56, 22, 31), p], [13, 9, 12], rust)
        m.joint("Pincer" + side(s), p, "Claw" + side(s))
        with m.at(p, R(0, s * 18, s * 11)):
            b(O, (19, 18, 17), rust)
            w([(0, -7, 4), (-s * 15, -7, 8), (-s * 29, -3, 9), (-s * 37, 7, 7)], [10, 10, 6, 0.1], light)
            w([(s * 5, 7, 0), (-s * 4, 17, 7), (-s * 21, 20, 9), (-s * 34, 12, 8)], [13, 11, 6, 0.1], light)
            for n in range(3):
                for t in S:
                    a = V(-s * (10 + n * 6), 5 + t * 9, 11)
                    shard(m, a, a - Y * t * 6, 2.6, bone)
        m.joint("Head", (0, 50, 34))
        a = V(17 * s, 50, 37)
        rod(a - Y * 15, a, 5, D)
        eye(m, a, s, 9, sun)
        w([(6 * s, 53, 39), (22 * s, 57, 37), (34 * s, 63, 28)], [4, 6, 0.08], stone, 0.76, 5, Y)
        for i in range(3):
            q = V(s * (6 + i * 6), 32, 35)
            w([q, q + V(s * 2, 4, 7), q + V(-5 * s, 11, 9)], [3, 3, 0.05], W, n=5)
    m.part = "Torso"
    for i in range(4):
        a = V(-16 + i * 6, 70, -6)
        w([a, a + Y * 13, a + V((i - 2) * 8, 23 + i % 2 * 6, 0)], [4, 3, 1], rust)
        w([a + Y * 9, a + V(-8, 16, 4), a + V(-8, 21, 5)], [3, 2, 0.6], light)
    for n in range(3):
        m.tor((15 + n * 5, 74 - n * 3, 4 * n), 4.4, 2, W, R(65, 0, 28))


def serpent(m, worm):
    w = m.path
    b = m.ball
    tor = m.tor
    m.joint("Coil", (0, 10, 0), "")
    if worm:
        for i in range(12):
            with m.at(r=R(0, i * 30, 0)):
                b((0, 7, 33), (15, 12, 12), L if i % 2 == 0 else B, n=6, sm=0)
                shard(m, (0, 4, 28), (0, 20 + i % 3 * 3, 48), 7, L2)
        m.part = "Torso"
        pts = V((0, 0, 0), (-4, 28, -4), (-8, 52, -8), (-8, 77, -6), (-3, 93, 1), (0, 107, 13), (0, 113, 28))
        w(pts, [33, 29, 26, 23, 24, 27, 30], "772436")
        for i in range(1, 12):
            k = i // 2
            t = i % 2 * 0.5
            a = mix(pts[k], pts[k + 1], t)
            r = 30 - i * 0.6
            with m.at(a, R(max(0, (i - 4) * 8), 0, 0)):
                m.loft(
                    [(-7, r, r), (0, r + 2, r + 2), (5, r + 1, r + 1), (7, r - 2, r - 2)],
                    "aa4553" if i % 2 else "e37867",
                )
                for s in S:
                    w([(s * r, 0, 0), (s * (r + 4), 0, 1), (s * (r + 10), -9, 0)], [4, 3, 0.02], bone, n=5)
        m.joint("Head", pts[-1])
        with m.at(pts[-1], R(-15, 8, 0)):
            tor(O, 27, 10, "922844")
            b((0, 0, 2), (26, 26, 11), Black)
            for i in range(16):
                with m.at(r=R(0, 0, i * 22.5)):
                    w([(0, 29, 3), (0, 24, 11), (0, 13 + i % 2 * 4, 18)], [6, 5, 0.08], bone, n=5)
                    w([(0, 13, 6), (0, 12, 11), (0, 8, 16)], [3, 3, 0.08], L2, n=5)
            for s in S:
                eye(m, (s * 20, 25, 5), s, 7, sun)
    else:
        a = np.linspace(2.7 * pi, 0, 28)
        pts = np.stack((np.sin(a) * a * 8, 11 + np.cos(a) * 4, np.cos(a) * a * 6), 1)
        w(pts, np.linspace(0.2, 20, 28), blue, axis=Y)
        for i, p in enumerate(pts[:-1]):
            shard(m, p, p + V(2, 7 + i, 3), 1 + i * 0.22, jade)
        m.part = "Torso"
        pts = V(
            (0, 16, 0), (-11, 36, -3), (-17, 59, -9), (-14, 86, -10), (-9, 104, 0), (0, 116, 17), (0, 117, 33)
        )
        w(pts, [22, 19, 16, 14, 13, 17, 16], blue)
        w(pts[:-1] + V(0, -3, 14), [14, 14, 12, 11, 10, 13], W, 0.56)
        for k in range(1, 5):
            for i in range(3):
                a = mix(pts[k], pts[k + 1], i / 3) + V(0, -6, 20)
                w([a - X * 9, a - Y * 3 + Z, a + X * 9], [0.5, 1.7, 0.5], G, n=5, axis=Y)
            shard(m, pts[k] - Z * 8, pts[k] + V(0, 16, -27), 6, cyan)
        m.joint("Head", (0, 120, 30))
        with m.at((0, 120, 30), R(7, -9, 0), 1):
            b(O, (22, 19, 25), blue)
            w([(0, -7, 8), (0, -9, 25), (0, -10, 39)], [19, 15, 11], W, 0.58)
            w([(0, 0, 7), (0, -1, 21), (0, -3, 41)], [17, 16, 10], blue, 0.53)
            for s in S:
                for i in range(5):
                    a = V(s * 14, 7 - i * 3, -5)
                    w(
                        [a, a + V(s * 13, 4 - i, -7), a + V(s * (24 - i), 24 - i * 10, -29)],
                        [4, 7, 0.03],
                        cyan if i % 2 == 0 else jade,
                        0.5,
                        5,
                        Y,
                    )
                w([(s * 10, 10, 2), (s * 16, 25, -6), (s * 21, 37, -20)], [6, 5, 0.03], G)
                eye(m, (s * 14, 4, 16), s, 6, sun)
                w([(s * 5, 7, 22), (s * 16, 10, 14), (s * 24, 18, 5)], [3, 4, 0.04], cyan, 0.58, 6, Y)
                w(
                    [(s * 8, -4, 36), (s * 25, -12, 39), (s * 40, -30, 20), (s * 30, -39, 3)],
                    [2, 1.6, 1, 0.04],
                    G,
                    n=6,
                )
                for i in range(4):
                    shard(m, (s * (13 - i), -5, 19 + i * 5), (s * (14 - i), -14, 21 + i * 5), 1.9, W)
            m.gem((0, 13, 17), 4, 10, Aq)
