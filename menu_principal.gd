extends Control

# Menú principal pixel-art de Luz Agonizante.
# Columnas a la izquierda sobre el arco oscuro para dejar libres a Ceniza y los enemigos.

const PartidaScript = preload("res://partida.gd")

const COLOR_DORADO := Color("#F2C14E")
const COLOR_NARANJA := Color("#FF9A3C")
const COLOR_ROJO_BRASA := Color("#FF4A3D")
const COLOR_MORADO := Color("#6B3FA0")
const COLOR_TEXTO := Color("#ECE8DF")
const COLOR_PIE := Color("#B5AFC6")

const MARGEN_PARALLAX_X := 14.0
const MARGEN_PARALLAX_Y := 8.0

@onready var fondo: TextureRect = $Fondo

var capa_ambiente: Control = null
var modal_controles: ColorRect = null
var panel_controles: PanelContainer = null
var btn_jugar: Button = null
var btn_controles: Button = null
var btn_salir: Button = null
var btn_volver: Button = null
var btn_sonido: Button = null
var fade: ColorRect = null

var botones_menu: Array[Button] = []
var brasas: Array[Dictionary] = []
var motas_moradas: Array[Dictionary] = []
var tiempo := 0.0
var iniciando := false
var _foco_listo := false
var parallax_actual := Vector2.ZERO


func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fondo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED

	_construir_vineta()
	_construir_ambiente()
	_construir_columna_izquierda()
	_construir_footer()
	_construir_boton_sonido()
	_construir_modal_controles()
	_construir_fade()
	UiPixel.aplicar_pixel(self)

	_inicializar_particulas()
	Sonido.atenuar_musica(false)
	Sonido.reproducir_musica("menu", 0.8)
	if btn_jugar != null:
		btn_jugar.call_deferred("grab_focus")
	call_deferred("_activar_sonido_foco")


func _process(delta: float) -> void:
	tiempo += delta
	_actualizar_parallax(delta)
	_actualizar_particulas(delta)
	if capa_ambiente != null:
		capa_ambiente.queue_redraw()


func _input(evento: InputEvent) -> void:
	if iniciando:
		return
	if modal_controles != null and modal_controles.visible:
		if evento.is_action_pressed("pausa") or evento.is_action_pressed("ui_cancel"):
			_cerrar_controles()
			get_viewport().set_input_as_handled()
		return

	if botones_menu.is_empty():
		return

	if evento.is_action_pressed("move_up") or evento.is_action_pressed("ui_up"):
		_mover_foco(-1)
		get_viewport().set_input_as_handled()
	elif evento.is_action_pressed("move_down") or evento.is_action_pressed("ui_down"):
		_mover_foco(1)
		get_viewport().set_input_as_handled()


func _mover_foco(paso: int) -> void:
	var actual := get_viewport().gui_get_focus_owner()
	var indice := botones_menu.find(actual)
	if indice == -1:
		indice = 0
	else:
		indice = posmod(indice + paso, botones_menu.size())
	botones_menu[indice].grab_focus()


func _actualizar_parallax(delta: float) -> void:
	var tam := size
	if tam.x <= 0.0 or tam.y <= 0.0:
		return
	var raton := (get_viewport().get_mouse_position() / tam - Vector2(0.5, 0.5)) * 2.0
	var respira := Vector2(sin(tiempo * 0.65) * 1.5, cos(tiempo * 0.85) * 0.8)
	var objetivo := Vector2(
		clampf(-raton.x * 4.5 + respira.x, -6.0, 6.0),
		clampf(-raton.y * 2.2 + respira.y, -3.0, 3.0)
	)
	parallax_actual = parallax_actual.lerp(objetivo, minf(delta * 6.0, 1.0))
	var ox := floorf(parallax_actual.x)
	var oy := floorf(parallax_actual.y)
	fondo.offset_left = -MARGEN_PARALLAX_X + ox
	fondo.offset_right = MARGEN_PARALLAX_X + ox
	fondo.offset_top = -MARGEN_PARALLAX_Y + oy
	fondo.offset_bottom = MARGEN_PARALLAX_Y + oy


