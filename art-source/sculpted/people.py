"""Uniform bases and fitted hair, brows, lids and hats for Sculpted figures."""

from math import cos, pi, radians, sin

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
    Ir,
    L,
    Mar,
    O,
    R,
    Red,
    Ry,
    S,
    St,
    V,
    W,
    X,
    Y,
    Z,
    mix,
    side,
    tint,
)

# Uniform, facing, hair, skin, iris
palettes = {
    "knight": [Red, Br, "4b2730", "bd714b", "ffae4fg"],
    "squire": [Red, W, "4d2726", "e99a6a", "62bdbag"],
    "brawler": ["c42522", "262238", "972619", "904839", "ffb33fg"],
    "fletcher": ["a50d26", "f93930", "e26221", "bf7a50", "a4ff6ag"],
    "chemist": ["df8226", "c31732", "331f3e", "b36244", "ffb333g"],
    "priest": ["f6d9a1", "a50f25", "302638", "eba875", "77c0efg"],
    "wizard": ["4b2679", "a52647", "d5b58f", "a55d40", "ffa93dg"],
    "elf": ["126b53", "afc946", "abdf9f", "d1804b", "55fcacg"],
    "time_caster": ["116571", "be152c", "f0e9ed", "824233", Aq],
    "white_mage": ["f9efdb", "d61832", "e48c96", "ffd1ab", "19afccg"],
    "vampire": ["291639", "a3102a", "1c1426", "c1b1ce", Ry],
    "zombie": ["504155", "8e522e", "294841", "99a868", "eefa63g"],
    "brigand": ["791d32", "2e2837", "522b25", "c87649", Fy],
    "brigand_archer": ["583341", "a51b32", "222137", "b96037", "ffad38g"],
    "hedge_mage": ["392458", "951436", "b2a395", "bb835d", "ff66a3g"],
    "goblin": ["692834", "86634d", "12676b", "97a943", "ffbf19g"],
}


