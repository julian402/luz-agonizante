extends Control

# Barra de habilidades abajo a la izquierda del HUD (debajo de la vida).
# Solo mira los nodos de Ceniza y los dibuja: combo, doble salto, esquiva y estallido.

const DORADO = Color("#F2C14E")
const CONTORNO = Color("#0B0912")
const GRIS = Color(0.22, 0.19, 0.30, 0.85)
const BLANCO = Color(1, 1, 1, 0.95)
const ANCHO = 124.0
const ALTO = 56.0
const SEPARACION = 8.0

var pj = null
var apuntar = null
var esquivar = null
var poder = null
var fuente: Font = null
var tiempo = 0.0
var panel: StyleBoxTexture = null
var panel_listo: StyleBoxTexture = null
var ico_daga: Texture2D = null
var ico_salto: Texture2D = null
var ico_esquiva: Texture2D = null
var ico_estallido: Texture2D = null


func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fuente = UiPixel.fuente()
	panel = UiPixel.panel("piedra", 6)
	panel_listo = UiPixel.panel("oro", 6)
	ico_daga = UiPixel.tex("ico_daga")
	ico_salto = UiPixel.tex("ico_salto")
	ico_esquiva = UiPixel.tex("ico_esquiva")
	ico_estallido = UiPixel.tex("ico_estallido")
	pj = get_tree().get_first_node_in_group("jugador")
	if pj != null:
		apuntar = pj.get_node_or_null("Apuntar")
		esquivar = pj.get_node_or_null("Esquivar")
		poder = pj.get_node_or_null("Poder")


func _process(delta):
	tiempo += delta
	queue_redraw()


func _draw():
	if pj == null:
		return
	var x = 20
	var y = floori(size.y - ALTO - 20.0)
	# Combo: 3 golpes, el tercero es el remate (blanco).
	var combo = apuntar.combo if apuntar != null else 0
	_tarjeta(Vector2(x, y), "COMBO", "J", ico_daga, false)
	for i in 3:
		var lleno = i < combo
		var c = (BLANCO if i == 2 else DORADO) if lleno else GRIS
		if i == 2 and combo == 2:
			c = Color(1, 1, 1, 0.45 + 0.4 * sin(tiempo * 14.0))   # el proximo es el remate
		_pip(Vector2i(x + 48 + i * 24, y + 37), 7 if i == 2 else 6, c, lleno or (i == 2 and combo == 2))
	x += int(ANCHO + SEPARACION)
	# Salto: 2 rombos pixelados, se gastan en el aire.
	var quedan = 2 if pj.is_on_floor() else maxi(0, 2 - maxi(pj.saltos, 1))
	_tarjeta(Vector2(x, y), "SALTO x2", "ESP", ico_salto, false)
	for i in 2:
		var activo = i < quedan
		_pip(Vector2i(x + 56 + i * 28, y + 37), 6, Color("#9FC7FF") if activo else GRIS, activo)
	x += int(ANCHO + SEPARACION)
	# Esquiva: barra pixelada segmentada de 4px que se llena en la recarga.
	var carga = 1.0
	if esquivar != null:
		if esquivar.estado == 1:
			carga = 0.0
		elif esquivar.estado == 2:
			carga = clampf(1.0 - esquivar.tiempo / maxf(esquivar.recarga, 0.01), 0.0, 1.0)
	_tarjeta(Vector2(x, y), "ESQUIVA", "SHIFT", ico_esquiva, false)
	_barra(Vector2i(x + 38, y + 32), carga, Color("#9FC7FF") if carga >= 1.0 else Color(0.6, 0.7, 0.9, 0.7))
	x += int(ANCHO + SEPARACION)
	# Estallido: se carga pegando; lleno brilla y late.
	if poder != null:
		var parte = poder.energia / poder.maximo
		var listo = poder.listo()
		_tarjeta(Vector2(x, y), "ESTALLIDO", "K", ico_estallido, listo)
		var color = DORADO if listo else Color(0.95, 0.75, 0.3, 0.85)
		if listo:
			color = color.lerp(Color.WHITE, 0.35 + 0.35 * sin(tiempo * 8.0))
		_barra(Vector2i(x + 38, y + 32), parte, color)
		if listo:
			var pos_listo = Vector2(x + roundi(ANCHO) + 10, y + 36)
			draw_string_outline(fuente, pos_listo, "¡LISTO!", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, CONTORNO)
			draw_string(fuente, pos_listo, "¡LISTO!", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, DORADO)


