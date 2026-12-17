# Rebuilds Lincs' level-1 walk sheet with Astra's pipeline (/tmp/artb/build.py), with and without the sword layer.
import sys, os, glob
import numpy as np
from PIL import Image, ImageOps
committed, dest = sys.argv[1], sys.argv[2]
os.chdir('/tmp/artb')
code = open('/tmp/artb/build.py').read()
head = code[:code.index("sprites=blank(768,448)")]
head = head.replace("def equip(im,i,j,k):", "def equip(im,i,j,k,armed=True):")
old = " s=resize(sword if i==0 else common,29,75)\n"
assert old in head
head = head.replace(old, old + " if not armed:s=blank(1,1)\n")
exec(head)
def build(armed):
    sheet = blank(1280, 672)
    src = Image.open(glob.glob('01*uniform.png')[0]).convert('RGBA')
    for k in range(3):
        for j in range(5):
            im = equip(cell(src, j, k, 160, 224), 0, j, k, armed)
            v = np.array(im); v[:, :, 3] = np.where(v[:, :, 3] < 85, 0, v[:, :, 3]); v[v[:, :, 3] == 0] = 0; im = Image.fromarray(v)
            tmp = blank(160, 224); tmp.paste(im, (0, 220 - im.getbbox()[3])); im = tmp
            sheet.paste(im, (j * 160, k * 224))
            if j in [1, 2, 3]:
                sheet.paste(ImageOps.mirror(im), ((8 - j) * 160, k * 224))
    return sheet
armed = np.array(build(True)); ref = np.array(Image.open(committed).convert('RGBA'))
diff = np.argwhere((armed != ref).any(axis=2))
print("armed rebuild differs from committed sheet in", len(diff), "pixels")
if len(diff):
    sys.exit(1)
build(False).save(dest)
print("wrote", dest)
