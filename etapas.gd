extends Node

# Las etapas de la partida: Tumbas -> Catacumbas -> Guardia -> Trono (jefe).
# Cada etapa tiene un objetivo. Al cumplirlo se rompe el Sello de luz que cierra la siguiente,
# la camara se aleja para mostrarla y aparece su titulo. La ultima es la Sombra Madre.
# Si Ceniza muere, la partida vuelve a empezar desde la Etapa 1 con todos los enemigos otra vez.

const SELLO = preload("res://sello.gd")
const LLAVE = preload("res://llave.tscn")
const DORADO = Color("#F2C14E")
const ROJO = Color("#E8433A")

# vista: lo que muestra la camara alejada (x, y, ancho, alto en metros).
# sellos: los que se rompen al TERMINAR esta etapa (centro x, y, ancho, alto).
const ETAPAS = [
	{
		"numero": "ETAPA 1", "nombre": "LAS TUMBAS",
		"objetivo": "Vence al Coloso de la Cripta y toma su llave",
		"tipo": "guardian", "guardian": "ColosoCripta", "llave_nombre": "Llave de la Cripta",
		"vista": Rect2(0, -19, 76.8, 29), "inicio": Vector3(6.4, 0.1, 0),
		"sellos": [[58.88, 4.75, 0.6, 9.5], [72.32, -9.75, 0.6, 8.5]],
	},
	{
		"numero": "ETAPA 2", "nombre": "LAS CATACUMBAS",
		"objetivo": "Derrota a %d enemigos de las catacumbas",
		"tipo": "matar", "meta": 6,
		"vista": Rect2(56.32, -19, 112.64, 47), "inicio": Vector3(61.44, 0.1, 0),
		"sellos": [[166.4, 4.25, 0.6, 8.5], [166.4, -9.75, 0.6, 8.5]],
	},
	{
		"numero": "ETAPA 3", "nombre": "LA GUARDIA",
		"objetivo": "Vence al Guardián y toma la Llave del Trono",
		"tipo": "guardian", "guardian": "ColosoMuralla", "llave_nombre": "Llave del Trono",
		"vista": Rect2(161.28, -21, 87.04, 31), "inicio": Vector3(170.24, 0.1, 0),
		"sellos": [[234.56, -19.5, 17.28, 0.6]],
	},
	{
		"numero": "ETAPA FINAL", "nombre": "EL TRONO DE LA SOMBRA",
		"objetivo": "Derrota a la Sombra Madre",
		"tipo": "jefe",
		"vista": Rect2(122.88, -30, 128, 13), "inicio": Vector3(234.24, -27.9, 0),
		"sellos": [],
	},
]

@export var intro = true          # cinematica al empezar
@export var espera_saltar = 0.8   # segundos antes de poder saltar la cinematica

var actual = 0
var sellos = []                   # por etapa: lista de sellos
var enemigos = []                 # por etapa: enemigos que habia al empezar
var llave = null
var guardian = null
var pos_guardian = Vector3.ZERO
var jefe = null
var hecho = false
var _musica_jefe_puesta = false
var jugador = null
var camara = null
var entorno = null
var cinematica = null             # el Tween de la cinematica, o null
var t_cinematica = 0.0
var reloj = 0.0

