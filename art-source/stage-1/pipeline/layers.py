"""Pack transparent Squire gear strips aligned to the approved uniform walks.

Run from anywhere with the same Pillow, NumPy and SciPy tools as build.py.
Never writes to the original sheets. The cap and gloves use the existing
level 1 pixels. New pieces follow the shading and silhouettes of each pose.
"""
from pathlib import Path
import json

import numpy as np
from PIL import Image, ImageDraw, ImageOps
from scipy import ndimage as nd

SOURCE = Path(__file__).resolve().parent
ROOT = SOURCE.parents[2] / "game/art/squires"
ATLAS = ROOT / "atlas"
CELL = (160, 224)
Y, X = np.indices(CELL[::-1])
INK = "#29182e"
GOLD = "#ffb83d"
LIGHT = "#fff4b6"
STEEL = ["#231b35", "#494364", "#7685a7", "#b8cce1", "#f0f8ff"]
BLUE = ["#20152e", "#29214e", "#413879", "#5a62a5", "#a9c1ef"]
BRASS = ["#331733", "#883c25", "#d37522", "#ffc24c", "#fffbc7"]


def blank():
    return Image.new("RGBA", CELL)


def shade(source, mask, palette, low, high):
    """Paint a material ramp without moving antialiased edges or seams."""
    lum = np.asarray(source.convert("L"), float)
    colors = np.array([Image.new("RGB", (1, 1), color).getpixel((0, 0)) for color in palette])
    ramp = np.linspace(low, high, len(colors))
    pixels = np.array(source)
    for channel in range(3):
        pixels[:, :, channel] = np.interp(lum, ramp, colors[:, channel])
    pixels[~mask] = 0
    return Image.fromarray(pixels)


def cut_sword():
    sword = Image.open(SOURCE / "sword.png").convert("RGBA")
    mask = Image.new("L", sword.size)
    # Same cut line as the original level 1 hilt and scabbard in build.py.
    ImageDraw.Draw(mask).polygon([
        (15, 30), (22, 20), (32, 17), (43, 20), (51, 31), (50, 42), (43, 49),
        (46, 77), (57, 77), (64, 84), (63, 92), (55, 98), (94, 208), (86, 238),
        (66, 221), (25, 108), (13, 108), (10, 99), (15, 91), (23, 88), (20, 49), (13, 41)
    ], 255)
    sword.putalpha(mask)
    return sword.crop(sword.getbbox())


SWORD = cut_sword()


def blade(kind, angle, step, hand):
    pixels = np.array(SWORD)
    r, g, b, a = pixels.transpose(2, 0, 1).astype(float)
    if kind == "lincs_glory":
        pixels[b > r * 1.16, :3] = [207, 48, 47]
        pixels[(r < 110) & (r > 44) & (a > 0) & (g < r), :3] = [56, 46, 103]
    elif kind != "grandfathers_sword":
        blue = b > r * 1.16
        pixels[blue, :3] = np.minimum(255, b[blue, None] * [.88, .54, .33] + [22, 7, 0])
    size = {"dagger": (21, 47), "two_handed_sword": (39, 101), "lincs_glory": (34, 86)}.get(kind, (29, 75))
    sword = Image.fromarray(pixels).resize(size, Image.Resampling.LANCZOS)
    if angle < 4:
        sword = ImageOps.mirror(sword)
    if angle == 2:
        sword = sword.rotate(-17, Image.Resampling.BICUBIC, expand=True)
    x = [48, 54, 51, 42, 88][angle] + (29 - size[0]) // 2
    y = 110 + (2 if step else 0) + (75 - size[1]) // 4
    layer = blank()
    layer.alpha_composite(sword, (x, y))
    layer.paste((0, 0, 0, 0), mask=Image.fromarray(nd.binary_dilation(hand, iterations=2)))
    return layer


def jewel(draw, x, y, radius, ruby):
    for size, fill in [(radius + 2, INK), (radius + 1, GOLD), (radius, "#982744" if ruby else "#15546c")]:
        draw.polygon([(x, y-size-1), (x+size, y), (x, y+size+1), (x-size, y)], fill)
    draw.line([(x-1, y+1), (x+1, y-1)], "#ff7647" if ruby else "#60eeea", 2)
    draw.point((x, y-1), "white")


