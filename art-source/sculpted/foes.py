"""Enemy-only designs: story foes with a person's body. Beasts and monsters live in creatures.py.

Brigands, brigand archers and hedge mages fight as Knights, Archers and Wizards but keep their own
rough looks. Elves, vampires, zombies and goblins have their own faces in the kit's Face piece.
"""

from math import cos, pi, sin

import numpy as np
from hats import crest, fletcher_hood, floppy_hat, headband, leaf_circlet, slick
from heads import face
from jobs import BOW, FUR, SHIRT, STAFF, SWORD, pose
from mesh import BOOT, CLOTH, EDGE, G2, GLOVE, HAIR, JEWEL, LEG, METAL, SKIN, TEAM, TRIM, B, Black, G, Ir, L, L2, Mar, O, R, S, St, V, W, X, Y, Z, mix, side, tint


def claws(r, col=SKIN, nail=W):
    """Bare hands with long nails, on the hands slot so gloves still replace them."""
    b, m = r.b, r.m
    r.hands(col)
    for s in S:
        with m.at(r.grips[s], part="Hand" + side(s) + "/hands"):
            for k in range(4):
                t = V((k - 1.5) * 1.9, -1, 4)
                m.path([t, t + V((k - 1.5) * 0.6, -1, 3.4), t + V((k - 1.5) * 0.9, -4.6, 5.6)], [1.1, 0.8, 0.1], nail, n=5)


def elf(r):
    """A forest tunic with a leaf-cut skirt, feathered pauldrons, a leafy cape and a leaf circlet."""
    b, m, f = r.b, r.m, r.b.f
    face(m, b.sex, "Face", "elf")
    r.trousers(tint(CLOTH, 0.7), shin_end=0.4)
    r.boots(BOOT, top=0.32)
    for s in S:
        for t in (0.4, 0.55, 0.7):
            r.shin_band(s, t, t + 0.04, 2.0, EDGE)
    r.feet("wrap", BOOT)
    r.hips(tint(CLOTH, 0.7))
    r.skirt(CLOTH, length=33, panels=12, alt=EDGE, flare=1.2, tip=0.1)
    r.torso_shell(CLOTH, add=1.0)
    r.belt("6b4a2e", G, jewel=JEWEL, **r.waist_belt())
    r.neck()
    r.cape(tint(CLOTH, 0.78), length=55, leafy=True, panels=9)
    arms = pose(r, right=SWORD)
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, CLOTH, add=0.9)
        r.cuff(s, el, wr, L, t0=0.4, t1=1.0, add=1.6)
        r.pauldron(s, sh, EDGE, G, layers=1, size=0.85)
        with m.at(part="Arm" + side(s) + "/armor.shoulder"):
            for i in range(3):
                t = V(s * (b.sx + 9 - i * 2.4), sh[1] + 1 + i, 6 - i * 4.4)
                m.path([t - Y * 5, t + Y * 4, t + V(s * (5 + i * 1.6), 9 + i * 3.4, -3)], [1.9, 3.4, 0.08], EDGE, 0.55, 4)
    r.gloves(GLOVE)
    r.hat(leaf_circlet, hair="short", women="long", men="long")


def vampire(r):
    """A long frock coat over a red vest and jabot, a high-collared cape, claws and slick hair."""
    b, m = r.b, r.m
    face(m, "m", "Face", "vampire")
    r.trousers(LEG, shin_end=0.6)
    r.boots(Black, top=0.4, cuff=tint(TEAM, 0.6))
    r.feet("shoe", Black)
    r.hips(LEG)
    r.coat(CLOTH, length=58, panels=12, edge=TEAM, flare=1.1)
    r.torso_shell(CLOTH, add=1.4)
    r.chest_panel(EDGE, b.shoulder_y - 3, 99, w=6.5, add=2.0)
    with m.at(part="Torso/armor"):
        for i in range(3):
            y = b.shoulder_y + 2 - i * 3.2
            m.ball((0, y, r.front_at(y, 2.4) + 0.8), (3.0 - i * 0.5, 1.6, 1.4), W, n=8)
        m.gem((0, b.shoulder_y - 10, r.front_at(b.shoulder_y - 10, 2.4) + 0.9), 1.6, 2.2, JEWEL)
    r.neck()
    r.cape(TEAM, length=16, width=1.5, edge=Mar, panels=9)
    r.collar(CLOTH, TEAM, gem=None, add=1.8)
    for s in S:
        m.plate([(0, b.shoulder_y - 3, -15), (s * 26, b.shoulder_y + 7, -12), (s * 37, b.shoulder_y + 41, -16), (s * 13, b.shoulder_y + 26, -16)], TEAM, 4, 3)
    arms = pose(r, right=((10, 25, 5), (14, 42, 25)), left=((10, 25, 5), (14, 12, 25)))
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, CLOTH, add=1.2)
        r.cuff(s, el, wr, W, t0=0.84, t1=1.0, add=2.0)
    claws(r, SKIN, "e8e0f0")
    r.hat(slick, hair="none")
    r.meta["reach"] = 0.52