func _construir_vineta() -> void:
	var grad_izq := Gradient.new()
	grad_izq.offsets = PackedFloat32Array([0.0, 0.28, 0.52])
	grad_izq.colors = PackedColorArray([
		Color(0.03, 0.02, 0.06, 0.90),
		Color(0.03, 0.02, 0.06, 0.66),
		Color(0.03, 0.02, 0.06, 0.0),
	])
	var tex_izq := GradientTexture2D.new()
	tex_izq.gradient = grad_izq
	tex_izq.width = 256
	tex_izq.height = 1
	tex_izq.fill = GradientTexture2D.FILL_LINEAR
	tex_izq.fill_from = Vector2(0.0, 0.5)
	tex_izq.fill_to = Vector2(1.0, 0.5)

	var vineta_izq := TextureRect.new()
	vineta_izq.set_anchors_preset(Control.PRESET_FULL_RECT)
	vineta_izq.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vineta_izq.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vineta_izq.stretch_mode = TextureRect.STRETCH_SCALE
	vineta_izq.texture = tex_izq
	add_child(vineta_izq)

	var grad_abajo := Gradient.new()
	grad_abajo.offsets = PackedFloat32Array([0.0, 0.72, 1.0])
	grad_abajo.colors = PackedColorArray([
		Color(0.03, 0.02, 0.06, 0.0),
		Color(0.03, 0.02, 0.06, 0.0),
		Color(0.03, 0.02, 0.06, 0.80),
	])
	var tex_abajo := GradientTexture2D.new()
	tex_abajo.gradient = grad_abajo
	tex_abajo.width = 1
	tex_abajo.height = 128
	tex_abajo.fill = GradientTexture2D.FILL_LINEAR
	tex_abajo.fill_from = Vector2(0.5, 0.0)
	tex_abajo.fill_to = Vector2(0.5, 1.0)

	var vineta_abajo := TextureRect.new()
	vineta_abajo.set_anchors_preset(Control.PRESET_FULL_RECT)
	vineta_abajo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vineta_abajo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vineta_abajo.stretch_mode = TextureRect.STRETCH_SCALE
	vineta_abajo.texture = tex_abajo
	add_child(vineta_abajo)


func _construir_ambiente() -> void:
	capa_ambiente = Control.new()
	capa_ambiente.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa_ambiente.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_ambiente.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	capa_ambiente.draw.connect(_dibujar_ambiente)
	add_child(capa_ambiente)


func _construir_columna_izquierda() -> void:
	var columna := VBoxContainer.new()
	columna.anchor_left = 0.0
	columna.anchor_top = 0.5
	columna.anchor_right = 0.0
	columna.anchor_bottom = 0.5
	columna.offset_left = 48.0
	columna.offset_right = 448.0
	columna.offset_top = -190.0
	columna.offset_bottom = 190.0
	columna.grow_vertical = Control.GROW_DIRECTION_BOTH
	columna.add_theme_constant_override("separation", 12)
	add_child(columna)

	var fila_etiqueta := HBoxContainer.new()
	fila_etiqueta.add_theme_constant_override("separation", 10)
	fila_etiqueta.alignment = BoxContainer.ALIGNMENT_BEGIN
	columna.add_child(fila_etiqueta)

	var ico_llama := _crear_icono("ico_llama", 32)
	fila_etiqueta.add_child(ico_llama)

	var etiqueta := Label.new()
	etiqueta.text = "LA ÚLTIMA LLAMA · LAS RUINAS"
	etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiPixel.estilizar_label(etiqueta, 14, COLOR_DORADO)
	fila_etiqueta.add_child(etiqueta)

	var titulo := Label.new()
	titulo.text = "LUZ AGONIZANTE"
	UiPixel.estilizar_label(titulo, 40, COLOR_DORADO)
	columna.add_child(titulo)

	var regla := VBoxContainer.new()
	regla.add_theme_constant_override("separation", 0)
	columna.add_child(regla)

	var linea_oro := ColorRect.new()
	linea_oro.color = COLOR_DORADO
	linea_oro.custom_minimum_size = Vector2(0, 2)
	regla.add_child(linea_oro)

	var linea_morada := ColorRect.new()
	linea_morada.color = Color(COLOR_MORADO, 0.9)
	linea_morada.custom_minimum_size = Vector2(0, 2)
	regla.add_child(linea_morada)

	var panel_botones := PanelContainer.new()
	panel_botones.add_theme_stylebox_override("panel", UiPixel.panel("piedra", 14))
	columna.add_child(panel_botones)

	var lista_botones := VBoxContainer.new()
	lista_botones.add_theme_constant_override("separation", 12)
	panel_botones.add_child(lista_botones)

	btn_jugar = UiPixel.crear_boton("JUGAR", 22)
	btn_jugar.custom_minimum_size = Vector2(0, 50)
	btn_jugar.pressed.connect(_jugar)
	_registrar_boton_menu(lista_botones, btn_jugar)

	btn_controles = UiPixel.crear_boton("CONTROLES", 20)
	btn_controles.custom_minimum_size = Vector2(0, 46)
	btn_controles.pressed.connect(_abrir_controles)
	_registrar_boton_menu(lista_botones, btn_controles)

	if not OS.has_feature("web"):
		btn_salir = UiPixel.crear_boton("SALIR", 20)
		btn_salir.custom_minimum_size = Vector2(0, 46)
		btn_salir.pressed.connect(_salir)
		_registrar_boton_menu(lista_botones, btn_salir)


