extends Node

# Mejoras ambientales y de legibilidad del nivel:
# - Estiliza bloques 3D por bioma con terreno_bioma.gdshader (pixel-masonry en espacio mundial)
#   y armoniza props decorativos (columnas, rejas, craneos, musgo, altares) con el tinte del bioma.
# - Resalta las plataformas atravesables (capa 2) con moldura frontal por bioma, bisel inferior y soportes.
# - Interpola luz ambiental, niebla, luz direccional y particulas atmosfericas por bioma, con aviso pixelado.
# - Hace interactivo el cofre secreto de la Boveda (CofreBoveda) con aura, particulas y mejora permanente.

const DORADO := Color("#F2C14E")
const DIST_PARTICULAS_SQ := 784.0   # 28 m^2
const SHADER_TERRENO := preload("res://materiales/terreno_bioma.gdshader")

const PREFIJOS_PROPS := [
	"Pillar", "Fence", "Wall", "Gate", "Altar", "Vase", "Skull", "Moss",
	"Baranda", "Pilar", "Reja", "Craneo", "Vasija", "Musgo",
	"MarcoPuerta", "Puerta", "Armadura", "Estandarte", "Plinto",
]

const GRUPOS_PROTEGIDOS := [
	"antorchas", "sellos", "enemigos", "llaves", "orbes", "jugador", "meta", "luz",
]

const PREFIJOS_PROTEGIDOS := [
	"Cofre", "Faro", "Orbe", "Lampara", "Antorcha", "Ventana", "Trampa", "Moneda",
]

const PALETAS := {
	"tumbas": {
		"clave": "tumbas",
		"nombre": "LAS TUMBAS",
		"ambient": Color("#191B30"),
		"fog": Color("#0A0914"),
		"dir_light": Color("#A8B4DC"),
		"toast": Color("#B8C4E8"),
		"base": Color("#1B1E32"),
		"sombra": Color("#0D0E1B"),
		"tope": Color("#5E647E"),
		"acento": Color("#3B5E42"),
		"emision_acento": 0.0,
		"pulso": 0.0,
		"trim": Color("#9C8B68", 0.82),
		"prop_tinte": Color("#7C8098"),
		"particula": Color(0.75, 0.78, 0.90, 0.45),
		"particula_dir_y": -0.35,
	},
	"cripta": {
		"clave": "cripta",
		"nombre": "CRIPTA OSCURA",
		"ambient": Color("#11142D"),
		"fog": Color("#060616"),
		"dir_light": Color("#8C92DC"),
		"toast": Color("#8C9EFF"),
		"base": Color("#121329"),
		"sombra": Color("#080816"),
		"tope": Color("#4F5685"),
		"acento": Color("#6F58C9"),
		"emision_acento": 0.25,
		"pulso": 0.0,
		"trim": Color("#7C89C8", 0.82),
		"prop_tinte": Color("#6E74A6"),
		"particula": Color(0.56, 0.50, 0.96, 0.50),
		"particula_dir_y": 0.28,
	},
	"campanario": {
		"clave": "campanario",
		"nombre": "EL CAMPANARIO",
		"ambient": Color("#16223C"),
		"fog": Color("#091122"),
		"dir_light": Color("#A4C8F0"),
		"toast": Color("#88BFFF"),
		"base": Color("#132138"),
		"sombra": Color("#091121"),
		"tope": Color("#6B8CB8"),
		"acento": Color("#6BB8E8"),
		"emision_acento": 0.12,
		"pulso": 0.0,
		"trim": Color("#8BB4E0", 0.84),
		"prop_tinte": Color("#7A94B8"),
		"particula": Color(0.65, 0.82, 1.0, 0.45),
		"particula_dir_y": -0.95,
	},
	"alcantarillas": {
		"clave": "alcantarillas",
		"nombre": "ALCANTARILLAS MUSGOSAS",
		"ambient": Color("#102A22"),
		"fog": Color("#051610"),
		"dir_light": Color("#78C4A0"),
		"toast": Color("#6BE3A4"),
		"base": Color("#0D221D"),
		"sombra": Color("#06120F"),
		"tope": Color("#3E8E64"),
		"acento": Color("#4CE896"),
		"emision_acento": 0.45,
		"pulso": 0.6,
		"trim": Color("#52B886", 0.84),
		"prop_tinte": Color("#5C9478"),
		"particula": Color(0.35, 0.92, 0.60, 0.55),
		"particula_dir_y": 0.42,
	},
	"murallas": {
		"clave": "murallas",
		"nombre": "MURALLAS DEL ABISMO",
		"ambient": Color("#221434"),
		"fog": Color("#0D0618"),
		"dir_light": Color("#B898E4"),
		"toast": Color("#C58FFF"),
		"base": Color("#1D142B"),
		"sombra": Color("#0E0916"),
		"tope": Color("#685086"),
		"acento": Color("#A35CE8"),
		"emision_acento": 0.22,
		"pulso": 0.0,
		"trim": Color("#9E78C9", 0.82),
		"prop_tinte": Color("#846E9E"),
		"particula": Color(0.70, 0.52, 0.95, 0.45),
		"particula_dir_y": -0.45,
	},
	"trono": {
		"clave": "trono",
		"nombre": "EL TRONO DE LA SOMBRA",
		"ambient": Color("#2D101B"),
		"fog": Color("#16050B"),
		"dir_light": Color("#D88296"),
		"toast": Color("#F06A7E"),
		"base": Color("#1A0B12"),
		"sombra": Color("#0B0408"),
		"tope": Color("#7A2D40"),
		"acento": Color("#FF3B5C"),
		"emision_acento": 0.48,
		"pulso": 1.0,
		"trim": Color("#C9525E", 0.85),
		"prop_tinte": Color("#8E5664"),
		"particula": Color(1.0, 0.34, 0.42, 0.65),
		"particula_dir_y": 0.78,
	},
}

