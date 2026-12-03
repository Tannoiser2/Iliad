extends SceneTree
## Partite automatiche fra IA: controlla che le regole reggano (le 75 carte ci sono sempre tutte,
## ogni partita finisce) e stampa qualche statistica. Uso: godot --headless -s tests/sim.gd [partite]

func _init() -> void:
	var quante := 30
	for a in OS.get_cmdline_user_args():
		if a.is_valid_int():
			quante = int(a)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var errori := 0
	for np in [2, 3, 4, 5, 6]:
		for sq in ([false, true] if np == 4 else [false]):
			var assedi := 0
			var mosse_tot := 0
			var vitt := []
			vitt.resize(np)
			vitt.fill(0)
			var per_punti := 0
			var gorg := 0
			var spar := 0
			for k in quante:
				var gg := []
				for i in np:
					gg.append({"nome": "G%d" % (i + 1), "ia": true})
				var s := Motore.nuova({"giocatori": gg, "squadre": sq, "seme": 1000 + k * 7 + np})
				var passi := 0
				while s.fase != "fine" and passi < 5000:
					passi += 1
					var m := IA.scegli(s, 2 if Motore.attore(s) == 0 else 1, rng)
					# passaggio da JSON, come in rete
					m = Motore.normalizza(JSON.parse_string(JSON.stringify(m)))
					if not Motore.applica(s, m):
						print("MOSSA RIFIUTATA ", m, " fase ", s.fase)
						errori += 1
						break
					var tot: int = s.mazzo.size() + s.scarti.size()
					for g in s.g:
						tot += g.mano.size()
						for q in g.tavolo:
							tot += q.c.size() + (0 if q.k == "fa" else 1)
					if tot != 75:
						print("CARTE ", tot, " dopo ", m)
						errori += 1
						break
					if passi % 97 == 0:
						s = Motore.normalizza(JSON.parse_string(JSON.stringify(s)))
				if s.fase != "fine":
					print("NON FINITA np=", np, " seme ", 1000 + k * 7 + np, " fase ", s.fase)
					errori += 1
					continue
				assedi += int(s.assedio)
				mosse_tot += passi
				if s.spareggio.size() > 0:
					spar += 1
				for v in s.vincitori:
					vitt[v] += 1
				var top := 0
				for i in np:
					top = maxi(top, Motore.punti_squadra(s, i))
				if top < int(s.obiettivo):
					per_punti += 1
			print("giocatori %d%s: assedi medi %.1f, mosse medie %.0f, vittorie %s, finite ai punti %d, spareggi %d" % [np, " a squadre" if sq else "", float(assedi) / quante, float(mosse_tot) / quante, str(vitt), per_punti, spar])
	print("ERRORI: ", errori)
	quit(1 if errori > 0 else 0)
