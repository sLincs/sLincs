"""Job uniforms. Each function dresses one Look (people.py) for either sex: b.f is True for women.

Every job has its own silhouette, not only its own colours: headwear, garment cut, armour and
props differ. Enemy units of a job wear the same design in the enemy palette.
"""

from math import cos, pi, radians, sin

import numpy as np
from body import at_t
from hats import (
    barrel_helm,
    beret,
    bandana,
    clock_cap,
    cowl,
    fin_helm,
    fletcher_hood,
    goggles,
    halo,
    headband,
    high_tail,
    horned_helm,
    kabuto,
    knight_helm,
    mitre,
    peaked_hood,
    petal_crown,
    plume_hat,
    ranger_hood,
    spiked_circlet,
    veil,
    wide_brim,
    winged_circlet,
    wizard_hat,
)
from mesh import BOOT, CLOTH, EDGE, G2, GLOVE, HAIR, JEWEL, LEG, METAL, SKIN, TEAM, TRIM, Aq, B, Black, Br, G, Ir, L, L2, Mar, O, R, S, Si, V, W, X, Y, Z, mix, side, tint

SHIRT = "e8dcc4"
FUR = "8a6a4a"


def pose(r, right=None, left=None):
    """Arms from offsets (out, down, forward) of the elbow and the grip from each shoulder."""
    b = r.b
    k = 0.93 if b.f else 1.0

    def at(s, e, g):
        return ((s * (b.sx + e[0]), b.shoulder_y - e[1] * k, e[2] * k), (s * (b.sx + g[0]), b.shoulder_y - g[1] * k, g[2] * k))

    return r.default_arms(right=at(-1, *right) if right else None, left=at(1, *left) if left else None)


SWORD = ((7, 23, -1), (9, 42, 14))
SHIELD = ((8, 23, 2), (6, 31, 18))
STAFF = ((8, 25, 3), (13, 16, 22))
BOW = ((9, 22, 5), (12, 33, 20))


def plate_legs(r, metal=METAL, trim=G, knee=1.3):
    r.trousers(LEG, shin_end=0.3)
    r.boots(metal, top=0.06, add=2.0, sharp=0.85)
    r.knee_cop(metal, trim, size=knee)
    r.shin_plate(tint(metal, 1.12), trim)
    r.feet("sabaton", metal, trim=trim)


def plate_arms(r, arms, metal=METAL, under=LEG, trim=G, layers=3, size=1.1, gem=TEAM, spikes=None):
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, under, add=0.8)
        r.sleeve(s, sh, el, wr, metal, add=2.1, fore=False)
        r.cuff(s, el, wr, metal, t0=0.1, t1=0.92, add=2.2)
        with r.m.at(part="Hand" + side(s)):
            r.m.ball(el + V(s * 0.5, 0, -1.2), (4.2, 3.8, 3.6) if r.b.f else (5.0, 4.6, 4.4), tint(metal, 1.15), n=10)
        r.pauldron(s, sh, metal, trim, layers=layers, size=size, gem=gem, spikes=spikes)
    r.gloves(metal, knuckle=tint(metal, 1.2))


def breastplate(r, metal=METAL, trim=G, add=2.5, faulds=(97, 102)):
    r.torso_shell(LEG, add=0.8)
    r.torso_shell(metal, add=add, lo=94)
    r.rings(tint(metal, 1.1), faulds, add=add + 0.5, part="Torso")
    r.strap(trim, (0, r.b.shoulder_y - 1), (0, 101), add=add + 0.3, w=0.7)


# --- the first nine: these also march for the enemy ----------------------------------


def squire(r):
    b, m, f = r.b, r.m, r.b.f
    r.trousers(LEG, shin_end=0.4)
    r.boots(BOOT, top=0.3, cuff=tint(BOOT, 1.18))
    r.knee_cop(L, G)
    r.feet("boot", BOOT)
    r.hips(LEG)
    r.skirt(CLOTH, length=29 if f else 24, sides=0.78 if f else 0.66, flare=1.25 if f else 1.0)
    r.belt(L, G, jewel=TEAM, **r.waist_belt())
    r.torso_shell(CLOTH, add=1.0)
    r.rings(tint(CLOTH, 0.8), [104, 109] if f else [104, 110, 116])
    r.strap(L, (-12 if f else -15, b.shoulder_y + 1), (12, 96))
    r.neck()
    r.cape(TEAM, length=74, edge=G)
    r.collar(TEAM, EDGE)
    arms = pose(r, right=((12, 22, 0), (-1, 35, 15)))
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, CLOTH, add=0.9, fore_to=0.78)
        r.cuff(s, el, wr, L, t0=0.5, t1=1.0, add=1.6)
        r.pauldron(s, sh, CLOTH, G, layers=2, size=0.8 if f else 0.9, part="Arm" + side(s) + "/armor.shoulder")
    r.gloves(GLOVE)
    r.hat(beret, women="long")


