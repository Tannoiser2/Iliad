class_name Motore
extends RefCounted
## Regole di Iliad (Dominique Ehrhard). Lo stato della partita è un Dictionary fatto solo di numeri,
## testi, elenchi e dizionari, così si salva e si spedisce in rete come JSON.
##
## Carte Esercito: o1..o4 opliti, ar arcieri, ca carro, el elefante, ba balista, ct catapulta,
## pa palizzata, cv cavallo di Troia.
## Gruppi sul tavolo: {id, k, c}; k = "fa" falange (c = opliti dal più forte al più debole),
## "el" elefante (c = carte in groppa, al massimo 2), "cv" cavallo di Troia (c = carte nascoste),
## "ar", "ca", "ba", "ct", "pa" carte da sole.

const MAZZO := {"o4": 10, "o3": 9, "o2": 8, "o1": 7, "ar": 9, "ba": 6, "cv": 4, "ct": 6, "el": 6, "pa": 4, "ca": 6}
const VITTORIE := {"trireme1": 3, "trireme2": 4, "trireme3": 3, "citta1": 3, "citta2": 4, "citta3": 3, "elena": 1}
const ORACOLI := {"gorgone": 2, "thanatos1": 3, "thanatos2": 3}
const NOMI := {"o1": "Opliti 1", "o2": "Opliti 2", "o3": "Opliti 3", "o4": "Opliti 4", "ar": "Arcieri", "ca": "Carro", "el": "Elefante",
	"ba": "Balista", "ct": "Catapulta", "pa": "Palizzata", "cv": "Cavallo di Troia"}
const EROI := {1: "Patroclo", 2: "Menelao", 3: "Ulisse", 4: "Aiace", 5: "Achille", 6: "Nestore"}
const NOMI_VITTORIA := {"trireme": "Trireme", "citta": "Città", "elena": "Elena"}

# ------------------------------------------------------------------ utilità

static func oplita(c: String) -> bool:
	return c.begins_with("o")

static func val(c: String) -> int:
	return int(c.substr(1)) if c.begins_with("o") else (1 if c == "ar" else (3 if c == "ca" else 0))

static func val_vittoria(c: String) -> int:
	return int(c.right(1))

static func tipo_vittoria(c: String) -> String:
	return c.left(c.length() - 1) if c != "elena" else "elena"

static func nome_vittoria(c: String) -> String:
	if c == "elena":
		return "Elena (5)"
	return "%s (%d)" % [NOMI_VITTORIA[tipo_vittoria(c)], val_vittoria(c)]

static func _caso(s: Dictionary, n: int) -> int:
	# generatore proprio: la stessa partita si ripete uguale dallo stesso seme
	s.seme = (int(s.seme) * 1103515245 + 12345) & 0x7fffffff
	return int((s.seme >> 8) % maxi(n, 1))