# Interfaz (se arma en codigo).
var capa = CanvasLayer.new()
var panel_etapa = Label.new()
var panel_objetivo = Label.new()
var titulo = Label.new()
var subtitulo = Label.new()
var texto_obj = Label.new()
var franja_arriba = ColorRect.new()
var franja_abajo = ColorRect.new()
var saltar_txt = Label.new()
var barra_jefe = ProgressBar.new()
var caja_objetivo = PanelContainer.new()   # recuadro del objetivo (arriba a la izquierda)
var aviso = Label.new()                    # "OBJETIVO" grande al centro
var aviso_txt = Label.new()
var aviso_caja = PanelContainer.new()
var ultimo_texto = ""
var ultima_base = ""
var sin_avance = 0.0                       # segundos sin que cambie el objetivo
const RECORDAR_CADA = 90.0
var nombre_jefe = Label.new()
var cabecera_jefe = HBoxContainer.new()
var aviso_icono = TextureRect.new()


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("etapas")
	_armar_interfaz()
	await get_tree().process_frame
	jugador = get_tree().get_first_node_in_group("jugador")
	camara = get_viewport().get_camera_3d()
	var we = get_tree().current_scene.find_child("WorldEnvironment", true, false)
	if we != null:
		entorno = we.environment
	var nivel = get_tree().current_scene.get_node_or_null("Nivel")
	# Sellos de cada etapa.
	for i in ETAPAS.size():
		var lista = []
		for s in ETAPAS[i]["sellos"]:
			var sello = SELLO.new()
			sello.name = "Sello%d" % (i + 1)
			nivel.add_child(sello)
			sello.armar(Vector2(s[0], s[1]), Vector2(s[2], s[3]))
			lista.append(sello)
		sellos.append(lista)
		enemigos.append([])
	# Enemigos de cada etapa (para contar los que caen).
	for e in get_tree().get_nodes_in_group("enemigos"):
		enemigos[etapa_de(e.global_position)].append(e)
	for m in get_tree().get_nodes_in_group("meta"):
		jefe = m
	# Siempre se empieza desde la Etapa 1 (sin puntos de control).
	empezar_etapa(0)
	if intro:
		mostrar_cinematica(actual, null)
	Sonido.atenuar_musica(false)
	Sonido.reproducir_musica("ruinas", 0.8)


# En que etapa queda un punto del mapa.
func etapa_de(p):
	if p.y < -19.0:
		return 3 if p.x >= 122.0 else 0
	if p.x < 58.88 and p.y > -5.0:
		return 0
	if p.x < 72.32 and p.y <= -5.0:
		return 0
	if p.x < 166.4:
		return 1
	return 2


func empezar_etapa(i):
	actual = i
	hecho = false
	llave = null
	guardian = null
	var e = ETAPAS[i]
	if e["tipo"] == "guardian":
		# El guardian de la etapa: al caer suelta la llave.
		guardian = get_tree().current_scene.get_node("Nivel").find_child(e["guardian"], true, false)
		if guardian != null:
			pos_guardian = guardian.global_position
	if e["tipo"] == "llave":
		_soltar_llave(e["llave"], "Llave de la Cripta")
	actualizar_panel()


func _soltar_llave(pos, nombre):
	llave = LLAVE.instantiate()
	llave.nombre = nombre
	# La posicion va ANTES de add_child: la llave guarda su altura en _ready para flotar.
	llave.position = pos   # Nivel esta en el origen: local = global
	get_tree().current_scene.get_node("Nivel").add_child(llave)
	llave.recogida.connect(completar)


func _process(delta):
	reloj += delta
	if cinematica != null:
		# Saltar la cinematica: solo con ESPACIO y despues de un rato
		# (si no, el mismo golpe o salto con el que se tomo la llave la cortaba al instante).
		t_cinematica += delta
		if t_cinematica >= espera_saltar and Input.is_action_just_pressed("saltar"):
			cinematica.custom_step(100.0)
		return
	if get_tree().paused or hecho:
		_actualizar_jefe()
		return
	sin_avance += delta
	if sin_avance >= RECORDAR_CADA:
		sin_avance = 0.0
		mostrar_aviso("RECUERDA")
		_destellar(false)
	var e = ETAPAS[actual]
	match e["tipo"]:
		"matar":
			if caidos(actual) >= e["meta"]:
				completar()
		"guardian":
			if guardian != null:
				if _vivo(guardian):
					pos_guardian = guardian.global_position
				elif llave == null:
					# El Guardian cae y suelta la llave.
					_soltar_llave(pos_guardian + Vector3(0, 1.2, 0), e["llave_nombre"])
					guardian = null
	actualizar_panel()
	_actualizar_jefe()