def knight(r):
    """Full plate, a long cape and an open plumed bascinet."""
    b, f = r.b, r.b.f
    plate_legs(r)
    r.hips(LEG)
    r.skirt(Ir, length=27, panels=14, sides=0.9, flare=0.8)
    r.skirt(METAL, length=16, panels=8, add=2.8, depth=0.4, tip=1.8, edge=G, sides=0.85, start=22.5)
    r.belt(L, G)
    breastplate(r)
    r.neck()
    r.cape(TEAM, length=24, edge=G, width=1.1)
    r.collar(METAL, G, gem=TEAM, add=2.6)
    plate_arms(r, pose(r, right=SWORD, left=SHIELD))
    r.hat(knight_helm, women="braid")
    r.meta["masked"] = True


def chemist(r):
    """A vest over rolled shirtsleeves, a long apron, potions and goggles."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(LEG, shin_end=0.45)
    r.boots(BOOT, top=0.42, cuff=tint(BOOT, 1.2), cuff_add=1.8)
    r.feet("boot", BOOT)
    r.hips(LEG)
    r.torso_shell(CLOTH, add=0.9)
    r.torso_shell(EDGE, add=1.8, lo=94)
    r.chest_panel(CLOTH, b.shoulder_y + 3, 103, w=3.2, add=2.4)
    for i in range(4):
        y = 104 + i * 6
        with m.at(part="Torso/armor"):
            m.ball((3.6, y, r.front_at(y, 2.4, 3.6) + 0.4), 0.8, G, n=5)
    r.chest_panel(SHIRT, b.shoulder_y - 12, b.hip_y + 3, w=8.5, add=2.8)
    r.strap(L, (-8.6, b.shoulder_y - 11), (-12, b.shoulder_y + 4), add=2.6, w=0.8)
    r.strap(L, (8.6, b.shoulder_y - 11), (12, b.shoulder_y + 4), add=2.6, w=0.8)
    r.flaps(SHIRT, length=40, width=9.5, edge=tint(SHIRT, 0.86), back=False)
    r.belt(L, G)
    r.vials(1)
    r.satchel(L, s=-1)
    r.neck()
    r.collar(CLOTH, None, gem=None, add=1.0, high=-4)
    arms = pose(r, right=((7, 24, 2), (6, 40, 18)))
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, CLOTH, add=1.0, fore_to=0.34)
        r.cuff(s, el, wr, tint(CLOTH, 0.9), t0=0.24, t1=0.38, add=1.9)
        r.sleeve(s, sh, el, wr, SKIN, add=0.0, upper=False)
    r.gloves(GLOVE)
    r.hat(goggles, hair="short", women="braids")


def fletcher(r):
    """A hooded archer: long tunic, short capelet, quiver and a feather in the hood."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(LEG, shin_end=0.4)
    r.boots(BOOT, top=0.22, flare=1.2, cuff=tint(BOOT, 0.85), cuff_add=2.0)
    r.feet("boot", BOOT)
    r.hips(LEG)
    r.skirt(CLOTH, length=31 if f else 28, panels=10, sides=1.08, flare=1.1, edge=EDGE)
    r.torso_shell(CLOTH, add=1.0)
    r.belt(L, G, **r.waist_belt())
    r.quiver(L)
    r.neck()
    r.cape(tint(CLOTH, 0.78), length=b.shoulder_y - 30, width=1.05, edge=EDGE, panels=9)
    arms = pose(r, left=BOW)
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, CLOTH, add=0.9)
        r.cuff(s, el, wr, L, t0=0.3 if s > 0 else 0.72, t1=1.0, add=1.6)
    r.gloves(GLOVE)
    r.hat(fletcher_hood, women="long")


def brawler(r):
    """Bare-chested (a wrap top for women), a sash, taped fists and a high ponytail."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(EDGE, shin_end=0.62, add=1.0, gather=tint(W, 0.86))
    for s in S:
        r.shin_band(s, 0.6, 0.98, 0.9, tint(W, 0.86))
    r.feet("wrap", tint(W, 0.86))
    r.hips(EDGE)
    r.sash(CLOTH, tails=True)
    r.torso_shell(SKIN, add=0.2)
    if f:
        r.band(CLOTH, 109, 127, add=0.9)
    else:
        with m.at(part="Torso"):
            for s in S:
                m.ball((s * 10, 123, 9.4), (10.6, 6.6, 6.0), SKIN, R(10, 0, 8 * s))
                for i in range(3):
                    m.ball((s * 4.6, 113 - i * 5.6, 9.6), (4.6, 4.0, 3.0), tint(SKIN, 0.97))
        r.strap(TEAM, (-15, 135), (13, 98), add=1.2, w=4.6, d=0.3)
    r.neck()
    arms = pose(r, right=((11, 24, 8), (1, 13, 26)), left=((11, 24, 8), (1, 4, 26)))
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, SKIN, add=0.2)
        r.cuff(s, el, wr, tint(W, 0.86), t0=0.45, t1=1.0, add=0.9)
    r.gloves(SKIN, knuckle=TEAM)
    r.hat(headband, TEAM, hair="short", men="high_tail", women="high_tail")
    r.meta["reach"] = 0.52


def wizard(r):
    """A long robe with bell sleeves and the broad pointed hat."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(LEG, shin_end=0.8)
    r.feet("shoe", tint(CLOTH, 0.6))
    rows = r.robe(CLOTH, hem=12)
    for x in (-4.6, 4.6):
        r.robe_band(EDGE, x, width=2.4)
    r.ring(rows, rows[-1][0] + 1.2, G, h=0.8)
    r.torso_shell(CLOTH, add=1.1)
    for s in S:
        r.strap(EDGE, (s * 9, b.shoulder_y + 4), (s * 5, b.hip_y + 7), add=1.5, w=2.6)
    r.sash(EDGE, tails=False, y=b.hip_y + 7, h=2.4)
    r.neck()
    r.collar(CLOTH, EDGE, gem=JEWEL, high=2)
    arms = pose(r, right=STAFF)
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, CLOTH, add=1.6, fore=False)
        r.bell(s, el, wr, CLOTH, edge=EDGE, trim=G)
    r.hands()
    r.hat(wizard_hat, women="long")
    r.meta.update(step=0.45)