static func _mescola(s: Dictionary, a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := _caso(s, i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

static func _scrivi(s: Dictionary, t: String) -> void:
	s.diario.append(t)
	if s.diario.size() > 80:
		s.diario.pop_front()

static func nome(s: Dictionary, i: int) -> String:
	return str(s.g[i].nome)

## I numeri letti da JSON tornano interi.
static func normalizza(v):
	if v is float:
		return int(v)
	if v is Array:
		for i in v.size():
			v[i] = normalizza(v[i])
	elif v is Dictionary:
		for k in v.keys():
			v[k] = normalizza(v[k])
	return v

# ------------------------------------------------------------------ nuova partita

## cfg: {giocatori: [{nome, ia (bool)}], squadre (bool), seme}
static func nuova(cfg: Dictionary) -> Dictionary:
	var np: int = cfg.giocatori.size()
	var squadre: bool = bool(cfg.get("squadre", false)) and (np == 4 or np == 6)
	if np == 6:
		squadre = true
	var s := {
		"n": 0, "np": np, "squadre": squadre, "seme": int(cfg.get("seme", 1)) & 0x7fffffff,
		"obiettivo": 15 if (np == 2 or squadre) else 12,
		"limite": 10 if np == 6 else 12,
		"mazzo": [], "scarti": [], "vittoria": [], "oracoli": [],
		"premi": [], "oracolo": "", "eroi": [], "g": [],
		"agamennone": -1, "atena": -1, "poseidone": -1,
		"turno": 0, "fase": "assedio", "assedio": 0, "gid": 0,
		"coda": [], "passi": 0, "ultimo_passo": -1, "dopo_gorgone": false,
		"spareggio": [], "vincitori": [], "riepilogo": {}, "diario": [], "ult": {},
	}
	for c in MAZZO:
		for i in MAZZO[c]:
			s.mazzo.append(c)
	for c in VITTORIE:
		for i in VITTORIE[c]:
			s.vittoria.append(c)
	if np > 2:
		for c in ORACOLI:
			for i in ORACOLI[c]:
				s.oracoli.append(c)
	_mescola(s, s.mazzo)
	_mescola(s, s.vittoria)
	_mescola(s, s.oracoli)
	for i in np:
		var d: Dictionary = cfg.giocatori[i]
		var g := {"nome": str(d.get("nome", "Giocatore %d" % (i + 1))), "ia": bool(d.get("ia", false)), "mano": [], "tavolo": [],
			"eroe": 0, "passato": false, "fuori": false, "vittorie": [], "thanatos": []}
		for k in s.limite:
			g.mano.append(s.mazzo.pop_back())
		g.mano.sort()
		s.g.append(g)
	s.turno = _caso(s, np)
	_scrivi(s, "Comincia la guerra di Troia: vince chi arriva a %d punti vittoria%s." % [s.obiettivo, " con la propria squadra" if squadre else ""])
	_inizia_assedio(s)
	return s

static func squadra(s: Dictionary, i: int) -> int:
	if not s.squadre:
		return i
	return i % (int(s.np) / 2)

static func alleati(s: Dictionary, a: int, b: int) -> bool:
	return a != b and s.squadre and squadra(s, a) == squadra(s, b)

# ------------------------------------------------------------------ punti e forza

static func somma_tipo(s: Dictionary, i: int, tipo: String) -> int:
	var t := 0
	for c in s.g[i].vittorie:
		if tipo_vittoria(c) == tipo:
			t += val_vittoria(c)
	return t

static func punti(s: Dictionary, i: int) -> int:
	var t := 0
	for c in s.g[i].vittorie:
		t += val_vittoria(c)
	for v in s.g[i].thanatos:
		t -= int(v)
	if int(s.agamennone) == i:
		t += 1
	if int(s.atena) == i:
		t += 2
	if int(s.poseidone) == i:
		t += 2
	return t

static func punti_squadra(s: Dictionary, i: int) -> int:
	if not s.squadre:
		return punti(s, i)
	var t := 0
	for j in s.np:
		if squadra(s, j) == squadra(s, i):
			t += punti(s, j)
	return t

static func forza_gruppo(g: Dictionary) -> int:
	match g.k:
		"fa":
			var t := 0
			for c in g.c:
				t += val(c)
			return t * g.c.size()
		"ar":
			return 1
		"ca":
			return 3
		"el":
			var t := 0
			for c in g.c:
				t += val(c) * 2
			return t
	return 0

## Forza dell'armata sul tavolo (le carte nel cavallo di Troia non contano finché non escono).
static func forza(s: Dictionary, i: int) -> int:
	var t: int = int(s.g[i].eroe)
	for g in s.g[i].tavolo:
		t += forza_gruppo(g)
	return t

static func ha(s: Dictionary, i: int, k: String) -> bool:
	for g in s.g[i].tavolo:
		if g.k == k:
			return true
	return false

static func gruppo(s: Dictionary, i: int, id: int):
	for g in s.g[i].tavolo:
		if int(g.id) == id:
			return g
	return null

static func gorgone(s: Dictionary) -> bool:
	return s.oracolo == "gorgone"

static func in_gara(s: Dictionary, i: int) -> bool:
	return not s.g[i].passato and not s.g[i].fuori

# ------------------------------------------------------------------ chi deve agire e che cosa può fare

static func attore(s: Dictionary) -> int:
	match s.fase:
		"assedio":
			return int(s.turno)
		"premi", "scarto":
			return int(s.coda[0]) if s.coda.size() > 0 else -1
	return -1

## Quante carte deve scartare chi è di turno nella fase "scarto".
static func da_scartare(s: Dictionary, i: int) -> int:
	return maxi(0, s.g[i].mano.size() - int(s.limite))

static func mosse(s: Dictionary) -> Array:
	var r := []
	var p := attore(s)
	if p < 0:
		return r
	if s.fase == "premi":
		for i in s.premi.size():
			r.append({"a": "premio", "i": i})
		return r
	if s.fase == "scarto":
		return r   # la scelta è libera: {a: "scarta", c: [...]}
	var g: Dictionary = s.g[p]
	var visti := {}
	for c in g.mano:
		if visti.has(c):
			continue
		visti[c] = true
		if c == "cv" and gorgone(s):
			continue
		r.append({"a": "gioca", "c": c, "su": 0})
		if oplita(c) or c == "ar":
			for q in g.tavolo:
				if q.k == "fa" and oplita(c) and val(q.c[q.c.size() - 1]) > val(c):
					r.append({"a": "gioca", "c": c, "su": q.id})
				elif q.k == "el" and q.c.size() < 2:
					r.append({"a": "gioca", "c": c, "su": q.id})
				elif q.k == "cv":
					r.append({"a": "gioca", "c": c, "su": q.id})
		if c == "ca":
			_bersagli(s, p, -1, "ca", false, r)
	var fatto_ar := false
	for q in g.tavolo:
		match q.k:
			"ar":
				if not fatto_ar:   # gli arcieri da soli sono tutti uguali: basta un attaccante
					fatto_ar = true
					_bersagli(s, p, q.id, "ar", false, r)
			"ca":
				_bersagli(s, p, q.id, "ca", false, r)
			"el":
				if q.c.has("ar"):
					_bersagli(s, p, q.id, "ar", true, r)
			"ba":
				_bersagli(s, p, q.id, "ba", false, r)
			"ct":
				_bersagli(s, p, q.id, "ct", false, r)
	r.append({"a": "passa"})
	return r

static func _bersagli(s: Dictionary, p: int, da: int, k: String, alto: bool, r: Array) -> void:
	for b in s.np:
		if b == p or s.g[b].fuori:
			continue
		if k == "ca" and ha(s, b, "pa"):
			continue
		for q in s.g[b].tavolo:
			var ok := false
			match k:
				"ar", "ca":
					ok = q.k == "ar" or q.k == "fa"
				"ba":
					ok = q.k == "el" or q.k == "ca"
				"ct":
					ok = q.k == "ct" or q.k == "pa" or q.k == "ba" or q.k == "cv"
			if not ok:
				continue
			r.append({"a": "attacca", "da": da, "b": b, "su": q.id, "alto": false})
			if alto and q.k == "fa" and q.c.size() > 1:
				r.append({"a": "attacca", "da": da, "b": b, "su": q.id, "alto": true})

static func _uguali(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for k in a:
		if not b.has(k) or str(a[k]) != str(b[k]):
			return false
	return true

static func legale(s: Dictionary, m: Dictionary) -> bool:
	var p := attore(s)
	if p < 0:
		return false
	if s.fase == "scarto":
		if m.get("a") != "scarta" or not (m.get("c") is Array) or m.c.size() != da_scartare(s, p):
			return false
		var mano: Array = s.g[p].mano.duplicate()
		for c in m.c:
			if not mano.has(c):
				return false
			mano.erase(c)
		return true
	for x in mosse(s):
		if _uguali(x, m):
			return true
	return false

# ------------------------------------------------------------------ eseguire una mossa

## Applica la mossa di chi deve agire e manda avanti la partita. Restituisce false se non è valida.
static func applica(s: Dictionary, m: Dictionary) -> bool:
	if not legale(s, m):
		return false
	var p := attore(s)
	s.n = int(s.n) + 1
	match m.a:
		"premio":
			_premio(s, p, int(m.i))
		"scarta":
			for c in m.c:
				s.g[p].mano.erase(c)
				s.scarti.append(c)
			_scrivi(s, "%s scarta %s per restare a %d." % [nome(s, p), "1 carta" if m.c.size() == 1 else "%d carte" % m.c.size(), s.limite])
			s.coda.pop_front()
			if s.coda.is_empty():
				_inizia_assedio(s)
		_:
			esegui(s, p, m)
			if m.a == "passa":
				s.passi = int(s.passi) + 1
				s.ultimo_passo = p
			else:
				s.passi = 0
			_prossimo(s)
	return true

## Solo l'effetto della mossa sul tavolo, senza passare il turno (lo usa anche l'IA per provare le mosse).
static func esegui(s: Dictionary, p: int, m: Dictionary) -> void:
	var g: Dictionary = s.g[p]
	s.ult = {"g": p, "a": m.a}
	match m.a:
		"gioca":
			var c: String = m.c
			g.mano.erase(c)
			s.ult["c"] = c
			if int(m.su) == 0:
				s.gid = int(s.gid) + 1
				var k: String = "fa" if oplita(c) else c
				g.tavolo.append({"id": s.gid, "k": k, "c": [c] if k == "fa" else []})
				s.ult["id"] = s.gid
				_scrivi(s, "%s schiera %s." % [g.nome, NOMI[c]])
			else:
				var q = gruppo(s, p, int(m.su))
				q.c.append(c)
				s.ult["id"] = q.id
				match q.k:
					"fa":
						_scrivi(s, "%s aggiunge %s alla falange (ora vale %d)." % [g.nome, NOMI[c], forza_gruppo(q)])
					"el":
						_scrivi(s, "%s fa salire %s sull'elefante (valore doppio)." % [g.nome, NOMI[c]])
					"cv":
						s.ult["c"] = "?"
						_scrivi(s, "%s nasconde una carta nel cavallo di Troia." % g.nome)
		"attacca":
			var b: int = int(m.b)
			var arma := ""
			if int(m.da) < 0:
				g.mano.erase("ca")
				arma = "ca"
			else:
				var q = gruppo(s, p, int(m.da))
				if q.k == "el":
					q.c.erase("ar")
					arma = "ar"
				else:
					arma = q.k
					g.tavolo.erase(q)
			s.scarti.append(arma)
			var t = gruppo(s, b, int(m.su))
			var colpita: String = t.k
			var extra := ""
			match t.k:
				"fa":
					colpita = t.c.pop_front() if bool(m.alto) else t.c.pop_back()
					if t.c.is_empty():
						s.g[b].tavolo.erase(t)
				"el", "cv":
					s.g[b].tavolo.erase(t)
					for c in t.c:   # le carte cadono e restano sul tavolo, ognuna per conto suo
						s.gid = int(s.gid) + 1
						s.g[b].tavolo.append({"id": s.gid, "k": "fa" if oplita(c) else c, "c": [c] if oplita(c) else []})
					if t.c.size() > 0:
						extra = " Le %d carte che portava restano sul tavolo, ognuna da sola." % t.c.size()
				_:
					s.g[b].tavolo.erase(t)
			s.scarti.append(colpita)
			s.ult.merge({"b": b, "c": arma, "x": colpita, "mano": int(m.da) < 0, "da": int(m.da), "su": int(m.su)})
			_scrivi(s, "%s attacca %s con %s%s: elimina %s.%s" % [g.nome, nome(s, b), NOMI[arma], " (dalla mano)" if int(m.da) < 0 else "", NOMI[colpita], extra])
		"passa":
			g.passato = true
			if gorgone(s):
				for q in g.tavolo:
					_scarta_gruppo(s, q)
				g.tavolo.clear()
				_scrivi(s, "%s abbandona l'assedio e scarta la sua armata." % g.nome)
			elif int(s.np) == 2:
				g.passato = false   # in due chi passa può tornare a giocare
				_scrivi(s, "%s passa." % g.nome)
			else:
				var e := 0
				for v in s.eroi:
					e = maxi(e, int(v))
				if e > 0:
					s.eroi.erase(e)
					g.eroe = e
					s.ult["eroe"] = e
					_scrivi(s, "%s passa e chiama %s (+%d)." % [g.nome, EROI[e], e])
				else:
					_scrivi(s, "%s passa." % g.nome)

static func _scarta_gruppo(s: Dictionary, q: Dictionary) -> void:
	if q.k != "fa":
		s.scarti.append(q.k)
	for c in q.c:
		s.scarti.append(c)

# ------------------------------------------------------------------ assedio

static func _inizia_assedio(s: Dictionary) -> void:
	s.assedio = int(s.assedio) + 1
	s.eroi = []
	var np: int = s.np
	var finale: bool = s.spareggio.size() > 0
	for i in np:
		s.g[i].tavolo = []
		s.g[i].eroe = 0
		s.g[i].passato = false
		s.g[i].fuori = finale and not s.spareggio.has(i)
	s.passi = 0
	s.ultimo_passo = -1
	if finale:
		s.oracolo = "gorgone"
		_scrivi(s, "Assedio di spareggio (Gorgone) fra chi è in testa: chi lo vince, vince la partita.")
	elif np == 2:
		s.oracolo = ""
		while s.premi.size() < 2 and s.vittoria.size() > 0:
			s.premi.append(s.vittoria.pop_back())
	else:
		s.oracolo = s.oracoli.pop_back()
		if not gorgone(s):   # con la Gorgone gli eroi non si usano
			for v in range(1, mini(np, 6) + 1):
				s.eroi.append(v)
		var quante: int = 1 if s.dopo_gorgone else {3: 1, 4: 2, 5: 3, 6: 3}[np]
		for k in quante:
			if s.vittoria.size() > 0:
				s.premi.append(s.vittoria.pop_back())
		s.dopo_gorgone = false
	if not finale:
		var tipo := "in due" if np == 2 else ("Gorgone: vince subito chi, all'inizio del proprio turno, ha l'armata più forte" if gorgone(s) else "Thanatos (-%s all'armata più debole)" % str(s.oracolo).right(1))
		_scrivi(s, "--- Assedio %d: %s." % [s.assedio, tipo])
	if int(s.agamennone) >= 0 and not s.g[int(s.agamennone)].fuori:
		s.turno = int(s.agamennone)
	while s.g[int(s.turno)].fuori:
		s.turno = (int(s.turno) + 1) % np
	s.fase = "assedio"
	s.riepilogo = {}

static func _prossimo(s: Dictionary) -> void:
	var np: int = s.np
	if np == 2 and not gorgone(s):
		if int(s.passi) >= 2:
			_fine_assedio(s)
			return
		s.turno = 1 - int(s.turno)
		return
	for k in range(1, np + 1):
		var i: int = (int(s.turno) + k) % np
		if in_gara(s, i):
			s.turno = i
			if gorgone(s):
				var meglio := true
				for j in np:
					if j != i and forza(s, j) >= forza(s, i):
						meglio = false
				if meglio:
					_vince_gorgone(s, i)
			return
	# hanno passato tutti
	if gorgone(s):
		_scrivi(s, "Tutti hanno abbandonato: nessuno vince l'assedio.")
		s.riepilogo = {"tipo": "gorgone", "forze": _forze(s), "ordine": [], "ultimo": -1}
		if s.spareggio.size() > 0:
			s.vincitori = s.spareggio.duplicate()
			s.fase = "fine"
			return
		s.dopo_gorgone = true
		_dopo_premi(s)
	else:
		_fine_assedio(s)

static func _forze(s: Dictionary) -> Array:
	var f := []
	for i in s.np:
		f.append(forza(s, i))
	return f

static func _vince_gorgone(s: Dictionary, i: int) -> void:
	_scrivi(s, "%s ha l'armata più forte all'inizio del suo turno (%d): vince l'assedio della Gorgone!" % [nome(s, i), forza(s, i)])
	s.riepilogo = {"tipo": "gorgone", "forze": _forze(s), "ordine": [i], "ultimo": -1}
	if s.spareggio.size() > 0:
		s.vincitori = [i]
		if s.squadre:
			s.vincitori = []
			for j in s.np:
				if squadra(s, j) == squadra(s, i):
					s.vincitori.append(j)
		s.fase = "fine"
		_scrivi(s, "%s vince lo spareggio e la partita!" % nome(s, i))
		return
	s.dopo_gorgone = true
	s.agamennone = i
	s.coda = [i] if s.premi.size() > 0 else []
	if s.coda.is_empty():
		_dopo_premi(s)
	else:
		s.fase = "premi"

## Le carte uscite dal cavallo di Troia si sistemano nel modo migliore: in coda alle falangi,
## sugli elefanti con posto libero o da sole.
static func _apri_cavalli(s: Dictionary, i: int) -> void:
	var g: Dictionary = s.g[i]
	var carte := []
	var resto := []
	for q in g.tavolo:
		if q.k == "cv":
			carte.append_array(q.c)
			s.scarti.append("cv")
		else:
			resto.append(q)
	if carte.is_empty() and resto.size() == g.tavolo.size():
		return
	g.tavolo = resto
	if carte.is_empty():
		return
	carte.sort()
	carte.reverse()   # dal più forte: così le falangi nuove si costruiscono in ordine
	var meglio := {"v": -1, "t": []}
	_prova_cavallo(s, g.tavolo, carte, 0, meglio, [0])
	g.tavolo = meglio.t
	var nomi := []
	for c in carte:
		nomi.append(NOMI[c])
	_scrivi(s, "Dal cavallo di Troia di %s escono: %s." % [g.nome, ", ".join(nomi)])

static func _prova_cavallo(s: Dictionary, tav: Array, carte: Array, k: int, meglio: Dictionary, conta: Array) -> void:
	if k == carte.size():
		var v := 0
		for q in tav:
			v += forza_gruppo(q)
		if v > meglio.v:
			meglio.v = v
			meglio.t = tav.duplicate(true)
		return
	conta[0] += 1
	var c: String = carte[k]
	var provati := {}
	if conta[0] < 20000:
		for q in tav:
			var ok := false
			if q.k == "fa" and oplita(c) and val(q.c[q.c.size() - 1]) > val(c):
				ok = true
			elif q.k == "el" and q.c.size() < 2:
				ok = true
			var firma := "%s%s" % [q.k, str(q.c)]
			if ok and not provati.has(firma):
				provati[firma] = true
				q.c.append(c)
				_prova_cavallo(s, tav, carte, k + 1, meglio, conta)
				q.c.pop_back()
	s.gid = int(s.gid) + 1
	tav.append({"id": s.gid, "k": "fa" if oplita(c) else c, "c": [c] if oplita(c) else []})
	_prova_cavallo(s, tav, carte, k + 1, meglio, conta)
	tav.pop_back()

static func _fine_assedio(s: Dictionary) -> void:
	var np: int = s.np
	for i in np:
		_apri_cavalli(s, i)
	var f := _forze(s)
	var ordine := []
	for i in np:
		ordine.append(i)
	var up: int = s.ultimo_passo
	ordine.sort_custom(func(a, b):
		if f[a] != f[b]:
			return f[a] > f[b]
		if int(s.g[a].eroe) != int(s.g[b].eroe):
			return int(s.g[a].eroe) > int(s.g[b].eroe)
		return a == up)
	var ultimo := -1
	var testo := []
	for i in ordine:
		testo.append("%s %d" % [nome(s, i), f[i]])
	_scrivi(s, "Fine dell'assedio. Armate: %s." % ", ".join(testo))
	if np > 2:
		var deboli := ordine.duplicate()
		deboli.sort_custom(func(a, b):
			if f[a] != f[b]:
				return f[a] < f[b]
			return int(s.g[a].eroe) < int(s.g[b].eroe))
		ultimo = deboli[0]
		var pen: int = int(str(s.oracolo).right(1))
		s.g[ultimo].thanatos.append(pen)
		_scrivi(s, "%s ha l'armata più debole e prende Thanatos (-%d)." % [nome(s, ultimo), pen])
	s.agamennone = ordine[0]
	_scrivi(s, "%s ha l'armata più forte e prende Agamennone (+1)." % nome(s, ordine[0]))
	s.coda = []
	var quanti: int = 1 if np == 2 else mini(s.premi.size(), np)
	for k in quanti:
		s.coda.append(ordine[k])
	s.riepilogo = {"tipo": "thanatos" if np > 2 else "due", "forze": f, "ordine": ordine, "ultimo": ultimo}
	if _controlla_vittoria(s):
		return
	if s.coda.is_empty() or s.premi.is_empty():
		s.coda = []
		_dopo_premi(s)
	else:
		s.fase = "premi"

static func _premio(s: Dictionary, p: int, i: int) -> void:
	var c: String = s.premi[i]
	s.premi.remove_at(i)
	s.g[p].vittorie.append(c)
	s.ult = {"g": p, "a": "premio", "c": c}
	_scrivi(s, "%s prende %s." % [nome(s, p), nome_vittoria(c)])
	_segnalino(s, p, "citta", "atena", "Atena")
	_segnalino(s, p, "trireme", "poseidone", "Poseidone")
	s.coda.pop_front()
	if _controlla_vittoria(s):
		return
	if s.coda.is_empty() or s.premi.is_empty():
		s.coda = []
		_dopo_premi(s)

static func _segnalino(s: Dictionary, p: int, tipo: String, chiave: String, chi: String) -> void:
	var mio := somma_tipo(s, p, tipo)
	var di: int = s[chiave]
	if mio > 0 and di != p and (di < 0 or mio > somma_tipo(s, di, tipo)):
		s[chiave] = p
		_scrivi(s, "%s ha più punti in %s di tutti: prende %s (+2)." % [nome(s, p), "Città" if tipo == "citta" else "Triremi", chi])

static func _controlla_vittoria(s: Dictionary) -> bool:
	var vinc := []
	var top := -99
	for i in s.np:
		var v := punti_squadra(s, i)
		if v >= int(s.obiettivo):
			top = maxi(top, v)
	if top < -50:
		return false
	for i in s.np:
		if punti_squadra(s, i) == top:
			vinc.append(i)
	s.vincitori = vinc
	s.fase = "fine"
	s.coda = []
	_scrivi(s, "%s raggiunge %d punti vittoria: la guerra è vinta!" % [_nomi(s, vinc), top])
	return true

static func _nomi(s: Dictionary, a: Array) -> String:
	var t := []
	for i in a:
		t.append(nome(s, i))
	return " e ".join(t)

static func _dopo_premi(s: Dictionary) -> void:
	var np: int = s.np
	for i in np:
		for q in s.g[i].tavolo:
			_scarta_gruppo(s, q)
		s.g[i].tavolo = []
		s.g[i].eroe = 0
	s.eroi = []
	var finita: bool = (np > 2 and s.oracoli.is_empty()) or (np == 2 and s.vittoria.is_empty())
	if finita:
		var top := -99
		for i in np:
			top = maxi(top, punti_squadra(s, i))
		var primi := []
		for i in np:
			if punti_squadra(s, i) == top:
				primi.append(i)
		var squadre_prime := {}
		for i in primi:
			squadre_prime[squadra(s, i)] = true
		if squadre_prime.size() == 1 or np == 2:
			s.vincitori = primi
			s.fase = "fine"
			_scrivi(s, "Gli oracoli sono finiti: vince %s con %d punti vittoria." % [_nomi(s, primi), top])
			return
		s.spareggio = primi
		_scrivi(s, "Gli oracoli sono finiti con un pareggio a %d punti fra %s." % [top, _nomi(s, primi)])
	# tre carte nuove a testa (solo a chi gioca lo spareggio, se è l'ultimo assedio)
	s.coda = []
	for i in np:
		if s.spareggio.size() > 0 and not s.spareggio.has(i):
			continue
		for k in 3:
			if s.mazzo.is_empty():
				s.mazzo = s.scarti
				s.scarti = []
				_mescola(s, s.mazzo)
			if s.mazzo.size() > 0:
				s.g[i].mano.append(s.mazzo.pop_back())
		s.g[i].mano.sort()
		if s.g[i].mano.size() > int(s.limite):
			s.coda.append(i)
	if s.coda.is_empty():
		_inizia_assedio(s)
	else:
		s.fase = "scarto"