var jugador: Node3D = null
var nivel: Node3D = null
var entorno: Environment = null
var sol: DirectionalLight3D = null
var etapas: Node = null

var _terreno_mats: Dictionary = {}
var _prop_mats: Dictionary = {}
var _trim_mats: Dictionary = {}
var _bisel_material: StandardMaterial3D = null
var _particulas_bioma: CPUParticles3D = null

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
	sol = escena.get_node_or_null("DirectionalLight3D")
	var we := escena.find_child("WorldEnvironment", true, false)
	if we != null:
		entorno = we.environment

	if nivel != null:
		_estilizar_escenario_por_bioma()
		_decorar_plataformas_capa2()
		_preparar_cofre_boveda()

	_armar_particulas_bioma(escena)

	if jugador != null:
		var pal: Dictionary = _paleta_bioma(jugador.global_position)
		_zona_actual = str(pal["nombre"])
		if _particulas_bioma != null:
			_particulas_bioma.color = pal["particula"]
			var dir_y: float = float(pal["particula_dir_y"])
			_particulas_bioma.direction = Vector3(0.15, dir_y, 0.0).normalized()
			_particulas_bioma.gravity = Vector3(0.0, dir_y * 0.25, 0.0)


func _process(delta: float) -> void:
	if jugador == null or not is_instance_valid(jugador):
		return

	if _cofre_particulas != null and is_instance_valid(_cofre_particulas) and not _boveda_abierta:
		var dist_sq := jugador.global_position.distance_squared_to(_cofre_particulas.global_position)
		_cofre_particulas.emitting = dist_sq <= DIST_PARTICULAS_SQ

	var cam := get_viewport().get_camera_3d()
	var en_cinematica := etapas != null and is_instance_valid(etapas) and etapas.get("cinematica") != null
	var pos_ref: Vector3 = cam.global_position if (en_cinematica and cam != null) else jugador.global_position
	var z: Dictionary = _paleta_bioma(pos_ref)
	var peso := clampf(delta * 2.2, 0.0, 1.0)

	if entorno != null:
		var amb_obj: Color = z["ambient"]
		var fog_obj: Color = z["fog"]
		entorno.ambient_light_color = entorno.ambient_light_color.lerp(amb_obj, peso)
		entorno.fog_light_color = entorno.fog_light_color.lerp(fog_obj, peso)

	if sol != null and is_instance_valid(sol):
		var dir_obj: Color = z["dir_light"]
		sol.light_color = sol.light_color.lerp(dir_obj, peso)

	if _particulas_bioma != null and is_instance_valid(_particulas_bioma):
		if cam != null:
			_particulas_bioma.global_position = Vector3(cam.global_position.x, cam.global_position.y, -2.2)
		var part_col: Color = z["particula"]
		_particulas_bioma.color = _particulas_bioma.color.lerp(part_col, peso)
		var dir_y_obj: float = float(z["particula_dir_y"])
		var dir_y_cur: float = lerpf(_particulas_bioma.direction.y, dir_y_obj, peso)
		_particulas_bioma.direction = Vector3(0.15, dir_y_cur, 0.0).normalized()
		_particulas_bioma.gravity = Vector3(0.0, dir_y_cur * 0.25, 0.0)

	var en_pausa := get_tree().paused or en_cinematica
	var nombre_z: String = str(z["nombre"])
	if not en_pausa and nombre_z != _zona_actual:
		_zona_actual = nombre_z
		var toast_col: Color = z["toast"]
		_mostrar_toast(_zona_actual, toast_col)


