class_name Carta
extends Control
## Una carta sul tavolo o in mano. Le carte sono i comandi del gioco: si toccano per usarle.

signal toccata(c: Carta)

enum { NORMALE, ATTIVA, SCELTA, BERSAGLIO, SPENTA, SEGNATA }

var tex: Texture2D
var stato := NORMALE
var dati := {}
var tocco := false

func prepara(t: Texture2D, r: Rect2, st := NORMALE, d := {}) -> Carta:
	tex = t
	position = r.position
	size = r.size
	pivot_offset = r.size / 2
	stato = st
	dati = d
	tocco = st == ATTIVA or st == SCELTA or st == BERSAGLIO or st == SEGNATA
	mouse_filter = Control.MOUSE_FILTER_STOP if tocco else Control.MOUSE_FILTER_IGNORE
	if tocco:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return self

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	# ombra sotto la carta
	if tex:
		draw_rect(Rect2(Vector2(3, 4), size), Color(0, 0, 0, 0.35), true)
	var tinta := Color(0.55, 0.5, 0.48) if stato == SPENTA else Color.WHITE
	if tex:
		draw_texture_rect(tex, r, false, tinta)
	var col := Color(0, 0, 0, 0)
	var sp := maxf(3.0, size.x * 0.035)
	match stato:
		ATTIVA:
			col = Color(1.0, 0.82, 0.3)
		SCELTA:
			col = Color(1, 1, 1)
			sp *= 1.6
		BERSAGLIO:
			col = Color(1.0, 0.25, 0.15)
			sp *= 1.4
		SEGNATA:
			col = Color(0.75, 0.75, 0.8)
	if col.a > 0:
		var rg := int(size.x * 0.07)
		var fuori := StyleBoxFlat.new()
		fuori.draw_center = false
		fuori.border_color = Color(0, 0, 0, 0.85)
		fuori.set_border_width_all(int(sp) + 3)
		fuori.set_corner_radius_all(rg)
		draw_style_box(fuori, r.grow(2))
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.border_color = col
		sb.set_border_width_all(int(sp))
		sb.set_corner_radius_all(rg)
		draw_style_box(sb, r.grow(1))
	if stato == SEGNATA:
		draw_rect(r, Color(0, 0, 0, 0.5), true)
		draw_line(Vector2(size.x * 0.2, size.y * 0.25), Vector2(size.x * 0.8, size.y * 0.75), Color(1, 0.3, 0.2), sp * 1.5)
		draw_line(Vector2(size.x * 0.8, size.y * 0.25), Vector2(size.x * 0.2, size.y * 0.75), Color(1, 0.3, 0.2), sp * 1.5)

func _gui_input(e: InputEvent) -> void:
	if tocco and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		toccata.emit(self)
