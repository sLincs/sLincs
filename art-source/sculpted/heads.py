"""Faces and hair for Sculpted people, in head space (origin at the head socket, +Z forward).

Eye geometry carries feature tags for the dialogue shader: 1 lids and lashes, 2 the eye white,
3 brows and 4 the iris, pupil and catch light. Model.eye_spans gives each face its own corners.
"""

from math import sin

from mesh import HAIR, IRIS, SKIN, D, G, O, R, S, V, W, X, Y, Z, tint

# Eye centre (x, y, z), size and the brow arch for each sex.
EYES = {
    "m": dict(x=4.9, y=0.25, z=9.6, k=1.0, lift=0.45),
    "f": dict(x=4.6, y=0.2, z=9.55, k=1.08, lift=0.45),
}


def skull(m, sex, skin=SKIN, chin=1.0):
    f = sex == "f"
    rows = (
        [(-10.8, 2.4, 3.0, 4.8), (-9.4, 5.2, 6.0, 3.2), (-6.4, 8.0, 8.6, 1.7), (-2.5, 9.5, 9.8, 0.5), (2, 10.2, 10.2, 0), (8, 9.7, 10.2, -0.6), (11, 8.0, 8.9, -0.9), (13.6, 3.2, 4.2, -1)]
        if f
        else [(-12.6, 5.8 * chin, 4.9, 4.4), (-10, 8.6, 7.9, 2.2), (-5, 9.9, 9.7, 1.0), (-1, 10.3, 10.4, 0.2), (2, 10.6, 10.7, 0), (8, 9.9, 10.5, -0.8), (11, 8.0, 8.9, -1), (13.8, 3.2, 4.2, -1)]
    )
    m.loft(rows, skin, 16, sharp=0.9 if f else 0.72, sm=0.96 if f else 0.94)
    if f:
        # A small, slightly upturned nose and no brow ridge.
        m.path([(0, 0.0, 9.9), (0, -1.6, 10.5), (0, -2.6, 10.9), (0, -3.15, 10.25)], [0.45, 0.68, 0.86, 0.8], tint(skin, 1.03), 0.85, 5, sm=0.4)
    else:
        m.path([(0, 4, 10), (0, 0, 10.7), (0, -3.8, 12.2), (0, -4.7, 10.9)], [1.1, 1.47, 1.8, 1.9], tint(skin, 1.04), 0.85, 5, sm=0.28)
        # A firmer jaw line and brow ridge.
        for s in S:
            m.path([(s * 8.6, -4, 5.6), (s * 7.2, -9.4, 5.2), (s * 3.2, -12, 5.4)], [1.6, 1.8, 1.4], tint(skin, 0.97), n=6)


def ears(m, skin, kind="human"):
    sh = tint(skin, 0.77)
    for s in S:
        if kind in ("elf", "goblin", "vampire"):
            tip = 27 if kind == "goblin" else 21
            m.path([(8 * s, -2, 0), (13 * s, 0, 0), (s * tip, 10, -5)], [3.5, 4, 0.1], skin, 0.48, 6, Y)
            m.path([(10 * s, -1, 1.6), (13 * s, 0, 2), (s * (tip - 4), 7, -2)], [2, 2, 0.06], sh, 0.26, 5, Y)
        else:
            m.ball((10 * s, -2, 0), (1.9, 3.3, 2.3) if kind != "f" else (1.6, 2.8, 2.0), skin, R(0, 0, -14 * s))


