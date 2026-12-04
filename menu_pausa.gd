extends CanvasLayer

# Menu de pausa (Esc): Reanudar, Reiniciar, Menú principal, Salir.
# Estilo pixel-art con UiPixel: marcos 9-slice, fuente bitmap y llama pixelada.
# No se abre durante una cinematica ni con la partida terminada; con el mapa abierto, Esc cierra el mapa.

const DORADO := Color("#F2C14E")
const MORADO := Color("#6B3FA0")
const TEXTO := Color("#ECE8DF")
const SUBTEXTO := Color("#B5AFC6")
const LLAMA_BASE := Color("#9A631B")
const LLAMA_NARANJA := Color("#E8833A")
const LLAMA_ORO := Color("#F2C14E")
const LLAMA_CENTRO := Color("#FFE394")

var abierto = false
var _foco_silencioso = false
var tiempo = 0.0
var raiz = Control.new()
var fondo = ColorRect.new()
var vineta = Control.new()
var caja = PanelContainer.new()
var info = Label.new()
var botones = []
var btn_sonido: Button = null
var llama = Control.new()


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 8
	add_to_group("menu_pausa")
	_armar()
	raiz.visible = false


func _unhandled_input(evento):
	if evento.is_action_pressed("pausa"):
		get_viewport().set_input_as_handled()
		if abierto:
			cerrar()
		else:
			abrir()