# Clasifica la posicion (x, y) en uno de los 6 biomas conectados con su paleta completa.
func _paleta_bioma(pos: Vector3) -> Dictionary:
	if pos.y < -19.0:
		return PALETAS["trono"]
	if pos.x < 72.32 and pos.y <= -5.0:
		return PALETAS["cripta"]
	if pos.x >= 72.32 and pos.x < 166.4 and pos.y <= -6.0:
		return PALETAS["alcantarillas"]
	if pos.x >= 58.88 and pos.x < 166.4 and pos.y > 8.0:
		return PALETAS["campanario"]
	if pos.x >= 166.4:
		return PALETAS["murallas"]
	return PALETAS["tumbas"]


# Compatibilidad con callers externos que consultan zona_de(pos).
func zona_de(pos: Vector3) -> Dictionary:
	return _paleta_bioma(pos)


func _material_terreno_bioma(clave: String) -> ShaderMaterial:
	if _terreno_mats.has(clave):
		return _terreno_mats[clave] as ShaderMaterial
	var pal: Dictionary = PALETAS[clave]
	var mat := ShaderMaterial.new()
	mat.shader = SHADER_TERRENO
	mat.set_shader_parameter("color_base", pal["base"])
	mat.set_shader_parameter("color_sombra", pal["sombra"])
	mat.set_shader_parameter("color_tope", pal["tope"])
	mat.set_shader_parameter("color_acento", pal["acento"])
	mat.set_shader_parameter("emision_acento", float(pal["emision_acento"]))
	mat.set_shader_parameter("pulso_emision", float(pal["pulso"]))
	_terreno_mats[clave] = mat
	return mat


func _material_transparente_o_emisivo(mi: MeshInstance3D, s_idx: int = 0) -> bool:
	var mat: Material = mi.get_surface_override_material(s_idx)
	if mat == null:
		mat = mi.material_override
	if mat == null and mi.mesh != null and s_idx < mi.mesh.get_surface_count():
		mat = mi.mesh.surface_get_material(s_idx)
	if mat is BaseMaterial3D:
		var bm := mat as BaseMaterial3D
		if bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return true
		if bm.emission_enabled and bm.emission_energy_multiplier > 0.0:
			return true
	return false


