"""Bake the studio pieces with Python, NumPy and the project's Godot executable."""

import json
import os
import subprocess
import tempfile
from base64 import b64encode
from pathlib import Path

import numpy as np
from creatures import monster
from gear import gear
from mesh import Model
from people import palettes, people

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


def bake(name):
    m = Model(name)
    if name == "gear":
        gear(m)
    elif name in palettes:
        people(m)
    else:
        monster(m)
    joints = {}
    for key, parent in m.parents.items():
        assert key in m.geom and (not parent or parent in joints), key
        joints[key] = [parent, m.pivots[key].tolist()]
    data = dict(
        id=name,
        joints=joints,
        sockets={k: v.tolist() for k, v in m.sockets.items()},
        palette=[s[:6] for s in palettes.get(name, [])],
        pieces={},
    )
    meshes = m.mesh()
    if m.parents:
        shade([meshes[k] for k in m.parents])
    for key, (vertices, indices) in meshes.items():
        if key not in m.parents:
            shade([(vertices, indices)])
        if key in m.pivots:
            vertices[:, :3] -= m.pivots[key]
        data["pieces"][key] = [encode(vertices), encode(indices)]
    return data


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        for name in [*palettes, *CREATURES, "gear"]:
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
