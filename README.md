# Iliad

Versione digitale di **Iliad** (Dominique Ehrhard, Asmodee 2006), il gioco di carte sull'assedio di Troia, da 2 a 6 giocatori.
Fatta con Godot 4.7 (versione web): https://tannoiser2.github.io/Iliad/

- Carte originali del gioco, con i nomi rifatti in italiano sulla stessa grafica.
- Regole complete: assedi di Thanatos e della Gorgone, eroi, falangi, elefanti, cavallo di Troia, segnalini di Agamennone,
  Atena e Poseidone, partita in due, a squadre in 4 e in 6, spareggio finale.
- **IA** (facile, normale, difficile) per tutti i posti non occupati da persone.
- **Più persone sullo stesso schermo**: a ogni turno lo schermo si copre finché non lo prende il giocatore giusto.
- **Online** con una stanza su Firebase: chi ospita apre la stanza, gli altri entrano con il codice di 4 lettere dal gioco completo
  oppure **dal telefono inquadrando il QR code** (pagina leggera in HTML, senza Godot). Si può anche usare la TV solo come tavolo.
- La partita si salva da sola (nel browser e su Firebase) e si riprende con «Continua la partita salvata».
- **Vista 3D** (pulsante in alto): le armate e gli eroi sono miniature su un panno verde attorno alla città di Troia, al posto delle carte.
  Ogni carta Opliti schiera tanti opliti quanto il suo valore; la falange è un cuneo di file con un solo numero, il suo valore.
  Le carte nascoste nel cavallo di Troia ci entrano di corsa e spariscono: sopra resta il loro numero.
  Entrano di corsa, i carri caricano, arcieri, baliste e catapulte tirano frecce, dardi e macigni, chi è colpito cade.
  La camera si muove con mouse e dita (un dito ruota, due dita zoom, rotazione e spostamento). La mano resta a carte.
- Regolamento in italiano dentro il gioco (pulsante Regole), tradotto dall'edizione russa.

## Come si gioca con le carte

Le carte sono i comandi: si tocca una carta della mano e poi dove metterla (o di nuovo la carta per schierarla da sola);
si tocca una propria carta sul tavolo e poi la carta nemica da eliminare; per passare si tocca l'eroe più forte (o il pulsante Passa).

## Cartelle

- `scripts/motore.gd` le regole (stato della partita in un dizionario, salvabile come JSON); `scripts/ia.gd` il giocatore artificiale;
  `scripts/main.gd` menu, tavolo, stanza online; `scripts/carta.gd` la carta; `scripts/regole.gd` il regolamento; `scripts/rete.gd` il ponte con il browser.
- `web/` la pagina di avvio, il ponte con Firebase (`js/ponte.js`, `js/rete.js`) e la pagina dei telefoni (`telefono.html`, `js/telefono.js`).
- `scripts/tavolo3d.gd` il campo 3D (la palizzata è costruita qui: un terrapieno curvo con i pali verso il nemico, davanti all'armata); `assets/3d` le 14 miniature e la città di Troia (Meshy, dalle illustrazioni delle carte, texture ridotte a 1024).
- `assets/carte`, `assets/segnalini` le immagini ricavate dal modulo di Tabletop Simulator con `tools/estrai_carte.py`.
- `ludoteca/` la scheda e la copertina per la ludoteca.

## Prove

- `tools/controlla.sh godot` controlla che gli script si carichino.
- `godot --headless -s tests/sim.gd -- 30` partite automatiche fra IA (conta le carte a ogni mossa); `tests/diario.gd` stampa una partita.
- `xvfb-run godot -s tests/tocchi.gd` gioca una partita toccando davvero carte e bottoni.
- `tools/foto.sh godot cartella` fotografie dell'interfaccia a varie risoluzioni (TV, iPad, telefono).
- `tools/costruisci_web.sh godot && python3 tests/web.py` TV e due telefoni nello stesso browser.
- `python3 tools/controlla_glifi.py` controlla che ogni carattere esista nei font.

## Pubblicazione

Actions → Pubblica → Run workflow, oppure un commit con `[pubblica]` nel messaggio. La ludoteca prende scheda e copertina da `ludoteca/`.

## Online: Firebase

Progetto condiviso della ludoteca (`flammerouge-f8669`), radice `iliad`: stanze in `iliad/rooms/<CODICE>` (struttura comune «stanze con mosse»),
salvataggi in `iliad/salvataggi/<uid>`. Non servono regole proprie.

