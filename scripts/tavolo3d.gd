class_name Tavolo3D
extends SubViewportContainer
## Il campo di battaglia in 3D: le armate sono miniature al posto delle carte, disposte in cerchio
## attorno alle mura di Troia. Le miniature restano ferme sul campo con il loro orientamento
## (non girano verso la camera). La camera si muove con il mouse e con le dita:
## un dito o tasto sinistro ruota, due dita pizzicano per lo zoom, ruotano e spostano; rotella = zoom.

const MODELLI := {"ar": "arcieri", "ca": "carro", "el": "elefante", "ba": "balista", "ct": "catapulta", "pa": "palizzata", "cv": "cavallo"}
const EROI := {1: "patroclo", 2: "menelao", 3: "ulisse", 4: "aiace", 5: "achille", 6: "nestore"}
# Altezze in proporzione fra loro: il carro (cavalli e auriga) fa da misura, un uomo è alto 1,6
const ALTEZZE := {"opliti": 1.6, "arcieri": 1.6, "carro": 1.8, "elefante": 3.4, "balista": 2.1, "catapulta": 2.8, "palizzata": 1.8, "cavallo": 3.7}
const ALTEZZA_EROE := 2.3     # solo gli eroi sono più grandi: sono i comandanti
const DIAMETRO_TROIA := 9.5
const PASSO := 0.8            # distanza fra due opliti affiancati
const RAGGIO_ARCO := 8.0      # curvatura della palizzata davanti all'armata
const PEZZO_ARCO := 3.4       # larghezza di una palizzata
const SCALA_PALI := 0.58      # la palizzata è bassa: arriva a metà oplita
const FILA := 1.15            # distanza fra due file della falange
const COLORI := [Color("d9a441"), Color("5c9bd6"), Color("d65c4a"), Color("6fbf73"), Color("b07cd8"), Color("e58c3a")]

var vp: SubViewport
var mondo: Node3D
var cam: Camera3D
var sopra: Control              # etichette e punti da toccare, sopra la scena
var font: Font
var u := 1.0

var imbardata := 0.0
var inclinazione := 0.8
var distanza := 24.5
var centro := Vector3(0, 0.5, 2.2)
var tocchi := {}
var trascina := false

var scene := {}                 # nome -> {scena, scala, base}
var mini := {}                  # chiave -> {nodo, nome, gruppo, giocatore, pos}
var cerchi := {}                # posto -> anello colorato
var etichette := []             # [{nodo, p}]
var punti := []                 # [{nodo, p}]
var ultimo_n := -1
var ultima_partita := -1
var raggio := 6.0

func _ready() -> void:
	stretch = true
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.handle_input_locally = false
	add_child(vp)
	mondo = Node3D.new()
	vp.add_child(mondo)
	cam = Camera3D.new()
	cam.fov = 45
	mondo.add_child(cam)
	# luce morbida: niente bianchi bruciati
	var sole := DirectionalLight3D.new()
	sole.rotation_degrees = Vector3(-52, 35, 0)
	sole.light_energy = 0.75
	sole.light_color = Color(1.0, 0.95, 0.86)
	sole.shadow_enabled = true
	sole.shadow_opacity = 0.55
	sole.directional_shadow_max_distance = 40
	mondo.add_child(sole)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.12, 0.08, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.93, 0.82)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = env
	mondo.add_child(we)
	# il tavolo: un panno verde
	var terra := MeshInstance3D.new()
	var piano := BoxMesh.new()
	piano.size = Vector3(90, 0.2, 70)
	terra.mesh = piano
	var mt := StandardMaterial3D.new()
	var rumore := FastNoiseLite.new()
	rumore.frequency = 0.5
	var trama := NoiseTexture2D.new()
	trama.width = 256
	trama.height = 256
	trama.seamless = true
	trama.noise = rumore
	var sfum := Gradient.new()
	sfum.set_color(0, Color(0.045, 0.2, 0.11))
	sfum.set_color(1, Color(0.085, 0.29, 0.16))
	trama.color_ramp = sfum
	mt.albedo_texture = trama
	mt.uv1_scale = Vector3(40, 30, 1)
	mt.roughness = 1.0
	terra.material_override = mt
	terra.position.y = -0.1
	mondo.add_child(terra)
	# la città di Troia al centro, con la porta verso chi guarda
	var mura := _fai_mini("troia")
	mondo.add_child(mura)
	sopra = Control.new()
	sopra.set_anchors_preset(Control.PRESET_FULL_RECT)
	sopra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sopra)
	_camera()

