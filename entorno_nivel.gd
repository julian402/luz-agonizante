extends Node

# Mejoras ambientales y de legibilidad del nivel (sin tocar scripts existentes):
# - Resalta todas las plataformas atravesables (capa 2) con moldura frontal y soportes inferiores.
# - Ajusta suave los colores de luz ambiental y niebla por bioma, con aviso pixelado al cambiar de zona.
# - Hace interactivo el cofre secreto de la Boveda (CofreBoveda) con aura, particulas y mejora permanente.

const DORADO := Color("#F2C14E")
const COLOR_TRIM := Color(0.62, 0.72, 0.88, 0.78)
const DIST_PARTICULAS_SQ := 784.0   # 28 m^2

var jugador: Node3D = null
var nivel: Node3D = null
var entorno: Environment = null
var etapas: Node = null

var _trim_material: StandardMaterial3D = null
var _bracket_mesh: BoxMesh = null

var _zona_actual: String = ""
var _toast_capa: CanvasLayer = null
var _toast_panel: PanelContainer = null
var _toast_label: Label = null
var _toast_tween: Tween = null

var _cofre: Node3D = null
var _cofre_luz: OmniLight3D = null
var _cofre_particulas: CPUParticles3D = null
var _cofre_area: Area3D = null
var _boveda_abierta: bool = false


func _ready() -> void:
	_armar_toast_ui()
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var escena := get_tree().current_scene
	if escena == null:
		escena = get_parent()
	jugador = get_tree().get_first_node_in_group("jugador")
	nivel = escena.get_node_or_null("Nivel")
	etapas = get_tree().get_first_node_in_group("etapas")
	var we := escena.find_child("WorldEnvironment", true, false)
	if we != null:
		entorno = we.environment

	if nivel != null:
		_decorar_plataformas_capa2()
		_preparar_cofre_boveda()

	if jugador != null:
		_zona_actual = zona_de(jugador.global_position)["nombre"]


func _process(delta: float) -> void:
	if jugador == null or not is_instance_valid(jugador):
		return

	if _cofre_particulas != null and is_instance_valid(_cofre_particulas) and not _boveda_abierta:
		var dist_sq := jugador.global_position.distance_squared_to(_cofre_particulas.global_position)
		_cofre_particulas.emitting = dist_sq <= DIST_PARTICULAS_SQ

	var z := zona_de(jugador.global_position)
	if entorno != null:
		var peso := clampf(delta * 2.2, 0.0, 1.0)
		entorno.ambient_light_color = entorno.ambient_light_color.lerp(z["ambient"], peso)
		entorno.fog_light_color = entorno.fog_light_color.lerp(z["fog"], peso)

	var en_pausa := get_tree().paused or (etapas != null and etapas.get("cinematica") != null)
	if not en_pausa and z["nombre"] != _zona_actual:
		_zona_actual = z["nombre"]
		_mostrar_toast(_zona_actual, z["toast"])


# Clasifica la posicion (x, y) en uno de los 6 biomas conectados.
func zona_de(pos: Vector3) -> Dictionary:
	if pos.y < -19.0:
		return {
			"nombre": "EL TRONO DE LA SOMBRA",
			"ambient": Color("#2D101B"),
			"fog": Color("#16050B"),
			"toast": Color("#F06A7E"),
		}
	if pos.x < 56.5 and pos.y <= -5.0:
		return {
			"nombre": "CRIPTA OSCURA",
			"ambient": Color("#11142D"),
			"fog": Color("#060616"),
			"toast": Color("#8C9EFF"),
		}
	if pos.x >= 56.5 and pos.x < 130.0 and pos.y <= -6.0:
		return {
			"nombre": "ALCANTARILLAS MUSGOSAS",
			"ambient": Color("#102A22"),
			"fog": Color("#051610"),
			"toast": Color("#6BE3A4"),
		}
	if pos.x >= 46.0 and pos.x < 130.0 and pos.y > 8.0:
		return {
			"nombre": "EL CAMPANARIO",
			"ambient": Color("#16223C"),
			"fog": Color("#091122"),
			"toast": Color("#88BFFF"),
		}
	if pos.x >= 130.0:
		return {
			"nombre": "MURALLAS DEL ABISMO",
			"ambient": Color("#221434"),
			"fog": Color("#0D0618"),
			"toast": Color("#C58FFF"),
		}
	return {
		"nombre": "LAS TUMBAS",
		"ambient": Color("#191B30"),
		"fog": Color("#0A0914"),
		"toast": Color("#B8C4E8"),
	}


