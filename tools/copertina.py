#!/usr/bin/env python3
"""Compone la copertina per la ludoteca con le carte del gioco. Uso: python3 tools/copertina.py"""
import os
from PIL import Image, ImageDraw, ImageFont, ImageFilter

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
L = 600
base = Image.open(R + '/assets/img/sfondo.webp').convert('RGBA').crop((660, 240, 1260, 840)).resize((L, L))
for nome, x, y, ang, h in [('o4', 40, 250, 14, 300), ('eroe5', 395, 250, -14, 300), ('cv', 200, 200, 0, 360)]:
    c = Image.open(f'{R}/assets/carte/{nome}.webp').convert('RGBA')
    c = c.resize((int(h * c.width / c.height), h), Image.LANCZOS).rotate(ang, expand=True, resample=Image.BICUBIC)
    ombra = Image.new('RGBA', c.size, (0, 0, 0, 0))
    ombra.putalpha(c.getchannel('A').point(lambda v: int(v * 0.6)))
    base.alpha_composite(ombra.filter(ImageFilter.GaussianBlur(8)), (x + 8, y + 10))
    base.alpha_composite(c, (x, y))
g = Image.open(R + '/assets/img/greca.png').convert('RGBA')
g = g.resize((g.width // 2 * 1, g.height // 2), Image.NEAREST)
for x in range(0, L, g.width):
    base.alpha_composite(g, (x, 0))
    base.alpha_composite(g, (x, L - g.height))
d = ImageDraw.Draw(base)
f = ImageFont.truetype(R + '/assets/font/CaesarDressing-Regular.ttf', 150)
bb = d.textbbox((0, 0), 'ILIAD', font=f)
x = (L - (bb[2] - bb[0])) // 2 - bb[0]
d.text((x + 4, 34), 'ILIAD', font=f, fill=(0, 0, 0, 200))
d.text((x, 28), 'ILIAD', font=f, fill=(224, 160, 74, 255))
base.convert('RGB').save(R + '/ludoteca/copertina.webp', quality=88)
print('copertina fatta')
