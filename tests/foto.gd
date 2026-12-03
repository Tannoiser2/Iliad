extends SceneTree
## Fotografie dell'interfaccia a varie risoluzioni: menu, tavolo, scelte, regole, fine partita.
## Uso: xvfb-run godot --path . --resolution LARGxALT -s tests/foto.gd -- LARGxALT cartella

var main
var cart := "/tmp/foto"
var pref := ""

func _init() -> void:
	var arg := OS.get_cmdline_user_args()
	var dim := Vector2i(1920, 1080)
	if arg.size() > 0:
		var p := arg[0].split("x")
		dim = Vector2i(int(p[0]), int(p[1]))
	if arg.size() > 1:
		cart = arg[1]
	pref = "%dx%d" % [dim.x, dim.y]
	DirAccess.make_dir_recursive_absolute(cart)
	root.size = dim
	DisplayServer.window_set_size(dim)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_giro()

func scatta(nome: String, attesa := 6) -> void:
	for i in attesa:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [cart, pref, nome])

## Manda avanti la partita con l'IA finché la condizione è vera.
func avanti(fino: Callable, mx := 4000) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for k in mx:
		if main.s.fase == "fine" or fino.call():
			return
		Motore.applica(main.s, IA.scegli(main.s, 1, rng))

func _giro() -> void:
	main.set_process(false)
	await scatta("1_menu", 20)
	main.cfg.np = 5
	main._gioca_locale()
	main.avviso = ""
	var s: Dictionary = main.s
	# a metà del primo assedio, quando tocca all'umano
	await avanti(func(): return Motore.attore(main.s) == 0 and main.s.fase == "assedio" and Motore.forza(main.s, 1) > 12)
	# l'umano schiera qualcosa per vedere il proprio tavolo
	for k in 3:
		for m in Motore.mosse(main.s):
			if m.a == "gioca" and Motore.attore(main.s) == 0:
				Motore.applica(main.s, m)
				break
		await avanti(func(): return Motore.attore(main.s) == 0 and main.s.fase == "assedio")
	main.ridisegna()
	await scatta("2_tavolo")
	main.vista3d = true
	main.ridisegna()
	await scatta("2b_3d", 40)
	main.vista3d = false
	if main.s.fase == "assedio" and main.s.g[0].mano.size() > 0:
		main.sel = {"tipo": "mano", "c": main.s.g[0].mano[0]}
		for c in main.s.g[0].mano:
			if c == "ca":
				main.sel = {"tipo": "mano", "c": "ca"}
		main.ridisegna()
		await scatta("3_scelta")
		main.sel = {}
	await avanti(func(): return main.s.fase == "premi" and Motore.attore(main.s) == 0, 400)
	main.ridisegna()
	await scatta("4_premi")
	await avanti(func(): return Motore.gorgone(main.s) and Motore.attore(main.s) == 0 and main.s.fase == "assedio" and Motore.forza(main.s, 1) > 0)
	main.ridisegna()
	await scatta("5_gorgone")
	main.vista3d = true
	main.ridisegna()
	await scatta("5b_3d", 30)
	main.vista3d = false
	main.finestra = "regole"
	for p in Regole.PAGINE.size():
		main.pagina = p
		main.ridisegna()
		await scatta("6_regole%d" % p)
	main.finestra = "diario"
	main.ridisegna()
	await scatta("7_diario")
	main.finestra = ""
	await avanti(func(): return false)
	main.finestra = "fine"
	main.ridisegna()
	await scatta("8_fine")
	# sei giocatori a squadre, tavolo da spettatore (come sulla TV)
	main.cfg.np = 6
	main.cfg.tipi = ["ia", "ia", "ia", "ia", "ia", "ia"]
	main._gioca_locale()
	main.avviso = ""
	await avanti(func(): return main.s.assedio >= 2 and Motore.forza(main.s, 0) > 15 and Motore.forza(main.s, 3) > 10)
	main.ridisegna()
	await scatta("9_tv")
	# due giocatori
	main.cfg.np = 2
	main.cfg.tipi = ["umano", "ia", "ia", "ia", "ia", "ia"]
	main._gioca_locale()
	main.avviso = ""
	await avanti(func(): return Motore.attore(main.s) == 0 and Motore.forza(main.s, 1) > 10)
	main.ridisegna()
	await scatta("10_due")
	quit()