func _material_trim() -> StandardMaterial3D:
	if _trim_material == null:
		_trim_material = StandardMaterial3D.new()
		_trim_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_trim_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_trim_material.albedo_color = COLOR_TRIM
	return _trim_material


func _malla_soporte() -> BoxMesh:
	if _bracket_mesh == null:
		_bracket_mesh = BoxMesh.new()
		_bracket_mesh.size = Vector3(0.16, 0.14, 0.14)
		_bracket_mesh.material = _material_trim()
	return _bracket_mesh


func _decorar_plataformas_capa2() -> void:
	var mat := _material_trim()
	var soporte_mesh := _malla_soporte()
	for sb in nivel.find_children("*", "StaticBody3D", true, false):
		if sb.collision_layer != 2:
			continue
		var cs_box: CollisionShape3D = null
		for c in sb.find_children("*", "CollisionShape3D", true, false):
			if c.shape is BoxShape3D:
				cs_box = c
				break
		if cs_box == null:
			continue
		var box := cs_box.shape as BoxShape3D
		var sz := box.size * cs_box.scale
		var offset := cs_box.position
		# Posicion +Z sobre el borde visual del bloque de piedra (minimo box.size.z * 0.5 + 0.02).
		var z_frente := maxf(sz.z * 0.5 + 0.02, 1.515)

		var liston_sup := MeshInstance3D.new()
		liston_sup.name = "TrimSuperior"
		var m_sup := BoxMesh.new()
		m_sup.size = Vector3(sz.x, 0.055, 0.05)
		m_sup.material = mat
		liston_sup.mesh = m_sup
		liston_sup.position = offset + Vector3(0.0, sz.y * 0.5 - 0.02, z_frente)
		liston_sup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sb.add_child(liston_sup)

		var liston_inf := MeshInstance3D.new()
		liston_inf.name = "TrimInferior"
		var m_inf := BoxMesh.new()
		m_inf.size = Vector3(sz.x, 0.035, 0.04)
		m_inf.material = mat
		liston_inf.mesh = m_inf
		liston_inf.position = offset + Vector3(0.0, -sz.y * 0.5 - 0.18, z_frente - 0.02)
		liston_inf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sb.add_child(liston_inf)

		var n_soportes := clampi(roundi(sz.x / 2.6), 2, 7)
		for i in n_soportes:
			var t := float(i) / float(n_soportes - 1) if n_soportes > 1 else 0.5
			var sx := lerpf(-sz.x * 0.5 + 0.35, sz.x * 0.5 - 0.35, t) if sz.x > 1.0 else 0.0
			var soporte := MeshInstance3D.new()
			soporte.name = "Soporte_%d" % i
			soporte.mesh = soporte_mesh
			soporte.position = offset + Vector3(sx, -sz.y * 0.5 - 0.09, z_frente - 0.05)
			soporte.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sb.add_child(soporte)


func _armar_toast_ui() -> void:
	_toast_capa = CanvasLayer.new()
	_toast_capa.name = "BiomeToastCapa"
	_toast_capa.layer = 2
	add_child(_toast_capa)

	var wrap := CenterContainer.new()
	wrap.set_anchors_preset(Control.PRESET_TOP_WIDE)
	wrap.offset_top = 74.0
	wrap.offset_bottom = 122.0
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_capa.add_child(wrap)

	_toast_panel = PanelContainer.new()
	_toast_panel.add_theme_stylebox_override("panel", UiPixel.panel("piedra", 8))
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.modulate.a = 0.0
	_toast_panel.visible = false
	wrap.add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiPixel.estilizar_label(_toast_label, 18, Color("#ECE8DF"), true)
	_toast_panel.add_child(_toast_label)
	UiPixel.aplicar_pixel(_toast_capa)


func _mostrar_toast(nombre: String, color: Color) -> void:
	if _toast_panel == null or _toast_label == null:
		return
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_label.text = "◆  " + nombre + "  ◆"
	UiPixel.estilizar_label(_toast_label, 18, color, true)
	_toast_panel.visible = true
	_toast_panel.modulate.a = 0.0
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, 0.25)
	_toast_tween.tween_interval(1.45)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.5)
	_toast_tween.tween_callback(func(): _toast_panel.visible = false)