def diadem(layer, x, y, angle):
    """A pair of gilded feathers, open at the brow so hair and eyes stay visible."""
    d = ImageDraw.Draw(layer)
    for side in (-1, 1):
        if angle in (1, 2, 3) and side == 1:
            continue
        def feather(coords, color, outline=None):
            d.polygon([(x + side * dx, y + dy) for dx, dy in coords], color, outline)
        feather([(20, 5), (24, -6), (44, -21), (40, -8), (44, -10),
                 (39, -1), (42, -2), (36, 5), (28, 8)], "#9f502c", INK)
        for i in range(3):
            tip = 41 - i
            feather([(23, 3+i), (tip, -16+i*8), (tip-4, -7+i*6), (27, 4+i)], GOLD)
            d.line([(x+side*25, y+1+i*2), (x+side*tip, y-16+i*8)], LIGHT, 1)
    if angle < 2:
        center = x + (16 if angle else 0)
        d.line([(x-26, y+4), (center, y-3), (x+27, y+3)], INK, 6)
        d.line([(x-26, y+3), (center, y-4), (x+27, y+2)], GOLD, 4)
        d.line([(x-26, y+2), (center, y-6), (x+27, y+1)], LIGHT, 1)
        jewel(d, center, y-4, 5, True)


def parts(uniform, starter, angle, step):
    r, g, b, a = np.array(uniform).transpose(2, 0, 1).astype(float)
    delta = (np.array(uniform) != np.array(starter)).any(axis=2)
    cap = delta & (Y < 85)
    # Isolate the same exposed hands that the level 1 sheet covers, excluding the sword.
    skin = (r > 98) & (g < r * .8) & (g > r * .32) & (b < g * .96) & (a > 100)
    hand = np.zeros_like(cap)
    labels, n = nd.label(skin & delta & (Y > 115) & (Y < 159))
    for label in range(1, n+1):
        part = labels == label
        if part.sum() > 85 and b[part].mean() < 141:
            hand |= part
    hand = nd.binary_fill_holes(nd.binary_closing(hand) & delta)
    boots = (Y >= 169) & (r > b * 1.14) & (r > g * 1.12) & (a > 100)
    cloth = (Y > 94) & (Y < 161) & (r > 105) & (g > r * .73) & (b < r) & (a > 100) & ~hand
    cloth = nd.binary_opening(cloth)
    belt = (Y >= 120) & (Y <= 137) & (r > g * 1.25) & (r > 70) & (a > 100) & ~hand & ~cloth
    belt &= (X >= 65) & (X <= 103)
    layers = {}
    for key, mask in [("leather_cap", cap), ("leather_gloves", hand)]:
        layers[key] = Image.fromarray(np.where(mask[:, :, None], np.asarray(starter), 0))
    layers["head"] = shade(starter, cap, STEEL, 30, 165)
    layers["hands"] = shade(starter, hand, STEEL, 35, 110)
    layers["armor"] = shade(uniform, cloth, STEEL, 138, 241)
    layers["feet"] = shade(uniform, boots, STEEL, 39, 139)
    layers["belt"] = shade(uniform, belt, BLUE, 43, 161)
    # Lightweight starter pieces keep their natural materials in mixed outfits.
    layers["cloth_tunic"] = shade(uniform, cloth, ["#553652", "#c48460", "#daa07a", "#ffe4c5", "#fff9db"], 100, 242)
    layers["leather_boots"] = shade(uniform, boots, ["#27132b", "#562b37", "#945335", "#b8734b", "#d49361"], 38, 147)
    for key in ["long_sword", "grandfathers_sword", "dagger", "two_handed_sword"]:
        layers[key] = blade(key, angle, step, hand)
    layers["amulet"] = blank()
    layers["ring"] = blank()
    buckle = [85, 95, 104, 77, 80][angle]
    if angle < 2:
        d = ImageDraw.Draw(layers["belt"])
        d.rounded_rectangle((buckle-7, 122, buckle+7, 135), 3, "#fcd773", INK, 2)
        d.rectangle((buckle-3, 126, buckle+3, 131), "#284054")
        d = ImageDraw.Draw(layers["amulet"])
        for color, width in [(INK, 3), (GOLD, 1)]:
            d.line([(buckle-14, 102), (buckle, 114), (buckle+10, 102)], color, width)
        jewel(d, buckle, 114, 4, False)
    left_hand = hand & (X < (95 if angle == 2 else 88))
    if left_hand.any():
        y = int(np.percentile(Y[left_hand], 75))
        x = int(np.median(X[left_hand & (Y == y)]))
        jewel(ImageDraw.Draw(layers["ring"]), x, y, 2, False)
    glory = blank()
    for source, mask, palette, lo, hi in [
        (uniform, cloth, BLUE, 115, 245), (uniform, boots, BRASS, 42, 160),
        (uniform, belt, BRASS, 33, 155), (starter, hand, BRASS, 34, 110),
        (starter, cap, BLUE, 29, 173)
    ]:
        glory.alpha_composite(shade(source, mask, palette, lo, hi))
    # Gilt edging follows the fitted plate through both contact poses.
    trim = cloth & ~nd.binary_erosion(cloth, iterations=2)
    glory.alpha_composite(shade(uniform, trim, BRASS, 128, 233))
    cx = int(np.median(X[cap]))
    cy = max(24, int(np.percentile(Y[cap], 67)))
    diadem(glory, cx, cy, angle)
    d = ImageDraw.Draw(glory)
    if angle < 2:
        for i in (0, 5):
            d.line([(buckle-14, 103+i), (buckle, 114+i), (buckle+10, 103+i)], GOLD, 2)
        jewel(d, buckle, 113, 5, True)
        jewel(d, buckle, 129, 4, True)
    glory.alpha_composite(blade("lincs_glory", angle, step, hand))
    glory.alpha_composite(layers["ring"])
    layers["lincs_glory"] = glory
    return layers