def eyes(m, sex, iris=IRIS, white=W, pupil=D, lid=D, brow=HAIR, kind="human"):
    """Both eyes and brows. Women get larger, rounder eyes, a fine liner with an outer flick and
    a thin, high, arched brow; men a narrower eye under a heavier, straighter brow."""
    e = EYES[sex]
    f = sex == "f"
    k = e["k"]
    for s in S:
        with m.at((e["x"] * s, e["y"], e["z"]), R(0, 17 * s, (2 if f else 8) * s), scale=k):
            m.feature = 1
            outline = (
                [(-3.15, -0.35), (-2.6, 0.75), (-1.2, 1.45), (0.4, 1.62), (2.0, 1.42), (3.1, 0.9), (4.05, 1.45), (3.4, 0.15), (2.4, -1.3), (0.4, -1.86), (-1.6, -1.62), (-2.8, -0.95)]
                if f
                else [(-3.75, 1.3), (2.9, 1.4), (3.4, 0), (0, -1.8), (-3.5, -0.25)]
            )
            m.plate([(x * s, y, 0) for x, y in outline], lid, 0.9, 1.25)
            if not (kind == "zombie" and s < 0):
                m.feature = 2
                if f:
                    m.ball((0, -0.32, 0.84), (2.72, 1.36, 0.62), white, n=10)
                else:
                    m.ball((0, -0.32, 0.84), (2.79, 1.03, 0.62), white, n=8)
                m.feature = 4
                if f:
                    m.ball((-s * 0.2, -0.22, 1.27), (1.36, 1.42, 0.37), pupil, n=10)
                    if kind != "vampire":
                        m.ball((-s * 0.24, -0.34, 1.6), (0.88, 0.96, 0.14), iris, n=10)
                    m.ball((-0.55 - s * 0.2, 0.25, 1.8), 0.3, W, n=6)
                else:
                    m.ball((-s * 0.26, -0.29, 1.29), (1.05, 1.01, 0.37), pupil, n=8)
                    if kind != "vampire":
                        m.ball((-s * 0.31, -0.39, 1.59), (0.63, 0.64, 0.14), iris, n=8)
                    m.ball((-0.48 - s * 0.2, 0.1, 1.78), 0.21, W, n=6)
            m.feature = 3
            lift = e["lift"]
            if f:
                m.path(
                    [(-s * 2.7, 1.75 + lift, 0.5), (-s * 0.9, 2.3 + lift, 0.8), (s * 1.4, 2.5 + lift, 0.66), (s * 3.3, 2.05 + lift, 0.2), (s * 4.2, 1.45 + lift, -0.3)],
                    [0.28, 0.4, 0.37, 0.24, 0.04],
                    tint(brow, 0.55),
                    0.9,
                    5,
                    Y,
                )
            else:
                m.path(
                    [(-s * 3.5, 1.0 + lift, 0.46), (0, 1.7 + lift, 0.89), (s * 2.8, 1.66 + lift, 0.7), (s * 4, 1.1 + lift, -0.2)],
                    [0.74, 1.04, 0.8, 0.08],
                    tint(brow, 0.46),
                    0.93,
                    5,
                    Y,
                )
            m.feature = 0
    m.eye_spans[m.part] = (1.0, 8.7) if f else (1.3, 8.3)


def face(m, sex, part=None, kind="human", skin=SKIN):
    with m.at(part=part or ("FaceF" if sex == "f" else "FaceM")):
        skull(m, sex, skin)
        ears(m, skin, "f" if kind == "human" and sex == "f" else kind)
        eyes(m, sex, kind=kind)


def cap(m, hair=HAIR, full=1.0, tilt=-27):
    with m.at((0, 2, -3), R(tilt, 0, 0)):
        m.loft([(-10, 7.5, 6), (-5, 11 * full, 10.5 * full), (3, 11.9 * full, 12.7 * full), (11, 10.2 * full, 9.7), (14, 4, 5)], hair, 12)