func _preparar_cofre_boveda() -> void:
	_cofre = nivel.find_child("CofreBoveda", true, false)
	if _cofre == null:
		return

	var padre := _cofre.get_parent()
	var pos_cofre := _cofre.global_position

	_cofre_luz = OmniLight3D.new()
	_cofre_luz.name = "LuzBoveda"
	_cofre_luz.light_color = DORADO
	_cofre_luz.light_energy = 1.6
	_cofre_luz.omni_range = 4.5
	_cofre_luz.shadow_enabled = false
	_cofre_luz.distance_fade_enabled = true
	_cofre_luz.distance_fade_begin = 22.0
	_cofre_luz.distance_fade_length = 6.0
	padre.add_child(_cofre_luz)
	_cofre_luz.global_position = pos_cofre + Vector3(0.0, 0.65, 0.5)

	_cofre_particulas = CPUParticles3D.new()
	_cofre_particulas.name = "ParticulasBoveda"
	_cofre_particulas.amount = 14
	_cofre_particulas.lifetime = 1.2
	_cofre_particulas.emitting = false
	_cofre_particulas.direction = Vector3.UP
	_cofre_particulas.spread = 28.0
	_cofre_particulas.gravity = Vector3(0.0, 0.3, 0.0)
	_cofre_particulas.initial_velocity_min = 0.25
	_cofre_particulas.initial_velocity_max = 0.65
	_cofre_particulas.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_cofre_particulas.emission_sphere_radius = 0.55
	_cofre_particulas.scale_amount_min = 0.7
	_cofre_particulas.scale_amount_max = 1.3
	_cofre_particulas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cofre_particulas.color = DORADO
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.9, 0.5, 0.9))
	grad.set_color(1, Color(0.95, 0.75, 0.3, 0.0))
	_cofre_particulas.color_ramp = grad
	var mp := StandardMaterial3D.new()
	mp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mp.vertex_color_use_as_albedo = true
	mp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mp.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var q := QuadMesh.new()
	q.size = Vector2(0.11, 0.11)
	q.material = mp
	_cofre_particulas.mesh = q
	padre.add_child(_cofre_particulas)
	_cofre_particulas.global_position = pos_cofre + Vector3(0.0, 0.45, 0.2)

	_cofre_area = Area3D.new()
	_cofre_area.name = "AreaCofreBoveda"
	_cofre_area.collision_layer = 0
	_cofre_area.collision_mask = 1
	_cofre_area.monitoring = true
	_cofre_area.monitorable = false
	var forma := CollisionShape3D.new()
	var esfera := SphereShape3D.new()
	esfera.radius = 1.6
	forma.shape = esfera
	_cofre_area.add_child(forma)
	padre.add_child(_cofre_area)
	# Centra en Z=-0.45 para cubrir tanto el plano de Ceniza (Z=0) como la posicion del cofre (Z=-0.95).
	_cofre_area.global_position = Vector3(pos_cofre.x, pos_cofre.y + 0.45, -0.45)
	_cofre_area.body_entered.connect(_al_tocar_boveda)


func _al_tocar_boveda(cuerpo: Node) -> void:
	if _boveda_abierta or not cuerpo.is_in_group("jugador"):
		return
	_boveda_abierta = true
	Sonido.tocar("cofre", 1.0, 0.02)
	if _cofre_area != null:
		_cofre_area.set_deferred("monitoring", false)
	if _cofre_particulas != null:
		_cofre_particulas.emitting = false

	var pos_fx := Vector3(_cofre.global_position.x, _cofre.global_position.y + 0.5, 0.0)
	Efectos.chispas(nivel, pos_fx, DORADO, 32)
	Efectos.anillo(nivel, Vector3(_cofre.global_position.x, _cofre.global_position.y, 0.0), DORADO, 2.4)
	Efectos.temblar(cuerpo, 0.16, 0.25)

	if _cofre_luz != null:
		var t_luz := create_tween()
		t_luz.tween_property(_cofre_luz, "light_energy", 0.0, 0.8)

	if _cofre != null:
		var tapa := _cofre.find_child("ChestCover", true, false)
		if tapa != null:
			var t_tapa := create_tween()
			t_tapa.tween_property(tapa, "rotation_degrees:x", -65.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var escala_base := _cofre.scale
		var t_cofre := create_tween()
		t_cofre.tween_property(_cofre, "scale", escala_base * 1.18, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t_cofre.tween_property(_cofre, "scale", escala_base * 1.05, 0.2)

	var salud := cuerpo.get_node_or_null("Salud")
	if salud != null and salud.has_method("curar"):
		salud.curar(salud.vida_inicial)

	var poder := cuerpo.get_node_or_null("Poder")
	if poder != null and poder.has_method("sumar"):
		poder.sumar(poder.maximo)

	var apuntar := cuerpo.get_node_or_null("Apuntar")
	if apuntar != null:
		apuntar.danio += 1
		apuntar.danio_remate += 2

	Efectos.numero(nivel, cuerpo.global_position + Vector3(0, 2.2, 0), "¡BÓVEDA SECRETA! +DAÑO Y LUZ", DORADO)