def face_layers(squires):
    """Only helms and the top of the cuirass enter the portrait crop.

    The face underneath still supplies the character, pose and dialogue mood.
    """
    portraits = Image.open(ATLAS / "portraits.png").convert("RGBA")
    keys = ["head", "armor", "lincs_glory"]
    sheet = Image.new("RGBA", (len(squires)*160, len(keys)*160))
    for spec in squires:
        x = spec["column"] * 160
        plain, equipped = (portraits.crop((x, y, x+160, y+160)) for y in (0, 480))
        r, g, b, a = np.array(plain).transpose(2, 0, 1).astype(float)
        cap = (np.array(plain) != np.array(equipped)).any(axis=2) & (Y[:160] < 86)
        cloth = (Y[:160] > 128) & (r > 105) & (g > r * .74) & (b < r) & (a > 100)
        crown = shade(equipped, cap, BLUE, 29, 173)
        crown.alpha_composite(shade(plain, cloth, BLUE, 115, 245))
        edge = cloth & ~nd.binary_erosion(cloth, iterations=2)
        crown.alpha_composite(shade(plain, edge, BRASS, 128, 233))
        top = int(np.percentile(Y[:160][cap], 67))
        center = int(np.median(X[:160][cap]))
        crest = blank()
        diadem(crest, 80, 28, 0)
        crown.alpha_composite(crest.crop((34, 4, 126, 40)).resize((120, 47), Image.Resampling.LANCZOS),
                              (center-60, top-31))
        for i, layer in enumerate([shade(equipped, cap, STEEL, 30, 165),
                                   shade(plain, cloth, STEEL, 138, 241), crown]):
            sheet.paste(layer, (x, i*160))
    sheet.save(ATLAS / "gear-faces.png")
    return keys


def build():
    manifest = json.loads((ROOT / "party.json").read_text())
    squires = [c for c in manifest["characters"] if c["job"] == "squire"]
    # Each strip has the eight columns and three rows of its original walk.
    # Crop only the empty scanlines common to all characters and poses.
    bounds, sheets = {}, {}
    for character in squires:
        unit = character["unit_id"]
        walks = [Image.open(ATLAS / Path(f).with_suffix(".png")).convert("RGBA") for f in character["frames"][:2]]
        poses = {}
        for step in range(3):
            for angle in range(5):
                x, y = angle * 160, step * 224
                inputs = (s.crop((x, y, x+160, y+224)) for s in walks)
                layers = parts(*inputs, angle, step)
                poses[angle, step] = layers
                for name, layer in layers.items():
                    if box := layer.getbbox():
                        top, bottom = bounds.get(name, (224, 0))
                        bounds[name] = min(top, box[1]), max(bottom, box[3])
        sheets[unit] = poses
    layout = {}
    offset = 0
    for name, (top, bottom) in bounds.items():
        layout[name] = [offset, top, bottom-top]
        offset += 3 * (bottom-top)
    for unit, poses in sheets.items():
        sheet = Image.new("RGBA", (1280, offset))
        for (angle, step), layers in poses.items():
            for name, (start, top, height) in layout.items():
                strip = layers[name].crop((0, top, 160, top+height))
                y = start + step * height
                sheet.paste(strip, (angle * 160, y))
                if angle in (1, 2, 3):
                    sheet.paste(ImageOps.mirror(strip), ((8-angle) * 160, y))
        sheet.save(ATLAS / f"{unit}-gear.png")
    layout["legs"] = layout["feet"]  # greaves draw with the boot strip until they get their own art
    data = {"walk": layout, "faces": face_layers(squires)}
    (ROOT / "layers.json").write_text(json.dumps(data, indent=2) + "\n")


if __name__ == "__main__":
    build()
