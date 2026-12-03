#!/usr/bin/env python3
"""Prova della versione web con TV e telefoni nello stesso browser (rete locale di prova, senza Firebase).

Uso: tools/costruisci_web.sh godot && python3 tests/web.py [cartella foto]
Apre il tavolo TV, fa entrare due telefoni, comincia la partita e gioca dai telefoni fino alla fine.
"""
import sys, os, threading, http.server, functools, time, random
from playwright.sync_api import sync_playwright

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'build', 'web')
OUT = sys.argv[1] if len(sys.argv) > 1 else '/tmp/web'
os.makedirs(OUT, exist_ok=True)
random.seed(4)

class H(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a): pass
srv = http.server.ThreadingHTTPServer(('127.0.0.1', 8765), functools.partial(H, directory=R))
threading.Thread(target=srv.serve_forever, daemon=True).start()
B = 'http://127.0.0.1:8765/'
errori = []

def gioca_telefono(p):
    """Se tocca a questo telefono fa una mossa. Restituisce una descrizione oppure ''."""
    if p.locator('.box.mio').count() == 0:
        return ''
    # scelta aperta: un bottone qualsiasi che non sia Annulla
    b = p.locator('.box.mio button')
    testi = [b.nth(i).inner_text() for i in range(b.count())]
    buoni = [i for i, t in enumerate(testi) if t != 'Annulla']
    if buoni:
        i = random.choice(buoni)
        b.nth(i).click()
        return testi[i]
    premi = p.locator('.premi img.ok')
    if premi.count():
        premi.first.click(); return 'premio'
    scarto = p.locator('button:has-text("Scarta")')
    if scarto.count():
        if scarto.first.is_disabled():
            p.locator('.mano img.ok').first.click(); return 'segna'
        scarto.first.click(); return 'scarta'
    ok = p.locator('.mano img.ok')
    att = p.locator('.grandi .gruppo.ok')
    r = random.random()
    if att.count() and r < 0.3:
        att.first.click(); return 'attaccante'
    if ok.count() and r < 0.85:
        ok.nth(random.randrange(ok.count())).click(); return 'carta'
    passa = p.locator('button:has-text("Passa"), button:has-text("Abbandona")')
    if passa.count():
        passa.first.click(); return 'passa'
    return ''

with sync_playwright() as pw:
    br = pw.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'])
    ctx = br.new_context(viewport={'width': 1920, 'height': 1080})
    ctx.set_default_timeout(120000)
    tv = ctx.new_page()
    tv.on('console', lambda m: errori.append(m.text) if m.type == 'error' else None)
    tv.on('pageerror', lambda e: errori.append(str(e)))
    tv.goto(B + 'index.html?rete=locale&prova=tv')
    tv.wait_for_selector('#avvio', state='detached', timeout=180000)
    codice = ''
    for k in range(60):
        time.sleep(0.5)
        codice = tv.evaluate('FR.codice()')
        if codice: break
    print('stanza', codice)
    assert codice and len(codice) == 4
    tel = []
    for nome in ['Anna', 'Bruno']:
        p = ctx.new_page()
        p.set_viewport_size({'width': 390, 'height': 844})
        p.on('pageerror', lambda e: errori.append('telefono: ' + str(e)))
        p.goto(B + f'telefono.html?s={codice}&rete=locale')
        p.wait_for_selector('.box')
        if p.locator('input').count():   # il secondo telefono trova già il nome salvato ed entra da solo
            p.locator('input').first.fill(nome)
            p.click('button:has-text("Entra")')
        p.wait_for_selector('text=Sei nella stanza', timeout=120000)
        tel.append(p)
    time.sleep(2)
    tv.screenshot(path=OUT + '/tv_1_sala.png')
    tv.mouse.click(1363, 925)          # Comincia la partita
    tel[0].wait_for_selector('text=La tua mano', timeout=120000)
    time.sleep(2)
    tv.screenshot(path=OUT + '/tv_2_inizio.png')
    tel[0].screenshot(path=OUT + '/tel_1_inizio.png', full_page=True)
    fatte = 0
    foto = 0
    t0 = time.time()
    fine = False
    while time.time() - t0 < 420 and not fine:
        for p in tel:
            d = gioca_telefono(p)
            if d:
                fatte += 1
                if d in ('carta', 'attaccante') and foto < 2:
                    time.sleep(0.3); p.screenshot(path=OUT + f'/tel_2_scelta{foto}.png', full_page=True); foto += 1
            if p.locator('text=Troia è caduta').count():
                fine = True
        time.sleep(0.25)
        if fatte == 25:
            tv.screenshot(path=OUT + '/tv_3_meta.png'); tel[1].screenshot(path=OUT + '/tel_3_meta.png', full_page=True); fatte += 1
    tv.screenshot(path=OUT + '/tv_4_fine.png')
    tel[0].screenshot(path=OUT + '/tel_4_fine.png', full_page=True)
    print('mosse dai telefoni:', fatte, 'partita finita:', fine)
    print('errori:', errori[:10])
    br.close()
    sys.exit(0 if (fine or fatte > 40) and not errori else 1)