def priest(r):
    """A cream robe under a long stole, a hand raised in blessing and the tall mitre."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(LEG, shin_end=0.8)
    r.feet("shoe", L)
    rows = r.robe(CLOTH, hem=11)
    r.robe_band(EDGE, 0, width=6.5, add=0.6)
    for i in range(4):
        y = 70 - i * 15
        with m.at(part="Waist"):
            m.gem((0, y, r.surface(rows, y) + 1.4), 1.8, 2.4, G2, None)
    r.ring(rows, rows[-1][0] + 1.0, G2, h=0.9)
    r.torso_shell(CLOTH, add=1.1)
    r.chest_panel(EDGE, b.shoulder_y + 2, b.hip_y + 7, w=6.5, add=1.9)
    r.chest_panel(EDGE, b.shoulder_y + 2, b.hip_y + 7, w=6.5, add=1.9, back=True)
    with m.at(part="Torso/armor"):
        m.gem((0, 118, r.front_at(118, 2.6) + 0.8), 2.4, 3.2, JEWEL)
    r.neck()
    r.collar(TEAM, G2, gem=JEWEL, add=1.6)
    arms = pose(r, right=((8, 24, 4), (11, 32, 17)), left=((5, 29, 10), (-17, 14, 21)))
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, CLOTH, add=1.6, fore=False)
        r.bell(s, el, wr, CLOTH, edge=TEAM, flare=5.5)
    r.hands()
    r.hat(mitre, women="long")
    r.meta.update(step=0.45)


def time_caster(r):
    """A long open coat with a high collar, clock medallion and hourglass, and the clock cap."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(LEG, shin_end=0.5)
    r.boots(BOOT, top=0.25, cuff=G)
    r.feet("boot", BOOT)
    r.hips(LEG)
    r.coat(CLOTH, length=60, panels=12, edge=EDGE, flare=1.0)
    r.torso_shell(CLOTH, add=1.4)
    r.chest_panel(EDGE, b.shoulder_y + 1, 99, w=4.2, add=2.0)
    with m.at(part="Torso/armor"):
        for i in range(4):
            y = 102 + i * 6
            m.gem((0, y, r.front_at(y, 2.4) + 0.6), 0.9, 1.2, G2, None)
        p = V(b.sx * 0.45, 121, r.front_at(121, 2.4, b.sx * 0.45) + 0.6)
        m.tor(p, 3.6, 0.6, G2, R(0, 8, 0))
        m.ball(p, (3.2, 3.2, 0.8), W)
        m.rod(p, p + V(0, 2.4, 0.6), 0.3, Black)
        m.path([p + V(-3.4, 0, 0), V(-4, 116, r.front_at(116, 2.4, -4) + 0.6), V(-b.sx * 0.4, 112, r.front_at(112, 2.4, -b.sx * 0.4) + 0.6)], [0.4, 0.4, 0.4], G2, n=4)
    r.belt(L, G2)
    with m.at((b.girth_at(b.hip_y, 2)[0] * 0.8, b.hip_y - 4, 8), R(0, 30, 0), part="Waist/prop"):
        m.loft([(-4, 2.4, 2.4), (-0.4, 0.4, 0.4), (0.4, 0.4, 0.4), (4, 2.4, 2.4)], Aq, 8)
        for y in (-4.4, 4.4):
            m.rod((0, y - 0.5, 0), (0, y + 0.5, 0), 3.0, G2, n=8)
    r.neck()
    r.collar(CLOTH, EDGE, gem=Aq, high=6)
    r.cape(TEAM, length=b.hip_y - 18, width=0.9, edge=G2)
    arms = pose(r, right=((9, 25, 8), (16, 4, 22)))
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, CLOTH, add=1.2)
        r.cuff(s, el, wr, EDGE, t0=0.66, t1=1.0, add=2.2)
        r.cuff(s, el, wr, G2, t0=0.62, t1=0.66, add=2.5)
    r.gloves(GLOVE)
    r.hat(clock_cap, women="long")


