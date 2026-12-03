#!/usr/bin/env python3
"""Disegna lo sfondo del tavolo (terracotta scura da vaso a figure nere) e il fregio a greca.
Uso: python3 tools/sfondo.py"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'img')
rng = np.random.default_rng(3)
W, H = 1920, 1080
# rumore a più scale, come una ceramica consumata
tot = np.zeros((H, W))
for passo, peso in [(240, 0.5), (90, 0.3), (30, 0.15), (6, 0.08)]:
    piccolo = rng.random((H // passo + 2, W // passo + 2))
    im = Image.fromarray((piccolo * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC)
    tot += np.asarray(im) / 255.0 * peso
tot = (tot - tot.min()) / (tot.max() - tot.min())
yy, xx = np.mgrid[0:H, 0:W]
vign = 1 - 0.55 * (((xx - W / 2) / (W / 2)) ** 2 + ((yy - H / 2) / (H / 2)) ** 2) / 2
base = np.array([58, 30, 18]) [None, None, :] * (0.55 + 0.7 * tot[..., None]) * vign[..., None]
Image.fromarray(np.clip(base, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.6)).save(R + '/sfondo.webp', quality=82)

# greca: un modulo che si ripete in orizzontale
u = 6
mod = Image.new('RGBA', (u * 8, u * 7), (0, 0, 0, 0))
d = ImageDraw.Draw(mod)
col = (214, 146, 62, 255)
def riga(x0, y0, x1, y1):
    d.rectangle((x0 * u, y0 * u, x1 * u + u - 1, y1 * u + u - 1), fill=col)
riga(0, 0, 7, 0)      # bordo sopra
riga(0, 6, 7, 6)      # bordo sotto
riga(0, 2, 0, 5); riga(0, 2, 5, 2); riga(5, 2, 5, 4); riga(2, 4, 5, 4)
mod.save(R + '/greca.png')
print('fatto')