# ------------------------------------------------------------------ modelli

func _dati(nome: String) -> Dictionary:
	if nome == "palizzata":   # non è un modello: si costruisce qui (vedi _fai_palizzata)
		return {"scena": null, "scala": 1.0, "base": 0.0, "alt": 1.3 * SCALA_PALI}
	if not scene.has(nome):
		var ps: PackedScene = load("res://assets/3d/%s.glb" % nome)
		var prova := ps.instantiate()
		var bb := AABB()
		var primo := true
		for n in prova.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = n.transform * n.get_aabb()
			bb = b if primo else bb.merge(b)
			primo = false
		prova.free()
		var alt: float = ALTEZZE.get(nome, ALTEZZA_EROE)   # gli eroi sono più alti dei soldati
		var sc := alt / maxf(bb.size.y, 0.01)
		if nome == "troia":
			sc = DIAMETRO_TROIA / maxf(bb.size.x, 0.01)
		scene[nome] = {"scena": ps, "scala": sc, "base": -bb.position.y * sc, "alt": bb.size.y * sc}
	return scene[nome]

func _fai_mini(nome: String, ingrandisci := 1.0) -> Node3D:
	if nome == "palizzata":
		return _fai_palizzata()
	var d := _dati(nome)
	var perno := Node3D.new()
	var m: Node3D = d.scena.instantiate()
	m.scale = Vector3.ONE * d.scala * ingrandisci
	m.position.y = d.base * ingrandisci
	perno.add_child(m)
	return perno

static func nome_modello(c: String) -> String:
	return "opliti" if c.begins_with("o") else MODELLI.get(c, "opliti")

# ------------------------------------------------------------------ camera

func _camera() -> void:
	inclinazione = clampf(inclinazione, 0.3, 1.45)
	distanza = clampf(distanza, 5.0, 55.0)
	centro.x = clampf(centro.x, -14, 14)
	centro.z = clampf(centro.z, -12, 12)
	var dir := Vector3(sin(imbardata) * cos(inclinazione), sin(inclinazione), cos(imbardata) * cos(inclinazione))
	cam.position = centro + dir * distanza
	cam.look_at(centro)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			tocchi[e.index] = e.position
		else:
			tocchi.erase(e.index)
	elif e is InputEventScreenDrag and tocchi.size() >= 2 and tocchi.has(e.index):
		var chiavi := tocchi.keys()
		var altro: int = chiavi[0] if chiavi[0] != e.index else chiavi[1]
		var prima: Vector2 = tocchi[e.index]
		var fermo: Vector2 = tocchi[altro]
		tocchi[e.index] = e.position
		var d0: float = prima.distance_to(fermo)
		var d1: float = e.position.distance_to(fermo)
		if d0 > 1 and d1 > 1:
			distanza *= d0 / d1                                            # pizzico: zoom
			imbardata -= (e.position - fermo).angle() - (prima - fermo).angle()  # torsione: rotazione
		_sposta((e.position - prima) * 0.5)                             # due dita insieme: spostamento
		_camera()
	elif e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			distanza *= 0.92
			_camera()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distanza *= 1.08
			_camera()
		elif e.button_index == MOUSE_BUTTON_LEFT or e.button_index == MOUSE_BUTTON_RIGHT or e.button_index == MOUSE_BUTTON_MIDDLE:
			trascina = e.pressed
	elif e is InputEventMouseMotion and trascina and tocchi.size() < 2:
		if e.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
			_sposta(e.relative)
		else:
			imbardata -= e.relative.x * 0.006
			inclinazione += e.relative.y * 0.005
		_camera()
	elif e is InputEventMagnifyGesture:
		distanza /= e.factor
		_camera()
	elif e is InputEventPanGesture:
		_sposta(-e.delta * 8.0)
		_camera()

