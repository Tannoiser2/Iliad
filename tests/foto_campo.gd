extends SceneTree
## Fotografa il campo 3D con un'armata preparata apposta (falange, palizzate, eroe, macchine)
## per controllare proporzioni e disposizione. Uso: xvfb-run godot --path . --resolution 1920x1080 -s tests/foto_campo.gd -- cartella

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var cart: String = a[0] if a.size() > 0 else "/tmp"
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main.cfg.np = 4
	main.vista3d = true
	main._gioca_locale()
	main.avviso = ""
	var s: Dictionary = main.s
	s.oracolo = "thanatos1"
	var id := 100
	for i in 4:
		var t := []
		for gruppo in [["fa", ["o4", "o3", "o1"]], ["pa", []], ["ar", []], ["ca", []], ["el", ["o2"]], ["pa", []], ["ba", []]]:
			if i % 2 == 1 and gruppo[0] == "pa":
				continue
			if i == 2 and gruppo[0] == "el":
				gruppo = ["cv", ["o3", "ar"]]
			id += 1
			t.append({"id": id, "k": gruppo[0], "c": gruppo[1].duplicate()})
		s.g[i].tavolo = t
		s.g[i].eroe = i + 1
	s.turno = 0
	main.ridisegna()
	for vista in [[0.0, 0.8, 21.5, "campo"], [0.0, 0.45, 9.0, "vicino"], [0.9, 0.5, 12.0, "lato"]]:
		main.t3d.imbardata = vista[0]
		main.t3d.inclinazione = vista[1]
		main.t3d.distanza = vista[2]
		if vista[3] != "campo":
			main.t3d.centro = Vector3(0, 0.8, 6.5)
		main.t3d._camera()
		for k in 30:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/campo_%s.png" % [cart, vista[3]])
	quit()