def zombie(r):
    """A torn shirt and trousers, one bare arm, bare feet and a lolling head."""
    b, m = r.b, r.m
    face(m, "m", "Face", "zombie")
    head = V(-4, b.head_y - 11, 11)
    m.socket("Head", head)
    m.frame("Head", head)
    r.trousers(LEG, shin_end=0.42)
    for s in S:
        r.shin_tube(s, [(0.3, 6.6), (0.6, 5.4), (1.0, 4.4), (1.1, 4.3)], SKIN)
        with m.at(part="Shin" + side(s)):
            for k in range(5):
                t = 0.38 + (k % 2) * 0.04
                p = r.on_shin(s, t) + V(s * 3 * cos(k * 1.3), 0, 6.6 * sin(k * 1.3 + 1))
                m.path([p, p + V(0, -3 - k % 3, 0.3)], [1.6, 0.1], LEG, 0.4, 4)
    r.feet("sandal", SKIN)
    r.hips(LEG)
    r.torso_shell(EDGE, add=0.8)
    with m.at(part="Waist"):
        for i in range(10):
            a = 2 * pi * (i + 0.5) / 10
            w, fz, kz = b.girth_at(b.hip_y + 4, 1.2)
            p = V(sin(a) * w, b.hip_y + 4, cos(a) * (fz if cos(a) > 0 else kz))
            m.path([p, p + V(sin(a) * 1.5, -7 - (i * 7) % 5, cos(a) * 1.5)], [3.2, 0.1], EDGE, 0.2, 4, axis=V(cos(a), 0, -sin(a)))
    with m.at(part="Torso"):
        for i in range(3):
            m.path([(-14, 110 + i * 5, 11), (0, 106 + i * 6, 13.2), (12, 104 + i * 6, 10.5)], [0.6, 0.9, 0.2], Mar, 0.5, 5, Y)
    with m.at(part="Torso"):
        m.tube((0, b.shoulder_y + 1, 0.6), head + V(0, -4, -2), [(0, 6.6), (1, 6.2)], SKIN)
    arms = pose(r, right=((9, 20, 8), (12, 24, 30)), left=((9, 20, 8), (12, 20, 30)))
    for s in S:
        sh, el, wr = arms[s]
        if s < 0:
            r.sleeve(s, sh, el, wr, EDGE, add=0.8, fore_to=0.45)
        else:
            r.sleeve(s, sh, el, wr, SKIN, add=0.0)
        r.sleeve(s, sh, el, wr, SKIN, add=0.0, upper=False)
    claws(r, SKIN, "c9c08a")
    with m.at(part="Hat"):
        for k in range(6):
            a = k * 1.1
            p = V(sin(a) * 8, 10 + (k % 3), cos(a) * 8 - 2)
            m.path([p, p + V(sin(a) * 3, 2, cos(a) * 2 - 3), p + V(sin(a) * 4, -4, cos(a) * 2 - 5)], [1.8, 1.4, 0.1], tint(HAIR, 1 + 0.1 * (k % 2)), 0.6, 5)
    r.meta.update(hair="none", reach=0.52, step=0.7)