func _sposta(d: Vector2) -> void:
	var k := distanza * 0.0016
	var destra := Vector3(cos(imbardata), 0, -sin(imbardata))
	var avanti := Vector3(sin(imbardata), 0, cos(imbardata))
	centro -= destra * d.x * k
	centro -= avanti * d.y * k

func _process(_d: float) -> void:
	if not visible:
		return
	for e in etichette + punti:
		var n: Control = e.nodo
		if not is_instance_valid(n):
			continue
		var p: Vector3 = e.p
		if cam.is_position_behind(p):
			n.visible = false
			continue
		n.visible = true
		n.position = cam.unproject_position(p) * (size / Vector2(vp.size)) - n.size / 2

# ------------------------------------------------------------------ dallo stato al campo

## Il posto di un giocatore: su un'ellisse più larga che profonda, come lo schermo.
func _posto(a: float) -> Vector3:
	var fx := clampf(size.x / maxf(size.y, 1.0) * 0.55, 0.95, 1.55)   # su schermi meno larghi (iPad) l'ellisse si stringe
	return Vector3(sin(a) * raggio * fx, 0, cos(a) * raggio * 0.93)

## Posizione di ogni miniatura voluta dallo stato della partita.
func _voluti(s: Dictionary, fuoco: int) -> Dictionary:
	var v := {}
	var np: int = s.np
	raggio = 9.9 if np <= 4 else 10.3
	var primo := maxi(fuoco, 0)
	for i in np:
		var k := (i - primo + np) % np
		var a := k * TAU / np
		var base := _posto(a)
		var fuori := base.normalized()
		var lato := Vector3(fuori.z, 0, -fuori.x)
		var rot := atan2(-fuori.x, -fuori.z)
		var elem := []
		if int(s.g[i].eroe) > 0:
			# l'eroe sta davanti a tutte le unità, verso Troia, come un vero comandante
			v["e%d" % i] = {"nome": EROI[int(s.g[i].eroe)], "pos": base - fuori * 2.9, "rot": rot, "g": i, "gruppo": -1, "sc": 1.0}
		# le palizzate non stanno in fila con le unità: formano un arco davanti all'armata, pali verso il nemico
		var pali := []
		for q in s.g[i].tavolo:
			if q.k == "pa":
				pali.append(q)
			else:
				elem.append(q)
		var fronte: Vector3 = base - fuori * 1.3
		var r_arco := RAGGIO_ARCO * SCALA_PALI
		for z in pali.size():
			var ang := (z - (pali.size() - 1) / 2.0) * (PEZZO_ARCO / RAGGIO_ARCO)
			var dove: Vector3 = fronte - lato * (r_arco * sin(ang)) - fuori * (r_arco * cos(ang) - r_arco)
			v["%d_b" % int(pali[z].id)] = {"nome": "palizzata", "pos": dove, "rot": rot + ang, "g": i, "gruppo": int(pali[z].id), "sc": SCALA_PALI, "k": "pa"}
		var larg := 0.0
		var larghezze := []
		for q in elem:
			var l := 1.9
			if q.has("k"):
				if q.k == "fa":
					l = Motore.val(q.c[0]) * PASSO + 0.8
				elif q.k == "ar":
					l = 1.5
				elif q.k == "el":
					l = 3.0
					for carta in q.c:
						l += 0.6 + 0.5 * maxi(Motore.val(carta) if Motore.oplita(carta) else 1, 1)
				elif q.k == "ca":
					l = 1.9
				elif q.k == "ba" or q.k == "ct" or q.k == "cv":
					l = 2.8
			larghezze.append(l)
			larg += l
		var spazio := 2.0 * raggio * 1.25 * sin(PI / maxi(np, 3)) if np > 2 else 24.0
		var stringi := minf(1.0, spazio / maxf(larg, 0.1))
		var x := -larg * stringi / 2
		for j in elem.size():
			var q: Dictionary = elem[j]
			var l: float = larghezze[j] * stringi
			var p := base + lato * (x + l / 2)
			x += l
			var id: int = q.id
			match q.k:
				"fa":
					# ogni carta è una fila con tanti opliti quanto il suo valore: la più forte davanti,
					# le altre dietro, così la falange prende la forma di un cuneo
					var forza := Motore.forza_gruppo(q)
					for c in q.c.size():
						var val: int = Motore.val(q.c[c])
						var fila: Vector3 = p + fuori * (c * FILA)
						for z in val:
							v["%d_%d_%d" % [id, c, z]] = {"nome": "opliti", "pos": fila + lato * ((z - (val - 1) / 2.0) * PASSO * stringi), "rot": rot, "g": i, "gruppo": id, "sc": 1.0,
								"ind": c, "n": q.c.size(), "forza": forza, "fila": fila, "primo": z == 0, "largo": val}
				"el", "cv":
					var larg_el := 0.0
					if q.k == "el":
						for carta in q.c:
							larg_el += 0.6 + 0.5 * maxi(Motore.val(carta) if Motore.oplita(carta) else 1, 1)
					var pe: Vector3 = p - lato * (larg_el * 0.5 * stringi)
					v["%d_b" % id] = {"nome": MODELLI[q.k], "pos": pe, "rot": rot, "g": i, "gruppo": id, "sc": 1.0, "k": q.k, "carico": q.c.size()}
					if q.k == "el":
						var xr := 1.7
						for c in q.c.size():
							var carta: String = q.c[c]
							var quanti: int = Motore.val(carta) if Motore.oplita(carta) else 1
							for z in quanti:
								v["%d_r%d_%d" % [id, c, z]] = {"nome": nome_modello(carta), "pos": pe + lato * ((xr + 0.5 * z) * stringi) + fuori * 0.3, "rot": rot, "g": i, "gruppo": id, "sc": 0.75,
									"cavaliere": true, "primo": z == 0, "val": Motore.val(carta) * 2, "centro": pe + lato * ((xr + 0.5 * (quanti - 1) / 2.0) * stringi) + fuori * 0.3}
							xr += 0.6 + 0.5 * quanti
				_:
					v["%d_b" % id] = {"nome": MODELLI[q.k], "pos": p, "rot": rot, "g": i, "gruppo": id, "sc": 1.0, "k": q.k}
	return v