def white_mage(r):
    """A white robe with a soft petal hem, two ribbon bands, a rounded petal capelet and the
    petal crown. The petals stay in the robe's own whites so no colored zigzag lines the hem."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(LEG, shin_end=0.8)
    r.feet("shoe", tint(EDGE, 0.8))
    rows = r.robe(CLOTH, hem=14, flare=1.05)
    r.hem_points(tint(CLOTH, 0.86), count=14, depth=6, round_tip=True)
    for x in (-3.4, 3.4):
        r.robe_band(EDGE, x, width=1.3, y1=rows[-1][0] - 4)
    r.torso_shell(CLOTH, add=1.1)
    r.sash(EDGE, tails=False, y=b.hip_y + 7, h=2.0)
    with m.at(part="Torso/armor"):
        y0 = b.shoulder_y + 6
        for i in range(12):
            a = 2 * pi * (i + 0.5) / 12
            u = V(sin(a), 0, cos(a))
            w = r.width_at(y0 - 6, 1.6)
            d = r.front_at(y0 - 6, 1.6) if cos(a) > 0 else r.back_at(y0 - 6, 1.6)
            rad = 1 / np.sqrt((sin(a) / w) ** 2 + (cos(a) / d) ** 2)
            p = u * rad * 0.62 + Y * y0
            q = u * (rad + 4.5) + Y * (y0 - 16)
            c = CLOTH if i % 2 else tint(CLOTH, 0.9)
            m.path([p, mix(p, q, 0.45) + u * 1.6, mix(p, q, 0.85) + u * 1.2, q], [3.4, 4.8, 4.2, 1.4], c, 0.18, 5, axis=V(cos(a), 0, -sin(a)))
    r.neck()
    arms = pose(r, right=((8, 23, 4), (12, 32, 17)))
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, CLOTH, add=1.5, fore=False)
        r.bell(s, el, wr, CLOTH, edge=EDGE, flare=6)
    r.hands()
    r.hat(petal_crown, hair="base", women="braids")
    r.meta.update(step=0.45)


# --- later jobs (player only for now) ------------------------------------------------


def white_knight(r):
    """Bright plate under a long tabard, winged pauldrons, a long cape and a winged circlet."""
    b, m, f = r.b, r.m, r.b.f
    plate_legs(r, trim=G2)
    r.hips(LEG)
    r.skirt(Ir, length=24, panels=12, sides=0.9, flare=0.8)
    r.belt(L, G2)
    breastplate(r, trim=G2)
    r.chest_panel(CLOTH, b.shoulder_y + 1, b.hip_y + 5, w=9.6, add=3.4)
    r.chest_panel(CLOTH, b.shoulder_y + 1, b.hip_y + 5, w=9.6, add=3.4, back=True)
    with m.at(part="Torso/armor"):
        y = 116
        m.gem((0, y, r.front_at(y, 3.6) + 0.6), 3.2, 4.4, TEAM)
    r.flaps(CLOTH, length=46, width=9.4, edge=EDGE, emblem=TEAM)
    r.neck()
    r.cape(TEAM, length=14, edge=G2, width=1.15, panels=9)
    r.collar(METAL, G2, gem=TEAM, add=2.6)
    arms = pose(r, right=SWORD, left=SHIELD)
    plate_arms(r, arms, trim=G2, layers=2, size=1.05)
    with m.at(part="Torso/armor.shoulder"):
        for s in S:
            sh = arms[s][0]
            for i in range(4):
                a = sh + V(s * (3 - i * 0.6), 7 + i * 0.4, 3 - i * 3.0)
                e = a + V(s * (7 + i * 2.2), 13 + i * 2.6 - i * i * 0.7, -5 - i * 2.8)
                m.path([a, mix(a, e, 0.5) + V(s, 1, 0), e], [2.0, 3.0, 0.1], W if i % 2 else G2, 0.45, 5, Y)
    r.hat(winged_circlet, hair="base")


def black_knight(r):
    """Dark spiked plate, a long jagged fauld, a tattered cape and a horned helm."""
    b, m, f = r.b, r.m, r.b.f
    plate_legs(r, trim=TRIM, knee=1.4)
    for s in S:
        lat, down, fwd = r.shin_basis(s)
        p = r.on_shin(s, 0.03) + fwd * (at_t(b.shin(), 0.0) + 2.6)
        with m.at(part="Shin" + side(s) + "/legs"):
            m.path([p, p + fwd * 5 + V(0, 3, 0)], [1.6, 0.05], TRIM, n=6)
    r.hips(LEG)
    r.skirt(METAL, length=34, panels=10, add=2.6, depth=0.35, tip=0.1, edge=tint(METAL, 1.25), sides=0.75, flare=1.2)
    r.belt(Ir, TRIM, jewel=JEWEL)
    breastplate(r, trim=TRIM, add=2.7, faulds=(97, 102, 107))
    with m.at(part="Torso/armor"):
        m.gem((0, 119, r.front_at(119, 3.0) + 0.6), 2.6, 3.8, JEWEL)
    r.neck()
    r.cape(TEAM, length=16, width=1.25, tattered=True, panels=9)
    r.collar(METAL, TRIM, gem=JEWEL, add=2.8, high=4)
    plate_arms(r, pose(r, right=SWORD, left=((9, 24, 3), (8, 40, 14))), trim=TRIM, layers=3, size=1.25, gem=JEWEL, spikes=TRIM)
    r.hat(horned_helm, hair="under", women="braid")
    r.meta["masked"] = True


def lancer(r):
    """Scale mail, one great pauldron, tall boots, a long scarf and a finned sallet."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(LEG, shin_end=0.3)
    r.boots(BOOT, top=0.08, add=1.7, cuff=METAL, cuff_add=2.4)
    r.knee_cop(METAL, TRIM, size=1.15)
    r.feet("boot", BOOT, trim=METAL)
    r.hips(LEG)
    r.skirt(CLOTH, length=30, panels=8, sides=1.0, edge=EDGE)
    r.belt(L, G)
    r.torso_shell(LEG, add=0.8)
    r.torso_shell(METAL, add=1.7, lo=95)
    r.rings(tint(METAL, 0.82), list(range(99, 128, 4)), add=2.1, part="Torso", h=1.1)
    r.rings(tint(METAL, 1.12), list(range(101, 130, 4)), add=2.25, part="Torso", h=0.7)
    r.neck()
    r.scarf(TEAM, tails=2, length=70, edge=EDGE)
    arms = pose(r, right=((8, 22, 2), (12, 36, 16)))
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, LEG, add=0.8)
        r.cuff(s, el, wr, METAL, t0=0.2, t1=0.95, add=1.8)
        if s > 0:
            r.pauldron(s, sh, METAL, TRIM, layers=3, size=1.3, gem=TEAM)
        else:
            r.pauldron(s, sh, METAL, TRIM, layers=1, size=0.85)
    r.gloves(GLOVE)
    r.hat(fin_helm, women="long")
    r.meta["masked"] = True


