extends Control
## Iliad: menu, tavolo di gioco, partita locale contro l'IA, stanza online con telefoni e ospiti.
## Tutta l'interfaccia si ridisegna a ogni cambiamento, con le misure prese dalla finestra:
## niente contenitori automatici, così ogni testo ha la sua larghezza e nulla scorre.

const ORO := Color("e0a04a")
const TERRA := Color("b5532a")
const PERG := Color("f3e6c4")
const NERO := Color("17110d")
const ROSSO := Color("e0492e")
const GRIGIO := Color("b9a98c")
const COLORI := [Color("d9a441"), Color("5c9bd6"), Color("d65c4a"), Color("6fbf73"), Color("b07cd8"), Color("e58c3a")]
const NOMI_IA := ["Agamennone", "Ettore", "Priamo", "Paride", "Diomede", "Enea"]
const CHIAVE := "iliad_partita"

var rete: Rete
var f_titolo: Font
var f_testo: Font
var tex := {}

var s := {}                     # stato della partita (vedi Motore)
var schermo := "menu"           # menu, sala (chi ospita aspetta), attesa (ospite), gioco
var cfg := {"np": 4, "tipi": ["umano", "ia", "ia", "ia", "ia", "ia"], "squadre": false, "livello": 1}
var locali := []                # posti giocati su questo schermo
var remoti := {}                # uid -> posto (chi ospita)
var nomi_remoti := {}           # uid -> nome
var aperti := []                # posti per chi entra da fuori
var ospite := false
var mio_posto := -1
var con_host := false           # chi ospita gioca anche lui
var fuoco := -1                 # il posto di cui si vede la mano
var coperto := false
var sel := {}
var segnati := []               # carte della mano segnate per lo scarto (indici)
var finestra := ""              # regole, diario, fine
var pagina := 0
var visto_fine := false
var salvato := ""
var avviso := ""
var avviso_t := 0.0
var attesa_ia := 0.0
var inviata := -1
var assedio_visto := 0
var rng := RandomNumberGenerator.new()

var strato: Control
var t3d: Tavolo3D
var vista3d := false         # miniature 3D al posto delle carte
var sopra: Control
var pos_gruppi := {}            # id del gruppo -> rettangolo sullo schermo
var pos_giocatori := {}         # posto -> rettangolo dell'intestazione
var W := 1920.0
var H := 1080.0
var u := 1.0

# ------------------------------------------------------------------ avvio

func _ready() -> void:
	rng.randomize()
	f_titolo = load("res://assets/font/CaesarDressing-Regular.ttf")
	f_testo = load("res://assets/font/GFSNeohellenicBold.ttf")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sf := TextureRect.new()
	sf.texture = load("res://assets/img/sfondo.webp")
	sf.set_anchors_preset(Control.PRESET_FULL_RECT)
	sf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sf.stretch_mode = TextureRect.STRETCH_SCALE
	sf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sf)
	t3d = Tavolo3D.new()
	t3d.font = f_testo
	t3d.visible = false
	add_child(t3d)
	strato = Control.new()
	strato.set_anchors_preset(Control.PRESET_FULL_RECT)
	strato.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strato)
	sopra = Control.new()
	sopra.set_anchors_preset(Control.PRESET_FULL_RECT)
	sopra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sopra)
	rete = Rete.new()
	add_child(rete)
	rete.evento.connect(_evento_rete)
	salvato = rete.carica(CHIAVE)
	vista3d = rete.carica("iliad_vista") == "3d"
	get_viewport().size_changed.connect(ridisegna)
	ridisegna()
	if rete.web:
		var par := rete.parametri()
		if str(par.get("s", "")) != "":
			_entra_stanza(str(par.s))
		elif str(par.get("prova", "")) == "tv":   # per le prove automatiche: apre subito un tavolo TV
			cfg.np = int(par.get("np", "4"))
			cfg.tipi = ["umano", "umano", "ia", "ia", "ia", "ia"]
			_ospita(false)

func _t(nome: String) -> Texture2D:
	if not tex.has(nome):
		var p := "res://assets/carte/%s.webp" % nome
		if not ResourceLoader.exists(p):
			p = "res://assets/segnalini/%s.webp" % nome
		tex[nome] = load(p)
	return tex[nome]

func _process(d: float) -> void:
	if avviso_t > 0:
		avviso_t -= d
		if avviso_t <= 0:
			avviso = ""
			ridisegna()
	if schermo != "gioco" or ospite or s.is_empty() or s.fase == "fine" or finestra == "regole":
		return
	var a := Motore.attore(s)
	if a >= 0 and s.g[a].ia:
		attesa_ia -= d
		if attesa_ia <= 0:
			_fai(IA.scegli(s, int(cfg.livello), rng))

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and not sel.is_empty():
		sel = {}
		ridisegna()

# ------------------------------------------------------------------ pezzi dell'interfaccia

func _et(testo: String, dim: float, col: Color, pos: Vector2, larg := 0.0, centro := 0, titolo := false, dove: Control = null) -> Label:
	var l := Label.new()
	l.text = testo
	l.add_theme_font_override("font", f_titolo if titolo else f_testo)
	l.add_theme_font_size_override("font_size", int(dim))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = pos
	if larg > 0:
		l.custom_minimum_size = Vector2(larg, 0)
		l.size = Vector2(larg, dim * 1.3)
		l.clip_text = true
		l.horizontal_alignment = [HORIZONTAL_ALIGNMENT_LEFT, HORIZONTAL_ALIGNMENT_CENTER, HORIZONTAL_ALIGNMENT_RIGHT][centro]
	(dove if dove else strato).add_child(l)
	return l

## Testo su più righe dentro un rettangolo di larghezza fissa.
func _blocco(testo: String, dim: float, col: Color, r: Rect2, dove: Control = null) -> Label:
	var l := _et(testo, dim, col, r.position, 0.0, 0, false, dove)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(r.size.x, 0)
	l.size = r.size
	l.clip_text = false
	return l

func _stile(bg: Color, bordo: Color, sp := 2, raggio := 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = bordo
	sb.set_border_width_all(sp)
	sb.set_corner_radius_all(raggio)
	return sb

func _pannello(r: Rect2, bg := Color(0.07, 0.045, 0.03, 0.78), bordo := Color(0.71, 0.33, 0.16, 0.9), sp := 2, dove: Control = null) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	p.add_theme_stylebox_override("panel", _stile(bg, bordo, sp, int(10 * u)))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(dove if dove else strato).add_child(p)
	return p

func _bottone(testo: String, r: Rect2, azione: Callable, acceso := false, dove: Control = null, dim := 0.0) -> Button:
	var b := Button.new()
	b.text = testo
	b.position = r.position
	b.custom_minimum_size = r.size
	b.size = r.size
	b.clip_text = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", f_testo)
	b.add_theme_font_size_override("font_size", int(dim if dim > 0 else 27 * u))
	var c1 := Color("f3e6c4") if acceso else Color("7a3a1c")
	b.add_theme_stylebox_override("normal", _stile(c1, ORO, 2, int(9 * u)))
	b.add_theme_stylebox_override("hover", _stile(c1.lightened(0.12), Color.WHITE, 2, int(9 * u)))
	b.add_theme_stylebox_override("pressed", _stile(c1.darkened(0.2), Color.WHITE, 2, int(9 * u)))
	b.add_theme_stylebox_override("disabled", _stile(Color(0.25, 0.2, 0.17), Color(0.4, 0.33, 0.25), 2, int(9 * u)))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, NERO if acceso else PERG)
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.5, 0.45))
	b.pressed.connect(azione)
	(dove if dove else strato).add_child(b)
	return b

func _greca(r: Rect2, dove: Control = null) -> void:
	var t := TextureRect.new()
	t.texture = load("res://assets/img/greca.png")
	t.stretch_mode = TextureRect.STRETCH_TILE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sc := r.size.y / 42.0
	t.scale = Vector2(sc, sc)
	t.position = r.position
	t.size = Vector2(r.size.x / sc, 42)
	(dove if dove else strato).add_child(t)