func _registrar_boton_menu(contenedor: VBoxContainer, boton: Button) -> void:
	boton.focus_entered.connect(_tocar_mover)
	boton.mouse_entered.connect(boton.grab_focus)
	contenedor.add_child(boton)
	botones_menu.append(boton)


func _activar_sonido_foco() -> void:
	_foco_listo = true


func _tocar_mover() -> void:
	if _foco_listo and not iniciando:
		Sonido.tocar("ui_mover", -4.0, 0.03)


func _construir_boton_sonido() -> void:
	btn_sonido = UiPixel.crear_boton("", 16)
	btn_sonido.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_sonido.offset_left = -210.0
	btn_sonido.offset_top = -62.0
	btn_sonido.offset_right = -24.0
	btn_sonido.offset_bottom = -20.0
	btn_sonido.pressed.connect(_alternar_sonido)
	btn_sonido.focus_entered.connect(_tocar_mover)
	btn_sonido.mouse_entered.connect(btn_sonido.grab_focus)
	_actualizar_sonido_btn()
	add_child(btn_sonido)


func _actualizar_sonido_btn() -> void:
	if btn_sonido != null:
		btn_sonido.text = "SONIDO: OFF" if Sonido.esta_silenciado() else "SONIDO: ON"


func _alternar_sonido() -> void:
	if iniciando:
		return
	var silenciado := Sonido.alternar_silencio()
	_actualizar_sonido_btn()
	if not silenciado:
		Sonido.tocar("ui_confirmar", -2.0, 0.03)


func _construir_footer() -> void:
	var pie := Label.new()
	pie.anchor_left = 0.0
	pie.anchor_top = 1.0
	pie.anchor_right = 0.0
	pie.anchor_bottom = 1.0
	pie.offset_left = 48.0
	pie.offset_top = -36.0
	pie.offset_right = 640.0
	pie.offset_bottom = -12.0
	pie.grow_vertical = Control.GROW_DIRECTION_BEGIN

	var partes: Array[String] = []
	if PartidaScript.mejor > 0.0:
		var seg := int(PartidaScript.mejor)
		partes.append("MEJOR TIEMPO: %d:%02d" % [seg / 60, seg % 60])
	partes.append("V2 · DEAD CELLS PIXEL UI")
	pie.text = "  ·  ".join(partes)
	UiPixel.estilizar_label(pie, 14, COLOR_PIE)
	add_child(pie)