def warden(r):
    """The heaviest armour: huge round pauldrons, a fur mantle, a thick belt and a barrel helm."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(LEG, shin_end=0.35, add=0.8)
    r.boots(BOOT, top=0.16, add=2.4, cuff=FUR, cuff_add=3.4)
    r.knee_cop(METAL, TRIM, size=1.45)
    r.feet("sabaton", METAL, trim=TRIM)
    r.hips(LEG)
    r.skirt(L, length=27, panels=10, add=2.2, depth=0.35, edge=TRIM, sides=0.9)
    r.belt(L, G, add=2.0, lo=b.hip_y - 2, hi=b.hip_y + 9)
    breastplate(r, trim=TRIM, add=3.0, faulds=(98,))
    with m.at(part="Torso/armor"):
        y = 117
        z = r.front_at(y, 3.0)
        m.ball((0, y, z + 0.2), (5.4, 5.4, 2.6), TRIM, n=12)
        m.gem((0, y, z + 2.2), 2.0, 2.6, TEAM)
    with m.at(part="Torso/armor"):
        for i in range(14):
            a = 2 * pi * i / 14
            rad_x = r.width_at(b.shoulder_y + 3, 2.6)
            rad_z = r.front_at(b.shoulder_y + 3, 2.6) if cos(a) > 0 else r.back_at(b.shoulder_y + 3, 2.6)
            m.ball((sin(a) * rad_x * 0.82, b.shoulder_y + 5 + (i % 2), cos(a) * rad_z * 0.95), (5.6, 4.6, 5.0), tint(FUR, 1 + 0.12 * (i % 3)), n=8)
    r.neck()
    r.cape(CLOTH, length=30, width=1.25, edge=FUR)
    r.collar(FUR, None, gem=None, add=3.4, high=-3)
    plate_arms(r, pose(r, right=SWORD, left=SHIELD), layers=3, size=1.5, trim=TRIM)
    r.hat(barrel_helm, hair="under", women="braid")
    r.meta["masked"] = True


def samurai(r):
    """Lacquered lamellar, broad shoulder guards, wide hakama, two swords and a crested kabuto."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(CLOTH, shin_end=0.98, add=1.6, flare=6.5)
    r.feet("wrap", W)
    r.hips(CLOTH)
    r.skirt(METAL, length=23, panels=7, add=3.2, depth=0.35, tip=2.8, edge=TEAM, sides=0.9)
    r.sash(EDGE, tails=False, y=b.hip_y + 3, h=2.6)
    r.torso_shell(CLOTH, add=0.9)
    r.torso_shell(METAL, add=2.2, lo=95)
    r.rings(TEAM, list(range(99, 126, 4)), add=2.55, part="Torso", h=0.35)
    with m.at((-(b.girth_at(b.hip_y + 3, 3)[0] + 1), b.hip_y + 3, 3), R(-12, 0, -64), part="Waist/prop"):
        m.rod((0, -6, 0), (0, 64, 0), 2.0, B, n=8, d=0.7)
        for y in (-4, 6, 62):
            m.rod((0, y, 0), (0, y + 1.5, 0), 2.4, G, n=8, d=0.75)
        m.rod((0, -24, 0), (0, -7, 0), 1.5, TEAM, n=6)
    r.neck()
    r.collar(METAL, TEAM, gem=None, add=2.6, high=-2)
    arms = pose(r, right=SWORD)
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, CLOTH, add=2.2, fore_to=0.6)
        r.cuff(s, el, wr, METAL, t0=0.3, t1=0.95, add=1.9)
        with m.at(part="Arm" + side(s)):
            for k in range(4):
                x = s * (b.sx + 7.4 + k * 0.7)
                y = sh[1] + 1 - k * 4.4
                pts = [V(x - s * abs(z) * 0.12, y, z) for z in np.linspace(-8, 8, 5)]
                m.path(pts, [2.2] * 5, tint(METAL, 1 + 0.06 * k), 0.24, 4, axis=Y)
                m.path([p + V(s * 0.4, -1.8, 0) for p in pts], [0.4] * 5, TEAM, 1, 4)
    r.gloves(GLOVE)
    r.hat(kabuto, hair="under", women="braid", men="short")


