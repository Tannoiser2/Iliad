extends SceneTree
## Gioca una partita intera toccando davvero le carte e i bottoni (eventi del mouse sullo schermo):
## controlla che ogni fase si possa giocare dall'interfaccia. Uso: xvfb-run godot --path . -s tests/tocchi.gd

var main
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = 5
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_giro()

func tocca(p: Vector2) -> void:
	for premuto in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = premuto
		e.position = p
		e.global_position = p
		root.push_input(e)
		await process_frame
	await process_frame

func carte(stato: int) -> Array:
	var r := []
	for c in main.strato.get_children():
		if c is Carta and c.stato == stato:
			r.append(c)
	return r

func bottone(testo: String):
	for c in main.strato.get_children() + main.sopra.get_children():
		if c is Button and c.text.begins_with(testo) and not c.disabled:
			return c
	return null

func centro(c: Control) -> Vector2:
	return c.global_position + c.size / 2

func _giro() -> void:
	for i in 10:
		await process_frame
	main.cfg.np = 4
	await tocca(centro(bottone("Gioca su questo schermo")))
	assert(main.schermo == "gioco")
	var fatti := {"gioca": 0, "su": 0, "attacca": 0, "passa": 0, "premio": 0, "scarta": 0}
	var passi := 0
	var fermo := 0
	while main.s.fase != "fine" and passi < 4000:
		passi += 1
		await process_frame
		var s: Dictionary = main.s
		if Motore.attore(s) != 0:
			main.attesa_ia = 0.0
			continue
		var n0: int = s.n
		main.avviso = ""
		main.ridisegna()
		await process_frame
		await process_frame
		match s.fase:
			"premi":
				await tocca(centro(carte(Carta.ATTIVA)[0]))
				fatti.premio += 1
			"scarto":
				for k in Motore.da_scartare(s, 0):
					await tocca(centro(carte(Carta.ATTIVA)[0]) + Vector2(0, 40))
				await tocca(centro(bottone("Scarta")))
				fatti.scarta += 1
			"assedio":
				var att := []
				var mano := []
				for c in carte(Carta.ATTIVA):
					if c.dati.has("id"):
						att.append(c)
					elif c.position.y > main.H * 0.7:
						mano.append(c)
				var tiro := rng.randf()
				var forza_mia := Motore.forza(s, 0)
				if att.size() > 0 and tiro < 0.4:
					await tocca(centro(att[0]))
					var b := carte(Carta.BERSAGLIO)
					assert(b.size() > 0, "nessun bersaglio mostrato")
					await tocca(centro(b[rng.randi() % b.size()]) + Vector2(0, b[0].size.y * 0.3))
					fatti.attacca += 1
				elif mano.size() > 0 and (forza_mia < 30 or tiro < 0.5):
					var c: Carta = mano[rng.randi() % mano.size()]
					await tocca(centro(c) + Vector2(-c.size.x * 0.3, 0))
					var dove := []
					for d in carte(Carta.ATTIVA):
						if d.dati.has("id"):
							dove.append(d)
					var bers := carte(Carta.BERSAGLIO)
					if bers.size() > 0 and rng.randf() < 0.5:
						await tocca(centro(bers[0]) + Vector2(0, bers[0].size.y * 0.3))
						fatti.attacca += 1
					elif dove.size() > 0:
						await tocca(centro(dove[0]) + Vector2(0, dove[0].size.y * 0.3))
						fatti.su += 1
					else:
						var sc := carte(Carta.SCELTA)
						assert(sc.size() == 1, "carta scelta non mostrata")
						await tocca(centro(sc[0]) + Vector2(-sc[0].size.x * 0.3, 0))
						fatti.gioca += 1
				else:
					var b = bottone("Passa")
					if b == null:
						b = bottone("Abbandona")
					if b != null:
						await tocca(centro(b))
						b = bottone("Conferma")
						assert(b != null, "manca la conferma del passo")
						await tocca(centro(b))
					else:
						var e := carte(Carta.ATTIVA)
						var eroe = null
						for c in e:
							if not c.dati.has("id") and c.position.y < main.H * 0.7:
								eroe = c
						assert(eroe != null, "nessun modo di passare")
						await tocca(centro(eroe))
						await tocca(centro(carte(Carta.SCELTA)[0]))
					fatti.passa += 1
		if int(main.s.n) == n0:
			fermo += 1
			main.sel = {}
			if fermo > 30:
				print("BLOCCATO fase ", s.fase, " sel ", main.sel)
				quit(1)
				return
		else:
			fermo = 0
	print("tocchi: ", fatti, " fase finale: ", main.s.fase, " assedi: ", main.s.assedio)
	var ok: bool = main.s.fase == "fine" and fatti.gioca > 5 and fatti.passa > 2
	print("ESITO: ", "bene" if ok else "MALE")
	quit(0 if ok else 1)
