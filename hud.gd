extends CanvasLayer

# El HUD no guarda la vida, solo la muestra.
@onready var barra = $Vida
@onready var lenta = $Lenta      # la barra blanca de atras: baja despacio y muestra lo perdido
@onready var numero = $Numero
@onready var texto_zona = $Zona
@onready var borde = $Borde      # bordes de pantalla: rojos al golpe, oscuros en la oscuridad
@onready var fin = $Fin
var salud = null
var pj = null
var relleno: StyleBoxTexture = null
var tiempo = 0.0
var rojo = 0.0                   # cuanto rojo queda del ultimo golpe (0.7 -> 0 en 0.3 s)

# Lo que baja la barra blanca por segundo.
@export var rapidez_lenta = 40.0
# Con menos de esto la barra parpadea en rojo.
@export var vida_baja = 30.0

const DORADO = Color("#F2C14E")
const GRIS = Color("#8A93B8")
const MORADO = Color("#6B3FA0")
const ROJO = Color("#E8433A")
const OSCURO = Color(0.08, 0.02, 0.15)

var emblema: PanelContainer = null
var zona_caja: PanelContainer = null
var zona_icono: TextureRect = null
var ico_antorcha: Texture2D = null
var ico_sello: Texture2D = null
var _ultima_zona := ""

var fin_overlay: Control = null
var fin_panel: PanelContainer = null
var fin_icono: TextureRect = null
var fin_titulo: Label = null
var fin_sep: TextureRect = null
var fin_detalle: Label = null
var fin_mejor: Label = null
var btn_reintentar: Button = null
var btn_menu: Button = null
var _fin_foco_silencioso := false


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	# La Partida lo busca por el grupo para mostrar el final.
	add_to_group("hud")
	ico_antorcha = UiPixel.tex("ico_antorcha")
	ico_sello = UiPixel.tex("ico_sello")
	_estilizar_barra()
	_armar_emblema_y_zona()
	_armar_fin()
	UiPixel.aplicar_pixel(self)

	pj = get_tree().get_first_node_in_group("jugador")
	if pj != null:
		salud = pj.get_node_or_null("Salud")
	if salud != null:
		salud.cambio.connect(mostrar)
		salud.golpeado.connect(_al_golpe)
		barra.max_value = maxf(salud.vida_inicial, salud.vida)
		lenta.max_value = barra.max_value
		lenta.value = salud.vida
		# Al empezar todavia no hay golpes: se muestra la vida inicial.
		mostrar(salud.vida)


func _estilizar_barra():
	lenta.add_theme_stylebox_override("background", UiPixel.barra_fondo())
	lenta.add_theme_stylebox_override("fill", UiPixel.barra_relleno(Color(1, 1, 1, 0.88)))
	barra.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	relleno = UiPixel.barra_relleno(DORADO).duplicate()
	barra.add_theme_stylebox_override("fill", relleno)
	UiPixel.estilizar_label(numero, 16, Color("#ECE8DF"), true)
	UiPixel.estilizar_label(texto_zona, 16, Color("#ECE8DF"), true)


func _armar_emblema_y_zona():
	emblema = PanelContainer.new()
	emblema.name = "Emblema"
	emblema.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emblema.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	emblema.offset_left = 20.0
	emblema.offset_top = -114.0
	emblema.offset_right = 54.0
	emblema.offset_bottom = -80.0
	emblema.add_theme_stylebox_override("panel", UiPixel.panel("oro", 4))
	var ico := TextureRect.new()
	ico.texture = UiPixel.tex("ico_llama")
	ico.custom_minimum_size = Vector2(24, 24)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emblema.add_child(ico)
	add_child(emblema)
	move_child(emblema, lenta.get_index())

	zona_caja = PanelContainer.new()
	zona_caja.name = "ZonaCaja"
	zona_caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zona_caja.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	zona_caja.offset_left = 20.0
	zona_caja.offset_top = -148.0
	zona_caja.offset_right = 150.0
	zona_caja.offset_bottom = -120.0
	zona_caja.add_theme_stylebox_override("panel", UiPixel.panel("piedra", 6))
	add_child(zona_caja)
	move_child(zona_caja, texto_zona.get_index())

	zona_icono = TextureRect.new()
	zona_icono.name = "ZonaIcono"
	zona_icono.texture = ico_antorcha
	zona_icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	zona_icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	zona_icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zona_icono.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	zona_icono.offset_left = 28.0
	zona_icono.offset_top = -142.0
	zona_icono.offset_right = 44.0
	zona_icono.offset_bottom = -126.0
	add_child(zona_icono)
	move_child(zona_icono, texto_zona.get_index())


