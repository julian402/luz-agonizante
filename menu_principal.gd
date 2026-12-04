extends Node3D

# Menú principal 3D en vivo de Luz Agonizante.
# Ceniza enfrenta a los 4 enemigos en las ruinas góticas bajo una capa UI 100 % pixel-art.

const PartidaScript = preload("res://partida.gd")
const PROPORCIONES = preload("res://proporciones.gd")
const BUFANDA = preload("res://bufanda.gd")
const TEXTURA_CENIZA = preload("res://Assets/Personajes/Ceniza/ceniza_dc.png")

const COLOR_DORADO := Color("#F2C14E")
const COLOR_NARANJA := Color("#FF9A3C")
const COLOR_ROJO_BRASA := Color("#FF4A3D")
const COLOR_MORADO := Color("#6B3FA0")
const COLOR_TEXTO := Color("#ECE8DF")
const COLOR_PIE := Color("#B5AFC6")

const CAM_BASE_POS := Vector3(0.0, 2.05, 8.6)
const CAM_OBJETIVO := Vector3(-0.35, 1.55, 0.0)
const OCULTAR_CENIZA := ["1H_Crossbow", "2H_Crossbow", "Throwable"]
const BAYER_4X4: Array[float] = [
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0,
]

@onready var camara: Camera3D = $Camera3D
@onready var raiz_ui: Control = $UI/RaizUI
@onready var ceniza: CharacterBody3D = $Personajes/Ceniza
@onready var ceniza_modelo: Node3D = $Personajes/Ceniza/Modelo
@onready var carronero_modelo: Node3D = $Personajes/Carronero/Modelo
@onready var escupidor: Node3D = $Personajes/Escupidor
@onready var escupidor_modelo: Node3D = $Personajes/Escupidor/Modelo
@onready var coloso_modelo: Node3D = $Personajes/Coloso/Modelo
@onready var espectro: Node3D = $Personajes/Espectro
@onready var espectro_modelo: Node3D = $Personajes/Espectro/Modelo
@onready var espectro_luz: OmniLight3D = $Personajes/Espectro/Luz

var esqueleto_ceniza: Skeleton3D = null
var hueso_cabeza := -1
var pose_cabeza := Transform3D.IDENTITY
var llama_ceniza: CPUParticles3D = null
var luz_llama_ceniza: OmniLight3D = null
var dagas_ceniza: Array[ShaderMaterial] = []
var espectro_base_y := 2.65
var espectro_base_rot_y := 0.0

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
var tiempo := 0.0
var iniciando := false
var _foco_listo := false
var cam_offset := Vector2.ZERO


func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false

	_preparar_camara()
	_preparar_antorchas()
	_preparar_ceniza()
	_preparar_enemigos()

	raiz_ui.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_construir_vineta()
	_construir_ambiente()
	_construir_columna_izquierda()
	_construir_footer()
	_construir_boton_sonido()
	_construir_modal_controles()
	_construir_fade()
	UiPixel.aplicar_pixel(raiz_ui)

	_inicializar_particulas()
	Sonido.atenuar_musica(false)
	Sonido.reproducir_musica("menu", 0.8)
	if btn_jugar != null:
		btn_jugar.call_deferred("grab_focus")
	call_deferred("_activar_sonido_foco")


func _process(delta: float) -> void:
	tiempo += delta
	_actualizar_camara(delta)
	_actualizar_ceniza()
	_actualizar_espectro()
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


func _preparar_camara() -> void:
	if camara == null:
		return
	camara.fov = 42.0
	camara.look_at_from_position(CAM_BASE_POS, CAM_OBJETIVO, Vector3.UP)


