#!/usr/bin/env python3
"""Ritaglia le carte dal modulo TTS di Iliad e sostituisce i nomi inglesi con quelli italiani,
tenendo la grafica originale (il testo vecchio viene tolto e ridisegnato sopra lo stesso fondo).

Uso: python3 tools/estrai_carte.py <cartella Mods/Images del modulo> <cartella dei font> [cartella di prova]
Scrive assets/carte/*.webp e assets/segnalini/*.webp
"""
import sys, os, glob
import numpy as np
import cv2
from PIL import Image, ImageDraw, ImageFont, ImageFilter

SRC, FONT = sys.argv[1], sys.argv[2]
PROVA = sys.argv[3] if len(sys.argv) > 3 else ''
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = R + '/assets/carte'
os.makedirs(OUT, exist_ok=True)
os.makedirs(R + '/assets/segnalini', exist_ok=True)
FILE = {os.path.splitext(f)[0][-8:]: f for f in glob.glob(SRC + '/*')}
FNOME = FONT + '/Righteous-Regular.ttf'
LARGA = 440   # larghezza finale delle carte

def foglio(k):
    return Image.open(FILE[k]).convert('RGB')

def cella(img, nc, nr, i):
    w, h = img.size
    cw, ch = w / nc, h / nr
    c, r = i % nc, i // nc
    return img.crop((round(c * cw), round(r * ch), round((c + 1) * cw), round((r + 1) * ch)))

def maschera_testo(im, rett, modo, soglia=140, dil=17):
    """Trova i pixel del testo dentro il rettangolo (frazioni della carta)."""
    a = np.asarray(im).astype(np.int32)
    h, w = a.shape[:2]
    x0, y0, x1, y1 = int(rett[0] * w), int(rett[1] * h), int(rett[2] * w), int(rett[3] * h)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    if modo == 'chiaro':
        m = (np.minimum(np.minimum(r, g), b) > soglia) & (r + g + b > soglia * 3 + 60)
    elif modo == 'rosso':
        m = (r > 150) & (g < 110) & (b < 100) & (r - g > 80)
    else:
        m = np.ones((h, w), bool)
    q = np.zeros((h, w), np.uint8)
    q[y0:y1, x0:x1] = m[y0:y1, x0:x1] * 255
    if modo != 'tutto':
        q = cv2.dilate(q, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (dil, dil)))
        z = np.zeros((h, w), np.uint8)
        z[max(0, y0 - 8):y1 + 8, max(0, x0 - 8):x1 + 8] = 1
        q = q * z
    return q, (x0, y0, x1, y1)

def scrivi(im, testo, rett, modo, verticale=0, colore=None, bordo=None, alt=38, soglia=140, centro=None, dil=17, solo=None):
    q, (x0, y0, x1, y1) = maschera_testo(im, rett, modo, soglia, dil)
    if solo is not None:
        q = q * (np.asarray(solo) > 250)
    ys, xs = np.where(q > 0)
    a = cv2.inpaint(np.asarray(im)[..., ::-1].copy(), q, 7, cv2.INPAINT_TELEA)[..., ::-1]
    # un po' di grana come il resto della scansione
    rum = np.random.default_rng(7).normal(0, 4, a.shape)
    a = np.where(q[..., None] > 0, np.clip(a + rum, 0, 255), a).astype(np.uint8)
    im = Image.fromarray(a)
    if not testo:
        return im
    # il nuovo testo va al centro del rettangolo del vecchio, con la stessa altezza delle lettere
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    if centro == 'testo' and len(xs):
        cx, cy = (xs.min() + xs.max()) / 2, (ys.min() + ys.max()) / 2
    massimo = ((y1 - y0) if verticale else (x1 - x0))
    dim = int(alt / 0.72)
    while True:
        f = ImageFont.truetype(FNOME, dim)
        bb = f.getbbox(testo, stroke_width=0)
        if bb[2] - bb[0] <= massimo - 10 or dim < 14:
            break
        dim -= 1
    sw = max(2, dim // 11) if bordo else 0
    tw, th = bb[2] - bb[0] + sw * 2 + 24, bb[3] - bb[1] + sw * 2 + 24
    strato = Image.new('RGBA', (tw, th), (0, 0, 0, 0))
    d = ImageDraw.Draw(strato)
    pos = (12 + sw - bb[0], 12 + sw - bb[1])
    if bordo:
        ombra = Image.new('RGBA', (tw, th), (0, 0, 0, 0))
        ImageDraw.Draw(ombra).text((pos[0] + 2, pos[1] + 3), testo, font=f, fill=(20, 12, 4, 170), stroke_width=sw, stroke_fill=(20, 12, 4, 170))
        strato = Image.alpha_composite(strato, ombra.filter(ImageFilter.GaussianBlur(2.5)))
        d = ImageDraw.Draw(strato)
        d.text(pos, testo, font=f, fill=colore, stroke_width=sw, stroke_fill=bordo)
    else:
        d.text(pos, testo, font=f, fill=colore)
    strato = strato.filter(ImageFilter.GaussianBlur(0.7))
    if verticale:
        strato = strato.rotate(verticale, expand=True)
    im = im.convert('RGBA')
    im.alpha_composite(strato, (int(cx - strato.width / 2), int(cy - strato.height / 2)))
    return im.convert('RGB')

def rifila(im, taglio=0.012):
    global LARGA
    LARGA = 620 if im.width > im.height else 440
    """Toglie il margine della scansione e arrotonda gli angoli."""
    w, h = im.size
    im = im.crop((int(w * taglio), int(h * taglio), int(w * (1 - taglio)), int(h * (1 - taglio))))
    w, h = im.size
    im = im.resize((LARGA, round(h * LARGA / w)), Image.LANCZOS).convert('RGBA')
    m = Image.new('L', (im.width * 3, im.height * 3), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, m.width - 1, m.height - 1), radius=26 * 3, fill=255)
    im.putalpha(m.resize(im.size, Image.LANCZOS))
    return im