func _img(nome: String, r: Rect2, dove: Control = null, tinta := Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	t.texture = _t(nome)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = r.position
	t.size = r.size
	t.modulate = tinta
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(dove if dove else strato).add_child(t)
	return t

func _carta(nome: String, r: Rect2, stato := Carta.NORMALE, dati := {}, azione := Callable(), dove: Control = null) -> Carta:
	var c := Carta.new().prepara(_t(nome), r, stato, dati)
	if azione.is_valid():
		c.toccata.connect(azione)
	(dove if dove else strato).add_child(c)
	return c

func _mostra_avviso(t: String, durata := 5.0) -> void:
	avviso = t
	avviso_t = durata

# ------------------------------------------------------------------ ridisegno

func ridisegna() -> void:
	var vr := get_viewport_rect().size
	W = vr.x
	H = vr.y
	u = minf(H / 1080.0, W / 1500.0)
	for c in strato.get_children():
		c.queue_free()
	for c in sopra.get_children():
		c.queue_free()
	t3d.visible = schermo == "gioco" and vista3d and not s.is_empty()
	match schermo:
		"menu":
			_menu()
		"sala":
			_sala()
		"attesa":
			_attesa()
		"gioco":
			_gioco()
	match finestra:
		"regole":
			_finestra_regole()
		"diario":
			_finestra_diario()
		"fine":
			_finestra_fine()

# ------------------------------------------------------------------ menu

func _menu() -> void:
	_greca(Rect2(0, 0, W, 28 * u))
	_greca(Rect2(0, H - 28 * u, W, 28 * u))
	# gli eroi a ventaglio a destra del pannello delle scelte
	var bordo_p := 60 * u + minf(W * 0.42, 760 * u) + 30 * u
	var wc := minf(H * 0.44 * 0.713, (W - bordo_p - 40 * u) / 3.1)
	var hc := wc / 0.713
	var cx := (bordo_p + W) / 2
	for k in 6:
		var c := _carta("eroe%d" % (k + 1), Rect2(cx + (k - 2.5) * wc * 0.36 - wc / 2, H * 0.94 - hc - 30 * u + absf(k - 2.5) * 14 * u, wc, hc))
		c.rotation = (k - 2.5) * 0.09
	_et("ILIAD", 180 * u, ORO, Vector2(bordo_p, 30 * u), W - bordo_p, 1, true)
	_et("L'assedio di Troia", 44 * u, PERG, Vector2(bordo_p, 225 * u), W - bordo_p, 1, true)
	# colonna delle scelte
	var x := 60 * u
	var larg := minf(W * 0.42, 760 * u)
	var y := 60 * u
	var pann := _pannello(Rect2(x - 20 * u, y - 14 * u, larg + 40 * u, H - 92 * u))
	_et("Giocatori", 30 * u, ORO, Vector2(x, y), larg, 0, true)
	y += 46 * u
	var bw := (larg - 4 * 10 * u) / 5
	for n in range(2, 7):
		_bottone(str(n), Rect2(x + (n - 2) * (bw + 10 * u), y, bw, 52 * u), func(): cfg.np = n; ridisegna(), int(cfg.np) == n)
	y += 64 * u
	var np: int = cfg.np
	var hr := 50 * u
	for i in np:
		var nome := "Giocatore %d" % (i + 1)
		var sq := ""
		if np == 6 or (np == 4 and cfg.squadre):
			sq = "  squadra %s" % "ABC"[i % (np / 2)]
		var pall := ColorRect.new()
		pall.color = COLORI[i]
		pall.position = Vector2(x, y + 9 * u)
		pall.size = Vector2(30 * u, 30 * u)
		pall.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strato.add_child(pall)
		_et(nome + sq, 27 * u, PERG, Vector2(x + 44 * u, y + 6 * u), larg * 0.5)
		var um: bool = cfg.tipi[i] == "umano"
		_bottone("Umano", Rect2(x + larg * 0.56, y, larg * 0.21, hr - 6 * u), func(): cfg.tipi[i] = "umano"; ridisegna(), um)
		_bottone("IA", Rect2(x + larg * 0.79, y, larg * 0.21, hr - 6 * u), func(): cfg.tipi[i] = "ia"; ridisegna(), not um)
		y += hr
	y += 6 * u
	if np == 4:
		_bottone("Tutti contro tutti", Rect2(x, y, larg * 0.49, 48 * u), func(): cfg.squadre = false; ridisegna(), not cfg.squadre)
		_bottone("A squadre (2 contro 2)", Rect2(x + larg * 0.51, y, larg * 0.49, 48 * u), func(): cfg.squadre = true; ridisegna(), cfg.squadre)
		y += 58 * u
	elif np == 6:
		_et("In sei si gioca a squadre: tre coppie.", 24 * u, GRIGIO, Vector2(x, y + 4 * u), larg)
		y += 44 * u
	_et("Forza dell'IA", 30 * u, ORO, Vector2(x, y), larg, 0, true)
	y += 44 * u
	var liv := ["Facile", "Normale", "Difficile"]
	for k in 3:
		_bottone(liv[k], Rect2(x + k * (larg / 3 + 3 * u), y, larg / 3 - 6 * u, 48 * u), func(): cfg.livello = k; ridisegna(), int(cfg.livello) == k)
	y += 66 * u
	var voci := [["Gioca su questo schermo", _gioca_locale, true]]
	if rete.web:
		voci.append(["Ospita online: gioco anch'io", func(): _ospita(true), true])
		voci.append(["Tavolo sulla TV con i telefoni", func(): _ospita(false), true])
		voci.append(["Entra in una stanza", func(): _entra_stanza(""), true])
	if salvato != "":
		voci.append(["Continua la partita salvata", _continua, true])
	voci.append(["Regole", func(): finestra = "regole"; pagina = 0; ridisegna(), true])
	var spazio := H - 50 * u - y
	var hb := minf(64 * u, spazio / voci.size() - 8 * u)
	for v in voci:
		_bottone(v[0], Rect2(x, y, larg, hb), v[1], v[0] == "Gioca su questo schermo")
		y += hb + 8 * u
	pann.size.y = y + 6 * u - pann.position.y
	if avviso != "":
		_et(avviso, 26 * u, ROSSO, Vector2(W * 0.46, H - 90 * u), W * 0.52, 1)

func _giocatori_cfg() -> Array:
	var gg := []
	var n_ia := 0
	for i in int(cfg.np):
		if cfg.tipi[i] == "ia":
			gg.append({"nome": NOMI_IA[n_ia], "ia": true})
			n_ia += 1
		else:
			gg.append({"nome": "Giocatore %d" % (i + 1), "ia": false})
	return gg

func _gioca_locale() -> void:
	var gg := _giocatori_cfg()
	locali = []
	for i in gg.size():
		if not gg[i].ia:
			locali.append(i)
	if locali.size() == 1:
		gg[locali[0]].nome = "Ulisse"
	ospite = false
	remoti = {}
	_comincia(gg)

func _comincia(gg: Array) -> void:
	s = Motore.nuova({"giocatori": gg, "squadre": cfg.squadre, "seme": rng.randi()})
	s["id"] = rng.randi() % 1000000
	schermo = "gioco"
	finestra = ""
	visto_fine = false
	sel = {}
	segnati = []
	fuoco = -1
	coperto = false
	assedio_visto = 0
	attesa_ia = 1.2
	_dopo_mossa(false)

func _continua() -> void:
	var d = JSON.parse_string(salvato)
	if not (d is Dictionary) or not d.has("s"):
		salvato = ""
		ridisegna()
		return
	d = Motore.normalizza(d)
	s = d.s
	locali = d.get("locali", [0])
	remoti = d.get("remoti", {})
	cfg.livello = int(d.get("livello", 1))
	ospite = false
	schermo = "gioco"
	finestra = ""
	visto_fine = false
	sel = {}
	assedio_visto = int(s.assedio)
	if str(d.get("codice", "")) != "" and rete.web:
		rete.avvia(str(d.codice))
	ridisegna()

func _al_menu() -> void:
	if rete.codice != "":
		rete.chiudi()
	schermo = "menu"
	finestra = ""
	ospite = false
	s = {}
	salvato = rete.carica(CHIAVE)
	ridisegna()

# ------------------------------------------------------------------ online

func _ospita(anche_io: bool) -> void:
	con_host = anche_io
	aperti = []
	locali = []
	remoti = {}
	nomi_remoti = {}
	var primo := true
	for i in int(cfg.np):
		if cfg.tipi[i] == "umano":
			if anche_io and primo:
				locali.append(i)
				primo = false
			else:
				aperti.append(i)
	if aperti.is_empty():
		_mostra_avviso("Per ospitare serve almeno un posto Umano libero per chi entra.")
		ridisegna()
		return
	ospite = false
	schermo = "sala"
	s = {}
	rete.avvia()
	ridisegna()

func _entra_stanza(codice: String) -> void:
	if codice == "":
		codice = rete.chiedi("Codice della stanza (4 lettere)", "")
	codice = codice.strip_edges().to_upper()
	if codice.length() != 4:
		return
	var nome := rete.carica("iliad_nome")
	nome = rete.chiedi("Il tuo nome", nome if nome != "" else "Ospite")
	if nome == "":
		nome = "Ospite"
	rete.salva("iliad_nome", nome)
	ospite = true
	mio_posto = -1
	s = {}
	schermo = "attesa"
	rete.entra(codice, nome)
	ridisegna()

func _evento_rete(e: Dictionary) -> void:
	match e.get("e"):
		"stanza":
			_pubblica()
			ridisegna()
		"entra":
			if ospite:
				return
			var uid := str(e.uid)
			nomi_remoti[uid] = str(e.get("nome", "Ospite"))
			if not remoti.has(uid):
				for i in aperti:
					if not remoti.values().has(i):
						remoti[uid] = i
						break
			if remoti.has(uid) and not s.is_empty():
				s.g[int(remoti[uid])].nome = nomi_remoti[uid]
			_pubblica()
			ridisegna()
		"esce":
			pass
		"azione":
			if ospite or s.is_empty() or schermo != "gioco":
				return
			var d = JSON.parse_string(str(e.get("p", "")))
			if not (d is Dictionary):
				return
			d = Motore.normalizza(d)
			var uid := str(e.uid)
			if not remoti.has(uid) or int(remoti[uid]) != Motore.attore(s):
				return
			if int(d.get("n", -1)) != int(s.n) or int(d.get("id", -1)) != int(s.id) or not (d.get("m") is Dictionary):
				return
			_fai(d.m)
		"stato":
			if not ospite:
				return
			var d = JSON.parse_string(str(e.get("j", "")))
			if not (d is Dictionary):
				return
			d = Motore.normalizza(d)
			if d.get("sala", false):
				nomi_remoti = d.get("nomi", {})
				schermo = "attesa"
				ridisegna()
				return
			var prima_n := -1 if s.is_empty() else int(s.n)
			var vecchie := pos_gruppi.duplicate()
			var vecchi_g := pos_giocatori.duplicate()
			s = d.s
			mio_posto = int(d.get("posti", {}).get(rete.uid, -1))
			locali = [mio_posto] if mio_posto >= 0 else []
			schermo = "gioco"
			if int(s.n) != prima_n:
				sel = {}
				segnati = []
				inviata = -1
				_novita()
				ridisegna()
				_anima(vecchie, vecchi_g)
			if s.fase == "fine" and not visto_fine:
				visto_fine = true
				finestra = "fine"
				ridisegna()
		"dentro":
			ridisegna()
		"errore":
			_mostra_avviso(str(e.get("msg", "errore di rete")), 8.0)
			if schermo == "attesa" or schermo == "sala":
				schermo = "menu"
			ridisegna()

func _pubblica() -> void:
	if ospite or rete.codice == "":
		return
	if schermo == "sala":
		var nomi := {}
		for uid in remoti:
			nomi[uid] = nomi_remoti.get(uid, "")
		rete.stato({"n": -1, "sala": true, "posti": remoti, "nomi": nomi})
		return
	if s.is_empty():
		return
	var copia := s.duplicate(true)
	while copia.diario.size() > 14:
		copia.diario.pop_front()
	var f := []
	var pv := []
	for i in s.np:
		f.append(Motore.forza(s, i))
		pv.append(Motore.punti(s, i))
	var att := Motore.attore(s)
	rete.stato({"n": s.n, "s": copia, "posti": remoti, "mosse": Motore.mosse(s), "f": f, "pv": pv, "att": att,
		"ds": Motore.da_scartare(s, att) if att >= 0 and s.fase == "scarto" else 0})

func _sala() -> void:
	_greca(Rect2(0, 0, W, 28 * u))
	_et("ILIAD", 90 * u, ORO, Vector2(0, 40 * u), W, 1, true)
	if rete.codice == "":
		_et("Apro la stanza...", 40 * u, PERG, Vector2(0, H * 0.45), W, 1)
		_bottone("Annulla", Rect2(W / 2 - 150 * u, H - 110 * u, 300 * u, 60 * u), _al_menu)
		return
	var lato := minf(H * 0.5, W * 0.3)
	var qx := W * 0.12
	var qy := 190 * u
	var q := rete.qr(rete.url)
	if q != "":
		var n := int(sqrt(q.length()))
		var im := Image.create(n + 4, n + 4, false, Image.FORMAT_RGB8)
		im.fill(Color.WHITE)
		for i in q.length():
			if q[i] == "1":
				im.set_pixel(2 + i % n, 2 + i / n, Color.BLACK)
		var t := TextureRect.new()
		t.texture = ImageTexture.create_from_image(im)
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.position = Vector2(qx, qy)
		t.size = Vector2(lato, lato)
		strato.add_child(t)
	_et("Inquadra il codice con il telefono", 30 * u, PERG, Vector2(qx - 100 * u, qy + lato + 14 * u), lato + 200 * u, 1)
	_et("oppure apri il gioco, scegli Entra in una stanza e scrivi", 24 * u, GRIGIO, Vector2(qx - 150 * u, qy + lato + 56 * u), lato + 300 * u, 1)
	_et(rete.codice, 110 * u, ORO, Vector2(qx - 100 * u, qy + lato + 84 * u), lato + 200 * u, 1, true)
	var x := W * 0.5
	var larg := W * 0.42
	_pannello(Rect2(x - 20 * u, qy - 10 * u, larg + 40 * u, 80 * u + int(cfg.np) * 58 * u))
	_et("Posti al tavolo", 34 * u, ORO, Vector2(x, qy), larg, 0, true)
	var y := qy + 56 * u
	var gg := _giocatori_cfg()
	for i in int(cfg.np):
		var chi := ""
		var col := GRIGIO
		if locali.has(i):
			chi = "Tu, su questo schermo"
			col = PERG
		elif aperti.has(i):
			chi = "libero: se resta vuoto gioca l'IA"
			for uid in remoti:
				if int(remoti[uid]) == i:
					chi = "%s (collegato)" % nomi_remoti.get(uid, "Ospite")
					col = Color("9fd36a")
		else:
			chi = "IA: %s" % gg[i].nome
		var pall := ColorRect.new()
		pall.color = COLORI[i]
		pall.position = Vector2(x, y + 8 * u)
		pall.size = Vector2(30 * u, 30 * u)
		strato.add_child(pall)
		_et("Posto %d" % (i + 1), 28 * u, PERG, Vector2(x + 44 * u, y + 4 * u), 150 * u)
		_et(chi, 28 * u, col, Vector2(x + 200 * u, y + 4 * u), larg - 200 * u)
		y += 58 * u
	_bottone("Comincia la partita", Rect2(x, H - 190 * u, larg, 70 * u), _comincia_online, true)
	_bottone("Annulla", Rect2(x, H - 105 * u, larg, 56 * u), _al_menu)

func _comincia_online() -> void:
	var gg := _giocatori_cfg()
	for i in gg.size():
		if locali.has(i):
			gg[i].nome = "Ospite di casa"
		elif aperti.has(i):
			var preso := false
			for uid in remoti:
				if int(remoti[uid]) == i:
					gg[i].nome = str(nomi_remoti.get(uid, "Ospite"))
					preso = true
			if not preso:   # posto rimasto vuoto: gioca l'IA
				gg[i].ia = true
				gg[i].nome = NOMI_IA[i]
	_comincia(gg)

func _attesa() -> void:
	_greca(Rect2(0, 0, W, 28 * u))
	_et("ILIAD", 120 * u, ORO, Vector2(0, H * 0.2), W, 1, true)
	_et("Sei nella stanza %s" % rete.codice if rete.codice != "" else "Entro nella stanza...", 44 * u, PERG, Vector2(0, H * 0.45), W, 1)
	_et("La partita comincia quando chi ospita dà il via.", 30 * u, GRIGIO, Vector2(0, H * 0.45 + 70 * u), W, 1)
	_bottone("Esci", Rect2(W / 2 - 150 * u, H - 130 * u, 300 * u, 60 * u), _al_menu)

# ------------------------------------------------------------------ mosse

func _umano_qui(i: int) -> bool:
	return i >= 0 and locali.has(i) and not s.g[i].ia

func _fai(m: Dictionary) -> void:
	if ospite:
		if inviata == int(s.n):
			return
		inviata = int(s.n)
		rete.azione("a", {"n": s.n, "id": s.get("id", 0), "m": m})
		sel = {}
		ridisegna()
		return
	var vecchie := pos_gruppi.duplicate()
	var vecchi_g := pos_giocatori.duplicate()
	if not Motore.applica(s, Motore.normalizza(m)):
		return
	sel = {}
	segnati = []
	_dopo_mossa(true)
	_anima(vecchie, vecchi_g)

func _novita() -> void:
	if int(s.assedio) != assedio_visto and s.fase == "assedio":
		assedio_visto = int(s.assedio)
		var t := "Assedio %d" % s.assedio
		if s.spareggio.size() > 0:
			t = "Spareggio finale: assedio della Gorgone"
		elif Motore.gorgone(s):
			t += ": Gorgone. Vince chi, all'inizio del suo turno, ha l'armata più forte"
		elif int(s.np) > 2:
			t += ": Thanatos. Chi passa prende un eroe; l'armata più debole perde %s" % ("1 punto" if s.oracolo == "thanatos1" else "2 punti")
		_mostra_avviso(t, 6.0)

func _dopo_mossa(pausa: bool) -> void:
	attesa_ia = [1.0, 1.0, 1.0][int(cfg.livello)] if pausa else 1.2
	if s.ult.get("a", "") == "attacca":
		attesa_ia = 1.7
	_novita()
	if s.fase == "fine":
		rete.salva(CHIAVE, "")
		rete.salva_remoto("")
		salvato = ""
		if not visto_fine:
			visto_fine = true
			finestra = "fine"
	else:
		var copia := s.duplicate(true)
		while copia.diario.size() > 30:
			copia.diario.pop_front()
		var j := JSON.stringify({"s": copia, "locali": locali, "remoti": remoti, "livello": cfg.livello, "codice": rete.codice})
		rete.salva(CHIAVE, j)
		if s.fase != "assedio" or int(s.n) % 6 == 0:
			rete.salva_remoto(j)
	_pubblica()
	ridisegna()

func _aggiorna_fuoco() -> void:
	var a := Motore.attore(s)
	var nuovo := fuoco
	if ospite:
		nuovo = mio_posto
	elif _umano_qui(a):
		nuovo = a
	elif locali.is_empty():
		nuovo = -1
	elif not locali.has(fuoco):
		nuovo = locali[0]
	if nuovo != fuoco:
		if not ospite and locali.size() > 1 and nuovo >= 0:
			coperto = true
		fuoco = nuovo

# ------------------------------------------------------------------ il tavolo

func _gioco() -> void:
	if s.is_empty():
		return
	_aggiorna_fuoco()
	pos_gruppi = {}
	pos_giocatori = {}
	var np: int = s.np
	var att := Motore.attore(s)
	var tocca_a_me: bool = fuoco >= 0 and att == fuoco and (ospite or _umano_qui(att)) and not coperto
	var legali: Array = Motore.mosse(s) if tocca_a_me else []
	var hb := 62 * u
	_barra(hb, att, tocca_a_me)
	var m := 8 * u
	if vista3d:
		_gioco3d(hb, m, legali, tocca_a_me, att)
	elif fuoco < 0:
		# tavolo da spettatore (TV): tutti i giocatori su due file, il centro in mezzo
		var sopra_n := int(ceil(np / 2.0))
		var sotto_n := np - sopra_n
		var hc := H * 0.2
		var hp := (H - hb - hc - 4 * m) / 2
		for k in sopra_n:
			var lw := (W - m * (sopra_n + 1)) / sopra_n
			_giocatore(k, Rect2(m + k * (lw + m), hb + m, lw, hp), false, [], att)
		_centro(Rect2(m, hb + hp + 2 * m, W - 2 * m, hc), legali, tocca_a_me)
		for k in sotto_n:
			var lw := (W - m * (sotto_n + 1)) / sotto_n
			_giocatore(np - 1 - k, Rect2(m + k * (lw + m), hb + hp + hc + 3 * m, lw, hp), false, [], att)
	else:
		var altri := []
		for k in range(1, np):
			altri.append((fuoco + k) % np)
		var ha := H * 0.27
		var hc := H * 0.175
		var hm := H * 0.255
		var lw := (W - m * (altri.size() + 1)) / altri.size()
		for k in altri.size():
			_giocatore(altri[k], Rect2(m + k * (lw + m), hb + m, lw, ha), false, legali, att)
		_centro(Rect2(m, hb + ha + 2 * m, W - 2 * m, hc), legali, tocca_a_me)
		var ym := hb + ha + hc + 3 * m
		_giocatore(fuoco, Rect2(m, ym, W - 2 * m, H - ym - hm - m), true, legali, att)
		_mano(Rect2(m, H - hm, W - 2 * m, hm - m), legali, tocca_a_me)
	if avviso != "":
		var la := minf(W * 0.8, 1500 * u)
		var p := _pannello(Rect2((W - la) / 2, H * 0.33, la, 84 * u), Color(0.05, 0.03, 0.02, 0.93), ORO, 3, sopra)
		_et(avviso, 32 * u, PERG, Vector2((W - la) / 2 + 16 * u, H * 0.33 + 20 * u), la - 32 * u, 1, false, sopra)
	if coperto:
		var p := _pannello(Rect2(0, hb, W, H - hb), Color(0.05, 0.03, 0.02, 0.97), TERRA, 0, sopra)
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		_et("Tocca a %s" % s.g[fuoco].nome, 90 * u, ORO, Vector2(0, H * 0.3), W, 1, true, sopra)
		_et("Passa lo schermo: gli altri non devono vedere le carte.", 32 * u, PERG, Vector2(0, H * 0.3 + 130 * u), W, 1, false, sopra)
		_bottone("Mostra le mie carte", Rect2(W / 2 - 220 * u, H * 0.6, 440 * u, 76 * u), func(): coperto = false; ridisegna(), true, sopra)

func _cambia_vista() -> void:
	vista3d = not vista3d
	rete.salva("iliad_vista", "3d" if vista3d else "carte")
	sel = {}
	ridisegna()

## Il tavolo con le miniature: campo 3D, striscia con oracolo e premi in alto, mano in basso.
func _gioco3d(hb: float, m: float, legali: Array, tocca_a_me: bool, att: int) -> void:
	var hm := H * 0.215 if fuoco >= 0 else 0.0
	var hc := H * 0.135
	t3d.u = u
	t3d.position = Vector2(0, hb + hc + m)
	t3d.size = Vector2(W, H - hb - hc - m - hm)
	_centro(Rect2(m, hb + m * 0.5, W - 2 * m, hc), legali, tocca_a_me)
	var righe := []
	for i in int(s.np):
		var g: Dictionary = s.g[i]
		var t := "%s   %d PV" % [g.nome, Motore.punti(s, i)]
		if s.squadre:
			t = "[%s] " % "ABC"[Motore.squadra(s, i)] + t
		if g.passato and s.fase == "assedio":
			t += "   ha passato"
		t += "\narmata %d   %d carte" % [Motore.forza(s, i), g.mano.size()]
		var segn := []
		for coppia in [["Agamennone", s.agamennone], ["Atena", s.atena], ["Poseidone", s.poseidone]]:
			if int(coppia[1]) == i:
				segn.append(coppia[0])
		if segn.size() > 0:
			t += "\n" + ", ".join(segn)
		righe.append(t)
	# che cosa si può toccare sul campo
	var cl := {}
	for i in int(s.np):
		for q in s.g[i].tavolo:
			var id: int = q.id
			if i == fuoco and tocca_a_me:
				if sel.get("tipo") == "mano":
					for mm in legali:
						if mm.a == "gioca" and mm.c == sel.c and int(mm.su) == id:
							cl[str(id)] = {"stato": Carta.ATTIVA, "azione": func(_c): _fai({"a": "gioca", "c": sel.c, "su": id})}
				elif sel.get("tipo") == "tavolo" and int(sel.id) == id:
					cl[str(id)] = {"stato": Carta.SCELTA, "azione": func(_c): sel = {}; ridisegna()}
				else:
					for mm in legali:
						if mm.a == "attacca" and int(mm.da) == id:
							cl[str(id)] = {"stato": Carta.ATTIVA, "azione": func(_c): sel = {"tipo": "tavolo", "id": id}; ridisegna()}
							break
			elif i != fuoco and tocca_a_me and not sel.is_empty():
				var da := -1 if sel.get("tipo") == "mano" else int(sel.get("id", -99))
				if sel.get("tipo") == "mano" and sel.c != "ca":
					da = -99
				for mm in legali:
					if mm.a == "attacca" and int(mm.da) == da and int(mm.b) == i and int(mm.su) == id:
						var alto: bool = mm.alto
						cl[str(id) + (":alto" if alto else "")] = {"stato": Carta.BERSAGLIO, "azione": func(_c): _fai({"a": "attacca", "da": da, "b": i, "su": id, "alto": alto})}
	t3d.aggiorna(s, fuoco, cl, righe)
	if fuoco >= 0:
		_mano(Rect2(m, H - hm, W - 2 * m, hm - m), legali, tocca_a_me)

func _barra(hb: float, att: int, tocca_a_me: bool) -> void:
	_pannello(Rect2(0, 0, W, hb), Color(0.05, 0.03, 0.02, 0.9), Color(0, 0, 0, 0), 0)
	_greca(Rect2(0, hb - 10 * u, W, 10 * u))
	_et("ILIAD", 44 * u, ORO, Vector2(14 * u, 0), 160 * u, 0, true)
	var tipo := "in due"
	if s.spareggio.size() > 0:
		tipo = "spareggio"
	elif Motore.gorgone(s):
		tipo = "Gorgone"
	elif int(s.np) > 2:
		tipo = "Thanatos -%s" % str(s.oracolo).right(1)
	_et("Assedio %d  %s" % [s.assedio, tipo], 28 * u, PERG, Vector2(180 * u, 9 * u), 330 * u)
	var bl := 150 * u
	var xb := W - 3 * (bl + 8 * u)
	var lv3 := 190 * u
	_bottone("Vista carte" if vista3d else "Vista 3D", Rect2(xb - lv3 - 8 * u, 5 * u, lv3, hb - 20 * u), _cambia_vista, vista3d, null, 24 * u)
	_bottone("Regole", Rect2(xb, 5 * u, bl, hb - 20 * u), func(): finestra = "regole"; pagina = 0; ridisegna(), false, null, 24 * u)
	_bottone("Diario", Rect2(xb + bl + 8 * u, 5 * u, bl, hb - 20 * u), func(): finestra = "diario"; ridisegna(), false, null, 24 * u)
	_bottone("Menu", Rect2(xb + 2 * (bl + 8 * u), 5 * u, bl, hb - 20 * u), _al_menu, false, null, 24 * u)
	var t := ""
	var col := PERG
	if s.fase == "fine":
		t = "La guerra è finita."
	elif att >= 0:
		var chi: String = s.g[att].nome
		if tocca_a_me:
			col = ORO
			t = "Tocca a te."
		else:
			match s.fase:
				"assedio":
					t = "Tocca a %s." % chi
				"premi":
					t = "%s sceglie la sua carta Vittoria." % chi
				"scarto":
					t = "%s scarta le carte in più." % chi
			if not ospite and not s.g[att].ia and not locali.has(att):
				t += " (gioca da un altro schermo)"
	var con_ia: bool = not ospite and att >= 0 and not s.g[att].ia and not locali.has(att) and s.fase != "fine"
	_et(t, 28 * u, col, Vector2(500 * u, 9 * u), xb - 516 * u - lv3 - (258 * u if con_ia else 0.0))
	if not ospite and att >= 0 and not s.g[att].ia and not locali.has(att) and s.fase != "fine":
		_bottone("Fai giocare l'IA", Rect2(xb - 250 * u - lv3 - 8 * u, 5 * u, 240 * u, hb - 20 * u), func(): _fai(IA.scegli(s, int(cfg.livello), rng)), false, null, 22 * u)

## Il suggerimento su che cosa fare, scritto sopra la mano.
func _suggerimento(att: int) -> String:
	match s.fase:
		"assedio":
			if sel.is_empty():
				return "Tocca una carta della mano per schierarla, una tua carta sul tavolo per attaccare, oppure passa."
			if sel.get("tipo") == "mano":
				if sel.c == "ca":
					return "Tocca di nuovo il Carro per schierarlo, oppure una carta nemica con il bordo rosso per attaccare dalla mano."
				return "Tocca di nuovo la carta per schierarla da sola, oppure tocca dove metterla (bordo dorato)."
			if sel.get("tipo") == "tavolo":
				return "Tocca la carta nemica da eliminare (bordo rosso)."
			if sel.get("tipo") == "passa":
				return "Tocca ancora per confermare: passi il turno." if int(s.np) == 2 else "Tocca ancora per confermare: passi e non giochi più in questo assedio."
		"premi":
			return "Tocca la carta Vittoria che vuoi prendere."
		"scarto":
			return "Hai troppe carte: tocca quelle da scartare (%d), poi conferma." % Motore.da_scartare(s, att)
	return ""

## Disegna le carte sul tavolo di un giocatore dentro il rettangolo.
func _gruppi(i: int, r: Rect2, legali: Array, mio: bool) -> void:
	var tav: Array = s.g[i].tavolo
	var elem := []
	if int(s.g[i].eroe) > 0:
		elem.append({"eroe": int(s.g[i].eroe)})
	for q in tav:
		elem.append(q)
	if elem.is_empty():
		return
	var prof := 1.0
	for q in elem:
		if q.has("k") and q.c.size() > 0:
			if q.k == "fa":
				prof = maxf(prof, 1.0 + 0.2 * (q.c.size() - 1))
			else:
				prof = maxf(prof, 1.0 + 0.2 * (q.c.size() - 1) if q.c.size() > 1 else 1.0)
	var hc := minf(r.size.y / prof, r.size.x / elem.size() / 0.5)
	hc = minf(hc, H * 0.3)
	# se le carte non ci stanno una accanto all'altra si rimpiccioliscono un po' prima di sovrapporsi
	hc = minf(hc, maxf(hc * 0.66, (r.size.x / elem.size() - 10 * u) / 0.713))
	var wc := hc * 0.713
	var passo := wc + 8 * u
	var larghi := 0.0
	for q in elem:
		larghi += passo + (wc * 0.28 if q.has("k") and (q.k == "el" or q.k == "cv") and q.c.size() > 0 else 0.0)
	var stretta := minf(1.0, (r.size.x - wc * 1.3) / maxf(larghi - passo, 1.0))
	var x := r.position.x + maxf(0.0, (r.size.x - larghi * stretta) / 2)
	var y := r.position.y
	for q in elem:
		if q.has("eroe"):
			_carta("eroe%d" % q.eroe, Rect2(x, y, wc, hc))
			x += passo * stretta
			continue
		var id: int = q.id
		pos_gruppi[id] = Rect2(x, y, wc, hc)
		# che cosa si può fare con questo gruppo
		var st := Carta.NORMALE
		var dati := {"g": i, "id": id}
		var az := Callable()
		if mio:
			if sel.get("tipo") == "mano":
				for mm in legali:
					if mm.a == "gioca" and mm.c == sel.c and int(mm.su) == id:
						st = Carta.ATTIVA
						az = func(_c): _fai({"a": "gioca", "c": sel.c, "su": id})
			elif sel.get("tipo") == "tavolo" and int(sel.id) == id:
				st = Carta.SCELTA
				az = func(_c): sel = {}; ridisegna()
			elif sel.is_empty() or sel.get("tipo") == "tavolo" or sel.get("tipo") == "passa":
				for mm in legali:
					if mm.a == "attacca" and int(mm.da) == id:
						st = Carta.ATTIVA
						az = func(_c): sel = {"tipo": "tavolo", "id": id}; ridisegna()
						break
		var bers_basso := false
		var bers_alto := false
		if not mio and not sel.is_empty():
			var da := -1 if sel.get("tipo") == "mano" else int(sel.get("id", -99))
			if sel.get("tipo") == "mano" and sel.c != "ca":
				da = -99
			for mm in legali:
				if mm.a == "attacca" and int(mm.da) == da and int(mm.b) == i and int(mm.su) == id:
					if mm.alto:
						bers_alto = true
					else:
						bers_basso = true
		var colpisci := func(alto: bool): _fai({"a": "attacca", "da": -1 if sel.get("tipo") == "mano" else int(sel.id), "b": i, "su": id, "alto": alto})
		match q.k:
			"fa":
				for k in q.c.size():
					var rr := Rect2(x, y + k * hc * 0.2, wc, hc)
					var ultimo: bool = k == q.c.size() - 1
					if ultimo and bers_basso:
						_carta(q.c[k], rr, Carta.BERSAGLIO, dati, func(_c): colpisci.call(false))
					elif k == 0 and bers_alto:
						_carta(q.c[k], rr, Carta.BERSAGLIO, dati, func(_c): colpisci.call(true))
					elif ultimo and st != Carta.NORMALE:
						_carta(q.c[k], rr, st, dati, az)
					else:
						_carta(q.c[k], rr)
				if q.c.size() > 1:
					_valore(Rect2(x, y + (q.c.size() - 1) * hc * 0.2 + hc * 0.36, wc, hc * 0.24), str(Motore.forza_gruppo(q)))
				x += passo * stretta
			"el", "cv":
				_carta(q.k, Rect2(x, y, wc, hc), Carta.BERSAGLIO if bers_basso else st, dati, (func(_c): colpisci.call(false)) if bers_basso else az)
				for k in q.c.size():
					var nome: String = q.c[k]
					if q.k == "cv" and not (i == fuoco and not coperto):
						nome = "dorso_esercito"
					_carta(nome, Rect2(x + wc * 0.5, y + hc * 0.24 + k * hc * 0.2, wc * 0.76, hc * 0.76))
				x += (passo + (wc * 0.28 if q.c.size() > 0 else 0.0)) * stretta
			_:
				_carta(q.k, Rect2(x, y, wc, hc), Carta.BERSAGLIO if bers_basso else st, dati, (func(_c): colpisci.call(false)) if bers_basso else az)
				x += passo * stretta

func _valore(r: Rect2, t: String) -> void:
	var l := minf(r.size.x * 0.7, r.size.y * 2.2)
	var p := _pannello(Rect2(r.position.x + (r.size.x - l) / 2, r.position.y, l, r.size.y), Color(0.05, 0.03, 0.02, 0.85), ORO, 2)
	_et(t, r.size.y * 0.78, ORO, Vector2(r.position.x + (r.size.x - l) / 2, r.position.y - r.size.y * 0.03), l, 1)

func _giocatore(i: int, r: Rect2, mio: bool, legali: Array, att: int) -> void:
	var g: Dictionary = s.g[i]
	var di_turno: bool = att == i and s.fase != "fine"
	var bordo: Color = ORO if di_turno else Color(COLORI[i].r, COLORI[i].g, COLORI[i].b, 0.75)
	_pannello(r, Color(0.07, 0.045, 0.03, 0.78 if not g.passato else 0.9), bordo, 4 if di_turno else 2)
	pos_giocatori[i] = r
	var x := r.position.x + 10 * u
	var y := r.position.y + 4 * u
	var larg := r.size.x - 20 * u
	var h1 := 40 * u
	# prima riga: nome, punti, armata
	var pall := ColorRect.new()
	pall.color = COLORI[i]
	pall.position = Vector2(x, y + 9 * u)
	pall.size = Vector2(22 * u, 22 * u)
	pall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strato.add_child(pall)
	var nome: String = g.nome
	if s.squadre:
		nome += " [%s]" % "ABC"[Motore.squadra(s, i)]
	var stretto := larg < 700 * u
	var pv := "%d PV" % Motore.punti(s, i)
	if s.squadre:
		pv = "%d PV (sq. %d)" % [Motore.punti(s, i), Motore.punti_squadra(s, i)]
	var fr := [0.42, 0.22, 0.36] if stretto else [0.2, 0.14, 0.2]
	if s.squadre and stretto:
		fr = [0.34, 0.36, 0.30]
	var dn := clampf((larg * fr[0] - 34 * u) / (nome.length() * 0.66), 15 * u, 27 * u)
	var dp := clampf(larg * fr[1] / (pv.length() * 0.6), 15 * u, 27 * u)
	_et(nome, dn, PERG, Vector2(x + 30 * u, y + 2 * u + (27 * u - dn) * 0.6), larg * fr[0] - 30 * u, 0, true)
	_et(pv, dp, ORO, Vector2(x + larg * fr[0], y + 2 * u + (27 * u - dp) * 0.6), larg * fr[1] - 4 * u, 0)
	var arm := "Armata %d" % Motore.forza(s, i)
	if g.fuori:
		arm = "fuori"
	var da := clampf(larg * fr[2] / (arm.length() * 0.6), 15 * u, 26 * u)
	_et(arm, da, PERG if not g.passato else GRIGIO, Vector2(x + larg * (fr[0] + fr[1]), y + 3 * u + (26 * u - da) * 0.6), larg * fr[2], 0)
	# seconda riga (o seguito della prima): carte in mano, segnalini, carte Vittoria
	var x2 := x
	var y2 := y + h1
	var lim := x + larg
	if not stretto:
		x2 = x + larg * 0.56
		y2 = y
	var hs := 38 * u
	_carta("dorso_esercito", Rect2(x2, y2 + 1 * u, hs * 0.713, hs))
	_et("x%d" % g.mano.size(), 26 * u, PERG, Vector2(x2 + hs * 0.713 + 5 * u, y2 + 2 * u), 54 * u)
	x2 += hs * 0.713 + 62 * u
	for coppia in [["agamennone", s.agamennone], ["atena", s.atena], ["poseidone", s.poseidone]]:
		if int(coppia[1]) == i:
			_img(coppia[0], Rect2(x2, y2 - 2 * u, hs * 0.8, hs * 1.08))
			x2 += hs * 0.8 + 4 * u
	var vitt: Array = g.vittorie
	var resto: float = lim - x2 - g.thanatos.size() * (hs * 0.713 + 3 * u)
	var lv := hs * 1.42
	var passo_v := minf(lv + 3 * u, resto / maxf(vitt.size(), 1.0))
	for c in vitt:
		_carta(c, Rect2(x2, y2 + 1 * u, lv, hs))
		x2 += passo_v
	if vitt.size() > 0:
		x2 += lv - passo_v + 4 * u
	for v in g.thanatos:
		_carta("thanatos%d" % int(v), Rect2(x2, y2 + 1 * u, hs * 0.713, hs))
		x2 += hs * 0.713 + 3 * u
	var testa := (h1 + hs + 12 * u) if stretto else (h1 + 8 * u)
	_gruppi(i, Rect2(r.position.x + 8 * u, r.position.y + testa, r.size.x - 16 * u, r.size.y - testa - 8 * u), legali, mio)
	if g.passato and not g.fuori and s.fase == "assedio":
		var lp := 150 * u
		_pannello(Rect2(lim - lp, r.position.y + r.size.y - 44 * u, lp, 34 * u), Color(0.35, 0.1, 0.05, 0.9), ROSSO, 2)
		_et("ha passato", 22 * u, PERG, Vector2(lim - lp, r.position.y + r.size.y - 42 * u), lp, 1)

func _centro(r: Rect2, legali: Array, tocca_a_me: bool) -> void:
	_pannello(r, Color(0.05, 0.03, 0.02, 0.6), Color(0.88, 0.63, 0.29, 0.5), 2)
	var hc := r.size.y - 16 * u
	var wc := hc * 0.713
	var x := r.position.x + 12 * u
	var y := r.position.y + 8 * u
	# oracolo e mazzi
	if str(s.oracolo) != "":
		_carta(str(s.oracolo), Rect2(x, y, wc, hc))
		x += wc + 10 * u
	if int(s.np) > 2:
		_carta("dorso_oracolo", Rect2(x, y, wc * 0.5, hc * 0.5))
		_et("x%d" % s.oracoli.size(), 22 * u, PERG, Vector2(x + wc * 0.5 + 4 * u, y + hc * 0.12), 50 * u)
	_carta("dorso_esercito", Rect2(x, y + hc * 0.5, wc * 0.5, hc * 0.5))
	_et("x%d" % s.mazzo.size(), 22 * u, PERG, Vector2(x + wc * 0.5 + 4 * u, y + hc * 0.62), 50 * u)
	x += wc * 0.5 + 62 * u
	# carte Vittoria in palio
	var scelgo: bool = tocca_a_me and s.fase == "premi"
	var hv := minf(hc - 30 * u, 150 * u)
	var n_premi: int = s.premi.size()
	hv = minf(hv, (r.size.x * 0.36 - (n_premi - 1) * 8 * u) / maxf(n_premi, 1) / 1.42)
	var lv := hv * 1.42
	_et("In palio", 24 * u, ORO, Vector2(x, y - 4 * u), 200 * u, 0, true)
	var spazio_premi := maxf(lv, minf(n_premi * (lv + 8 * u), r.size.x * 0.34))
	var passo := minf(lv + 8 * u, (spazio_premi - lv) / maxf(n_premi - 1, 1))
	for k in n_premi:
		var rr := Rect2(x + k * passo, y + 28 * u, lv, hv)
		if scelgo:
			_carta(s.premi[k], rr, Carta.ATTIVA, {}, func(_c): _fai({"a": "premio", "i": k}))
		else:
			_carta(s.premi[k], rr)
	if n_premi == 0:
		_et("nessuna carta", 22 * u, GRIGIO, Vector2(x, y + 50 * u), 200 * u)
	var fine_premi := x + (n_premi - 1) * passo + lv if n_premi > 0 else x + 200 * u
	_carta("dorso_vittoria", Rect2(fine_premi + 8 * u, y + 28 * u, hv * 0.5 * 0.713, hv * 0.5))
	_et("x%d" % s.vittoria.size(), 22 * u, PERG, Vector2(fine_premi + 8 * u, y + 28 * u + hv * 0.52), 60 * u)
	x = fine_premi + 80 * u
	# eroi: in un assedio di Thanatos, toccare l'eroe più forte vuol dire passare
	var puo_passare := false
	for mm in legali:
		if mm.a == "passa":
			puo_passare = true
	var thanatos: bool = int(s.np) > 2 and not Motore.gorgone(s)
	if s.eroi.size() > 0:
		_et("Eroi per chi passa", 24 * u, ORO, Vector2(x, y - 4 * u), 300 * u, 0, true)
		var he := hc - 30 * u
		var we := he * 0.713
		var eroi: Array = s.eroi.duplicate()
		eroi.sort()
		eroi.reverse()
		var pe := minf(we + 6 * u, (r.size.x * 0.27) / eroi.size())
		for k in eroi.size():
			var rr := Rect2(x + k * pe, y + 28 * u, we, he)
			if k == 0 and puo_passare and thanatos:
				var scelto: bool = sel.get("tipo") == "passa"
				_carta("eroe%d" % eroi[k], rr, Carta.SCELTA if scelto else Carta.ATTIVA, {}, func(_c): _tocca_passa())
			else:
				_carta("eroe%d" % eroi[k], rr)
		x += maxf((eroi.size() - 1) * pe + we, 300 * u) + 16 * u
	if puo_passare and (not thanatos or s.eroi.is_empty()):
		var scelto: bool = sel.get("tipo") == "passa"
		var testo := "Passa" if int(s.np) == 2 else ("Abbandona l'assedio" if Motore.gorgone(s) else "Passa")
		_bottone("Conferma: " + testo.to_lower() if scelto else testo, Rect2(x, y + hc * 0.3, 300 * u, 64 * u), _tocca_passa, scelto)
		x += 316 * u
	# ultime righe del diario
	var ld := r.position.x + r.size.x - x - 12 * u
	if ld > 260 * u:
		var righe := int(hc / (25 * u))
		var da := maxi(0, s.diario.size() - righe)
		for k in range(da, s.diario.size()):
			var ultima: bool = k == s.diario.size() - 1
			_et(str(s.diario[k]), 21 * u, PERG if ultima else GRIGIO, Vector2(x, y + (k - da) * 25 * u - 2 * u), ld)

func _tocca_passa() -> void:
	if sel.get("tipo") == "passa":
		_fai({"a": "passa"})
	else:
		sel = {"tipo": "passa"}
		ridisegna()

func _mano(r: Rect2, legali: Array, tocca_a_me: bool) -> void:
	var mano: Array = s.g[fuoco].mano
	var scarto: bool = tocca_a_me and s.fase == "scarto"
	var lb := 300 * u if scarto else 0.0
	var hs := 34 * u
	if tocca_a_me:
		_et(_suggerimento(fuoco), 25 * u, ORO, Vector2(r.position.x, r.position.y - 2 * u), r.size.x, 1)
	elif s.fase != "fine" and Motore.attore(s) >= 0:
		_et("Aspetta il tuo turno: tocca a %s." % s.g[Motore.attore(s)].nome, 25 * u, GRIGIO, Vector2(r.position.x, r.position.y - 2 * u), r.size.x, 1)
	r = Rect2(r.position.x, r.position.y + hs, r.size.x, r.size.y - hs)
	var hc := r.size.y - 6 * u
	var wc := hc * 0.713
	var n := mano.size()
	if n == 0:
		_et("Non hai più carte in mano.", 28 * u, GRIGIO, Vector2(r.position.x, r.position.y + hc * 0.4), r.size.x, 1)
	var spazio := r.size.x - lb - 8 * u
	var passo := minf(wc + 10 * u, (spazio - wc) / maxf(n - 1, 1))
	var x0 := r.position.x + maxf(0.0, (spazio - (passo * (n - 1) + wc)) / 2)
	var giocabili := {}
	for mm in legali:
		if mm.a == "gioca":
			giocabili[mm.c] = true
		elif mm.a == "attacca" and int(mm.da) < 0:
			giocabili["ca"] = true
	var scelta_fatta := false
	for k in n:
		var c: String = mano[k]
		var rr := Rect2(x0 + k * passo, r.position.y + 4 * u, wc, hc)
		if coperto:
			_carta("dorso_esercito", rr)
		elif scarto:
			var segn := segnati.has(k)
			_carta(c, rr, Carta.SEGNATA if segn else Carta.ATTIVA, {}, func(_c): _segna(k))
		elif sel.get("tipo") == "mano" and sel.c == c and not scelta_fatta:
			scelta_fatta = true
			rr.position.y -= 8 * u
			_carta(c, rr, Carta.SCELTA, {}, func(_c): _fai({"a": "gioca", "c": c, "su": 0}))
		elif giocabili.has(c):
			_carta(c, rr, Carta.ATTIVA, {}, func(_c): sel = {"tipo": "mano", "c": c}; ridisegna())
		else:
			_carta(c, rr, Carta.SPENTA if tocca_a_me and s.fase == "assedio" else Carta.NORMALE)
	if scarto:
		var serve := Motore.da_scartare(s, fuoco)
		var b := _bottone("Scarta 1 carta" if serve == 1 else "Scarta %d carte" % serve, Rect2(r.position.x + r.size.x - lb + 10 * u, r.position.y + hc * 0.35, lb - 20 * u, 70 * u), _conferma_scarto, segnati.size() == serve)
		b.disabled = segnati.size() != serve

func _segna(k: int) -> void:
	if segnati.has(k):
		segnati.erase(k)
	elif segnati.size() < Motore.da_scartare(s, fuoco):
		segnati.append(k)
	ridisegna()

func _conferma_scarto() -> void:
	var carte := []
	for k in segnati:
		carte.append(s.g[fuoco].mano[k])
	_fai({"a": "scarta", "c": carte})

# ------------------------------------------------------------------ animazioni

func _anima(vecchie: Dictionary, vecchi_g: Dictionary) -> void:
	if s.is_empty() or not s.has("ult") or s.ult.is_empty():
		return
	var e: Dictionary = s.ult
	match e.get("a", ""):
		"gioca":
			var id := int(e.get("id", 0))
			if pos_gruppi.has(id):
				_lampo(pos_gruppi[id], Color(1, 0.85, 0.4))
		"attacca":
			var su := int(e.get("su", 0))
			if vista3d or not vecchie.has(su):
				return
			var arrivo: Rect2 = vecchie[su]
			var partenza: Rect2 = arrivo
			if vecchie.has(int(e.get("da", -1))):
				partenza = vecchie[int(e.da)]
			elif pos_giocatori.has(int(e.g)):
				var rg: Rect2 = pos_giocatori[int(e.g)]
				partenza = Rect2(rg.position + rg.size / 2 - arrivo.size / 2, arrivo.size)
			var colpita := _carta(str(e.x), arrivo, Carta.NORMALE, {}, Callable(), sopra)
			var arma := _carta(str(e.c), partenza, Carta.NORMALE, {}, Callable(), sopra)
			var tw := create_tween()
			tw.tween_property(arma, "position", arrivo.position + Vector2(arrivo.size.x * 0.25, -arrivo.size.y * 0.1), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			tw.tween_property(colpita, "modulate", Color(1.6, 0.3, 0.2), 0.12)
			tw.parallel().tween_property(colpita, "rotation", 0.25, 0.12)
			tw.tween_interval(0.25)
			tw.tween_property(colpita, "modulate:a", 0.0, 0.45)
			tw.parallel().tween_property(arma, "modulate:a", 0.0, 0.45)
			tw.parallel().tween_property(colpita, "position:y", arrivo.position.y + arrivo.size.y * 0.4, 0.45)
			tw.tween_callback(_via.bind(colpita))
			tw.tween_callback(_via.bind(arma))
		"passa", "premio":
			if pos_giocatori.has(int(e.g)):
				var rg: Rect2 = pos_giocatori[int(e.g)]
				_lampo(Rect2(rg.position, Vector2(rg.size.x, 46 * u)), Color(1, 0.85, 0.4))

func _via(n) -> void:
	if is_instance_valid(n):
		n.queue_free()

func _lampo(r: Rect2, col: Color) -> void:
	var p := Panel.new()
	p.position = r.position - Vector2(6, 6)
	p.size = r.size + Vector2(12, 12)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := _stile(Color(col.r, col.g, col.b, 0.25), col, 5, int(12 * u))
	p.add_theme_stylebox_override("panel", sb)
	sopra.add_child(p)
	var tw := create_tween()
	tw.tween_property(p, "modulate:a", 0.0, 0.9)
	tw.tween_callback(_via.bind(p))

# ------------------------------------------------------------------ finestre

func _velo() -> void:
	var p := _pannello(Rect2(0, 0, W, H), Color(0.03, 0.02, 0.01, 0.88), Color(0, 0, 0, 0), 0, sopra)
	p.mouse_filter = Control.MOUSE_FILTER_STOP

func _finestra_regole() -> void:
	_velo()
	var lw := minf(W - 60 * u, 1500 * u)
	var x := (W - lw) / 2
	_pannello(Rect2(x, 30 * u, lw, H - 60 * u), Color(0.09, 0.055, 0.035, 0.98), ORO, 3, sopra)
	_greca(Rect2(x + 3, 33 * u, lw - 6, 22 * u), sopra)
	var pg: Array = Regole.PAGINE[pagina]
	_et(pg[0], 52 * u, ORO, Vector2(x + 40 * u, 66 * u), lw - 80 * u, 0, true, sopra)
	var dim := 27 * u
	if H / W > 0.7:
		dim = 29 * u
	_blocco(pg[1], dim, PERG, Rect2(x + 40 * u, 150 * u, lw - 80 * u, H - 320 * u), sopra)
	var yb := H - 120 * u
	var n := Regole.PAGINE.size()
	_et("pagina %d di %d" % [pagina + 1, n], 24 * u, GRIGIO, Vector2(x, yb + 14 * u), lw, 1, false, sopra)
	if pagina > 0:
		_bottone("Indietro", Rect2(x + 40 * u, yb, 220 * u, 60 * u), func(): pagina -= 1; ridisegna(), false, sopra)
	if pagina < n - 1:
		_bottone("Avanti", Rect2(x + 280 * u, yb, 220 * u, 60 * u), func(): pagina += 1; ridisegna(), true, sopra)
	_bottone("Chiudi", Rect2(x + lw - 260 * u, yb, 220 * u, 60 * u), func(): finestra = ""; ridisegna(), false, sopra)

func _finestra_diario() -> void:
	_velo()
	var lw := minf(W - 60 * u, 1500 * u)
	var x := (W - lw) / 2
	_pannello(Rect2(x, 30 * u, lw, H - 60 * u), Color(0.09, 0.055, 0.035, 0.98), ORO, 3, sopra)
	_et("Diario dell'assedio", 48 * u, ORO, Vector2(x + 40 * u, 44 * u), lw - 80 * u, 0, true, sopra)
	var hr := 29 * u
	var righe := int((H - 260 * u) / hr)
	var da := maxi(0, s.diario.size() - righe)
	for k in range(da, s.diario.size()):
		var t := str(s.diario[k])
		_et(t, 23 * u, ORO if t.begins_with("---") else PERG, Vector2(x + 40 * u, 120 * u + (k - da) * hr), lw - 80 * u, 0, false, sopra)
	_bottone("Chiudi", Rect2(x + lw - 260 * u, H - 120 * u, 220 * u, 60 * u), func(): finestra = ""; ridisegna(), true, sopra)

func _finestra_fine() -> void:
	_velo()
	var lw := minf(W - 60 * u, 1200 * u)
	var x := (W - lw) / 2
	var np: int = s.np
	var ht := 300 * u + np * 56 * u
	var y := (H - ht) / 2
	_pannello(Rect2(x, y, lw, ht), Color(0.09, 0.055, 0.035, 0.98), ORO, 3, sopra)
	_greca(Rect2(x + 3, y + 3, lw - 6, 22 * u), sopra)
	var nomi := []
	for i in s.vincitori:
		nomi.append(str(s.g[i].nome))
	var titolo := "Troia è caduta!"
	_et(titolo, 70 * u, ORO, Vector2(x, y + 36 * u), lw, 1, true, sopra)
	var chi := " e ".join(nomi)
	var mia := false
	for i in s.vincitori:
		if (ospite and i == mio_posto) or (not ospite and locali.size() == 1 and locali.has(i)):
			mia = true
	var vinto := "Hai vinto la guerra!" if mia else ("Vince %s" % chi if nomi.size() == 1 else "Vincono %s" % chi)
	_et(vinto, 40 * u, PERG, Vector2(x, y + 126 * u), lw, 1, false, sopra)
	var ordine := []
	for i in np:
		ordine.append(i)
	ordine.sort_custom(func(a, b): return Motore.punti(s, a) > Motore.punti(s, b))
	var yy := y + 196 * u
	for i in ordine:
		var col: Color = ORO if s.vincitori.has(i) else PERG
		var nm: String = s.g[i].nome
		if s.squadre:
			nm += "  (squadra %s: %d)" % ["ABC"[Motore.squadra(s, i)], Motore.punti_squadra(s, i)]
		_et(nm, 32 * u, col, Vector2(x + 80 * u, yy), lw * 0.6, 0, false, sopra)
		_et("%d punti" % Motore.punti(s, i), 32 * u, col, Vector2(x + lw * 0.62, yy), lw * 0.3, 2, false, sopra)
		yy += 56 * u
	_bottone("Guarda il tavolo", Rect2(x + 60 * u, y + ht - 84 * u, 300 * u, 60 * u), func(): finestra = ""; ridisegna(), false, sopra)
	_bottone("Torna al menu", Rect2(x + lw - 360 * u, y + ht - 84 * u, 300 * u, 60 * u), _al_menu, true, sopra)
