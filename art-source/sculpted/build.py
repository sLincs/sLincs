"""Bake the studio pieces with Python, NumPy and the project's Godot executable."""

import json
import os
import subprocess
import sys
import tempfile
from base64 import b64encode
from pathlib import Path

import numpy as np
from body import CHEST_BAND, ENVELOPE, HIP_BAND, Body
from creatures import monster
from gear import gear
from heads import heads
from mesh import Model
from people import SEXLESS, palettes, people

ROOT = Path(__file__).resolve().parents[2]
CREATURES = [
    "wolf",
    "ashfang",
    "bat",
    "big_parrot",
    "ghost",
    "rock_crab",
    "fire_bomb",
    "water_bomb",
    "earthworm",
    "water_creature",
    "skeletal_remains",
    "demon",
    "rock_monster",
    "swamp_monster",
]


def encode(arr):
    return b64encode(arr.tobytes()).decode("ascii")


def shade(pieces):
    """Bake local contact shadows once, using nearby samples of the sculpt.
    Sample a hemisphere above each vertex. Leave exposed edges and gems bright.
    Each removable accessory casts shade only on itself.
    """
    cell = 1.8
    coords = np.vstack([v[:, :3] for v, i in pieces])
    origin = coords.min(axis=0) - 12
    grid = np.zeros(tuple(((coords.max(axis=0) - origin + 14) / cell).astype(int)), bool)
    for vertices, indices in pieces:
        triangles = vertices[indices, :3]
        for points in (triangles.mean(axis=1), vertices[:, :3], (triangles[:, 0] + triangles[:, 1]) / 2):
            grid[tuple(((points - origin) / cell).astype(int).T)] = True
    for vertices, _ in pieces:
        positions = (vertices[:, :3] - origin) / cell
        normal = vertices[:, 3:6]
        blocked = np.zeros(len(vertices))
        count = 24
        for i in range(count):
            y = 2 * (i + 0.5) / count - 1
            a = i * 2.399963
            r = np.sqrt(1 - y * y)
            radial = np.array([np.cos(a) * r, y, np.sin(a) * r], dtype="f")
            weight = np.clip(normal @ radial, 0, 1)

            def occupied(distance):
                return grid[tuple((positions + radial * distance).astype(int).T)]

            blocked += weight * np.maximum(occupied(1.5), 0.7 * occupied(3.2))
        occlusion = np.minimum(0.41, blocked * 2.4 / count)
        occlusion[vertices[:, 10] == 2] = 0
        vertices[:, 6:9] *= 1 - np.round(occlusion[:, None] * 24) / 24


def fit(points, rows, sharp=0.9, bust=None):
    """The smallest uniform x/z scale of `rows` (y, w, front, back) that contains every point."""
    ys = np.array([r[0] for r in rows])
    keep = (points[:, 1] >= ys[0]) & (points[:, 1] <= ys[-1])
    p = points[keep]
    if not len(p):
        return 1.0
    w = np.interp(p[:, 1], ys, [r[1] for r in rows])
    f = np.interp(p[:, 1], ys, [r[2] for r in rows])
    k = np.interp(p[:, 1], ys, [r[3] for r in rows])
    if bust:
        by, spread, height, bx, bw = bust
        lift = height * np.exp(-(((p[:, 1] - by) / spread) ** 2))
        f = f + lift * (np.exp(-(((p[:, 0] - bx) / bw) ** 2)) + np.exp(-(((p[:, 0] + bx) / bw) ** 2)))
    q = 2 / sharp
    depth = np.where(p[:, 2] > 0, p[:, 2] / f, -p[:, 2] / k)
    norm = (np.abs(p[:, 0] / w) ** q + np.abs(depth) ** q) ** (1 / q)
    return float(max(1.0, np.percentile(norm, 99.5)))


def gear_frames(m, meshes, sex):
    """Chest and Hips frames that fit the reference Coat, Breastplate and Belt to this body."""
    ref = Body(sex)
    world = {}
    for key, (vertices, _) in meshes.items():
        world[key] = vertices[:, :3]
    torso = world.get("Torso")
    if torso is None:
        return
    chest = [r for r in ref.torso(ENVELOPE) if CHEST_BAND[0] - 6 <= r[0] <= CHEST_BAND[1] + 3]
    s = fit(torso, chest, bust=ref.bust(ENVELOPE))
    m.frames["Chest"] = (np.zeros(3), np.diag([s, 1.0, s]))
    hips = [(y, *ref.girth_at(y, ENVELOPE)) for y in np.linspace(HIP_BAND[0], HIP_BAND[1], 5)]
    parts = [world[k] for k in ("Waist", "SkirtL", "SkirtR") if k in world]
    h = fit(np.vstack(parts), hips) if parts else 1.0
    m.frames["Hips"] = (np.zeros(3), np.diag([h, 1.0, h]))


def bake(name):
    m = Model(name)
    design = name.split("~")[0]
    sex = "f" if name.endswith("~f") else "m"
    if name == "gear":
        gear(m)
    elif name == "heads":
        heads(m)
    elif design in palettes:
        people(m, sex)
    else:
        monster(m)
    joints = {}
    for key, parent in m.parents.items():
        assert key in m.geom and (not parent or parent in joints), (name, key)
        joints[key] = [parent, m.pivots[key].tolist()]
    meshes = m.mesh()
    if design in palettes:
        gear_frames(m, meshes, sex)
    data = dict(
        id=name,
        joints=joints,
        sockets={k: v.tolist() for k, v in m.sockets.items()},
        frames={k: [o.tolist(), *np.asarray(b, float).T.tolist()] for k, (o, b) in m.frames.items()},
        palette=[s[:6] for s in palettes.get(design, [])],
        meta=getattr(m, "meta", {}),
        pieces={},
    )
    if m.parents:
        shade([meshes[k] for k in m.parents])
    for key, (vertices, indices) in meshes.items():
        if key not in m.parents:
            shade([(vertices, indices)])
        owner = key.split("/")[0]
        if owner in m.pivots:
            vertices[:, :3] -= m.pivots[owner]
        data["pieces"][key] = [encode(vertices), encode(indices)]
    return data


def names():
    for design in palettes:
        yield design
        if design not in SEXLESS:
            yield design + "~f"
    yield from CREATURES
    yield "gear"
    yield "heads"


if __name__ == "__main__":
    only = sys.argv[1:]
    with tempfile.TemporaryDirectory() as tmp:
        for name in names():
            kit = bake(name)
            Path(tmp, name + ".json").write_text(json.dumps(kit, separators=(",", ":")))
        subprocess.run(
            [
                os.environ.get("GODOT", "godot"),
                "--headless",
                "--path",
                str(ROOT / "game"),
                "-s",
                str(Path(__file__).with_name("bake.gd").resolve()),
                "--",
                tmp,
            ],
            check=True,
        )