def archer(r):
    """A long split coat, thigh boots, a back quiver and a broad hat with a long feather."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(LEG, shin_end=0.2)
    r.boots(BOOT, top=0.0, add=1.6, cuff=tint(BOOT, 1.2), cuff_add=2.6, flare=1.0)
    r.feet("boot", BOOT)
    r.hips(LEG)
    r.coat(CLOTH, length=52, panels=10, edge=EDGE)
    r.torso_shell(CLOTH, add=1.5)
    r.chest_panel(EDGE, b.shoulder_y, 100, w=5.0, add=2.0)
    with m.at(part="Torso/armor"):
        for i in range(4):
            for s in S:
                y = 104 + i * 5.5
                m.ball((s * 5.6, y, r.front_at(y, 2.2, s * 5.6) + 0.3), 0.7, G, n=5)
    r.belt(L, G)
    r.quiver(L, x=-9, tilt=22)
    r.neck()
    r.collar(CLOTH, EDGE, gem=None, add=1.9)
    arms = pose(r, left=BOW)
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, CLOTH, add=1.0)
        r.cuff(s, el, wr, EDGE, t0=0.68, t1=1.0, add=2.6)
        if s > 0:
            r.cuff(s, el, wr, L, t0=0.3, t1=0.64, add=1.6)
    r.gloves(GLOVE)
    r.hat(plume_hat, women="long")


def ranger(r):
    """A long leaf-cut hooded cloak, wrapped boots and a satchel."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(LEG, shin_end=0.45)
    r.boots(BOOT, top=0.36)
    for s in S:
        for t in (0.42, 0.56, 0.7):
            r.shin_band(s, t, t + 0.05, 2.1, B)
    r.feet("wrap", BOOT)
    r.hips(LEG)
    r.skirt(CLOTH, length=25, panels=10, sides=0.85)
    r.torso_shell(CLOTH, add=1.0)
    r.strap(L, (-14, b.shoulder_y + 2), (12, b.hip_y + 8), w=1.2)
    r.belt(L, G, **r.waist_belt())
    r.satchel(L, s=1)
    r.neck()
    r.cape(tint(CLOTH, 0.75), length=18, width=1.25, leafy=True, panels=9)
    arms = pose(r, left=((9, 23, 2), (10, 40, 14)))
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, CLOTH, add=0.9)
        r.cuff(s, el, wr, L, t0=0.35, t1=1.0, add=1.7)
    r.gloves(GLOVE)
    r.hat(ranger_hood, tint(CLOTH, 0.75), women="long")


def thief(r):
    """A bandana, an open vest over a loose shirt, a knotted sash and baggy gathered trousers."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(CLOTH, shin_end=0.8, add=1.4, flare=2.6, gather=B)
    r.feet("wrap", L)
    r.hips(CLOTH)
    r.torso_shell(SHIRT, add=0.9)
    r.torso_shell(tint(CLOTH, 0.7), add=1.8, lo=96)
    r.chest_panel(SHIRT, b.shoulder_y + 2, 100, w=3.8, add=2.3)
    r.sash(EDGE, tails=True, s=1)
    with m.at((-6, b.hip_y + 2, -b.girth_at(b.hip_y + 2, 3)[2] - 1), R(0, 0, 70), part="Waist/prop"):
        m.rod((0, -10, 0), (0, 10, 0), 1.8, L, n=8, d=0.6)
        m.rod((0, 10, 0), (0, 15, 0), 1.0, B, n=6)
    r.neck()
    arms = pose(r, right=((8, 24, 3), (8, 40, 17)))
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, SHIRT, add=1.6, fore_to=0.7)
        r.cuff(s, el, wr, B, t0=0.62, t1=1.0, add=1.0)
    r.gloves(GLOVE)
    r.hat(bandana, hair="base")


def ninja(r):
    """A fitted jacket with crossed lapels, wrapped shins, a long trailing scarf and a masked cowl."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(CLOTH, shin_end=0.55, add=0.9)
    for s in S:
        r.shin_band(s, 0.45, 0.98, 1.0, tint(CLOTH, 0.7))
    r.feet("wrap", tint(CLOTH, 0.75))
    r.hips(CLOTH)
    r.torso_shell(CLOTH, add=1.0)
    r.strap(EDGE, (9, b.shoulder_y + 5), (-7, 101), add=1.3, w=1.8)
    r.strap(tint(CLOTH, 0.8), (-9, b.shoulder_y + 5), (3, 108), add=1.2, w=1.6)
    r.sash(EDGE, tails=True, s=-1)
    r.neck()
    r.scarf(EDGE, tails=2, length=74)
    arms = pose(r, right=((8, 22, 4), (8, 38, 18)))
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, CLOTH, add=0.8)
        r.cuff(s, el, wr, tint(CLOTH, 0.7), t0=0.4, t1=1.0, add=1.1)
    r.gloves(tint(CLOTH, 0.8))
    r.hat(cowl, tint(CLOTH, 0.85), hair="none", women="high_tail")
    r.meta["masked"] = True