func _es_malla_trim_o_no_terreno(mi: MeshInstance3D, limite: Node) -> bool:
	var n: String = str(mi.name)
	if n == "TrimSuperior" or n == "TrimInferior" or n == "BiselInferior" or n.begins_with("Soporte_"):
		return true
	var cur: Node = mi
	while cur != null and cur != limite:
		var cn: String = str(cur.name)
		if cn.begins_with("Baranda") or cn.begins_with("Fence") or cn.begins_with("Cofre") or cn.begins_with("Chest"):
			return true
		cur = cur.get_parent()
	return false


func _es_nodo_protegido(nodo: Node) -> bool:
	var cur: Node = nodo
	while cur != null and cur != nivel:
		for g in GRUPOS_PROTEGIDOS:
			if cur.is_in_group(g):
				return true
		var cn: String = str(cur.name)
		if cn == "CofreBoveda":
			return true
		for pref in PREFIJOS_PROTEGIDOS:
			if cn.begins_with(pref):
				return true
		cur = cur.get_parent()
	return false


func _es_prop_decorativo(mi: MeshInstance3D) -> bool:
	var cur: Node = mi
	while cur != null and cur != nivel:
		var cn: String = str(cur.name)
		for pref in PREFIJOS_PROPS:
			if cn.begins_with(pref):
				return true
		cur = cur.get_parent()
	return false


func _obtener_mat_prop(orig: BaseMaterial3D, pal: Dictionary) -> StandardMaterial3D:
	var clave_bioma: String = str(pal["clave"])
	var tex: Texture2D = orig.albedo_texture
	var tex_id: int = tex.get_instance_id() if tex != null else 0
	var base_col: Color = orig.albedo_color
	var key := "%d|%s|%s|%d" % [tex_id, base_col.to_html(), clave_bioma, int(orig.cull_mode)]
	if _prop_mats.has(key):
		return _prop_mats[key] as StandardMaterial3D

	var mat := StandardMaterial3D.new()
	mat.cull_mode = orig.cull_mode
	mat.albedo_texture = tex
	var tinte: Color = pal["prop_tinte"]
	mat.albedo_color = Color(base_col.r * tinte.r, base_col.g * tinte.g, base_col.b * tinte.b, base_col.a)
	mat.roughness = 0.88
	mat.metallic = orig.metallic
	mat.vertex_color_use_as_albedo = orig.vertex_color_use_as_albedo
	_prop_mats[key] = mat
	return mat


func _estilizar_escenario_por_bioma() -> void:
	for clave in PALETAS.keys():
		_material_terreno_bioma(str(clave))

	# 1. Bloques estructurales y plataformas (StaticBody3D capa 1 y 2) con shader pixel-masonry.
	for sb in nivel.find_children("*", "StaticBody3D", true, false):
		if sb.collision_layer != 1 and sb.collision_layer != 2:
			continue
		if _es_nodo_protegido(sb):
			continue
		var pal_sb: Dictionary = _paleta_bioma(sb.global_position)
		var mat_terreno := _material_terreno_bioma(str(pal_sb["clave"]))
		for mi in sb.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null:
				continue
			if _es_malla_trim_o_no_terreno(mi, sb):
				continue
			if _material_transparente_o_emisivo(mi, 0):
				continue
			mi.material_override = mat_terreno

	# 2. Props decorativos bajo nivel (columnas, rejas, barandas, muros, altares, vasijas, craneos, musgo).
	for mi in nivel.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		if mi.material_override is ShaderMaterial:
			continue
		if _es_nodo_protegido(mi):
			continue
		if not _es_prop_decorativo(mi):
			continue
		var pal_prop: Dictionary = _paleta_bioma(mi.global_position)
		var surf_count: int = mi.mesh.get_surface_count()
		if mi.material_override is BaseMaterial3D:
			var bm_ov := mi.material_override as BaseMaterial3D
			if not _material_transparente_o_emisivo(mi, 0):
				mi.material_override = _obtener_mat_prop(bm_ov, pal_prop)
			continue
		for s_idx in surf_count:
			if _material_transparente_o_emisivo(mi, s_idx):
				continue
			var surf_mat: Material = mi.get_surface_override_material(s_idx)
			if surf_mat == null:
				surf_mat = mi.mesh.surface_get_material(s_idx)
			if surf_mat is BaseMaterial3D:
				mi.set_surface_override_material(s_idx, _obtener_mat_prop(surf_mat as BaseMaterial3D, pal_prop))