def brigand(r):
    """A studded leather jerkin with an iron plate, a fur-trimmed pauldron and a ragged cape."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(LEG, shin_end=0.4)
    r.boots(BOOT, top=0.3, cuff=FUR, cuff_add=2.8)
    r.knee_cop(St, None)
    r.feet("boot", BOOT)
    r.hips(LEG)
    r.skirt(L, length=24, panels=8, tip=1.2, add=1.6, depth=0.3)
    r.torso_shell(L, add=1.2)
    r.rings(tint(L, 0.8), [103, 110, 117], add=1.6)
    with m.at(part="Torso/armor"):
        for y in (106, 113, 120):
            for x in (-9, -3, 3, 9):
                m.ball((x, y, r.front_at(y, 1.7, x) + 0.2), 0.7, G, n=4)
    r.chest_panel(Ir, b.shoulder_y - 2, 112, w=7.5, add=2.2)
    r.belt(L2, G, add=1.4)
    r.neck()
    r.cape(tint(CLOTH, 0.85), length=72, tattered=True, panels=7)
    arms = pose(r, right=SWORD)
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, CLOTH, add=0.9, fore_to=0.55)
        r.cuff(s, el, wr, L, t0=0.45, t1=1.0, add=1.6)
        if s > 0:
            r.pauldron(s, sh, Ir, None, layers=2, size=1.05)
            with m.at(part="Arm" + side(s) + "/armor.shoulder"):
                for i in range(7):
                    a = i * 0.5 - 1.5
                    m.ball((s * (b.sx + 2 + cos(a) * 4), sh[1] + 6, sin(a) * 9), (3.6, 3.0, 3.2), tint(FUR, 1 + 0.1 * (i % 2)), n=6)
    r.gloves(GLOVE)
    r.hat(headband, TEAM, hair="base", tails=True)


def brigand_archer(r):
    """A rough hood and face scarf, a laced leather vest, wrapped legs, a quiver and a ragged capelet."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(LEG, shin_end=0.5)
    for s in S:
        for t in (0.45, 0.6, 0.75, 0.9):
            r.shin_band(s, t, t + 0.06, 1.2, tint(B, 1.3))
    r.feet("wrap", L)
    r.hips(LEG)
    r.skirt(tint(CLOTH, 0.8), length=22, panels=8, tip=1.0)
    r.torso_shell(SHIRT, add=0.9)
    r.torso_shell(L, add=1.7, lo=96)
    r.chest_panel(SHIRT, b.shoulder_y + 2, 100, w=3.2, add=2.2)
    with m.at(part="Torso/armor"):
        for i in range(4):
            y = 103 + i * 5
            m.path([V(-3.6, y, r.front_at(y, 2.3, -3.6)), V(3.6, y + 2.2, r.front_at(y + 2.2, 2.3, 3.6))], [0.35, 0.35], B, 1, 4)
    r.belt(L2, G)
    r.quiver(L, x=9, tilt=-24)
    r.neck()
    r.cape(tint(CLOTH, 0.7), length=b.shoulder_y - 34, tattered=True, panels=7)
    arms = pose(r, left=BOW)
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, SHIRT, add=1.0, fore_to=0.6)
        r.cuff(s, el, wr, L, t0=0.5, t1=1.0, add=1.5)
    r.gloves(GLOVE)
    r.hat(fletcher_hood, tint(CLOTH, 0.8), EDGE, feather=False, mask=True, women="long")


def hedge_mage(r):
    """A patched robe with a rope belt, a satchel of scrolls and a battered, drooping hat."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(LEG, shin_end=0.8)
    r.feet("shoe", L)
    rows = r.robe(CLOTH, hem=14, flare=1.0)
    r.hem_points(tint(CLOTH, 0.85), count=12, depth=4)
    with m.at(part="Waist"):
        for x, y, c in ((-8, 62, "8a6a4a"), (7, 40, "6b5a7a"), (-3, 28, "7a6a4a")):
            z = r.surface(rows, y, x) + 0.4
            m.box((x, y, z), (3.4, 3.0, 0.5), c, R(0, np.degrees(np.arctan2(x, 22)), 8), bev=0.3)
    r.torso_shell(CLOTH, add=1.1)
    r.sash(B, tails=True, y=b.hip_y + 6, h=1.2, s=1)
    r.satchel(L, s=-1)
    r.neck()
    r.collar(tint(CLOTH, 0.8), None, gem=None, add=1.4, high=-3)
    arms = pose(r, right=STAFF)
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, CLOTH, add=1.5, fore=False)
        r.bell(s, el, wr, CLOTH, edge=tint(CLOTH, 0.8), flare=5)
    r.hands()
    r.hat(floppy_hat, women="long")
    r.meta.update(step=0.45)


def goblin(r):
    """Small and wiry: a ragged vest, a loincloth, wrapped wrists, a teal crest and one hoop."""
    b, m = r.b, r.m
    face(m, "m", "Face", "goblin")
    for s in S:
        r.thigh_tube(s, b.thigh(0.1), SKIN)
        r.shin_tube(s, [(t, q) for t, q in b.shin(0.1)], SKIN)
        r.shin_band(s, 0.82, 0.96, 0.6, B)
    r.feet("sandal", SKIN)
    r.hips(L)
    r.flaps(L, length=26, width=7.0, edge=tint(L, 0.8), add=1.0)
    r.torso_shell(SKIN, add=0.2)
    r.torso_shell(tint(L2, 0.9), add=1.0, lo=104)
    r.chest_panel(SKIN, b.shoulder_y + 2, 104, w=4.0, add=1.3)
    r.belt(B, None, add=0.9)
    r.neck()
    arms = pose(r, right=((8, 22, 6), (13, 46, 16)), left=((8, 22, 6), (13, 46, 16)))
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, SKIN, add=0.1)
        r.cuff(s, el, wr, B, t0=0.7, t1=1.0, add=0.8)
    r.hands()
    with m.at(part="Hat"):
        crest(m)
        m.tor((-10.6, -5.6, 1.2), 2.6, 0.55, G, R(0, 90, 0))
    r.meta.update(hair="none")


FOES = {
    "elf": elf,
    "vampire": vampire,
    "zombie": zombie,
    "brigand": brigand,
    "brigand_archer": brigand_archer,
    "hedge_mage": hedge_mage,
    "goblin": goblin,
}
