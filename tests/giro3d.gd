extends SceneTree
## Fa giocare una partita intera fra IA con la vista 3D accesa e il tempo che scorre,
## per far girare tutte le animazioni (entrate, attacchi, cavallo di Troia) e scoprire errori.
## Uso: xvfb-run godot --path . -s tests/giro3d.gd -- [cartella foto]

func _init() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.cfg.np = 5
	main.cfg.tipi = ["ia", "ia", "ia", "ia", "ia", "ia"]
	main.vista3d = true
	Engine.time_scale = 5.0
	main._gioca_locale()
	var a := OS.get_cmdline_user_args()
	var fotog := 0
	var passi := 0
	while main.s.fase != "fine" and passi < 20000:
		passi += 1
		main.attesa_ia = minf(main.attesa_ia, 0.6)
		await process_frame
		if a.size() > 0 and fotog < 3 and str(main.s.ult.get("a", "")) == ["attacca", "gioca", "passa"][fotog] and (fotog != 1 or str(main.s.ult.get("c", "")) == "?") and main.attesa_ia < 0.03:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/giro3d_%d.png" % [a[0], fotog])
			fotog += 1
	print("giro 3D: fase ", main.s.fase, " assedi ", main.s.assedio, " miniature in campo ", main.t3d.mini.size())
	quit(0 if main.s.fase == "fine" else 1)