def people(m):
    j = m.id
    knight = j == "knight"
    sq = j == "squire"
    bw = j == "brawler"
    ch = j == "chemist"
    vamp = j == "vampire"
    zom = j == "zombie"
    gob = j == "goblin"
    elf = j == "elf"
    pri = j == "priest"
    wiz = j in ("wizard", "hedge_mage")
    wm = j == "white_mage"
    tc = j == "time_caster"
    mage = wiz or pri or wm or tc
    bow = j in ("fletcher", "brigand_archer")
    brig = j == "brigand"
    fem = j in ["fletcher", "chemist", "elf", "time_caster", "white_mage", "brigand_archer"]
    cloth, edge, _hair, skin, eye = CLOTH, EDGE, HAIR, SKIN, IRIS
    trim = G2 if wm or pri else G
    metal = METAL
    b = m.ball
    w = m.path
    rod = m.rod
    lo = m.loft
    pl = m.plate
    gem = m.gem
    box = m.box
    m.joint("Torso", (0, 90, 0), "")
    m.socket("Head", (-4 if zom else 0, 145 if zom else 157, 12 if zom else 6 if gob else 2))
    # stance
    for s in S:
        x = s * (13 if mage or vamp else 24 if bw else 19)
        hip = V(9 * s, 87, 0)
        knee = V(0.75 * x, 51, 11 if s == -1 else 2)
        foot = V(x, 10, 9 if s == -1 else -7)
        if mage or vamp:
            hip = V(s * 7, 84, -2)
            knee = V(s * 9, 49, -1)
            foot = V(s * 11, 10, 4 if s < 0 else -6)
        if gob or zom:
            knee += V(s * 8, 1, 8)
        if bw:
            knee += V(s * 4, 0, 9)
        m.joint("Thigh" + side(s), hip, "")
        w(
            [hip + Y * 6, hip - Y * 10, knee + Y * 8, knee, knee - Y * 5],
            [8, 10.2, 7.8, 8.1, 6],
            skin if gob else LEG,
            1.1,
        )
        m.joint("Shin" + side(s), knee, "Thigh" + side(s))
        m.socket("Foot" + side(s), foot)
        w(
            [knee, knee - Y * 9, foot + Y * 12, foot, foot - Y * 5],
            [6, 8.2, 5.5, 5.2, 6],
            tint(BOOT, 0.55),
            1.1,
        )
        with m.at(foot, R(0, s * 17, 0)):
            lo([(-10, 7, 13, 5), (-7, 7.6, 14.6, 5), (-4, 7.1, 14, 5)], Black, sharp=0.57)
            lo([(-6, 7.4, 14, 5), (-1, 7.5, 13.8, 5), (2, 7, 9, 1), (7, 6.1, 7, 0)], BOOT, sharp=0.63)
            for i in range(3 if knight else 1):
                b((0, -2 + i, 14 - i * 4), (7.4, 3.8, 5), tint(BOOT, 1.08 + i * 0.11), R(9, 0, 0), sm=0)
            lo([(2, 6.5, 7), (4, 6.9, 7.6), (6, 6.3, 7)], G if knight else L2, sharp=0.7)
        end = mix(foot, knee, 0.79)
        w(
            [foot, foot + Y * 8, end - Y * 6, end, end + Y * 2],
            [5.4, 6.3, 8.6, 8.1, 8.7],
            BOOT,
            1.07,
            sharp=0.83,
        )
        rod(end - 2 * Y, end + Y * 1, 8.9, G if knight else tint(L, 1.4), d=1.08)
        if knight or brig or sq:
            with m.at(end + Z * 7, R(0, 10 * s, 0)):
                pl([(-7, 1), (0, 10), (7, 1), (4, -9), (0, -22), (-4, -9)], LEG, 4, 4)
                pl([(-8, 5), (0, 13), (8, 5), (6, -1), (0, -6), (-6, -1)], G if knight else St, 2, 5)
                pl([(-6, 5, 2), (0, 11, 2), (6, 5, 2), (0, -3, 2)], LEG, 2, 5)
        else:
            for k in [12, 21]:
                rod(mix(foot, end, k / 32), mix(foot, end, (k + 2) / 32), 7.7 if k == 12 else 8.6, B, d=1.14)
    m.joint("Waist", (0, 90, 0), "")
    # coat, folded panels and spine
    if mage or vamp:
        r = 36 if mage else 29
        length = 14 if not vamp else 37
        skirt = [
            (length, r, r * 0.68, -6),
            (length + 4, r * 0.98, r * 0.675, -5),
            (53, 23, 16, -2),
            (94, 16, 12),
        ]
        lo(skirt, cloth, 24, fold=0.07, sm=0)
        lo(
            [
                (length - 0.5, r + 1, r * 0.68 + 1, -6),
                (length + 1, r + 1, r * 0.68 + 1, -6),
                (length + 2, r + 0.5, r * 0.68 + 0.5, -5),
            ],
            trim,
            24,
            fold=0.07,
            sm=0,
        )
        for s in S:
            a = V(s * 6, 98, 13)
            c = V(s * 10, length, 19)
            w([a, V(s * 7, 60, 16), c + Y * 2, c + Y * (-5)], [5, 6, 7, 0.06], edge, 0.23, 4)
            rod(c - Y * 3, c + Y * 4, 1.6, G, n=4)
            gem(c + V(0, 12, 2), 2.4, 5, cloth)
    else:
        lo([(72, 23, 16, -2), (87, 19, 13), (97, 16, 12)], cloth, 16, fold=0.075)
        for k in range(12):
            a = 30 * k
            with m.at(r=R(0, a, 0)):
                l = 29 if k == 0 or k == 6 else 15 + 5 * (k % 3 == 0)
                if zom:
                    l += k * 13 % 15
                if elf:
                    l *= 1.18
                rd = 16 + 6 * abs(sin(radians(a)))
                co = cloth if not elf else (edge if k % 2 == 0 else "2d995e")
                w(
                    [
                        (0, 92, rd * 0.69),
                        (0, 78, rd * 0.94),
                        (0, 78 - l * 0.61, rd + 3),
                        (s * 3 if zom else 0, 78 - l, rd + 4),
                    ],
                    [4, 6.3, 6 if not elf else 4, 0.1],
                    co if k % 2 == 0 else tint(co, 0.8),
                    0.25,
                    4,
                )
                if knight and k not in (0, 6):
                    for i in range(2):
                        with m.at((0, 86 - i * 6, rd * 0.91 + i * 2.3), R(-18, 0, 0)):
                            pl([(-5, 4), (5, 4), (6, -3), (0, -6), (-6, -3)], METAL, 2, 2)
                            b((0, -3, 1.6), 0.88, G2, n=5)
                if k == 0 and not zom:
                    gem((0, 70, rd + 4), 3, 7, edge if not knight else G2)
    m.part = "Torso"
    lo(
        [
            (82, 17, 12),
            (102, 16, 11),
            (120, 21 if not fem else 18, 12.8),
            (131, 24, 13),
            (137, 19, 10),
            (142, 8, 8),
        ],
        skin if bw or gob else cloth,
        sharp=0.85,
    )
    if knight or brig or vamp or ch or sq or bow:
        body = metal if knight or brig or vamp else edge if ch else tint(cloth, 0.95)
        lo(
            [(96, 17, 12), (102, 18, 13), (112, 19, 14), (124, 24, 16, 1), (133, 23, 14), (139, 11, 10)],
            body,
            sharp=0.78,
        )
        if knight or vamp or brig:
            for i in range(3):
                y = 97 + i * 5
                lo(
                    [
                        (y, 18 + i * 0.7, 13.5 + i * 0.5),
                        (y + 1, 18.8 + i * 0.7, 14.2 + i * 0.5),
                        (y + 6, 18 + i * 0.7, 14 + i * 0.5),
                    ],
                    tint(body, 1 + i * 0.15),
                    sharp=0.8,
                )
            for s in S:
                pl(
                    [(0, 112, 15), (17 * s, 117, 13), (22 * s, 130, 9), (16 * s, 136, 11), (0, 131, 16)],
                    metal,
                    2,
                    4,
                )
                for i in [0, 1, 2]:
                    a = V(s * (2 + i * 2), 114 + i, 17.1)
                    u = V(s * (13 + i * 3), 134 - i * 2, 13)
                    w([a, mix(a, u, 0.55) + Z * 3, u], [0.2, 1.35, 0.1], G if knight else St, 0.7, 4, axis=Y)
            gem((0, 126, 18), 4, 7, TEAM if knight else JEWEL)
        else:
            w(
                [(-18, 133, 9), (-9, 123, 16), (0, 115, 16), (14, 98, 10.6)],
                [3.4, 3.4, 3.6, 3.4],
                L,
                0.36,
                6,
                axis=Y,
            )
            for i in range(3):
                b((9 - i * 3, 104 + i * 3, 14 + i * 1.45), 1.03, G, n=5)
            if sq:
                for i in range(3):
                    rod((-10, 107 + i * 5, 14 + i * 0.8), (10, 107 + i * 5, 14 + i * 0.8), 0.84, G)
    if bw:
        for s in S:
            b((s * 10, 124, 9), (11.2, 7, 6.6), skin, R(10, 0, 8 * s))
            for i in range(3):
                b((s * 4.9, 113 - i * 6, 10), (5, 4.4, 3.2), tint(skin, 0.96))
        w([(-14, 136, 5), (-8, 125, 16), (0, 114, 15), (13, 97, 10)], [5, 5, 5, 4], TEAM, 0.4, 8, axis=Y)
    if mage or elf:
        for s in S:
            w(
                [(s * 12, 140, 2), (s * 14, 129, 12), (s * 11, 117, 13), (s * 6, 94, 12)],
                [4, 6, 4, 3.5],
                edge,
                0.38,
                6,
            )
            w(
                [(s * 12, 139, 6), (s * 13, 129, 15), (s * 10, 117, 15), (s * 6, 94, 13)],
                [0.3, 0.89, 0.94, 0.45],
                G,
                0.82,
                5,
            )
        for i in range(3):
            gem((0, 104 + i * 6, 13.3), 1.35, 2, edge)
    m.part = "Waist"
    lo([(87, 19, 14), (88, 20, 14.8), (97, 18.5, 14), (98, 17, 13)], L if not bw else TEAM, sharp=0.8)
    for y in (88, 96):
        lo(
            [(y, 20.2 - (y - 88) * 0.16, 15.1), (y + 1, 20 - (y - 88) * 0.16, 15)],
            G if not zom else L2,
            sharp=0.8,
        )
    box((0, 92, 15.3), (6, 4.3, 1.8), G, bev=0.7)
    box((0, 92, 17), (4, 2.6, 1), B)
    gem((0, 92, 18), 2, 3.1, eye if mage else TEAM)
    for s in S:
        with m.at((s * 15, 88, 10), R(0, s * 35, -9 * s)):
            if ch or (wiz and s > 0):
                for i, t in enumerate([Aq, JEWEL]):
                    with m.at((i * 6 - 3, 0, 4)):
                        lo([(-9, 0, 0), (-7, 2.9, 3), (-1, 3, 3), (1, 1.7, 1.7), (4, 1.7, 1.7)], t, 8)
                        rod((0, 0, 0), (0, 3, 0), 2.45, Br)
                        rod((0, 3, 0), (0, 5, 0), 1.6, L)
            elif not knight:
                box(O, (5, 5, 3.5), L, bev=1)
                box((0, 2, 2), (5.5, 3, 2.1), L2, bev=0.6)
                b((0, 0.3, 4.2), 1, G, n=6)
    m.part = "Torso"
    rod((0, 131, 1), (0, 154, 2), 8, skin)
    # Cape with individually pleated panels
    if mage or knight or vamp or elf or sq or bow or brig:
        m.joint("Mantle", (0, 134, -9))
        l = 16 if knight or vamp or mage else 55 if elf or bow else 78
        mantle = TEAM if knight or tc or prim(j) or vamp or sq else tint(cloth, 0.78)
        for k in range(-3, 4):
            x = k * 6
            wid = 1.3 if not vamp else 1.55
            bot = V(x * 1.63 * wid + 9, l + abs(k) * 2 - (k % 2) * 9, -32 - 12 * (vamp) + 0.023 * x * x)
            a = V(x, 136 - abs(k), -6 - 8 * (1 - abs(k) / 4))
            c = V(x * 1.32, 111, -21 + 0.024 * x * x)
            w(
                [a, c, mix(c, bot, 0.7), bot + Y * 7, bot],
                [5.5, 6.9, 8 * wid, 7 * wid, 0.15],
                tint(mantle, 1 - 0.16 * (k % 2)),
                0.33,
                6,
            )
            if abs(k) == 3:
                w([a, c, bot], [1, 1.9, 0.3], G if mage or knight else Mar, n=6)
    m.joint("Insignia", (0, 133, 0))
    # collars, scarf and throat jewel
    if vamp:
        for s in S:
            pl([(0, 126, -15), (s * 26, 136, -12), (s * 39, 172, -16), (s * 13, 155, -16)], TEAM, 5, 4)
    if not zom:
        lo(
            [(126, 10, 8, 4), (134, 22, 15.5), (141, 17, 13), (142 if not bow else 151, 13.5, 12)],
            cloth if mage or bw or gob or elf else TEAM,
            sharp=0.78,
        )
        for s in S:
            w(
                [(s * 19, 138, 2), (s * 13, 134, 12), (0, 128, 17)],
                [3, 3.3, 1.7],
                edge if not knight else TEAM,
                0.76,
                6,
            )
        gem((0, 132, 17.8), 3.5, 5.2, JEWEL)
    if zom:
        for i in range(4):
            w(
                [(-18, 119 + i * 3, 8), (0, 112 + i * 4, 13), (14, 105 + i * 5, 9)],
                [2, 1, 0.1],
                Mar,
                0.6,
                5,
                Y,
            )
        w([(-24, 122, 3), (-15, 136, 7), (11, 135, 8), (19, 122, 8)], [3, 6, 5, 1], edge)
        for i in range(3):
            w(
                [(10 + i * 4, 132, 8), (13 + i * 3, 127, 9), (8 + i * 4, 114 + i % 2 * 6, 11)],
                [3, 3, 0.1],
                edge,
                0.5,
            )
    # arms
    for s in S:
        a = V(23 * s, 129, 0)
        el = V(30 * s, 106, -2)
        p = V(32 * s, 85, 9)
        fist = 6
        hand = skin if bw or gob or zom or vamp or mage else GLOVE
        if s == -1 and mage:
            p = V(-38, 112, 24)
            el = V(-31, 103, 2)
        if s == 1 and mage:
            p = V(27, 87, 8)
        if j == "hedge_mage" and s == 1:
            p = V(34, 109, 23)
        if pri and s == 1:
            p = V(6, 115, 21)
            el = V(28, 100, 10)
        if tc and s == 1:
            p = V(39, 126, 22)
            el = V(32, 104, 8)
        if wm and s == 1:
            p = V(35, 96, 17)
        if wiz and s == 1 and j != "hedge_mage":
            p = V(42, 113, 23)
            el = V(33, 100, 8)
        if sq and s == 1:
            p = V(21, 94, 15)
            el = V(35, 107, 0)
        if knight and s == 1:
            p = V(29, 103, 19)
        if s == -1 and (knight or sq or brig):
            p = V(-35, 88, 16)
            el = V(-31, 105, 1)
        if s == -1 and ch:
            p = V(-34, 105, 23)
        if bow and s == -1:
            p = V(-36, 95, 21)
        if bw:
            el = V(34 * s, 105, 8)
            p = V(23 * s, 126 if s == 1 else 116, 26)
            fist = 8
        if elf and s == -1:
            p = V(-37, 86, 17)
        if zom or vamp:
            el = V(s * 33, 104, 5)
            p = V(s * 37, 102 + 15 * s, 25)
        if gob:
            p = V(41 * s, 78, 16)
        arm = skin if bw or gob or zom else cloth
        m.joint("Arm" + side(s), a)
        m.socket("Grip" + side(s), p)
        w([a + Y * 5, a, mix(a, el, 0.52), el - Y * 3], [6, 9.4, 8.4, 6.6], arm, 1.1)
        if mage:
            w([a, el], [9.5, 11], cloth, 1.02, 12, X)
        m.joint("Hand" + side(s), el, "Arm" + side(s))
        w([el + Y * 3, el, mix(el, p, 0.45), p], [6.5, 7.6, 7.1, 4.7], arm)
        if mage:
            w([el + Y * 3, el, mix(el, p, 0.63), mix(el, p, 0.86)], [10.6, 11, 12.4, 13], cloth, 1.02, 12, X)
            w([mix(el, p, 0.71), mix(el, p, 0.81), mix(el, p, 0.87)], [13, 13.6, 13.2], edge, 1.02, 12)
            rod(mix(el, p, 0.805), mix(el, p, 0.86), 13.9, G, 12)
        if not mage and not zom:
            co = GLOVE
            w([mix(el, p, 0.12), mix(el, p, 0.27), mix(el, p, 0.8), p], [8.2, 8.5, 5.9, 5.5], co)
            for i in range(5 if bw or knight else 2):
                t = 0.2 + i * (0.14 if bw or knight else 0.49)
                rod(
                    mix(el, p, t),
                    mix(el, p, t + 0.087),
                    9.2 - (t - 0.2) * 4.4,
                    tint(Br, 1.3) if knight else TEAM if bw else G,
                )
        m.part = "Arm" + side(s)
        if not gob and not zom:
            pa = metal if knight or brig or vamp else edge if elf or mage or ch else cloth
            for i in range(3 if knight or vamp or brig else 2 if not bw else 1):
                y = 124 + i * 6
                rx = 11 + i * 1.36
                with m.at((s * (26 - i * 1), y, 0), R(0, 0, s * 10)):
                    lo(
                        [(-3, rx, 12), (0, rx + 0.4, 12.8), (6, rx * 0.78, 9), (9, rx * 0.21, 4)],
                        tint(pa, 1 + 0.09 * i),
                        sharp=0.83,
                    )
                    lo(
                        [(-4, rx + 0.2, 12.2), (-3, rx + 1, 13.2), (-1.5, rx + 0.9, 13)],
                        G if not bw else W,
                        sharp=0.83,
                    )
                    if knight or vamp:
                        gem((0, 2, 12), 1.45, 2.65, TEAM)
            if elf or wm or vamp or knight:
                for i in range(3):
                    t = V(s * (34 - i * 3), 130 + i, 7 - i * 4)
                    w(
                        [t - Y * 6, t + Y * 5, t + V(s * (6 + i * 1.65), 10 + i * 4, -4)],
                        [2.1, 4, 0.08],
                        G if knight else pa,
                        0.6,
                        4,
                    )
        with m.at(p, part="Hand" + side(s)):
            b(O, (fist, fist * 1.04, fist * 1.05), hand)
            if not zom and not vamp:
                for k in range(4):
                    b(
                        (s * 1.5, (k - 1.5) * fist * 0.43, fist * 0.63),
                        (fist * 0.69, fist * 0.25, fist * 0.49),
                        tint(hand, 1.13) if not bw else TEAM,
                        n=6,
                    )
                b((-s * fist * 0.71, 1, fist * 0.33), (2.6, 4.6, 3.4), hand, R(23, 0, -s * 21))
            else:
                for k in range(5):
                    t = V((k - 2) * 2.3, 0, 4)
                    w(
                        [t, t + V((k - 2) * 1.4, 1, 6), t + V((k - 2) * 1.9, -6, 11)],
                        [1.6, 1.4, 0.1],
                        skin,
                        n=5,
                    )
    if bow:
        with m.at((11, 120, -15), R(-10, 0, -23), part="Torso"):
            rod((0, -35, 0), (0, 15, 0), 7, L)
            rod((0, 14, 0), (0, 18, 0), 7.6, G)
            for k in range(4):
                a = V(-5 + 3 * k, 9, (-1) ** k * 3)
                u = a + V(k * 3 - 3, 36 + 4 * (k % 2), 0)
                rod(a, u, 0.84, B)
                w([u - Y * 12, u - Y * 7, u + Y * 3], [0.6, 2.6, 0.1], TEAM if k % 2 else W, 0.5, 4)
    for female in (True, False):
        face(m, j, HAIR, SKIN, IRIS, female)
    m.part = "Hat"
    headgear(m, j, HAIR, CLOTH, EDGE, IRIS)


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