def assassin(r):
    """A long tailcoat, a crossed harness with knives, blade bracers and a peaked hood."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(LEG, shin_end=0.3)
    r.boots(BOOT, top=0.06, add=1.5, cuff=TRIM, cuff_add=2.0)
    r.feet("boot", BOOT)
    r.hips(LEG)
    r.coat(CLOTH, length=40, panels=10, edge=TRIM, back=1.7, flare=0.9)
    r.torso_shell(CLOTH, add=1.4)
    for s in S:
        r.strap(L, (s * 15, b.shoulder_y + 2), (-s * 12, 98), add=2.1, w=1.5)
    with m.at(part="Torso/armor"):
        y = 114
        m.tor((0, y, r.front_at(y, 2.6) + 0.4), 1.8, 0.5, Si)
        for s in S:
            p = V(s * 7, 121, r.front_at(121, 2.6, s * 7) + 0.6)
            m.path([p, p + V(-s * 1.5, -7, 0.4)], [0.8, 0.1], Si, 0.3, 4, axis=Z)
    r.belt(L, Si)
    r.neck()
    arms = pose(r, right=((8, 23, 3), (9, 40, 17)))
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, CLOTH, add=1.0)
        r.cuff(s, el, wr, L, t0=0.3, t1=1.0, add=1.8)
        with m.at(part="Hand" + side(s)):
            a = mix(el, wr, 0.3) + V(s * 3.2, 0, 0)
            m.path([a, mix(el, wr, 1.05) + V(s * 3.6, 0, 0)], [0.9, 0.1], Si, 0.3, 4, axis=X)
    r.gloves(GLOVE)
    r.hat(peaked_hood, women="long")


def monk(r):
    """A crossed gi top with prayer beads, a broad sash, wide gathered trousers and a headband."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(CLOTH, shin_end=0.72, add=1.6, flare=3.4, gather=tint(W, 0.86))
    for s in S:
        r.shin_band(s, 0.72, 0.98, 0.9, tint(W, 0.86))
    r.feet("sandal", B)
    r.hips(CLOTH)
    r.torso_shell(CLOTH, add=1.0)
    r.strap(EDGE, (-9, b.shoulder_y + 5), (6, 100), add=1.3, w=2.2)
    r.strap(EDGE, (9, b.shoulder_y + 5), (-2, 106), add=1.2, w=2.2)
    r.sash(EDGE, tails=True, h=3.8, s=-1)
    r.beads(B, big=G)
    r.neck()
    arms = pose(r, right=((11, 24, 8), (2, 14, 25)), left=((11, 24, 8), (2, 6, 25)))
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, CLOTH, add=2.0, fore_to=0.28)
        r.sleeve(s, sh, el, wr, SKIN, add=0.1, upper=False)
        r.cuff(s, el, wr, tint(W, 0.86), t0=0.55, t1=1.0, add=0.9)
    r.gloves(SKIN)
    if f:
        r.hat(headband, EDGE, hair="short", women="bun")
    else:
        r.hat(headband, EDGE, hair="none")
    r.meta["reach"] = 0.52