func _armar_fin():
	fin.visible = false
	var fin_capa := CanvasLayer.new()
	fin_capa.name = "FinCapa"
	fin_capa.layer = 9
	fin_capa.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(fin_capa)

	fin_overlay = Control.new()
	fin_overlay.name = "FinOverlay"
	fin_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	fin_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	fin_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	fin_overlay.visible = false
	fin_capa.add_child(fin_overlay)

	var fondo := ColorRect.new()
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.color = Color(0.02, 0.01, 0.04, 0.78)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	fin_overlay.add_child(fondo)

	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fin_overlay.add_child(centro)

	fin_panel = PanelContainer.new()
	fin_panel.custom_minimum_size = Vector2(460, 0)
	fin_panel.add_theme_stylebox_override("panel", UiPixel.panel("oro", 20))
	centro.add_child(fin_panel)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 12)
	fin_panel.add_child(col)

	var ico_centro := CenterContainer.new()
	col.add_child(ico_centro)
	fin_icono = TextureRect.new()
	fin_icono.custom_minimum_size = Vector2(48, 48)
	fin_icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fin_icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico_centro.add_child(fin_icono)

	fin_titulo = Label.new()
	fin_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiPixel.estilizar_label(fin_titulo, 44, DORADO, true)
	col.add_child(fin_titulo)

	fin_sep = UiPixel.separador(true)
	col.add_child(fin_sep)

	fin_detalle = Label.new()
	fin_detalle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiPixel.estilizar_label(fin_detalle, 20, Color("#ECE8DF"), true)
	col.add_child(fin_detalle)

	fin_mejor = Label.new()
	fin_mejor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiPixel.estilizar_label(fin_mejor, 16, DORADO, true)
	fin_mejor.visible = false
	col.add_child(fin_mejor)

	var sep := Control.new()
	sep.custom_minimum_size = Vector2(0, 6)
	col.add_child(sep)

	var botones := HBoxContainer.new()
	botones.alignment = BoxContainer.ALIGNMENT_CENTER
	botones.add_theme_constant_override("separation", 16)
	col.add_child(botones)

	btn_reintentar = UiPixel.crear_boton("REINTENTAR", 18)
	btn_reintentar.custom_minimum_size = Vector2(180, 46)
	btn_reintentar.pressed.connect(_reintentar)
	botones.add_child(btn_reintentar)

	btn_menu = UiPixel.crear_boton("MENÚ PRINCIPAL", 18)
	btn_menu.custom_minimum_size = Vector2(210, 46)
	btn_menu.pressed.connect(_ir_al_menu)
	botones.add_child(btn_menu)

	for b in [btn_reintentar, btn_menu]:
		b.focus_entered.connect(_al_foco_fin)
		b.mouse_entered.connect(func():
			if fin_overlay != null and fin_overlay.visible:
				b.grab_focus())

	UiPixel.aplicar_pixel(fin_overlay)


func mostrar(vida):
	barra.value = vida
	numero.text = str(roundi(vida)) + " / " + str(roundi(barra.max_value))
	# Si se cura, la blanca sube de una vez.
	if vida > lenta.value:
		lenta.value = vida


# Solo los golpes de enemigos (la oscuridad no llama esto).
func _al_golpe(_danio, _fuente = null):
	rojo = 0.7
	if pj != null:
		Efectos.chispas(pj.get_parent(), pj.global_position + Vector3(0, 1.0, 0), ROJO, 14)