func _actualizar_camara(delta: float) -> void:
	if camara == null:
		return
	var vp := get_viewport()
	var tam := vp.get_visible_rect().size
	var raton := Vector2.ZERO
	if tam.x > 0.0 and tam.y > 0.0:
		raton = (vp.get_mouse_position() / tam - Vector2(0.5, 0.5)) * 2.0
		raton = raton.clamp(Vector2(-1.0, -1.0), Vector2(1.0, 1.0))

	var respira := Vector2(sin(tiempo * 0.65) * 0.028, cos(tiempo * 0.85) * 0.022)
	var objetivo := Vector2(
		clampf(raton.x * 0.18 + respira.x, -0.20, 0.20),
		clampf(-raton.y * 0.08 + respira.y, -0.10, 0.10)
	)
	cam_offset = cam_offset.lerp(objetivo, minf(delta * 4.5, 1.0))
	var pos := CAM_BASE_POS + Vector3(cam_offset.x, cam_offset.y, 0.0)
	var mira := CAM_OBJETIVO + Vector3(cam_offset.x * 0.15, cam_offset.y * 0.10, 0.0)
	camara.look_at_from_position(pos, mira, Vector3.UP)


func _preparar_antorchas() -> void:
	for nombre in ["AntorchaIzq", "AntorchaDer"]:
		var antorcha := get_node_or_null("Escenario3D/Arquitectura/" + nombre)
		if antorcha == null:
			continue
		for area_nombre in ["ZonaLuz", "ZonaPenumbra"]:
			var area := antorcha.get_node_or_null(area_nombre) as Area3D
			if area != null:
				area.monitoring = false
				area.monitorable = false
		for borde_nombre in ["BordeLuzIzq", "BordeLuzDer"]:
			var borde := antorcha.get_node_or_null(borde_nombre) as Node3D
			if borde != null:
				borde.visible = false


func _preparar_ceniza() -> void:
	if ceniza == null or ceniza_modelo == null:
		return
	ceniza.basis = Basis.looking_at(Vector3(1.0, 0.0, 0.22).normalized())
	ceniza.velocity = Vector3(1.8, 0.0, 0.0)
	ceniza_modelo.transform.basis = Basis.from_scale(Vector3(-0.74, 0.9, -0.74))

	for n in OCULTAR_CENIZA:
		var arma := ceniza_modelo.find_child(n, true, false)
		if arma != null:
			arma.visible = false

	Estilo.aplicar(ceniza_modelo, COLOR_NARANJA, Color.WHITE, 0.02, TEXTURA_CENIZA)

	var esqueletos := ceniza_modelo.find_children("*", "Skeleton3D", true, false)
	if not esqueletos.is_empty():
		esqueleto_ceniza = esqueletos[0] as Skeleton3D
		var prop := PROPORCIONES.new()
		esqueleto_ceniza.add_child(prop)
		hueso_cabeza = esqueleto_ceniza.find_bone("head")
		if hueso_cabeza >= 0:
			pose_cabeza = esqueleto_ceniza.get_bone_global_pose(hueso_cabeza)
		prop.modification_processed.connect(func():
			if esqueleto_ceniza != null and hueso_cabeza >= 0:
				pose_cabeza = esqueleto_ceniza.get_bone_global_pose(hueso_cabeza)
		)

	for n in ["Knife", "Knife_Offhand"]:
		var d := ceniza_modelo.find_child(n, true, false) as MeshInstance3D
		if d == null or d.mesh == null or d.mesh.get_surface_count() == 0:
			continue
		var mat := d.get_surface_override_material(0)
		if mat == null:
			continue
		var copia := mat.duplicate() as ShaderMaterial
		d.set_surface_override_material(0, copia)
		if copia != null:
			copia.set_shader_parameter("tinte", Color(1.0, 0.68, 0.35))
			copia.set_shader_parameter("emision", Color(1.0, 0.35, 0.05) * 0.95)
			dagas_ceniza.append(copia)

	_crear_llama_ceniza()

	if esqueleto_ceniza != null and hueso_cabeza >= 0:
		var buf := BUFANDA.new()
		buf.pj = ceniza
		buf.ancla = func(): return _punto_cabeza_ceniza(0.05) + Vector3(0.0, 0.0, 0.3)
		ceniza.add_child(buf)

	var anim := ceniza_modelo.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if anim != null and anim.has_animation("Idle"):
		anim.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
		anim.play("Idle")