# Donde esta lo que hay que hacer ahora (para el mapa), o null.
func objetivo_pos():
	if hecho:
		return null
	if llave != null and is_instance_valid(llave):
		return llave.global_position
	match ETAPAS[actual]["tipo"]:
		"guardian":
			if guardian != null and _vivo(guardian):
				return guardian.global_position + Vector3(0, 1.5, 0)
		"jefe":
			if jefe != null and _vivo(jefe):
				return jefe.global_position + Vector3(0, 2.0, 0)
	return null


# Enemigos de la etapa actual que siguen vivos (el mapa los marca en la etapa de "derrota N").
func enemigos_vivos():
	return enemigos[actual].filter(func(e): return _vivo(e))


func _vivo(n):
	return is_instance_valid(n) and not n.get("muerto")


func caidos(i):
	var n = 0
	for en in enemigos[i]:
		if not _vivo(en):
			n += 1
	return n


func actualizar_panel():
	var e = ETAPAS[actual]
	panel_etapa.text = e["numero"] + "  ·  " + e["nombre"]
	var t = e["objetivo"]
	match e["tipo"]:
		"llave":
			t += "   (0/1)" if not hecho else "   (1/1)"
		"matar":
			t = t % e["meta"] + "   (%d/%d)" % [mini(caidos(actual), e["meta"]), e["meta"]]
		"guardian":
			if guardian == null and llave != null and is_instance_valid(llave):
				t = "¡Toma la " + e["llave_nombre"] + "!"
	panel_objetivo.text = "◆ " + t
	panel_objetivo.add_theme_color_override("font_color", Color(0.6, 1, 0.6) if hecho else Color("#ECE8DF"))
	if panel_objetivo.text != ultimo_texto:
		var base = panel_objetivo.text.get_slice("   (", 0)
		var grande = base != ultima_base
		ultimo_texto = panel_objetivo.text
		ultima_base = base
		sin_avance = 0.0
		_destellar(grande)


# El recuadro del objetivo destella al cambiar. Si cambio la tarea (no solo el contador),
# tambien sale el aviso grande al centro.
func _destellar(grande):
	caja_objetivo.pivot_offset = Vector2(0, floorf(caja_objetivo.size.y * 0.5))
	var t = create_tween()
	t.tween_property(caja_objetivo, "self_modulate", Color(2.2, 1.8, 0.8), 0.12)
	t.parallel().tween_property(caja_objetivo, "scale", Vector2(1.08, 1.08), 0.12)
	t.tween_property(caja_objetivo, "self_modulate", Color.WHITE, 0.6)
	t.parallel().tween_property(caja_objetivo, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK)
	if grande and cinematica == null and not get_tree().paused:
		mostrar_aviso()