func _tarjeta(p: Vector2, titulo: String, tecla: String, icono: Texture2D, resaltada: bool):
	var px = floori(p.x)
	var py = floori(p.y)
	draw_style_box(panel_listo if resaltada else panel, Rect2(px, py, roundi(ANCHO), roundi(ALTO)))
	var pos_tit = Vector2(px + 8, py + 18)
	draw_string_outline(fuente, pos_tit, titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, CONTORNO)
	draw_string(fuente, pos_tit, titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ECE8DF"))
	# La tecla en una cajita pixelada con doble marco de 2px arriba a la derecha.
	var tam_tecla = 10
	var ancho_tecla = roundi(fuente.get_string_size(tecla, HORIZONTAL_ALIGNMENT_LEFT, -1, tam_tecla).x) + 12
	var kx = px + roundi(ANCHO) - ancho_tecla - 8
	var ky = py + 6
	var kh = 18
	draw_rect(Rect2(kx - 2, ky - 2, ancho_tecla + 4, kh + 4), CONTORNO)
	draw_rect(Rect2(kx, ky, ancho_tecla, kh), DORADO if resaltada else Color("#564D78"))
	draw_rect(Rect2(kx + 2, ky + 2, ancho_tecla - 4, kh - 4), Color("#1F1A33"))
	var pos_tecla = Vector2(kx + 6, ky + 13)
	draw_string_outline(fuente, pos_tecla, tecla, HORIZONTAL_ALIGNMENT_LEFT, -1, tam_tecla, 2, CONTORNO)
	draw_string(fuente, pos_tecla, tecla, HORIZONTAL_ALIGNMENT_LEFT, -1, tam_tecla, Color("#ECE8DF"))
	if icono != null:
		draw_texture_rect(icono, Rect2(px + 8, py + 25, 24, 24), false)


func _pip(c: Vector2i, r: int, color: Color, brillo: bool):
	# Rombo pixelado escalonado en pasos de 2px con contorno #0B0912 de 2px.
	var cx = roundi(c.x)
	var cy = roundi(c.y)
	var hr = maxi(4, ceili(float(r) / 2.0) * 2)
	draw_rect(Rect2(cx - (hr + 2), cy - 2, (hr + 2) * 2, 4), CONTORNO)
	draw_rect(Rect2(cx - hr, cy - 4, hr * 2, 8), CONTORNO)
	if hr >= 6:
		draw_rect(Rect2(cx - (hr - 2), cy - 6, (hr - 2) * 2, 12), CONTORNO)
	if hr >= 8:
		draw_rect(Rect2(cx - (hr - 4), cy - 8, (hr - 4) * 2, 16), CONTORNO)
	draw_rect(Rect2(cx - 2, cy - (hr + 2), 4, (hr + 2) * 2), CONTORNO)
	draw_rect(Rect2(cx - hr, cy - 2, hr * 2, 4), color)
	draw_rect(Rect2(cx - (hr - 2), cy - 4, (hr - 2) * 2, 8), color)
	if hr >= 6:
		draw_rect(Rect2(cx - (hr - 4), cy - 6, (hr - 4) * 2, 12), color)
	draw_rect(Rect2(cx - 2, cy - hr, 4, hr * 2), color)
	if brillo:
		draw_rect(Rect2(cx - 2, cy - (hr - 2), 2, 2), Color(1, 1, 1, 0.5))


func _barra(p: Vector2i, parte: float, color: Color):
	# Barra segmentada de 12 bloques de 4px separados por 2px (#0B0912) con contorno de 2px.
	var segs = 12
	var total_w = segs * 4 + (segs - 1) * 2
	draw_rect(Rect2(p.x - 2, p.y - 2, total_w + 4, 16), CONTORNO)
	var p_clamped = clampf(parte, 0.0, 1.0)
	for i in segs:
		var sx = p.x + i * 6
		var lleno = p_clamped >= float(i + 1) / float(segs) - 0.001
		if lleno:
			draw_rect(Rect2(sx, p.y, 4, 12), color)
			draw_rect(Rect2(sx, p.y, 4, 2), Color(1, 1, 1, 0.30))
			draw_rect(Rect2(sx, p.y + 10, 4, 2), Color(0, 0, 0, 0.25))
		else:
			draw_rect(Rect2(sx, p.y, 4, 12), Color(0.14, 0.11, 0.22, 0.92))
			draw_rect(Rect2(sx, p.y, 4, 2), Color(0.24, 0.20, 0.34, 0.55))