func _punto_cabeza_ceniza(alto: float, atras: float = 0.0) -> Vector3:
	if esqueleto_ceniza == null:
		return ceniza.global_position + Vector3(0.0, 1.5 + alto, atras)
	return esqueleto_ceniza.global_transform * pose_cabeza * Vector3(0.0, alto, atras)


func _crear_llama_ceniza() -> void:
	var p := CPUParticles3D.new()
	p.amount = 32
	p.lifetime = 0.65
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 22.0
	p.gravity = Vector3(0.0, 1.5, 0.0)
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 1.05
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.07
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.1
	var curva := Curve.new()
	curva.add_point(Vector2(0.0, 1.0))
	curva.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curva
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.85, 0.4, 1.0))
	grad.set_color(1, Color(1.0, 0.3, 0.05, 0.0))
	p.color_ramp = grad
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var q := QuadMesh.new()
	q.size = Vector2(0.10, 0.10)
	q.material = m
	p.mesh = q
	p.top_level = true
	ceniza.add_child(p)
	llama_ceniza = p

	luz_llama_ceniza = OmniLight3D.new()
	luz_llama_ceniza.light_color = Color(1.0, 0.55, 0.2)
	luz_llama_ceniza.omni_range = 1.8
	p.add_child(luz_llama_ceniza)
	p.global_position = _punto_cabeza_ceniza(0.82)


func _actualizar_ceniza() -> void:
	if llama_ceniza != null:
		llama_ceniza.global_position = _punto_cabeza_ceniza(0.82)
	if luz_llama_ceniza != null:
		var parpadeo := 1.0 + 0.15 * sin(tiempo * 23.0) + 0.1 * sin(tiempo * 51.0)
		luz_llama_ceniza.light_energy = 0.65 * parpadeo
	var pulso_daga := 0.85 + 0.20 * sin(tiempo * 3.4)
	for m in dagas_ceniza:
		m.set_shader_parameter("emision", Color(1.0, 0.35, 0.05) * pulso_daga)


func _preparar_enemigos() -> void:
	var carronero := get_node_or_null("Personajes/Carronero") as Node3D
	if carronero != null:
		carronero.basis = Basis.looking_at(Vector3(-1.0, 0.0, 0.25).normalized())
	if carronero_modelo != null:
		Esqueleto.preparar(carronero_modelo, Color("#FF8A3D"), 8.0)
		_reproducir_idle_skel(carronero_modelo, 1.0, 0.25)

	if escupidor != null:
		escupidor.basis = Basis.looking_at(Vector3(-1.0, 0.0, 0.20).normalized())
	if escupidor_modelo != null:
		Esqueleto.preparar(escupidor_modelo, Color("#7CFF4F"))
		_reproducir_idle_skel(escupidor_modelo, 0.95, 0.95)
		var luz_veneno := OmniLight3D.new()
		luz_veneno.light_color = Color("#7CFF4F")
		luz_veneno.light_energy = 0.9
		luz_veneno.omni_range = 2.4
		luz_veneno.shadow_enabled = false
		var sk_esc := escupidor_modelo.find_child("Skeleton3D", true, false) as Skeleton3D
		if sk_esc != null and sk_esc.find_bone("mixamorig_RightHand") >= 0:
			var hueso := BoneAttachment3D.new()
			hueso.bone_name = "mixamorig_RightHand"
			sk_esc.add_child(hueso)
			hueso.add_child(luz_veneno)
		else:
			luz_veneno.position = Vector3(0.0, 1.3, 0.35)
			escupidor.add_child(luz_veneno)

	var coloso := get_node_or_null("Personajes/Coloso") as Node3D
	if coloso != null:
		coloso.basis = Basis.looking_at(Vector3(-1.0, 0.0, 0.15).normalized())
	if coloso_modelo != null:
		Esqueleto.preparar(coloso_modelo, Color("#FF3B30"), 9.0, 0.35, 0.045)
		_reproducir_idle_skel(coloso_modelo, 0.75, 1.6)

	if espectro != null and espectro_modelo != null:
		espectro_base_y = espectro.position.y
		espectro_base_rot_y = -0.45
		espectro.rotation.y = espectro_base_rot_y
		Estilo.aplicar(espectro_modelo, Color("#9B5CFF"), Color(0.9, 0.85, 1.0), 0.03, null, null, 1.4)