# En la luz la vida no cambia y no llega la senal: la zona se mira cada cuadro.
func _process(delta):
	if salud == null:
		return
	tiempo += delta
	lenta.value = move_toward(lenta.value, salud.vida, rapidez_lenta * delta)
	rojo = maxf(rojo - delta * 0.7 / 0.3, 0.0)

	var color = DORADO
	var oscuro = 0.0
	if salud.en_luz > 0:
		texto_zona.text = "A SALVO" if salud.vida >= salud.vida_inicial else "A SALVO  ·  CURANDO +" + str(roundi(salud.regen_luz)) + "/s"
		zona_icono.texture = ico_antorcha
		zona_icono.modulate = Color.WHITE
	elif salud.en_penumbra > 0:
		color = GRIS
		oscuro = 0.4
		texto_zona.text = "PENUMBRA  -" + str(roundi(salud.penumbra)) + "/s"
		zona_icono.texture = ico_sello
		zona_icono.modulate = GRIS.lightened(0.3)
	else:
		color = MORADO
		# Late: para que se note que algo esta pasando.
		oscuro = 0.75 + 0.2 * sin(tiempo * 6.0)
		texto_zona.text = "OSCURIDAD  -" + str(roundi(salud.oscuridad)) + "/s"
		zona_icono.texture = ico_sello
		zona_icono.modulate = MORADO.lightened(0.35)

	texto_zona.add_theme_color_override("font_color", color.lightened(0.3))
	if texto_zona.text != _ultima_zona:
		_ultima_zona = texto_zona.text
		var w = ceilf(UiPixel.fuente().get_string_size(_ultima_zona, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
		zona_caja.offset_right = 20.0 + maxf(96.0, float(ceili(w) + 40))

	# Vida baja: la barra parpadea en rojo dos veces por segundo.
	if salud.vida > 0 and salud.vida < vida_baja and fmod(tiempo, 0.5) < 0.25:
		relleno.modulate_color = ROJO
	else:
		relleno.modulate_color = color

	# El golpe le gana a la zona: el rojo se ve aunque este a oscuras.
	var tinte = OSCURO.lerp(ROJO, clampf(rojo / 0.4, 0.0, 1.0) if rojo > 0 else 0.0)
	tinte.a = maxf(oscuro, rojo)
	borde.modulate = tinte


# Lo llama la Partida al terminar. El HUD no decide quien gana, solo lo muestra.
func mostrar_fin(titulo, detalle, color, gano = null):
	var es_victoria: bool = (str(titulo).to_upper() == "GANASTE") if gano == null else bool(gano)
	fin.text = str(titulo) + "\n" + str(detalle)
	fin.visible = false
	visible = true

	fin_panel.add_theme_stylebox_override("panel", UiPixel.panel("oro" if es_victoria else "jefe", 20))
	fin_icono.texture = UiPixel.tex("ico_llama" if es_victoria else "ico_craneo")
	fin_titulo.text = str(titulo)
	UiPixel.estilizar_label(fin_titulo, 44, color, true)
	if fin_sep != null:
		fin_sep.texture = UiPixel.tex("separador_oro" if es_victoria else "separador_piedra")
	fin_detalle.text = str(detalle)

	var partida = get_tree().get_first_node_in_group("partida")
	var mejor_t := 0.0
	if partida != null and partida.mejor > 0.0:
		mejor_t = float(partida.mejor)
	if mejor_t > 0.0:
		fin_mejor.text = "MEJOR TIEMPO  %d:%02d" % [int(mejor_t) / 60, int(mejor_t) % 60]
		fin_mejor.visible = true
	else:
		fin_mejor.visible = false

	var etapas = get_tree().get_first_node_in_group("etapas")
	if etapas != null:
		etapas.caja_objetivo.visible = false
		etapas.aviso_caja.visible = false
	fin_overlay.visible = true
	_fin_foco_silencioso = true
	btn_reintentar.grab_focus()
	_fin_foco_silencioso = false


func _al_foco_fin():
	if fin_overlay != null and fin_overlay.visible and not _fin_foco_silencioso:
		Sonido.tocar("ui_mover", -4.0, 0.03)


func _unhandled_input(event):
	if fin_overlay == null or not fin_overlay.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R or event.is_action_pressed("ui_accept"):
			_reintentar()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			_ir_al_menu()
			get_viewport().set_input_as_handled()


func _reintentar():
	Sonido.tocar("ui_confirmar", -1.0, 0.03)
	var partida = get_tree().get_first_node_in_group("partida")
	if partida != null and partida.has_method("reiniciar"):
		partida.reiniciar()
	else:
		Engine.time_scale = 1.0
		get_tree().paused = false
		get_tree().reload_current_scene()


func _ir_al_menu():
	Sonido.tocar("ui_confirmar", -1.0, 0.03)
	var partida = get_tree().get_first_node_in_group("partida")
	if partida != null and partida.has_method("ir_al_menu"):
		partida.ir_al_menu()
	else:
		Engine.time_scale = 1.0
		get_tree().paused = false
		get_tree().change_scene_to_file("res://menu_principal.tscn")