func _construir_modal_controles() -> void:
	modal_controles = ColorRect.new()
	modal_controles.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_controles.color = Color(0.02, 0.01, 0.04, 0.82)
	modal_controles.mouse_filter = Control.MOUSE_FILTER_STOP
	modal_controles.visible = false
	add_child(modal_controles)

	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_controles.add_child(centro)

	panel_controles = PanelContainer.new()
	panel_controles.add_theme_stylebox_override("panel", UiPixel.panel("oro", 18))
	panel_controles.custom_minimum_size = Vector2(700, 0)
	panel_controles.resized.connect(func(): panel_controles.pivot_offset = panel_controles.size * 0.5)
	centro.add_child(panel_controles)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel_controles.add_child(col)

	var titulo := Label.new()
	titulo.text = "CONTROLES Y REGLAS"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiPixel.estilizar_label(titulo, 24, COLOR_DORADO)
	col.add_child(titulo)

	var sep := ColorRect.new()
	sep.color = Color(COLOR_DORADO, 0.5)
	sep.custom_minimum_size = Vector2(0, 2)
	col.add_child(sep)

	var filas := [
		["ico_ceniza", "A / D · FLECHAS", "Moverse"],
		["ico_salto", "ESPACIO", "Doble salto (en tabla: S + ESPACIO para bajar)"],
		["ico_daga", "J", "Combo de dagas x3 (rompe proyectiles)"],
		["ico_esquiva", "SHIFT", "Esquivar con invulnerabilidad"],
		["ico_estallido", "K", "Estallido de luz (se carga al golpear)"],
		["ico_craneo", "M  ·  ESC", "Mapa de las ruinas  ·  Pausa"],
	]
	for fila_data in filas:
		col.add_child(_crear_fila_control(fila_data[0], fila_data[1], fila_data[2]))

	var regla_box := PanelContainer.new()
	regla_box.add_theme_stylebox_override("panel", UiPixel.panel("piedra", 10))
	col.add_child(regla_box)

	var regla_fila := HBoxContainer.new()
	regla_fila.add_theme_constant_override("separation", 10)
	regla_fila.alignment = BoxContainer.ALIGNMENT_CENTER
	regla_box.add_child(regla_fila)

	regla_fila.add_child(_crear_icono("ico_antorcha", 24))

	var regla_lbl := Label.new()
	regla_lbl.text = "LA LUZ CURA (+4/s) · LA OSCURIDAD CONSUME (-8/s)"
	regla_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiPixel.estilizar_label(regla_lbl, 16, COLOR_DORADO)
	regla_fila.add_child(regla_lbl)

	btn_volver = UiPixel.crear_boton("VOLVER", 18)
	btn_volver.custom_minimum_size = Vector2(200, 44)
	btn_volver.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_volver.pressed.connect(_cerrar_controles)
	btn_volver.focus_entered.connect(_tocar_mover)
	btn_volver.mouse_entered.connect(btn_volver.grab_focus)
	col.add_child(btn_volver)


func _crear_fila_control(icono: String, tecla: String, desc: String) -> HBoxContainer:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 12)
	fila.alignment = BoxContainer.ALIGNMENT_BEGIN

	fila.add_child(_crear_icono(icono, 24))

	var lbl_tecla := Label.new()
	lbl_tecla.text = tecla
	lbl_tecla.custom_minimum_size = Vector2(180, 0)
	lbl_tecla.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiPixel.estilizar_label(lbl_tecla, 16, COLOR_DORADO)
	fila.add_child(lbl_tecla)

	var lbl_desc := Label.new()
	lbl_desc.text = desc
	lbl_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiPixel.estilizar_label(lbl_desc, 16, COLOR_TEXTO)
	fila.add_child(lbl_desc)
	return fila


func _crear_icono(nombre: String, tam_px: int) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = UiPixel.tex(nombre)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(tam_px, tam_px)
	return tr


func _construir_fade() -> void:
	fade = ColorRect.new()
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0.02, 0.01, 0.04, 0.0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)


func _inicializar_particulas() -> void:
	brasas.clear()
	for i in 34:
		var origen := i % 3
		var b := _nueva_brasa(origen)
		b["vida"] = randf() * float(b["max_vida"])
		brasas.append(b)

	motas_moradas.clear()
	for i in 12:
		motas_moradas.append({
			"nx": randf_range(0.68, 0.96),
			"ny": randf_range(0.24, 0.86),
			"fase": randf() * TAU,
			"vel": randf_range(0.8, 1.8),
			"tam": 2.0 if i % 2 == 0 else 4.0,
		})


func _nueva_brasa(origen: int) -> Dictionary:
	var colores := [COLOR_DORADO, COLOR_NARANJA, COLOR_ROJO_BRASA]
	var nx := 0.052
	var ny := 0.39
	if origen == 0:
		nx = randf_range(0.042, 0.064)
		ny = randf_range(0.36, 0.42)
	elif origen == 1:
		nx = randf_range(0.562, 0.588)
		ny = randf_range(0.36, 0.41)
	else:
		nx = randf_range(0.34, 0.55)
		ny = randf_range(0.55, 0.72)
	return {
		"origen": origen,
		"nx": nx,
		"ny": ny,
		"vx": randf_range(-0.012, 0.012),
		"vy": randf_range(-0.085, -0.035),
		"vida": 0.0,
		"max_vida": randf_range(1.2, 2.6),
		"tam": 2.0 if randf() < 0.65 else 4.0,
		"color": colores[randi() % colores.size()],
		"fase": randf() * TAU,
	}


func _actualizar_particulas(delta: float) -> void:
	for i in brasas.size():
		var b := brasas[i]
		b["vida"] += delta
		if b["vida"] >= b["max_vida"]:
			brasas[i] = _nueva_brasa(b["origen"])
			continue
		b["nx"] += (b["vx"] + sin(tiempo * 2.6 + b["fase"]) * 0.008) * delta
		b["ny"] += b["vy"] * delta


