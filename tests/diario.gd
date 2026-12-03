extends SceneTree
## Stampa il diario di una partita fra IA, per leggere come giocano. Uso: godot --headless -s tests/diario.gd -- [giocatori] [seme]

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var np := int(a[0]) if a.size() > 0 else 4
	var gg := []
	for i in np:
		gg.append({"nome": ["Achille", "Ulisse", "Aiace", "Nestore", "Menelao", "Patroclo"][i], "ia": true})
	var s := Motore.nuova({"giocatori": gg, "seme": int(a[1]) if a.size() > 1 else 5})
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var visto := 0
	while s.fase != "fine":
		Motore.applica(s, IA.scegli(s, 2, rng))
		while visto < s.diario.size():
			print(s.diario[visto])
			visto += 1
		if s.diario.size() >= 80:
			visto = 79
	for i in np:
		print(s.g[i].nome, " punti ", Motore.punti(s, i), " carte in mano ", s.g[i].mano.size())
	quit()
