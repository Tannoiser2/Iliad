class_name Regole
extends RefCounted
## Il regolamento di Iliad in italiano (tradotto dall'edizione russa), a pagine: ogni pagina sta in una schermata.

const PAGINE := [
	["Lo scopo", """Siete eroi greci sotto le mura di Troia. La partita è una serie di assedi: in ogni assedio sono in palio una o più carte Vittoria (Triremi, Città, la bella Elena).

Vince subito chi arriva a 12 punti vittoria (15 in due giocatori o a squadre). Se finiscono gli oracoli vince chi ha più punti.

Si parte con 12 carte Esercito in mano (10 in sei). A ogni nuovo assedio se ne ricevono solo 3: le carte spese in un assedio non tornano, quindi bisogna scegliere bene per quali assedi battersi. In mano non si tengono mai più di 12 carte (10 in sei).

Nel tuo turno fai UNA sola cosa:
  - schieri una carta dalla mano davanti a te;
  - attacchi un avversario con una carta che hai già sul tavolo (il Carro attacca anche dalla mano);
  - passi."""],
	["L'oracolo: Thanatos e Gorgone", """All'inizio di ogni assedio si gira una carta Oracolo, che decide come si combatte.

THANATOS. L'assedio dura finché tutti hanno passato. Chi passa non gioca più in questo assedio e prende subito l'eroe più forte rimasto: il suo valore si somma all'armata. Chi passa può ancora essere attaccato, ma l'eroe no.
Alla fine l'armata più forte sceglie una carta Vittoria e prende Agamennone (+1 punto); poi scelgono le altre armate in ordine di forza, finché ci sono carte. L'armata più debole prende la carta Thanatos, che toglie 1 o 2 punti. Nei pareggi vince l'eroe più alto (e prende Thanatos l'eroe più basso).

GORGONE. Assedio rapido: vince chi, all'INIZIO del proprio turno, ha l'armata più forte di tutte. Solo lui prende una carta Vittoria e Agamennone. Chi passa scarta subito la sua armata e non riceve eroi. Niente Cavallo di Troia. Le carte Vittoria non prese restano per l'assedio dopo, in cui se ne aggiunge una sola.

Carte Vittoria girate a ogni assedio: 1 in tre giocatori, 2 in quattro, 3 in cinque e in sei."""],
	["Le carte Esercito", """OPLITI (valori da 1 a 4). Da soli valgono il loro numero. Messi uno sopra l'altro, sempre dal più forte al più debole, formano una FALANGE che vale la somma dei valori moltiplicata per il numero di carte: 4+3+1 fa 8, per 3 carte = 24. Non attaccano.

ARCIERI (1 punto). Eliminano altri Arcieri, un Oplita da solo o l'Oplita più debole di una falange.

CARRO (3 punti). Elimina come gli Arcieri e può attaccare anche direttamente dalla mano. Non può attaccare chi ha una Palizzata.

ELEFANTE. Porta fino a 2 carte fra Opliti e Arcieri: valgono il doppio e non possono essere attaccate. Un Arciere sull'elefante può eliminare anche l'Oplita più FORTE di una falange.

CAVALLO DI TROIA. Ci si nascondono Opliti e Arcieri a faccia in giù, quanti se ne vuole: non possono essere attaccati e a fine assedio escono e si uniscono all'armata nel modo migliore.

BALISTA. Elimina un Elefante o un Carro. CATAPULTA. Elimina una Catapulta, una Balista, una Palizzata o un Cavallo di Troia. PALIZZATA. Ferma i Carri avversari. Queste tre carte non danno punti.

Chi attacca scarta sia la carta usata sia quella colpita. Se cade un Elefante o un Cavallo, le carte che portava restano sul tavolo, ognuna da sola."""],
	["Punti vittoria e varianti", """PUNTI. Le carte Vittoria valgono il numero che portano (Elena 5). Agamennone vale 1 e passa ogni volta a chi vince l'assedio. Atena vale 2 e va a chi ha più punti in carte Città; Poseidone vale 2 e va a chi ha più punti in Triremi: cambiano padrone solo quando qualcuno supera chi li possiede. Ogni carta Thanatos toglie i suoi punti.

FINE. Appena qualcuno prende la carta che lo porta a 12 punti, vince. Con gli oracoli finiti vince chi ha più punti; in caso di pareggio si gioca un ultimo assedio della Gorgone fra i primi.

IN DUE. Niente oracoli né eroi. Due carte Vittoria in tavola; chi passa può tornare a giocare e l'assedio finisce quando passano tutti e due di seguito. Il più forte prende una carta (in parità, chi ha passato per ultimo). Si vince a 15 punti.

A SQUADRE (in 4 o in 6). I compagni siedono alternati agli avversari; ognuno ha la sua armata e i suoi punti, ma vince la squadra che insieme arriva a 15.

Parlare, promettere e minacciare è permesso; scambiarsi le carte no."""],
]