func _dibujar_ambiente() -> void:
	var tam := capa_ambiente.size
	if tam.x <= 0.0 or tam.y <= 0.0:
		return

	var ox := floorf(parallax_actual.x)
	var oy := floorf(parallax_actual.y)

	# Halos pixelados cuantizados en ambas antorchas
	for antorcha in [Vector2(0.052, 0.39), Vector2(0.575, 0.39)]:
		var cx := floorf((antorcha.x * tam.x + ox) * 0.5) * 2.0
		var cy := floorf((antorcha.y * tam.y + oy) * 0.5) * 2.0
		var pulso := 0.5 + 0.5 * sin(tiempo * 7.5 + antorcha.x * 13.0)
		for capa in [
			[56.0, 72.0, COLOR_NARANJA, 0.08 + pulso * 0.05],
			[34.0, 44.0, COLOR_DORADO, 0.14 + pulso * 0.08],
			[18.0, 24.0, Color("#FFE394"), 0.18 + pulso * 0.08],
		]:
			var w := float(capa[0])
			var h := float(capa[1])
			var a := floorf(float(capa[3]) * 8.0) / 8.0
			var c := Color(capa[2], a)
			capa_ambiente.draw_rect(Rect2(cx - w * 0.5, cy - h * 0.5, w, h), c)

	# Destellos morados sutiles en la bruma y el craneo de la derecha
	var craneo_x := floorf((0.752 * tam.x + ox) * 0.5) * 2.0
	var craneo_y := floorf((0.305 * tam.y + oy) * 0.5) * 2.0
	var halo_morado := floorf((0.10 + 0.05 * sin(tiempo * 3.1)) * 8.0) / 8.0
	capa_ambiente.draw_rect(Rect2(craneo_x - 32.0, craneo_y - 32.0, 64.0, 64.0), Color(COLOR_MORADO, halo_morado))

	for m in motas_moradas:
		var destello := 0.5 + 0.5 * sin(tiempo * m["vel"] + m["fase"])
		var a := floorf((0.12 + 0.25 * destello) * 8.0) / 8.0
		var mx := floorf((m["nx"] * tam.x + ox + sin(tiempo + m["fase"]) * 4.0) * 0.5) * 2.0
		var my := floorf((m["ny"] * tam.y + oy + cos(tiempo * 0.8 + m["fase"]) * 3.0) * 0.5) * 2.0
		capa_ambiente.draw_rect(Rect2(mx, my, m["tam"], m["tam"]), Color("#9E68FF", a))

	# Brasas cuadradas pixeladas
	for b in brasas:
		var t: float = b["vida"] / b["max_vida"]
		var alfa := 1.0 - maxf((t - 0.65) / 0.35, 0.0)
		var alfa_q := floorf(alfa * 6.0) / 6.0
		if alfa_q <= 0.0:
			continue
		var bx := floorf((b["nx"] * tam.x + ox) * 0.5) * 2.0
		var by := floorf((b["ny"] * tam.y + oy) * 0.5) * 2.0
		var ptam: float = b["tam"]
		capa_ambiente.draw_rect(Rect2(bx, by, ptam, ptam), Color(b["color"], alfa_q))


func _jugar() -> void:
	if iniciando:
		return
	iniciando = true
	Sonido.tocar("ui_confirmar", -1.0, 0.03)
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.25)
	tw.finished.connect(func(): get_tree().change_scene_to_file("res://main.tscn"))


func _abrir_controles() -> void:
	if iniciando:
		return
	Sonido.tocar("ui_confirmar", -1.0, 0.03)
	modal_controles.visible = true
	modal_controles.modulate.a = 0.0
	panel_controles.scale = Vector2(0.94, 0.94)
	var tw := create_tween().set_parallel()
	tw.tween_property(modal_controles, "modulate:a", 1.0, 0.14)
	tw.tween_property(panel_controles, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if btn_volver != null:
		_foco_listo = false
		btn_volver.call_deferred("grab_focus")
		call_deferred("_activar_sonido_foco")


func _cerrar_controles() -> void:
	if not modal_controles.visible:
		return
	Sonido.tocar("ui_cancelar", -1.0, 0.03)
	modal_controles.visible = false
	if btn_controles != null:
		_foco_listo = false
		btn_controles.call_deferred("grab_focus")
		call_deferred("_activar_sonido_foco")


func _salir() -> void:
	Sonido.tocar("ui_cancelar", -1.0, 0.03)
	get_tree().quit()