func _reproducir_idle_skel(modelo: Node3D, rapidez: float, fase: float) -> void:
	var anim := modelo.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if anim == null or not anim.has_animation("Idle"):
		return
	var clip := anim.get_animation("Idle")
	clip.loop_mode = Animation.LOOP_LINEAR
	anim.speed_scale = rapidez
	anim.play("Idle")
	var dur := clip.length
	if dur > 0.01:
		anim.seek(fmod(fase, dur), true)


func _actualizar_espectro() -> void:
	if espectro == null:
		return
	espectro.position.y = espectro_base_y + sin(tiempo * 2.1) * 0.16
	espectro.rotation.y = espectro_base_rot_y + sin(tiempo * 1.15) * 0.12
	if espectro_luz != null:
		espectro_luz.light_energy = 0.8 + 0.2 * sin(tiempo * 3.8)


func _mover_foco(paso: int) -> void:
	var actual := get_viewport().gui_get_focus_owner()
	var indice := botones_menu.find(actual)
	if indice == -1:
		indice = 0
	else:
		indice = posmod(indice + paso, botones_menu.size())
	botones_menu[indice].grab_focus()


func _construir_vineta() -> void:
	# Banda izquierda con tramado Bayer 4x4 (grilla 4px) para dar lectura perfecta al menú sin tapar la escena 3D.
	var w := 320
	var h := 180
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var base := Color(0.031, 0.024, 0.059, 1.0)
	for py in h:
		var v := float(py) / float(h)
		for px in w:
			var u := float(px) / float(w)
			var alfa_izq := 0.0
			if u < 0.45:
				var t := clampf((u - 0.28) / (0.45 - 0.28), 0.0, 1.0)
				alfa_izq = lerpf(0.94, 0.0, t)
			var alfa_abajo := 0.0
			if v > 0.86:
				var tb := clampf((v - 0.86) / 0.14, 0.0, 1.0)
				alfa_abajo = lerpf(0.0, 0.68, tb)
			var densidad := maxf(alfa_izq, alfa_abajo)
			var umbral: float = (BAYER_4X4[(py % 4) * 4 + (px % 4)] + 0.5) / 16.0
			var alfa := 0.0
			if densidad > 0.88:
				alfa = 0.90
			elif densidad > 0.02:
				var nivel := clampf(densidad * 1.05, 0.0, 1.0)
				alfa = 0.78 if nivel > umbral else (0.38 if nivel * 1.3 > umbral else 0.0)
			img.set_pixel(px, py, Color(base.r, base.g, base.b, alfa))

	var tex_dither := ImageTexture.create_from_image(img)
	var banda := TextureRect.new()
	banda.name = "BandaPixel"
	banda.set_anchors_preset(Control.PRESET_FULL_RECT)
	banda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banda.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	banda.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	banda.stretch_mode = TextureRect.STRETCH_SCALE
	banda.texture = tex_dither
	raiz_ui.add_child(banda)


func _construir_ambiente() -> void:
	capa_ambiente = Control.new()
	capa_ambiente.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa_ambiente.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa_ambiente.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	capa_ambiente.draw.connect(_dibujar_ambiente)
	raiz_ui.add_child(capa_ambiente)