func _material_trim(clave: String) -> StandardMaterial3D:
	if _trim_mats.has(clave):
		return _trim_mats[clave] as StandardMaterial3D
	var pal: Dictionary = PALETAS[clave]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = pal["trim"]
	_trim_mats[clave] = mat
	return mat


func _material_bisel() -> StandardMaterial3D:
	if _bisel_material == null:
		_bisel_material = StandardMaterial3D.new()
		_bisel_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_bisel_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_bisel_material.albedo_color = Color(0.03, 0.03, 0.06, 0.72)
	return _bisel_material


func _decorar_plataformas_capa2() -> void:
	var mat_bisel := _material_bisel()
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
		var pal: Dictionary = _paleta_bioma(sb.global_position)
		var mat := _material_trim(str(pal["clave"]))
		var box := cs_box.shape as BoxShape3D
		var sz := box.size * cs_box.scale
		var offset := cs_box.position
		# Posicion +Z sobre el borde visual del bloque de piedra adelgazado (z ~ +0.57).
		var z_frente := 0.58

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

		var bisel_inf := MeshInstance3D.new()
		bisel_inf.name = "BiselInferior"
		var m_bis := BoxMesh.new()
		m_bis.size = Vector3(sz.x, 0.045, 0.045)
		m_bis.material = mat_bisel
		bisel_inf.mesh = m_bis
		bisel_inf.position = offset + Vector3(0.0, -sz.y * 0.5 - 0.22, z_frente - 0.025)
		bisel_inf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sb.add_child(bisel_inf)

		var soporte_mesh := BoxMesh.new()
		soporte_mesh.size = Vector3(0.16, 0.14, 0.14)
		soporte_mesh.material = mat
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


func _armar_particulas_bioma(escena: Node) -> void:
	if escena == null:
		return
	_particulas_bioma = CPUParticles3D.new()
	_particulas_bioma.name = "ParticulasBioma"
	_particulas_bioma.process_mode = Node.PROCESS_MODE_ALWAYS
	_particulas_bioma.amount = 22
	_particulas_bioma.lifetime = 3.2
	_particulas_bioma.preprocess = 1.5
	_particulas_bioma.emitting = true
	_particulas_bioma.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_particulas_bioma.emission_box_extents = Vector3(11.0, 6.5, 0.9)
	_particulas_bioma.direction = Vector3(0.15, -0.35, 0.0).normalized()
	_particulas_bioma.spread = 28.0
	_particulas_bioma.gravity = Vector3(0.0, -0.08, 0.0)
	_particulas_bioma.initial_velocity_min = 0.35
	_particulas_bioma.initial_velocity_max = 0.85
	_particulas_bioma.scale_amount_min = 0.6
	_particulas_bioma.scale_amount_max = 1.4
	_particulas_bioma.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_particulas_bioma.color = PALETAS["tumbas"]["particula"]

	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 1.0, 0.0))
	grad.add_point(0.25, Color(1.0, 1.0, 1.0, 0.85))
	grad.add_point(0.75, Color(1.0, 1.0, 1.0, 0.65))
	grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	_particulas_bioma.color_ramp = grad

	var mp := StandardMaterial3D.new()
	mp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mp.vertex_color_use_as_albedo = true
	mp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mp.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.09)
	q.material = mp
	_particulas_bioma.mesh = q

	escena.add_child(_particulas_bioma)
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		_particulas_bioma.global_position = Vector3(cam.global_position.x, cam.global_position.y, -2.2)
	else:
		_particulas_bioma.global_position = Vector3(8.0, 2.0, -2.2)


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