def prim(j):
    return j in ("priest", "white_mage")


def face(m, j, hair, skin, eye, fem):
    b = m.ball
    w = m.path
    rod = m.rod
    lo = m.loft
    tor = m.tor
    pl = m.plate
    gob = j == "goblin"
    vamp = j == "vampire"
    zom = j == "zombie"
    with m.at(part="FaceF" if fem else "FaceM"):
        # narrower jaw and visible bridge, cheekbones and orbit
        lo(
            [
                (-12, 4.1 if fem else 5.6, 4.5, 4.3),
                (-10, 7 if fem else 8.3, 7.6, 2.1),
                (-5, 9.6, 9.5, 1),
                (-1, 10.2, 10.3, 0.2),
                (2, 10.5, 10.6),
                (8, 9.8, 10.4, -0.8),
                (11, 7.9, 8.8, -1),
                (13.7, 3, 4, -1),
            ],
            skin,
            16,
            sharp=0.72,
            sm=0.94,
        )
        sh = tint(skin, 0.77)
        w(
            [(0, 4, 10), (0, 0, 10.7), (0, -3.8, 12.2 if not gob else 16), (0, -4.7, 10.9)],
            [1.1, 1.47, 1.8, 1.9],
            tint(skin, 1.04),
            0.85,
            5,
            sm=0.28,
        )
        for s in S:
            if gob or j == "elf" or vamp:
                w(
                    [(8 * s, -2, 0), (13 * s, 0, 0), (s * (27 if gob else 21), 10, -5)],
                    [3.5, 4, 0.1],
                    skin,
                    0.48,
                    6,
                    Y,
                )
                w(
                    [(10 * s, -1, 1.6), (13 * s, 0, 2), (s * (23 if gob else 18), 7, -2)],
                    [2, 2, 0.06],
                    sh,
                    0.26,
                    5,
                    Y,
                )
            else:
                b((10 * s, -2, 0), (1.9, 3.3, 2.3), skin, R(0, 0, -14 * s))
            if j in ("brawler", "elf", "time_caster") or (gob and s == 1):
                tor((12 * s, -5, 0), 2.8, 0.68, G)
            with m.at((4.9 * s, 0.3, 9.6), R(0, 17 * s, 9 * s)):
                m.feature = 1
                pl(
                    [(-3.75, 1.3, 0), (2.9, 1.4, 0), (3.4, 0, 0), (0, -1.8, 0), (-3.5, -0.25, 0)],
                    D,
                    0.9,
                    1.25,
                )
                if not (zom and s < 0):
                    m.feature = 2
                    b((0, -0.32, 0.84), (2.79, 1.03, 0.62), W if not (vamp or gob) else eye, n=8)
                    b((-s * 0.26, -0.29, 1.29), (1.05, 1.01, 0.37), D if not vamp else JEWEL, n=8)
                    if not vamp:
                        b((-s * 0.31, -0.39, 1.59), (0.63, 0.64, 0.14), eye, n=8)
                    b((-0.48 - s * 0.2, 0.1, 1.78), 0.21, W, n=6)
                m.feature = 3
                w(
                    [(-s * 3.5, 0.87, 0.46), (0, 1.78, 0.89), (s * 2.8, 1.72, 0.7), (s * 4, 1.1, -0.2)],
                    [0.76, 1.17, 0.83, 0.08],
                    tint(hair, 0.46),
                    0.93,
                    5,
                    Y,
                )
                m.feature = 0
                if j in ("brawler", "goblin", "zombie", "elf"):
                    for k in range(2):
                        rod(
                            (1 * s, -2.5 - k * 1.5, 0.56),
                            (3.6 * s, -1.8 - k * 1.5, 0.1),
                            0.35,
                            W if not zom else D,
                            5,
                        )
            if vamp:
                w([(s * 3, -6, 10), (s * 3, -9, 10.4)], [1, 0.01], W, n=5)
        if not fem and j in ("wizard", "hedge_mage", "brigand"):
            m.part = "Beard"
            for i in range(-3, 4):
                long = 18 if j == "wizard" else 9 if j == "hedge_mage" else 3
                w(
                    [
                        (i * 2.6, -5, 9 - 0.43 * i * i),
                        (i * 2.55, -10, 10 - i * i * 0.4),
                        (i * 1.4, -12 - long * (1 - 0.056 * i * i), 14 - 0.56 * i * i),
                    ],
                    [2, 3.65, 0.03],
                    tint(hair, 1 - 0.08 * (i % 3)),
                    0.86,
                    6,
                )
            for s in S:
                w(
                    [(0, -5, 11), (s * 4, -6, 12), (s * 9, -12, 10)],
                    [1.3, 2.35, 0.1],
                    tint(hair, 1.13),
                    0.75,
                    6,
                    Y,
                )
        if zom:
            rod((-8, 8, 7), (6, 4, 11), 0.5, B)
            for i in range(-2, 3):
                rod((i * 2.7, 5 - i * 0.8, 10), (i * 2.7, 8 - i * 0.8, 9), 0.4, Black)
    with m.at(part="HairF" if fem else "HairM"):
        if gob:
            for k in range(8):
                w(
                    [(0, 11, 6 - 2 * k), (0, 15, 7 - 2.8 * k), (0, 27 - k * 1.6, -2 - 3 * k)],
                    [2.6, 4, 0.05],
                    tint(hair, 1.26 - 0.09 * (k % 3)),
                    0.73,
                )
        else:
            with m.at((0, 2, -3), R(-27, 0, 0)):
                lo([(-10, 7.5, 6), (-5, 11, 10.5), (3, 11.9, 12.7), (11, 10.2, 9.7), (14, 4, 5)], hair, 12)
            for i in range(-3, 4):
                x = i * 2.8
                w(
                    [
                        (x, 13, -1),
                        (x + 1.5, 16 - i * i * 0.36, 6),
                        (x + 2, 10, 10 - i * i * 0.41),
                        (x - 3, 4 + i * i * 0.39, 11.4 - i * i * 0.28),
                    ],
                    [2.6, 3.75, 3.37, 0.02],
                    tint(hair, 1.18 - 0.12 * (i % 3)),
                    0.62,
                    5,
                )
            for s in S:
                for k in range(4):
                    w(
                        [
                            (7 * s, 11, 5 - 3 * k),
                            (s * 10.6, 6, 5 - 3 * k),
                            (s * (9.8 + 1.5 * k), -4 - (6 if fem else 1) * k / 3, 5 - 4.5 * k),
                        ],
                        [3.2, 3.4, 0.01],
                        tint(hair, 1.25 - 0.08 * k),
                        0.76,
                        5,
                        Z,
                    )
                if vamp:
                    for k in range(3):
                        w(
                            [(0, 9, 8), (8 * s, 14, -k * 3), (s * (17 + k * 2), 20 - k * 4, -10)],
                            [4, 5, 0.02],
                            hair,
                            0.8,
                            6,
                            Y,
                        )
            if j in ("brawler", "time_caster", "squire", "chemist", "knight", "elf", "white_mage"):
                q = V(0, 12, -10) if j not in ("white_mage", "elf") else V(0, 0, -11)
                rod(q, q - Z * 5, 4, G)
                for i in range(-2, 3):
                    if j in ("elf", "white_mage"):
                        w(
                            [
                                q - 4 * Z,
                                (i * 2, -4, -18),
                                (i * 3, -19, -20),
                                (i * 4 + 3, -48 + 4 * abs(i), -31),
                            ],
                            [2.6, 4, 3.8, 0.1],
                            tint(hair, 1.27 - 0.1 * (i % 3)),
                            0.86,
                            6,
                        )
                    else:
                        w(
                            [
                                q - 4 * Z,
                                (i * 2, 17 - i * i, -22),
                                (i * 3, 6 - i * i, -31),
                                (i * 3 + 4, -16 - i, -33),
                            ],
                            [2, 4.3, 3.6, 0.1],
                            tint(hair, 1.27 - 0.1 * (i % 3)),
                            0.93,
                            6,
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


def headgear(m, j, hair, cl, ed, eye):
    if j == "knight":
        return helmet(m)
    b = m.ball
    lo = m.loft
    pl = m.plate
    w = m.path
    rod = m.rod
    tor = m.tor
    gem = m.gem
    if j in ("goblin", "zombie", "vampire"):
        return
    # close-cut hair gasket only under open crowns
    if j not in ("brawler", "brigand", "elf", "chemist", "white_mage"):
        with m.at((0, 3, -3), R(-28, 0, 0)):
            lo([(-10, 7, 7), (-4, 11, 10), (5, 11.8, 11.7), (10, 7, 7)], hair, 12)
    if j == "squire":
        lo([(4, 11, 12), (6, 12.6, 13), (9, 12, 13)], B, 12)
        lo(
            [(6, 12.6, 13), (9, 17, 14, -1, 2), (13, 17, 14, -2, 4), (16, 10, 10, -1, 3), (17, 1, 2, 0, 4)],
            cl,
            12,
        )
        w([(-8, 7, 11), (-14, 14, 7), (-22, 23, -2)], [1, 3.4, 0.01], W, 0.4, 4, axis=Y)
        gem((-8, 8, 11), 2.6, 3.6, TEAM)
    if j in ("brawler", "brigand", "elf", "chemist", "white_mage"):
        with m.at((0, 3, -3), R(-30, 0, 0)):
            lo([(-11, 5, 6), (-4, 11.6, 11), (4, 12.4, 12.5), (11, 9, 9), (13, 2, 1)], hair, 14)
        if j == "brawler":
            rod((0, 12, -4), (0, 19, -6), 4.5, G)
            for i in range(5):
                w(
                    [(0, 18, -6), (i - 2, 25, -9 - i), (i * 2 - 4, 25, -20), (i * 2 - 5, 6 - i * 2, -34)],
                    [3, 4, 5, 0.02],
                    tint(hair, 1.32 - 0.11 * i),
                    0.91,
                    7,
                )
        for s in S:
            if j in ("white_mage", "chemist", "elf"):
                for i in range(7):
                    b(
                        (s * (11.5 + sin(0.8 * i) + 0.87 * (i % 2)), -3.9 * i, 2 + i * 1.85),
                        (2.86, 4.6, 3.2),
                        tint(hair, 1 + 0.1 * (i % 2)),
                        R(0, 0, s * 28 * (-1) ** i),
                        n=7,
                    )
                rod((s * 11, -24, 13), (s * 11, -27, 14), 2.5, G)
                w([(s * 11, -26, 14), (s * 11, -29, 15), (s * 13, -36, 16)], [2, 3.2, 0.1], hair)
        lo(
            [(3, 12.4, 13), (5, 13, 14), (9, 12, 13)],
            ed if j == "white_mage" else TEAM if j != "elf" else cl,
            14,
        )
        gem((0, 6, 13.8), 2.1, 3, eye)
        if j == "chemist":
            for s in S:
                with m.at((s * 6.3, 8, 11), R(-16, 24 * s, 0)):
                    rod((0, 0, -4), (0, 0, 4), 6, Ir, 12)
                    tor((0, 0, 4), 5.6, 1.2, G)
                    b((0, 0, 4), (5, 5, 1.9), "147d89m", n=12)
                    rod((-2, 2.8, 5.8), (-3, 1, 5.8), 0.5, Aq)
            for k in range(4):
                b((0, 7 + k * 2, -12), (8 - k, 7, 7), hair)
        if j in ("elf", "white_mage"):
            for i in range(9):
                with m.at(r=R(0, 40 * i, 0)):
                    l = 21 if i % 3 == 0 else 14
                    w(
                        [(0, 6, 11), (0, 13, 12.2), (0, l + 3, 15)],
                        [2.8, 5.5, 0.02],
                        cl if j != "elf" else ed,
                        0.51,
                        5,
                    )
                    w([(0, 7, 12), (0, 12, 15), (0, l, 15.6)], [0.7, 1, 0.01], G, 0.7, 4)
            gem((0, 8, 15.3), 3, 5, JEWEL)
    if j in ("fletcher", "brigand_archer"):
        lo([(-11, 13, 9, -6), (2, 15, 11, -5), (10, 14, 13, -4), (17, 9, 9, -5), (20, 1, 1, -12)], cl, 12)
        for s in S:
            w(
                [(0, 7, 15), (s * 9, 7, 11), (s * 13, 1, 6), (s * 14, -9, 2), (s * 16, -21, 4)],
                [2, 4.4, 5.6, 6, 9],
                cl,
                0.93,
                7,
            )
            w(
                [(0, 6, 15), (s * 9, 5, 14), (s * 12, 0, 10), (s * 12, -12, 10), (s * 16, -18, 12)],
                [0.24, 1.1, 0.96, 1.3, 0.2],
                ed,
                n=6,
            )
        pl([(-14, 7, 8), (0, 5, 16), (14, 7, 8), (8, 15, 5), (0, 20, -4), (-8, 15, 5)], cl, 4, 4, (0, 13, 10))
        w([(10, 8, 9), (16, 16, 2), (24, 28, -4)], [0.7, 4, 0.02], W, 0.33, 4, Y)
        gem((0, 9, 16), 1.9, 3, G2)
        w([(-10, -3, 6), (0, -6, 11), (10, -3, 6)], [3, 6, 3], Mar, 0.58, 7, Y)
    if j == "priest":
        lo([(4, 12, 13), (9, 14, 14), (20, 13, 11), (30, 1.5, 6)], W, 8)
        for s in S:
            pl([(0, 5, 15), (s * 13, 9, 9), (s * 12, 23, 6), (0, 32, 8)], W, 2, 1.1)
            w([(0, 4, 16), (s * 12, 11, 10), (s * 17, 25, 3)], [1.6, 2.4, 0.15], G, 0.77, 5, Y)
            w(
                [(s * 10, 8, -7), (s * 15, -4, -10), (s * 19, -32, -14), (s * 27, -46, -12)],
                [3, 4.5, 4, 0.02],
                ed,
                0.35,
                5,
            )
        gem((0, 16, 14), 4, 7, JEWEL)
    if j in ("wizard", "hedge_mage"):
        lo([(5, 25, 23), (6, 28, 25), (8, 24, 22), (10, 14, 15)], cl, 16, fold=0.046)
        lo([(5, 27, 24), (6.3, 28.6, 25.7), (7, 28, 25)], G, 16, fold=0.046)
        lo(
            [(6, 15, 16), (17, 12, 12, -2), (30, 7, 8, -6, 2), (36, 4, 4, -9, 7), (33, 0.1, 0.1, -14, 17)],
            cl,
            10,
        )
        lo([(8, 15.3, 16.3), (13, 13.7, 14.7, -0.8)], ed, 14)
        gem((0, 11, 15.6), 3, 5, "cd67ffg")
        for s in S:
            for i in range(3):
                gem((s * (i * 3 + 1), 24 - i * 3, 5 + i * 1.2), 0.72, 1.8, G2, None)
    if j == "time_caster":
        lo([(4, 12, 14), (8, 14, 15), (14, 13, 13), (18, 9, 10), (19, 0, 0)], cl)
        tor((0, 10, 1), 18, 1.15, G, R(64, 0, -30))
        for s in S:
            w([(s * 10, 8, -1), (s * 15, 0, 0), (s * 17, -20, 0)], [4, 5, 0.1], hair, 0.7)
        rod((0, 9, 10), (0, 9, 15), 8, ed, 20)
        tor((0, 9, 15), 8, 1, G2)
        for i in range(12):
            a = V(sin(i * pi / 6), cos(i * pi / 6), 0)
            rod((0, 9, 15) + a * 5.8, (0, 9, 15) + a * 7, 0.43, G2, n=4)
        for t in [(-3, 11, 16), (2, 14, 16)]:
            rod((0, 9, 16), t, 0.55, W)
        gem((0, 9, 16), 1, 1, Aq)