func _construir_columna_izquierda() -> void:
	var columna := VBoxContainer.new()
	columna.anchor_left = 0.0
	columna.anchor_top = 0.5
	columna.anchor_right = 0.0
	columna.anchor_bottom = 0.5
	columna.offset_left = 48.0
	columna.offset_right = 438.0
	columna.offset_top = -195.0
	columna.offset_bottom = 195.0
	columna.grow_vertical = Control.GROW_DIRECTION_BOTH
	columna.add_theme_constant_override("separation", 12)
	raiz_ui.add_child(columna)

	var fila_etiqueta := HBoxContainer.new()
	fila_etiqueta.add_theme_constant_override("separation", 10)
	fila_etiqueta.alignment = BoxContainer.ALIGNMENT_BEGIN
	columna.add_child(fila_etiqueta)

	fila_etiqueta.add_child(_crear_icono("ico_llama", 32))

	var etiqueta := Label.new()
	etiqueta.text = "LA ÚLTIMA LLAMA · LAS RUINAS"
	etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiPixel.estilizar_label(etiqueta, 14, COLOR_DORADO)
	fila_etiqueta.add_child(etiqueta)

	var titulo := Label.new()
	titulo.text = "LUZ AGONIZANTE"
	UiPixel.estilizar_label(titulo, 40, COLOR_DORADO)
	columna.add_child(titulo)

	columna.add_child(UiPixel.separador(true))

	var panel_botones := PanelContainer.new()
	panel_botones.add_theme_stylebox_override("panel", UiPixel.panel("piedra", 16))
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
	raiz_ui.add_child(btn_sonido)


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
		partes.append("MEJOR TIEMPO  %d:%02d" % [seg / 60, seg % 60])
	partes.append("LUZ AGONIZANTE · V2")
	pie.text = "  ·  ".join(partes)
	UiPixel.estilizar_label(pie, 14, COLOR_PIE)
	raiz_ui.add_child(pie)


func _construir_modal_controles() -> void:
	modal_controles = ColorRect.new()
	modal_controles.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_controles.color = Color(0.02, 0.01, 0.04, 0.82)
	modal_controles.mouse_filter = Control.MOUSE_FILTER_STOP
	modal_controles.visible = false
	raiz_ui.add_child(modal_controles)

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

	col.add_child(UiPixel.separador(true))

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
	raiz_ui.add_child(fade)


func _inicializar_particulas() -> void:
	brasas.clear()
	for i in 20:
		var b := _nueva_brasa()
		b["vida"] = randf() * float(b["max_vida"])
		brasas.append(b)


func _nueva_brasa() -> Dictionary:
	var colores := [COLOR_DORADO, COLOR_NARANJA, COLOR_ROJO_BRASA]
	return {
		"nx": randf_range(0.04, 0.94),
		"ny": randf_range(0.45, 0.96),
		"vx": randf_range(-0.010, 0.010),
		"vy": randf_range(-0.065, -0.025),
		"vida": 0.0,
		"max_vida": randf_range(1.6, 3.2),
		"tam": 2.0 if randf() < 0.7 else 4.0,
		"color": colores[randi() % colores.size()],
		"fase": randf() * TAU,
	}


func _actualizar_particulas(delta: float) -> void:
	for i in brasas.size():
		var b := brasas[i]
		b["vida"] += delta
		if b["vida"] >= b["max_vida"]:
			brasas[i] = _nueva_brasa()
			continue
		b["nx"] += (b["vx"] + sin(tiempo * 2.4 + b["fase"]) * 0.006) * delta
		b["ny"] += b["vy"] * delta


func _dibujar_ambiente() -> void:
	var tam := capa_ambiente.size
	if tam.x <= 0.0 or tam.y <= 0.0:
		return
	for b in brasas:
		var t: float = b["vida"] / b["max_vida"]
		var alfa := 1.0 - maxf((t - 0.65) / 0.35, 0.0)
		var alfa_q := floorf(alfa * 6.0) / 6.0
		if alfa_q <= 0.0:
			continue
		var bx := floorf(b["nx"] * tam.x * 0.5) * 2.0
		var by := floorf(b["ny"] * tam.y * 0.5) * 2.0
		var ptam: float = b["tam"]
		capa_ambiente.draw_rect(Rect2(bx, by, ptam, ptam), Color(b["color"], alfa_q * 0.65))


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