def bangs(m, hair=HAIR, sweep=1.0, count=7, length=1.0):
    for i in range(-(count // 2), count // 2 + 1):
        x = i * 2.8
        m.path(
            [(x, 13, -1), (x + 1.5 * sweep, 16 - i * i * 0.36, 6), (x + 2 * sweep, 10, 10 - i * i * 0.41), (x - 3 * sweep, (4 + i * i * 0.39) / length, 11.4 - i * i * 0.28)],
            [2.6, 3.75, 3.37, 0.02],
            tint(hair, 1.18 - 0.12 * (i % 3)),
            0.62,
            5,
        )


def locks(m, hair=HAIR, drop=1.0, count=4):
    for s in S:
        for k in range(count):
            m.path(
                [(7 * s, 11, 5 - 3 * k), (s * 10.6, 6, 5 - 3 * k), (s * (9.8 + 1.5 * k), -4 - drop * k * 2.2, 5 - 4.5 * k)],
                [3.2, 3.4, 0.01],
                tint(hair, 1.25 - 0.08 * k),
                0.76,
                5,
                Z,
            )


def curtain(m, hair=HAIR, bottom=-19.0, sides=-15.0):
    """Long hair falling behind the shoulders, with face-framing locks."""
    for i in range(9):
        a = (i - 4) / 4.0
        x = a * 10.5
        z = -6 - 4.5 * (1 - abs(a))
        m.path(
            [(x * 0.7, 12, z * 0.6), (x * 1.02, 4, z - 1.5), (x * 1.08, -8, z - 2.2), (x * 1.0, bottom + abs(a) * 2.5, z - 1.2)],
            [3.4, 4.2, 3.8, 0.05],
            tint(hair, 1.2 - 0.1 * (i % 3)),
            0.62,
            6,
            X,
        )
    for s in S:
        for k in range(2):
            m.path(
                [(s * 9.6, 6, 6 - k * 3), (s * (11 + k), -4, 5 - k * 3), (s * (10.5 + k), sides + k * 2, 4 - k * 3.5)],
                [2.6, 3.0, 0.05],
                tint(hair, 1.22 - 0.1 * k),
                0.7,
                6,
                Z,
            )


def ponytail(m, hair=HAIR, tie=G, high=True, length=1.0):
    q = V(0, 12, -10) if high else V(0, 2, -11)
    m.rod(q, q - Z * 5, 4, tie)
    for i in range(-2, 3):
        m.path(
            [q - 4 * Z, (i * 2, q[1] + 5 - i * i, -22), (i * 3, q[1] - 6 * length - i * i, -31), (i * 3 + 4, q[1] - 28 * length - i, -33)],
            [2, 4.3, 3.6, 0.1],
            tint(hair, 1.27 - 0.1 * (i % 3)),
            0.93,
            6,
        )


def hair(m, style, part):
    with m.at(part=part):
        if style == "short":
            cap(m)
            bangs(m)
            locks(m, drop=0.3)
        elif style == "base_f":
            cap(m, full=1.03)
            bangs(m, sweep=1.25)
            locks(m, drop=1.2)
        elif style == "long":
            cap(m, full=1.04)
            bangs(m, sweep=1.35, length=0.9)
            locks(m, drop=1.4, count=3)
            curtain(m)
        elif style == "tail":
            cap(m)
            bangs(m)
            locks(m, drop=0.4)
            ponytail(m)


def hat_hair(m, style="long", part="HatHair", hair=HAIR):
    """Hair that shows under headwear: no crown, so the hat or hood sits on the head."""
    with m.at(part=part):
        if style == "long":
            curtain(m, hair)
            locks(m, hair, drop=1.2, count=2)
        elif style == "short":
            locks(m, hair, drop=0.3, count=3)
        elif style == "bob":
            locks(m, hair, drop=0.9, count=4)
        elif style == "tail":
            locks(m, hair, drop=0.8, count=2)
            ponytail(m, hair, high=False, length=0.9)
        elif style == "high_tail":
            ponytail(m, hair, high=True, length=1.0)
        elif style == "braids":
            for s in S:
                for i in range(7):
                    m.ball((s * (11.5 + sin(0.8 * i) * 0.6 + 0.6 * (i % 2)), -3.9 * i, 2 + i * 1.6), (2.7, 4.3, 3.0), tint(hair, 1 + 0.1 * (i % 2)), R(0, 0, s * 26 * (-1) ** i), n=7)
                m.rod((s * 11, -24, 12.5), (s * 11, -27, 13.5), 2.4, G)
                m.path([(s * 11, -26, 13.5), (s * 11, -29, 14.5), (s * 12.5, -35, 15.5)], [1.9, 3.0, 0.1], hair)
            locks(m, hair, drop=0.5, count=2)
        elif style == "bun":
            locks(m, hair, drop=0.4, count=2)
            m.ball((0, 14, -7), (6.4, 5.6, 6.0), tint(hair, 1.08), n=12)
            m.tor((0, 12.4, -6.2), 4.6, 0.8, G, R(-40, 0, 0), k=16)
        elif style == "braid":
            pts = [V(0, -4, -11), V(0, -10, -14), V(0, -17, -17), V(0, -24, -19), V(0, -31, -20)]
            for i, p0 in enumerate(pts):
                m.ball(p0, (3.0, 3.6, 3.0), tint(hair, 1 + 0.15 * (i % 2)), R(-18, 0, 30 * (-1) ** i), n=7)
            m.rod((0, -34, -20.5), (0, -36.5, -20.8), 2.4, G)
            m.path([(0, -36, -20.8), (0, -39, -21.2), (0, -45, -21)], [1.8, 2.8, 0.1], hair)
            locks(m, hair, drop=0.6, count=2)


def heads(m):
    """The shared kit: one face per sex, base hair for the named cast and generic styles."""
    face(m, "m", "FaceM")
    face(m, "f", "FaceF")
    hair(m, "short", "HairM")
    hair(m, "base_f", "HairF")
    hair(m, "long", "HairLong")
    hair(m, "tail", "HairTail")
    beards(m)


def beards(m):
    for name, long in (("BeardLong", 18), ("BeardShort", 9), ("Stubble", 3)):
        with m.at(part=name):
            for i in range(-3, 4):
                m.path(
                    [(i * 2.6, -5, 9 - 0.43 * i * i), (i * 2.55, -10, 10 - i * i * 0.4), (i * 1.4, -12 - long * (1 - 0.056 * i * i), 14 - 0.56 * i * i)],
                    [2, 3.65, 0.03],
                    tint(HAIR, 1 - 0.08 * (i % 3)),
                    0.86,
                    6,
                )
            for s in S:
                m.path([(0, -5, 11), (s * 4, -6, 12), (s * 9, -12, 10)], [1.3, 2.35, 0.1], tint(HAIR, 1.13), 0.75, 6, Y)