def gunslinger(r):
    """A long duster with a capelet, a vest, a bandolier, a holster and a wide-brimmed hat."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(LEG, shin_end=0.4)
    r.boots(BOOT, top=0.25, cuff=tint(BOOT, 1.2))
    r.feet("boot", BOOT, trim=G)
    r.hips(LEG)
    r.coat(CLOTH, length=58, panels=12, flare=1.3)
    r.torso_shell(CLOTH, add=2.0)
    r.chest_panel(EDGE, b.shoulder_y - 2, 100, w=6.5, add=2.5)
    r.chest_panel(SHIRT, b.shoulder_y + 3, 104, w=2.2, add=2.9)
    r.bandolier(L, G)
    r.belt(L, G, lo=b.hip_y - 3)
    w, fz, k = b.girth_at(b.hip_y - 5, 2.4)
    with m.at((-(w + 1.2), b.hip_y - 7, 2), R(0, -80, 0), part="Waist/prop"):
        m.box(O, (3.4, 6.0, 2.0), L, bev=0.8)
        m.rod((0, 5, 0.6), (0, 9, 0.6), 1.6, Ir, n=6)
    r.neck()
    with m.at(part="Torso/armor"):
        y = b.shoulder_y + 2
        m.plate([(-6, y + 2, r.front_at(y, 2.6) + 0.6), (6, y + 2, r.front_at(y, 2.6) + 0.6), (0, y - 9, r.front_at(y - 9, 2.6) + 0.8)], EDGE, 0.6, 0.6)
    r.cape(CLOTH, length=b.shoulder_y - 24, width=1.12, panels=9)
    arms = pose(r, right=((8, 24, 3), (9, 41, 16)))
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, CLOTH, add=1.7)
        r.cuff(s, el, wr, tint(CLOTH, 0.85), t0=0.72, t1=1.0, add=2.4)
    r.gloves(GLOVE)
    r.hat(wide_brim, women="long")


def warlock(r):
    """A dark tattered robe, a glowing rune stole, a spiked high collar and a spiked circlet."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(LEG, shin_end=0.8)
    r.feet("shoe", Ir)
    rows = r.robe(CLOTH, hem=12, flare=1.1)
    r.hem_points(tint(CLOTH, 0.8), count=16, depth=9)
    r.robe_band(EDGE, 0, width=3.0, add=0.5)
    for i in range(4):
        y = 72 - i * 14
        with m.at(part="Waist"):
            m.gem((0, y, r.surface(rows, y) + 1.2), 1.2, 1.8, JEWEL, None)
    r.torso_shell(CLOTH, add=1.1)
    r.chest_panel(EDGE, b.shoulder_y + 2, b.hip_y + 7, w=3.0, add=1.8)
    r.sash(EDGE, tails=False, y=b.hip_y + 7, h=2.0)
    r.neck()
    with m.at(part="Torso/armor"):
        y0 = b.shoulder_y + 3
        for i in range(7):
            a = radians(-95 + i * 31.7)
            rx = r.width_at(y0, 2.0) * 0.8
            rz = r.back_at(y0, 2.0)
            base = V(sin(a) * rx, y0, -cos(a) * rz * 0.9)
            tip = base + V(sin(a) * 6, 22 - abs(i - 3) * 3.4, -cos(a) * 5)
            m.path([base, mix(base, tip, 0.5) + V(0, 0, -1), tip], [3.4, 2.4, 0.1], EDGE if i % 2 else CLOTH, 0.3, 5, axis=V(cos(a), 0, sin(a)))
    arms = pose(r, right=STAFF)
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, CLOTH, add=1.6, fore=False)
        r.bell(s, el, wr, CLOTH, edge=EDGE, flare=7)
    r.hands()
    r.hat(spiked_circlet, hair="base")
    r.meta.update(step=0.45)


def saint(r):
    """Layered white robes, a gold stole, a short capelet, a halo and a veil."""
    b, m, f = r.b, r.m, r.b.f
    r.trousers(LEG, shin_end=0.8)
    r.feet("shoe", G2)
    rows = r.robe(CLOTH, hem=10, flare=1.05)
    r.ring(rows, rows[-1][0] + 1.2, G2, h=0.9)
    outer = r.robe(tint(CLOTH, 0.93), hem=46, flare=1.05, add=1.2)
    r.ring(outer, outer[-1][0] + 1.0, EDGE, h=1.0)
    for x in (-4.2, 4.2):
        r.robe_band(G2, x, width=1.6, add=1.8, y1=34)
    r.torso_shell(CLOTH, add=1.1)
    r.neck()
    r.collar(EDGE, G2, gem=JEWEL, add=1.8)
    r.cape(EDGE, length=b.shoulder_y - 28, width=1.15, panels=9, edge=G2)
    arms = pose(r, right=((8, 26, 6), (6, 32, 20)), left=((8, 26, 6), (-8, 30, 20)))
    for s in S:
        sh, el, wr = arms[s]
        r.sleeve(s, sh, el, wr, CLOTH, add=1.6, fore=False)
        r.bell(s, el, wr, CLOTH, edge=G2, flare=8)
    r.hands()
    with m.at(part="Hat"):
        halo(m)
    r.hat(veil, hair="none")
    r.meta.update(step=0.45)


DESIGNS = {
    "squire": squire,
    "knight": knight,
    "chemist": chemist,
    "fletcher": fletcher,
    "brawler": brawler,
    "wizard": wizard,
    "priest": priest,
    "time_caster": time_caster,
    "white_mage": white_mage,
    "white_knight": white_knight,
    "black_knight": black_knight,
    "lancer": lancer,
    "warden": warden,
    "samurai": samurai,
    "archer": archer,
    "ranger": ranger,
    "thief": thief,
    "ninja": ninja,
    "assassin": assassin,
    "monk": monk,
    "gunslinger": gunslinger,
    "warlock": warlock,
    "saint": saint,
}