# "OBJETIVO" grande en el centro unos segundos (al empezar la etapa, al cambiar la tarea y como recordatorio).
func mostrar_aviso(titulo_aviso = "OBJETIVO"):
	if hecho and actual == ETAPAS.size() - 1:
		return
	if llave != null and is_instance_valid(llave):
		aviso_icono.texture = UiPixel.tex("ico_llave")
	elif actual == ETAPAS.size() - 1:
		aviso_icono.texture = UiPixel.tex("ico_jefe")
	else:
		aviso_icono.texture = UiPixel.tex("ico_llama")
	aviso.text = "◆  " + titulo_aviso + "  ◆"
	aviso_txt.text = panel_objetivo.text.trim_prefix("◆ ")
	aviso_caja.modulate.a = 0.0
	aviso_caja.visible = true
	aviso_caja.scale = Vector2(0.9, 0.9)
	var t = create_tween()
	t.tween_property(aviso_caja, "modulate:a", 1.0, 0.25)
	t.parallel().tween_property(aviso_caja, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(2.2)
	t.tween_property(aviso_caja, "modulate:a", 0.0, 0.5)
	t.tween_callback(func(): aviso_caja.visible = false)


# Objetivo cumplido: se rompen los sellos, Ceniza se cura y gana vida, y la camara muestra la siguiente.
func completar():
	if hecho:
		return
	hecho = true
	actualizar_panel()
	var siguiente = actual + 1
	if siguiente >= ETAPAS.size():
		return
	var salud = jugador.get_node_or_null("Salud") if jugador != null else null
	if salud != null:
		salud.curar(salud.vida_inicial)   # se llena, pero el maximo sigue en 100
	var rotos = sellos[actual]
	empezar_etapa(siguiente)
	# Si se cumplio en el aire (tomar la llave saltando, matar en un combo aereo), espera a que Ceniza
	# toque el piso: la cinematica pausa todo y si no se quedaba flotando hasta el final.
	var espera = 0.0
	while jugador != null and is_instance_valid(jugador) and not jugador.is_on_floor() and espera < 2.5:
		await get_tree().physics_frame
		espera += get_physics_process_delta_time()
	mostrar_cinematica(siguiente, rotos)


# Cinematica sin zoom alejado: primer plano atmosferico al iniciar (etapa 1) o ruptura cercana del sello
# con presentacion del titulo de la siguiente etapa, conservando siempre la luz y niebla reales.
func mostrar_cinematica(i, rotos):
	if camara == null:
		return
	get_tree().paused = true
	_mostrar_hud(false)
	var e = ETAPAS[i]
	titulo.text = e["numero"]
	subtitulo.text = e["nombre"]
	texto_obj.text = panel_objetivo.text
	for n in [titulo, subtitulo, texto_obj, saltar_txt]:
		n.modulate.a = 0.0
	var desde = camara.global_position
	var t = create_tween()
	cinematica = t
	t_cinematica = 0.0
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	franja_arriba.visible = true
	franja_abajo.visible = true
	franja_abajo.position.y = get_viewport().get_visible_rect().size.y
	t.tween_property(franja_arriba, "size:y", 70.0, 0.35)
	t.parallel().tween_property(franja_abajo, "position:y", get_viewport().get_visible_rect().size.y - 70.0, 0.35)
	if rotos != null and not rotos.is_empty():
		var s = rotos[0]
		t.tween_property(camara, "global_position", s.global_position + Vector3(0.0, 0.6, 12.2), 0.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		t.tween_callback(func():
			for r in rotos:
				if is_instance_valid(r):
					r.abrir(false, self)
			Efectos.temblar(jugador, 0.2, 0.3))
		t.tween_interval(0.75)
		t.tween_property(titulo, "modulate:a", 1.0, 0.3)
		t.tween_property(subtitulo, "modulate:a", 1.0, 0.3)
		t.tween_property(texto_obj, "modulate:a", 1.0, 0.3)
		t.parallel().tween_property(saltar_txt, "modulate:a", 0.7, 0.3).set_delay(0.3)
		t.parallel().tween_property(camara, "global_position", desde, 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		t.tween_interval(0.85)
	else:
		camara.global_position = desde + Vector3(0.0, 0.15, -1.6)
		t.tween_property(camara, "global_position", desde, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(titulo, "modulate:a", 1.0, 0.35).set_delay(0.15)
		t.parallel().tween_property(subtitulo, "modulate:a", 1.0, 0.4).set_delay(0.3)
		t.parallel().tween_property(texto_obj, "modulate:a", 1.0, 0.35).set_delay(0.45)
		t.parallel().tween_property(saltar_txt, "modulate:a", 0.7, 0.35).set_delay(0.6)
		t.tween_interval(1.5)
	t.tween_property(titulo, "modulate:a", 0.0, 0.28)
	t.parallel().tween_property(subtitulo, "modulate:a", 0.0, 0.28)
	t.parallel().tween_property(texto_obj, "modulate:a", 0.0, 0.28)
	t.parallel().tween_property(saltar_txt, "modulate:a", 0.0, 0.28)
	t.tween_property(franja_arriba, "size:y", 0.0, 0.3)
	t.parallel().tween_property(franja_abajo, "position:y", get_viewport().get_visible_rect().size.y, 0.3)
	t.finished.connect(func():
		cinematica = null
		# Por si se salto: deja todo como estaba.
		for r in (rotos if rotos != null else []):
			if is_instance_valid(r) and not r.abierto:
				r.abrir(true)
		camara.global_position = desde
		franja_arriba.visible = false
		franja_abajo.visible = false
		franja_arriba.size.y = 0.0
		_mostrar_hud(true)
		get_tree().paused = false
		sin_avance = 0.0
		if not (hecho and i == ETAPAS.size() - 1):
			mostrar_aviso())


func _mostrar_hud(si):
	caja_objetivo.visible = si
	if not si:
		aviso_caja.visible = false
	for g in ["hud", "mapa"]:
		var n = get_tree().get_first_node_in_group(g)
		if n != null:
			n.visible = si


func _actualizar_jefe():
	var ver = jefe != null and _vivo(jefe) and actual == ETAPAS.size() - 1 and jugador != null \
		and jefe.global_position.distance_to(jugador.global_position) < 22.0 and cinematica == null
	barra_jefe.visible = ver
	cabecera_jefe.visible = ver
	nombre_jefe.visible = ver
	if ver:
		if not _musica_jefe_puesta:
			_musica_jefe_puesta = true
			Sonido.reproducir_musica("jefe", 1.2)
		barra_jefe.max_value = jefe.vida_max
		barra_jefe.value = maxf(jefe.vida, 0.0)
		if jefe.get("fase2"):
			nombre_jefe.text = "SOMBRA MADRE  ·  FURIA ABISAL"
			nombre_jefe.add_theme_color_override("font_color", Color("#FFD07A"))
			var pulso = 0.5 + 0.5 * sin(reloj * 6.0)
			barra_jefe.self_modulate = Color(1.0, 0.76, 0.42).lerp(Color(1.25, 0.55, 0.55), pulso)
		else:
			nombre_jefe.text = "SOMBRA MADRE"
			nombre_jefe.add_theme_color_override("font_color", Color(1, 0.78, 0.72))
			barra_jefe.self_modulate = Color.WHITE


func _armar_interfaz():
	capa.layer = 4
	capa.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(capa)
	# Recuadro del objetivo, arriba a la izquierda (la vida y la zona van abajo): marco pixelado dorado.
	caja_objetivo.add_theme_stylebox_override("panel", UiPixel.panel("oro", 10))
	caja_objetivo.position = Vector2(20, 20)
	caja_objetivo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja_objetivo.add_child(col)
	UiPixel.estilizar_label(panel_etapa, 14, DORADO, true)
	UiPixel.estilizar_label(panel_objetivo, 18, Color("#ECE8DF"), true)
	panel_etapa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_objetivo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(panel_etapa)
	col.add_child(panel_objetivo)
	capa.add_child(caja_objetivo)
	# Aviso grande arriba al centro, en marco pixelado dorado.
	var fila = CenterContainer.new()
	fila.set_anchors_preset(Control.PRESET_TOP_WIDE)
	fila.anchor_top = 0.2
	fila.anchor_bottom = 0.2
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(fila)
	aviso_caja.add_theme_stylebox_override("panel", UiPixel.panel("oro", 16))
	aviso_caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aviso_caja.resized.connect(func(): aviso_caja.pivot_offset = (aviso_caja.size * 0.5).floor())
	aviso_caja.visible = false
	fila.add_child(aviso_caja)
	var col_aviso = VBoxContainer.new()
	col_aviso.add_theme_constant_override("separation", 6)
	col_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aviso_caja.add_child(col_aviso)
	var aviso_ico_wrap = CenterContainer.new()
	aviso_ico_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aviso_icono.texture = UiPixel.tex("ico_llama")
	aviso_icono.custom_minimum_size = Vector2(24, 24)
	aviso_icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	aviso_icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	aviso_icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aviso_ico_wrap.add_child(aviso_icono)
	col_aviso.add_child(aviso_ico_wrap)
	UiPixel.estilizar_label(aviso, 18, DORADO, true)
	aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col_aviso.add_child(aviso)
	var aviso_sep = UiPixel.separador(true)
	aviso_sep.custom_minimum_size = Vector2(0, 8)
	col_aviso.add_child(aviso_sep)
	UiPixel.estilizar_label(aviso_txt, 24, Color("#ECE8DF"), true)
	aviso_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aviso_txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col_aviso.add_child(aviso_txt)
	# Franjas de cine con borde pixelado doble escalonado (4px oscuro + 2px oro + 2px ambar).
	for f in [franja_arriba, franja_abajo]:
		f.color = Color("#0B0912")
		f.clip_contents = true
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.size = Vector2(4000, 70)
		f.visible = false
		capa.add_child(f)
	for banda in [[-8.0, -6.0, Color("#9A631B")], [-6.0, -4.0, DORADO], [-4.0, 0.0, Color("#0B0912")]]:
		var trim_arriba = ColorRect.new()
		trim_arriba.color = banda[2]
		trim_arriba.mouse_filter = Control.MOUSE_FILTER_IGNORE
		trim_arriba.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		trim_arriba.offset_top = banda[0]
		trim_arriba.offset_bottom = banda[1]
		franja_arriba.add_child(trim_arriba)
	for banda in [[0.0, 4.0, Color("#0B0912")], [4.0, 6.0, DORADO], [6.0, 8.0, Color("#9A631B")]]:
		var trim_abajo = ColorRect.new()
		trim_abajo.color = banda[2]
		trim_abajo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		trim_abajo.set_anchors_preset(Control.PRESET_TOP_WIDE)
		trim_abajo.offset_top = banda[0]
		trim_abajo.offset_bottom = banda[1]
		franja_abajo.add_child(trim_abajo)
	franja_arriba.size.y = 0.0
	franja_abajo.position.y = 4000.0
	# Titulo grande al centro.
	for par in [[titulo, 30, DORADO, 0.36], [subtitulo, 60, Color("#ECE8DF"), 0.43], [texto_obj, 22, Color(0.9, 0.9, 1.0), 0.55]]:
		var l = par[0]
		UiPixel.estilizar_label(l, par[1], par[2], true)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.set_anchors_preset(Control.PRESET_TOP_WIDE)
		l.anchor_top = par[3]
		l.anchor_bottom = par[3]
		l.modulate.a = 0.0
		capa.add_child(l)
	UiPixel.estilizar_label(saltar_txt, 16, Color(1, 1, 1, 0.85), true)
	saltar_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	saltar_txt.text = "ESPACIO: saltar"
	saltar_txt.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	saltar_txt.position = Vector2(-180, -55)
	saltar_txt.modulate.a = 0.0
	capa.add_child(saltar_txt)
	# Barra del jefe arriba al centro (estilo pixel oscuro).
	barra_jefe.add_theme_stylebox_override("background", UiPixel.barra_fondo())
	barra_jefe.add_theme_stylebox_override("fill", UiPixel.barra_relleno(ROJO))
	barra_jefe.show_percentage = false
	barra_jefe.set_anchors_preset(Control.PRESET_CENTER_TOP)
	barra_jefe.size = Vector2(560, 20)
	barra_jefe.position = Vector2(-280, 46)
	barra_jefe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra_jefe.visible = false
	capa.add_child(barra_jefe)
	cabecera_jefe.set_anchors_preset(Control.PRESET_CENTER_TOP)
	cabecera_jefe.alignment = BoxContainer.ALIGNMENT_CENTER
	cabecera_jefe.add_theme_constant_override("separation", 10)
	cabecera_jefe.size = Vector2(560, 28)
	cabecera_jefe.position = Vector2(-280, 14)
	cabecera_jefe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cabecera_jefe.visible = false
	var ico_jefe = TextureRect.new()
	ico_jefe.texture = UiPixel.tex("ico_jefe")
	ico_jefe.custom_minimum_size = Vector2(24, 24)
	ico_jefe.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico_jefe.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico_jefe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cabecera_jefe.add_child(ico_jefe)
	UiPixel.estilizar_label(nombre_jefe, 20, Color(1, 0.78, 0.72), true)
	nombre_jefe.text = "SOMBRA MADRE"
	nombre_jefe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nombre_jefe.visible = false
	cabecera_jefe.add_child(nombre_jefe)
	capa.add_child(cabecera_jefe)
	UiPixel.aplicar_pixel(capa)