func abrir():
	var mapa = get_tree().get_first_node_in_group("mapa")
	if mapa != null and mapa.abierto:
		mapa.alternar()   # Esc con el mapa abierto: solo cierra el mapa
		return
	var partida = get_tree().get_first_node_in_group("partida")
	if partida != null and partida.estado != 0:
		return
	if get_tree().paused:   # cinematica u otra pausa
		return
	abierto = true
	get_tree().paused = true
	_actualizar_info()
	_actualizar_sonido_btn()
	Sonido.atenuar_musica(true)
	Sonido.tocar("ui_confirmar", -2.0, 0.03)
	raiz.visible = true
	raiz.modulate.a = 0.0
	caja.scale = Vector2(0.92, 0.92)
	var t = create_tween().set_parallel()
	t.tween_property(raiz, "modulate:a", 1.0, 0.18)
	t.tween_property(caja, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_foco_silencioso = true
	botones[0].grab_focus()
	_foco_silencioso = false


func cerrar():
	if not abierto:
		return
	abierto = false
	raiz.visible = false
	get_tree().paused = false
	Sonido.atenuar_musica(false)
	Sonido.tocar("ui_cancelar", -2.0, 0.03)


func _reiniciar():
	abierto = false
	raiz.visible = false
	Sonido.atenuar_musica(false)
	Sonido.tocar("ui_confirmar", -1.0, 0.03)
	var partida = get_tree().get_first_node_in_group("partida")
	if partida != null:
		partida.reiniciar()
	else:
		Engine.time_scale = 1.0
		get_tree().paused = false
		get_tree().reload_current_scene()


func _ir_al_menu():
	abierto = false
	raiz.visible = false
	Sonido.atenuar_musica(false)
	Sonido.tocar("ui_confirmar", -1.0, 0.03)
	var partida = get_tree().get_first_node_in_group("partida")
	if partida != null and partida.has_method("ir_al_menu"):
		partida.ir_al_menu()
	else:
		Engine.time_scale = 1.0
		get_tree().paused = false
		get_tree().change_scene_to_file("res://menu_principal.tscn")


func _alternar_sonido():
	var silenciado = Sonido.alternar_silencio()
	_actualizar_sonido_btn()
	if not silenciado:
		Sonido.tocar("ui_confirmar", -2.0, 0.03)


func _actualizar_sonido_btn():
	if btn_sonido != null:
		btn_sonido.text = "SONIDO: OFF" if Sonido.esta_silenciado() else "SONIDO: ON"


func _al_foco_boton():
	if abierto and not _foco_silencioso:
		Sonido.tocar("ui_mover", -4.0, 0.03)


func _salir():
	get_tree().quit()


func _process(delta):
	tiempo += delta
	if abierto:
		llama.queue_redraw()
		vineta.queue_redraw()


func _actualizar_info():
	var lineas = []
	var etapas = get_tree().get_first_node_in_group("etapas")
	if etapas != null:
		lineas.append(etapas.panel_etapa.text)
		lineas.append(etapas.panel_objetivo.text)
	var partida = get_tree().get_first_node_in_group("partida")
	if partida != null:
		var s = int(partida.tiempo)
		lineas.append("Tiempo restante  %d:%02d" % [s / 60, s % 60])
	info.text = "\n".join(lineas)


func _armar():
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(raiz)
	fondo.color = Color(0.02, 0.01, 0.04, 0.78)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.add_child(fondo)

	# Vineta pixelada: rectangulos morados escalonados de 4px.
	vineta.set_anchors_preset(Control.PRESET_FULL_RECT)
	vineta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vineta.draw.connect(_dibujar_vineta)
	raiz.add_child(vineta)

	var centro = CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.add_child(centro)

	caja.add_theme_stylebox_override("panel", UiPixel.panel("oro", 18))
	caja.custom_minimum_size = Vector2(460, 0)
	caja.resized.connect(func(): caja.pivot_offset = (caja.size * 0.5).floor())
	centro.add_child(caja)

	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	caja.add_child(col)

	# Llamita pixelada animada arriba del titulo.
	llama.custom_minimum_size = Vector2(0, 48)
	llama.draw.connect(_dibujar_llama)
	col.add_child(llama)

	var titulo = _texto("PAUSA", 40, DORADO)
	col.add_child(titulo)
	var sub = _texto("LUZ AGONIZANTE", 14, SUBTEXTO)
	col.add_child(sub)

	var raya = UiPixel.separador(true)
	raya.custom_minimum_size = Vector2(0, 8)
	col.add_child(raya)

	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiPixel.estilizar_label(info, 16, TEXTO)
	col.add_child(info)

	var lista = [
		["REANUDAR", cerrar],
		["REINICIAR", _reiniciar],
		["MENÚ PRINCIPAL", _ir_al_menu],
		["SONIDO: ON", _alternar_sonido],
	]
	if not OS.has_feature("web"):   # en el navegador no se puede cerrar la pestaña desde el juego
		lista.append(["SALIR", _salir])

	for par in lista:
		var b = UiPixel.crear_boton(par[0], 20)
		b.custom_minimum_size = Vector2(0, 46)
		b.pressed.connect(par[1])
		b.focus_entered.connect(_al_foco_boton)
		b.mouse_entered.connect(func():
			if abierto:
				b.grab_focus())
		col.add_child(b)
		botones.append(b)
		if par[1] == _alternar_sonido:
			btn_sonido = b
			_actualizar_sonido_btn()

	var ayuda = _texto("ESC: reanudar  ·  FLECHAS: elegir  ·  ENTER: aceptar", 12, SUBTEXTO)
	col.add_child(ayuda)
	var controles = _texto("A/D moverse · ESPACIO saltar · SHIFT esquivar · J atacar · K estallido · M mapa", 12, Color(DORADO, 0.85))
	controles.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(controles)

	UiPixel.aplicar_pixel(raiz)


func _texto(t, tam, color):
	var l = Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiPixel.estilizar_label(l, tam, color)
	return l


func _dibujar_vineta():
	var r = vineta.get_rect()
	var a = 0.22 + 0.06 * sin(tiempo * 2.0)
	for i in 10:
		var g = float(i * 8)
		var w = float(floori((r.size.x - g * 2.0) / 4.0) * 4)
		var h = float(floori((r.size.y - g * 2.0) / 4.0) * 4)
		if w <= 0.0 or h <= 0.0:
			break
		var alfa_q = floorf(a * (1.0 - float(i) / 10.0) * 0.4 * 8.0) / 8.0
		vineta.draw_rect(Rect2(g, g, w, h), Color(MORADO, alfa_q), false, 4.0)


# Llama pixel-art en rejilla de 4px (sin poligonos suavizados).
func _dibujar_llama():
	var px = 4.0
	var cx = floorf((llama.size.x * 0.5) / px) * px
	var base_y = floorf((llama.size.y - 4.0) / px) * px
	var cuadro = int(floor(tiempo * 8.0)) % 4
	var paleta = {
		"B": LLAMA_BASE,
		"N": LLAMA_NARANJA,
		"O": LLAMA_ORO,
		"C": LLAMA_CENTRO,
	}
	var fotogramas = [
		[
			"....O....",
			"...NO....",
			"...OON...",
			"..NOOON..",
			"..NOCON..",
			".NOCCCON.",
			".NOCCCON.",
			".NOOOOON.",
			"..NBBBN..",
			"...BBB...",
		],
		[
			"...O.....",
			"....ON...",
			"...NOO...",
			"..NOOON..",
			"..NOCON..",
			".NOCCCON.",
			".NOCCCON.",
			".NOOOOON.",
			"..NBBBN..",
			"...BBB...",
		],
		[
			".....O...",
			"...NO....",
			"...OON...",
			"..NOOON..",
			"..NOCON..",
			".NOCCCON.",
			".NOCCCON.",
			".NOOOOON.",
			"..NBBBN..",
			"...BBB...",
		],
		[
			"....O....",
			"...NOO...",
			"...OON...",
			"..NOOON..",
			"..NOCON..",
			".NOCCCON.",
			".NOCCCON.",
			".NOOOOON.",
			"..NBBBN..",
			"...BBB...",
		],
	]
	var matriz = fotogramas[cuadro]
	var filas = matriz.size()
	for r in filas:
		var linea: String = matriz[r]
		var gy = filas - 1 - r
		for c in linea.length():
			var ch := linea[c]
			if ch == ".":
				continue
			var gx = c - 4
			llama.draw_rect(Rect2(cx + gx * px, base_y - gy * px, px, px), paleta[ch])
	# Chispa pixelada ascendente
	var chispa_y = 9 + (cuadro % 3)
	var chispa_x = -1 if cuadro < 2 else 1
	llama.draw_rect(Rect2(cx + chispa_x * px, base_y - chispa_y * px, px, px), LLAMA_CENTRO)