## Aggiorna il campo. cliccabili: chiave ("id" oppure "id:alto") -> {stato, azione}
func aggiorna(s: Dictionary, fuoco: int, cliccabili: Dictionary, righe: Array) -> void:
	if not is_inside_tree():
		return
	var nuova: bool = int(s.get("id", 0)) != ultima_partita
	ultima_partita = int(s.get("id", 0))
	var voluti := _voluti(s, fuoco)
	var cambiato: bool = int(s.n) != ultimo_n
	ultimo_n = int(s.n)
	var ult: Dictionary = s.ult if cambiato and not nuova else {}
	var attacco: bool = ult.get("a", "") == "attacca"
	# se è stato colpito l'oplita più forte di una falange sparisce la prima fila e le altre avanzano
	if attacco and bool(ult.get("alto", false)):
		var cambi := {}
		for k in mini.keys():
			var d: Dictionary = mini[k]
			if int(d.gruppo) != int(ult.su) or int(d.giocatore) != int(ult.b):
				continue
			var pz: PackedStringArray = str(k).split("_")
			if pz.size() == 3 and not pz[1].begins_with("r"):
				cambi[k] = "via_%s" % k if int(pz[1]) == 0 else "%s_%d_%s" % [pz[0], int(pz[1]) - 1, pz[2]]
		var nuovi := {}
		for k in cambi:
			nuovi[cambi[k]] = mini[k]
			mini.erase(k)
		mini.merge(nuovi)
	# chi sparisce
	var attaccante: Node3D = null
	var colpiti := []
	for k in mini.keys():
		if voluti.has(k) and voluti[k].nome == mini[k].nome:
			continue
		var d: Dictionary = mini[k]
		mini.erase(k)
		if nuova:
			d.nodo.queue_free()
		elif attacco and int(d.gruppo) == int(ult.su) and int(d.giocatore) == int(ult.b) and (str(k).ends_with("_b") or d.nome == nome_modello(str(ult.x))):
			colpiti.append(d.nodo)
		elif attacco and int(d.gruppo) == int(ult.da) and int(d.giocatore) == int(ult.g) and attaccante == null and d.nome == nome_modello(str(ult.c)):
			attaccante = d.nodo
		else:
			_muori(d.nodo, 0.0)
	if attacco and colpiti.size() > 0:
		_scontro(ult, attaccante, colpiti)
	elif attaccante != null:
		_muori(attaccante, 0.0)
	# una carta entra nel cavallo di Troia: un soldato corre dentro e sparisce
	if ult.get("a", "") == "gioca" and str(ult.get("c", "")) == "?" and voluti.has("%d_b" % int(ult.get("id", -1))):
		_entra_nel_cavallo(voluti["%d_b" % int(ult.id)].pos)
	# chi arriva e chi si sposta
	for k in voluti:
		var w: Dictionary = voluti[k]
		if mini.has(k):
			var nodo: Node3D = mini[k].nodo
			if nodo.position.distance_to(w.pos) > 0.02 or absf(angle_difference(nodo.rotation.y, w.rot)) > 0.02:
				var tw := create_tween().set_parallel(true)
				tw.tween_property(nodo, "position", w.pos, 0.45).set_trans(Tween.TRANS_SINE)
				tw.tween_property(nodo, "rotation:y", nodo.rotation.y + angle_difference(nodo.rotation.y, w.rot), 0.45)
			nodo.scale = Vector3.ONE * w.sc
			mini[k].pos = w.pos
		else:
			var nodo := _fai_mini(w.nome)
			nodo.rotation.y = w.rot
			nodo.scale = Vector3.ONE * w.sc
			mondo.add_child(nodo)
			mini[k] = {"nodo": nodo, "nome": w.nome, "gruppo": w.gruppo, "giocatore": w.g, "pos": w.pos}
			if nuova or not cambiato:
				nodo.position = w.pos
			else:
				# entra in campo dall'esterno, di corsa, con un piccolo salto finale
				var fuori: Vector3 = w.pos.normalized() if w.pos.length() > 0.1 else Vector3(0, 0, 1)
				nodo.position = w.pos + fuori * 9.0
				var tw := create_tween()
				tw.tween_property(nodo, "position", w.pos + Vector3(0, 0.35, 0), 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				tw.tween_property(nodo, "position", w.pos, 0.15).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
				tw.tween_callback(_polvere.bind(w.pos))
	_anelli(s, fuoco)
	_scritte(s, voluti, cliccabili, righe, fuoco)

func _anelli(s: Dictionary, fuoco: int) -> void:
	var np: int = s.np
	var primo := maxi(fuoco, 0)
	var att := Motore.attore(s)
	for i in 6:
		if i >= np:
			if cerchi.has(i):
				cerchi[i].visible = false
			continue
		if not cerchi.has(i):
			var m := MeshInstance3D.new()
			var t := TorusMesh.new()
			t.inner_radius = 0.93
			t.outer_radius = 1.0
			t.rings = 48
			t.ring_segments = 6
			m.mesh = t
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.material_override = mat
			mondo.add_child(m)
			cerchi[i] = m
		var a := ((i - primo + np) % np) * TAU / np
		var m: MeshInstance3D = cerchi[i]
		m.visible = true
		var pp := _posto(a)
		m.scale = Vector3(3.6, 0.3, 3.6)
		m.position = pp + pp.normalized() * 0.5 + Vector3(0, 0.02, 0)
		var col: Color = COLORI[i]
		var di_turno: bool = att == i and s.fase != "fine"
		(m.material_override as StandardMaterial3D).albedo_color = col.lightened(0.35) if di_turno else col.darkened(0.35)

func _scritte(s: Dictionary, voluti: Dictionary, cliccabili: Dictionary, righe: Array, fuoco: int) -> void:
	for c in sopra.get_children():
		c.queue_free()
	etichette = []
	punti = []
	var np: int = s.np
	var primo := maxi(fuoco, 0)
	# il cartello di ogni giocatore, dietro la sua armata
	for i in np:
		var a := ((i - primo + np) % np) * TAU / np
		var pp := _posto(a)
		var p := pp + pp.normalized() * 2.2 + Vector3(0, 4.2, 0)
		if i == primo and fuoco >= 0:   # il cartello di chi guarda sta di lato, per non coprire la sua armata
			p = pp + Vector3(-9.5, 0.4, 1.2)
		var l := _cartello(str(righe[i]), 22 * u, COLORI[i], Motore.attore(s) == i and s.fase != "fine")
		etichette.append({"nodo": l, "p": p})
	# un solo numero per falange (il suo valore), uno per ogni carta sull'elefante, e le carte nel cavallo
	var fatti := {}
	for k in voluti:
		var w: Dictionary = voluti[k]
		var alto: float = _dati(w.nome).alt * w.sc
		if w.has("ind"):
			if int(w.ind) == 0 and not fatti.has(w.gruppo):
				fatti[w.gruppo] = true
				etichette.append({"nodo": _numero(str(w.forza), 34 * u, Color("f6c66a")), "p": w.fila + Vector3(0, alto + 0.55, 0)})
		elif w.get("cavaliere", false):
			if w.primo:
				etichette.append({"nodo": _numero("%d (doppio)" % w.val, 22 * u, Color("f3e6c4")), "p": w.centro + Vector3(0, alto + 0.25, 0)})
		elif w.get("k", "") == "cv" and int(w.carico) > 0:
			etichette.append({"nodo": _numero(str(w.carico), 38 * u, Color("f6c66a")), "p": w.pos + Vector3(0, alto + 0.3, 0)})
	# punti da toccare (attaccanti, destinazioni, bersagli)
	for chiave in cliccabili:
		var d: Dictionary = cliccabili[chiave]
		var parti: PackedStringArray = str(chiave).split(":")
		var id := int(parti[0])
		var dove := Vector3.ZERO
		var largo := 1
		var trovato := false
		for k in voluti:
			var w: Dictionary = voluti[k]
			if int(w.gruppo) != id or w.get("cavaliere", false):
				continue
			if w.has("ind"):
				var voglio: int = 0 if parti.size() > 1 else int(w.n) - 1
				if int(w.ind) != voglio:
					continue
				dove = w.fila + Vector3(0, 0.6, 0)
				largo = int(w.largo)
			else:
				dove = w.pos + Vector3(0, _dati(w.nome).alt * 0.5, 0)
			trovato = true
		if trovato:
			punti.append({"nodo": _punto(int(d.stato), d.azione, largo), "p": dove})

func _cartello(t: String, dim: float, col: Color, acceso: bool) -> Control:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.04, 0.03, 0.82)
	sb.border_color = Color("e0a04a") if acceso else col
	sb.set_border_width_all(4 if acceso else 2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", int(dim))
	l.add_theme_color_override("font_color", Color("f3e6c4"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	sopra.add_child(p)
	p.size = p.get_combined_minimum_size()
	return p

func _numero(t: String, dim: float, col: Color) -> Control:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", int(dim))
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.02))
	l.add_theme_constant_override("outline_size", int(dim * 0.35))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sopra.add_child(l)
	l.size = l.get_combined_minimum_size()
	return l

func _punto(stato: int, azione: Callable, largo := 1) -> Control:
	var c := Carta.new()
	var lato := 110 * u
	c.prepara(null, Rect2(0, 0, lato * (1.0 + 0.3 * (largo - 1)), lato * 1.1), stato)
	if azione.is_valid():
		c.toccata.connect(azione)
	sopra.add_child(c)
	return c

# ------------------------------------------------------------------ animazioni

func _polvere(p: Vector3) -> void:
	var pa := CPUParticles3D.new()
	pa.one_shot = true
	pa.explosiveness = 0.9
	pa.amount = 14
	pa.lifetime = 0.6
	var sfera := SphereMesh.new()
	sfera.radius = 0.07
	sfera.height = 0.14
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.62, 0.45, 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sfera.material = mat
	pa.mesh = sfera
	pa.direction = Vector3.UP
	pa.spread = 80
	pa.initial_velocity_min = 0.8
	pa.initial_velocity_max = 2.0
	pa.gravity = Vector3(0, -3, 0)
	pa.position = p + Vector3(0, 0.1, 0)
	mondo.add_child(pa)
	pa.emitting = true
	get_tree().create_timer(1.5).timeout.connect(_via.bind(pa))

func _via(n) -> void:
	if is_instance_valid(n):
		n.queue_free()

## La miniatura cade a terra e sparisce.
func _muori(nodo: Node3D, ritardo: float) -> void:
	var tw := create_tween()
	if ritardo > 0:
		tw.tween_interval(ritardo)
	tw.tween_callback(_polvere.bind(nodo.position))
	tw.tween_property(nodo, "rotation:x", -1.45, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.35)
	tw.tween_property(nodo, "position:y", -1.6, 0.5)
	tw.tween_callback(_via.bind(nodo))

func _entra_nel_cavallo(cavallo: Vector3) -> void:
	var fuori := cavallo.normalized() if cavallo.length() > 0.1 else Vector3(0, 0, 1)
	for j in 3:
		var m := _fai_mini("opliti")
		mondo.add_child(m)
		m.position = cavallo + fuori * (7.0 + j * 1.0) + Vector3(fuori.z, 0, -fuori.x) * (j - 1) * 0.7
		m.rotation.y = atan2(-fuori.x, -fuori.z)
		var tw := create_tween()
		tw.tween_interval(j * 0.12)
		tw.tween_property(m, "position", cavallo + fuori * 1.2, 0.7).set_trans(Tween.TRANS_SINE)
		tw.tween_property(m, "position", cavallo + Vector3(0, 1.4, 0), 0.3)
		tw.parallel().tween_property(m, "scale", Vector3.ONE * 0.05, 0.3)
		tw.tween_callback(_via.bind(m))

func _scontro(ult: Dictionary, attaccante: Node3D, colpiti: Array) -> void:
	var arma := str(ult.c)
	var dove := Vector3.ZERO
	for n in colpiti:
		dove += n.position
	dove /= colpiti.size()
	if attaccante == null:
		# il carro che attacca dalla mano arriva da fuori campo
		attaccante = _fai_mini(nome_modello(arma))
		mondo.add_child(attaccante)
		var da := Vector3.ZERO
		for k in mini:
			if int(mini[k].giocatore) == int(ult.g):
				da = mini[k].pos
		if da == Vector3.ZERO and cerchi.has(int(ult.g)):
			da = cerchi[int(ult.g)].position
		attaccante.position = da + da.normalized() * 6.0 if da.length() > 0.1 else Vector3(0, 0, raggio + 6.0)
	var parte := attaccante.position
	var verso := dove - parte
	attaccante.rotation.y = atan2(verso.x, verso.z)
	if arma == "ca":
		# il carro carica fino al bersaglio
		var tw := create_tween()
		tw.tween_property(attaccante, "position", dove - verso.normalized() * 1.4, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(_polvere.bind(dove))
		for n in colpiti:
			_muori(n, 0.6)
		_muori(attaccante, 0.9)
		return
	# arcieri, balista e catapulta tirano: freccia, dardo o macigno in parabola
	var colpo := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	if arma == "ct":
		var sf := SphereMesh.new()
		sf.radius = 0.22
		sf.height = 0.44
		colpo.mesh = sf
		mat.albedo_color = Color(0.5, 0.47, 0.42)
	else:
		var asta := BoxMesh.new()
		asta.size = Vector3(0.05, 0.05, 0.9 if arma == "ba" else 0.6)
		colpo.mesh = asta
		mat.albedo_color = Color(0.35, 0.24, 0.12)
	colpo.material_override = mat
	mondo.add_child(colpo)
	var su := Vector3(0, 1.0, 0)
	var altezza := 3.5 if arma == "ct" else 1.6
	var durata := 0.7 if arma == "ct" else 0.5
	var tw := create_tween()
	tw.tween_method(_vola.bind(colpo, parte + su, dove + Vector3(0, 0.6, 0), altezza), 0.0, 1.0, durata)
	tw.tween_callback(_via.bind(colpo))
	tw.tween_callback(_polvere.bind(dove))
	for n in colpiti:
		_muori(n, durata)
	_muori(attaccante, durata + 0.3)

func _vola(t: float, colpo: MeshInstance3D, da: Vector3, a: Vector3, altezza: float) -> void:
	if not is_instance_valid(colpo):
		return
	var p := da.lerp(a, t)
	p.y += sin(t * PI) * altezza
	if t > 0.02 and colpo.position.distance_to(p) > 0.01:
		colpo.look_at(p)
	colpo.position = p

## La palizzata: un tratto di terrapieno curvo con due file di pali appuntiti piegati in avanti.
## Davanti (verso il nemico) è +Z; il pezzo è un arco del cerchio di raggio RAGGIO_ARCO.
func _fai_palizzata() -> Node3D:
	var perno := Node3D.new()
	var mezzo := PEZZO_ARCO / RAGGIO_ARCO / 2.0
	var punto := func(ang: float, r: float, y: float) -> Vector3:
		return Vector3((RAGGIO_ARCO + r) * sin(ang), y, (RAGGIO_ARCO + r) * cos(ang) - RAGGIO_ARCO)
	# il terrapieno
	var profilo := [Vector2(-0.6, 0.0), Vector2(-0.25, 0.42), Vector2(0.1, 0.5), Vector2(0.55, 0.0)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var passi := 12
	for i in passi:
		var a0 := lerpf(-mezzo, mezzo, float(i) / passi)
		var a1 := lerpf(-mezzo, mezzo, float(i + 1) / passi)
		for j in profilo.size() - 1:
			var p00: Vector3 = punto.call(a0, profilo[j].x, profilo[j].y)
			var p01: Vector3 = punto.call(a0, profilo[j + 1].x, profilo[j + 1].y)
			var p10: Vector3 = punto.call(a1, profilo[j].x, profilo[j].y)
			var p11: Vector3 = punto.call(a1, profilo[j + 1].x, profilo[j + 1].y)
			for q in [p00, p10, p01, p01, p10, p11]:
				st.add_vertex(q)
	st.generate_normals()
	var terra := MeshInstance3D.new()
	terra.mesh = st.commit()
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.33, 0.24, 0.15)
	mt.roughness = 1.0
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	terra.material_override = mt
	perno.add_child(terra)
	# i pali: una fila bassa molto inclinata davanti e una più dritta dietro, sfalsate
	var caso := RandomNumberGenerator.new()
	caso.seed = 7
	var legni := []
	for k in 3:
		var ml := StandardMaterial3D.new()
		ml.albedo_color = Color(0.36 - k * 0.05, 0.23 - k * 0.035, 0.12 - k * 0.02)
		ml.roughness = 0.9
		legni.append(ml)
	for fila in 2:
		var quanti := 12 if fila == 0 else 11
		for k in quanti:
			var ang := lerpf(-mezzo, mezzo, (k + 0.5 + fila * 0.5) / 12.0)
			var lungo := (1.95 if fila == 0 else 1.6) + caso.randf_range(-0.15, 0.15)
			var piega := deg_to_rad((62.0 if fila == 0 else 42.0) + caso.randf_range(-6, 6))
			var radiale := Vector3(sin(ang + caso.randf_range(-0.05, 0.05)), 0, cos(ang))
			var dir := (radiale * sin(piega) + Vector3.UP * cos(piega)).normalized()
			var piede: Vector3 = punto.call(ang, 0.3 if fila == 0 else -0.05, 0.25 if fila == 0 else 0.4)
			var palo := MeshInstance3D.new()
			var cono := CylinderMesh.new()
			cono.top_radius = 0.012
			cono.bottom_radius = 0.1
			cono.height = lungo
			cono.radial_segments = 7
			cono.rings = 1
			palo.mesh = cono
			palo.material_override = legni[caso.randi() % 3]
			palo.basis = Basis(Quaternion(Vector3.UP, dir))
			palo.position = piede + dir * (lungo * 0.5 - 0.25)
			perno.add_child(palo)
	return perno
