class_name IA
extends RefCounted
## Giocatore artificiale di Iliad. Prova ogni mossa su una copia dello stato e la valuta:
## quanto migliora la posizione attesa a fine assedio (premi, Agamennone, Thanatos) meno il costo
## delle carte spese, che servono anche negli assedi successivi.

const COSTO := {"o4": 1.3, "o3": 1.0, "o2": 0.8, "o1": 0.6, "ar": 0.7, "ca": 1.1, "el": 1.0, "ba": 0.5, "ct": 0.5, "pa": 0.4, "cv": 0.5}
const RUMORE := [1.1, 0.3, 0.06]   # facile, normale, difficile

static func scegli(s: Dictionary, livello := 1, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var p := Motore.attore(s)
	match s.fase:
		"premi":
			return _premio(s, p)
		"scarto":
			return _scarto(s, p)
	var rum: float = RUMORE[clampi(livello, 0, 2)]
	var mosse := Motore.mosse(s)
	var gorg := Motore.gorgone(s)
	var peso := _avarizia(s, p)
	# passare
	var t := s.duplicate(true)
	Motore.esegui(t, p, {"a": "passa"})
	var meglio := {"a": "passa"}
	var vm: float = (0.0 if gorg else _utile(t, p, 0)) + rng.randf() * rum * 0.5
	if int(s.np) == 2:
		vm = _utile(s, p, 0)
	for m in mosse:
		if m.a == "passa":
			continue
		if m.a == "attacca" and Motore.alleati(s, p, int(m.b)):
			continue
		t = s.duplicate(true)
		Motore.esegui(t, p, m)
		var costo := 0.0
		if m.a == "gioca":
			costo = COSTO[m.c] * peso
		elif int(m.da) < 0:
			costo = COSTO["ca"] * peso
		var v: float
		if gorg:
			v = _gorgone(t, p) - costo
		else:
			v = _utile(t, p, 1) - costo
			if m.a == "gioca":
				v = maxf(v, _seguito(t, p, 2, peso) - costo)
		v += rng.randf() * rum
		if v > vm + 0.02:
			vm = v
			meglio = m
	return meglio

## Quanto pesa spendere una carta: meno verso la fine e quando la mano è piena (le carte in più si scarterebbero).
static func _avarizia(s: Dictionary, p: int) -> float:
	var a := 0.55
	var top := 0
	for i in s.np:
		top = maxi(top, Motore.punti_squadra(s, i))
	if top >= int(s.obiettivo) - 4:
		a = 0.3
	if int(s.np) > 2 and s.oracoli.size() <= 1:
		a = 0.15
	if s.g[p].mano.size() > int(s.limite) - 3:
		a *= 0.6
	if s.spareggio.size() > 0:
		a = 0.0
	return a

## Il meglio che posso ottenere schierando ancora fino a "prof" carte (ricerca in profondità sulle sole mie mosse).
static func _seguito(s: Dictionary, p: int, prof: int, peso: float) -> float:
	var meglio := -99.0
	if prof <= 0:
		return meglio
	var cand := []
	for m in Motore.mosse(s):
		if m.a != "gioca":
			continue
		var t := s.duplicate(true)
		Motore.esegui(t, p, m)
		cand.append([Motore.forza(t, p) + (2 if m.c == "el" else 0), t, m])
	cand.sort_custom(func(a, b): return a[0] > b[0])
	for k in mini(cand.size(), 5):
		var t: Dictionary = cand[k][1]
		var c: float = COSTO[cand[k][2].c] * peso
		var v := maxf(_utile(t, p, 1), _seguito(t, p, prof - 1, peso)) - c
		meglio = maxf(meglio, v)
	return meglio

static func _forza_stimata(s: Dictionary, i: int, io: int) -> float:
	var f := float(Motore.forza(s, i))
	for q in s.g[i].tavolo:
		if q.k == "cv":
			if i == io:
				for c in q.c:
					f += Motore.val(c) * 1.5
			else:
				f += q.c.size() * 3.0
	return f

## Valore atteso della mia posizione in un assedio di Thanatos (o in due).
## dopo: 0 se sto passando ora, 1 se continuo (l'eroe che prenderò sarà più basso).
static func _utile(s: Dictionary, p: int, dopo: int) -> float:
	var np: int = s.np
	var premi := []
	for c in s.premi:
		premi.append(_valore_premio(s, p, c))
	premi.sort()
	premi.reverse()
	if premi.size() > 0:
		premi[0] += 1.0   # Agamennone
	else:
		premi.append(1.0)
	var io := _forza_stimata(s, p, p)
	if Motore.in_gara(s, p) and np > 2:
		var e := 0
		for v in s.eroi:
			e = maxi(e, int(v))
		io += maxi(e - dopo, 0)
	var avanti := 0.0
	var rivali := 0
	for i in np:
		if i == p or s.g[i].fuori or Motore.alleati(s, p, i):
			continue
		rivali += 1
		var f := _forza_stimata(s, i, p)
		var temp := 1.0
		if Motore.in_gara(s, i):
			temp = 1.5 + 0.7 * minf(s.g[i].mano.size(), 8)
			f += 2.0   # crescerà ancora, e prenderà un eroe
		avanti += 1.0 / (1.0 + exp(-(f - io) / temp))
	if np == 2:
		return premi[0] * (1.0 - avanti)
	# premio per il posto atteso (interpolato fra i posti interi)
	var tab := []
	for k in rivali + 1:
		tab.append(premi[k] if k < premi.size() else 0.0)
	if not Motore.gorgone(s):
		tab[rivali] -= float(str(s.oracolo).right(1)) + 0.5
	var k0 := int(floor(avanti))
	var fr := avanti - k0
	var a: float = tab[mini(k0, rivali)]
	var b: float = tab[mini(k0 + 1, rivali)]
	return a + (b - a) * fr

static func _valore_premio(s: Dictionary, p: int, c: String) -> float:
	var v := float(Motore.val_vittoria(c))
	var tipo := Motore.tipo_vittoria(c)
	for coppia in [["citta", "atena"], ["trireme", "poseidone"]]:
		if tipo == coppia[0]:
			var di: int = s[coppia[1]]
			if di != p and (di < 0 or Motore.somma_tipo(s, p, tipo) + Motore.val_vittoria(c) > Motore.somma_tipo(s, di, tipo)):
				v += 2.0 if di < 0 else 3.0
	return v

## Assedio della Gorgone: conta essere da soli in testa quando torna il proprio turno.
static func _gorgone(s: Dictionary, p: int) -> float:
	var premio := 1.0
	for c in s.premi:
		premio = maxf(premio, _valore_premio(s, p, c) + 1.0)
	if s.spareggio.size() > 0:
		premio = 20.0
	var io := Motore.forza(s, p)
	var altri := -1
	var chi := -1
	var possono := false
	for i in s.np:
		if i == p or not Motore.in_gara(s, i):
			continue
		if s.g[i].mano.size() > 0:
			possono = true
		if Motore.forza(s, i) > altri:
			altri = Motore.forza(s, i)
			chi = i
	if chi < 0:
		return premio if io > 0 else 0.0
	if io > altri:
		if not possono:
			return premio
		return premio * (0.4 + 0.08 * minf(io - altri, 6))
	if io == altri:
		return premio * 0.18
	# un altro è in testa: se è il prossimo a giocare vince subito
	var prossimo := -1
	for k in range(1, int(s.np) + 1):
		var i: int = (p + k) % int(s.np)
		if Motore.in_gara(s, i):
			prossimo = i
			break
	return premio * (0.0 if prossimo == chi else 0.06)

static func _premio(s: Dictionary, p: int) -> Dictionary:
	var meglio := 0
	var vm := -99.0
	for i in s.premi.size():
		var v := _valore_premio(s, p, s.premi[i])
		if v > vm:
			vm = v
			meglio = i
	return {"a": "premio", "i": meglio}

static func _scarto(s: Dictionary, p: int) -> Dictionary:
	var mano: Array = s.g[p].mano.duplicate()
	var n := Motore.da_scartare(s, p)
	var via := []
	for k in n:
		# tiene la varietà: scarta prima i doppioni che valgono meno
		var conta := {}
		for c in mano:
			conta[c] = int(conta.get(c, 0)) + 1
		var peggio := ""
		var vp := 99.0
		for c in conta:
			var v: float = COSTO[c] - 0.12 * (int(conta[c]) - 1)
			if c == "cv" or c == "pa":
				v -= 0.1
			if v < vp:
				vp = v
				peggio = c
		mano.erase(peggio)
		via.append(peggio)
	return {"a": "scarta", "c": via}