def salva(im, nome, orizz=False):
    im = rifila(im)
    im.save(f'{OUT}/{nome}.webp', quality=88, method=6)
    if PROVA:
        im.save(f'{PROVA}/{nome}.png')

CREMA, BRUNO = (247, 240, 214, 255), (46, 30, 12, 255)
NOME = (0.225, 0.835, 0.775, 0.915)
A = foglio('A1A0E35D')
for i, (nome, testo) in enumerate([('o4', 'OPLITI'), ('ar', 'ARCIERI'), ('ba', 'BALISTA'), ('o3', 'OPLITI'), ('cv', 'CAVALLO DI TROIA'),
                                    ('ct', 'CATAPULTA'), ('o2', 'OPLITI'), ('o1', 'OPLITI'), ('el', 'ELEFANTE')]):
    salva(scrivi(cella(A, 3, 3, i), testo, NOME, 'chiaro', colore=CREMA, bordo=BRUNO), nome)
B = foglio('D4982BAD')
salva(scrivi(cella(B, 2, 2, 1), 'PALIZZATA', NOME, 'chiaro', colore=CREMA, bordo=BRUNO), 'pa')
salva(scrivi(cella(B, 2, 2, 3), 'CARRO', NOME, 'chiaro', colore=CREMA, bordo=BRUNO), 'ca')
salva(scrivi(cella(B, 2, 2, 0), 'ESERCITO', (0.17, 0.15, 0.83, 0.27), 'chiaro', colore=CREMA, bordo=BRUNO, alt=62), 'dorso_esercito')

# eroi: nome rosso in verticale lungo il bordo sinistro
E = foglio('92D02159')
ROSSO = (214, 48, 26, 255)
for i, (v, testo) in enumerate([(2, 'MENELAO'), (4, 'AIACE'), (5, 'ACHILLE'), (3, 'ULISSE'), (6, 'NESTORE'), (1, 'PATROCLO')]):
    salva(scrivi(cella(E, 2, 3, i), testo, (0.13, 0.10, 0.27, 0.62), 'rosso', verticale=90, colore=ROSSO, alt=60, centro='testo'), f'eroe{v}')

# carte Vittoria: sul foglio sono coricate (testa a sinistra); si raddrizzano dopo
V = foglio('EF2F66A6')
for i, nome, testo in [(0, 'trireme1', ''), (3, 'trireme2', ''), (6, 'trireme3', ''), (1, 'citta3', 'CITTÀ'), (4, 'citta2', 'CITTÀ'), (7, 'citta1', 'CITTÀ'), (2, 'elena', 'ELENA')]:
    c = cella(V, 3, 3, i).rotate(-90 if nome.startswith('tri') else 90, expand=True)
    if testo:
        c = scrivi(c, testo, (0.60, 0.76, 0.93, 0.95), 'chiaro', colore=CREMA, bordo=BRUNO, alt=52, soglia=175, centro='testo')
    salva(c, nome)
O = foglio('672C7360')
salva(scrivi(cella(O, 2, 3, 0), 'GORGONE', (0.2, 0.80, 0.8, 0.90), 'chiaro', colore=(240, 214, 120, 255), bordo=BRUNO, alt=40, soglia=110, centro='testo'), 'gorgone')
salva(cella(O, 2, 3, 2), 'thanatos2')
salva(cella(O, 2, 3, 4), 'thanatos1')
salva(scrivi(foglio('B582D817'), 'ORACOLO', (0.17, 0.15, 0.83, 0.27), 'chiaro', colore=(226, 196, 150, 255), bordo=BRUNO, alt=58, soglia=110), 'dorso_oracolo')
salva(scrivi(foglio('B7AC766F'), 'VITTORIA', (0.17, 0.15, 0.83, 0.27), 'chiaro', colore=(226, 196, 150, 255), bordo=BRUNO, alt=58, soglia=110), 'dorso_vittoria')
print('carte:', len(glob.glob(OUT + '/*.webp')))

# segnalini (anfore): via il nome inglese e quello cinese, nome italiano
for k, nome, testo, rett in [('30BFE3D9', 'agamennone', 'AGAMENNONE', (0.31, 0.595, 0.655, 0.70)), ('81180C1B', 'poseidone', 'POSEIDONE', (0.36, 0.615, 0.645, 0.715)),
                             ('05334840', 'atena', 'ATENA', (0.36, 0.61, 0.64, 0.705))]:
    t = Image.open(FILE[k]).convert('RGBA')
    t = t.resize((t.width * 2, t.height * 2), Image.LANCZOS)
    alfa = t.getchannel('A')
    c = scrivi(t.convert('RGB'), testo, rett, 'chiaro', colore=CREMA, bordo=BRUNO, alt=27, soglia=150, dil=11, solo=alfa.filter(ImageFilter.MinFilter(9))).convert('RGBA')
    c.putalpha(alfa)
    c = c.crop(alfa.getbbox())
    c.save(f'{R}/assets/segnalini/{nome}.webp', quality=90, method=6)
    if PROVA:
        c.save(f'{PROVA}/{nome}.png')
