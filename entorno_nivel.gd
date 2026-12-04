extends Node

# Mejoras ambientales y de legibilidad del nivel:
# - Estiliza bloques 3D por bioma con terreno_bioma.gdshader (pixel-masonry en espacio mundial)
#   y armoniza props decorativos (columnas, rejas, craneos, musgo, altares) con el tinte del bioma.
# - Resalta las plataformas atravesables (capa 2) con moldura frontal por bioma, bisel inferior y soportes.
# - Construye profundidad arquitectonica (columnas ancladas, haces volumetricos, bruma toxica, lianas, arcos y cadenas).
# - Interpola luz ambiental, niebla, luz direccional y particulas atmosfericas por bioma, con aviso pixelado.
# - Hace interactivos los cofres secretos (CofreBoveda y CofreBastion) con aura, particulas y mejora permanente.

const DORADO := Color("#F2C14E")
const DIST_PARTICULAS_SQ := 784.0   # 28 m^2
const SHADER_TERRENO := preload("res://materiales/terreno_bioma.gdshader")
const PORTAL := preload("res://portal.gd")
const PUENTES_CRITICOS := ["PuenteCeldas", "PuenteCripta", "PuentePozoCentral", "PuenteMuralla", "PA_Top"]
const COFRES_SECRETOS := [
	{"nombre": "CofreBoveda", "mensaje": "¡BÓVEDA SECRETA! +DAÑO Y LUZ"},
	{"nombre": "CofreBastion", "mensaje": "¡RELIQUIA DEL BASTIÓN! +DAÑO Y LUZ"},
	{"nombre": "CofreJardin", "mensaje": "¡RELIQUIA DEL JARDÍN! +DAÑO Y LUZ"},
	{"nombre": "CofreOsario", "mensaje": "¡RELIQUIA DEL OSARIO! +DAÑO Y LUZ"},
]

const PREFIJOS_PROPS := [
	"Pillar", "Fence", "Wall", "Gate", "Altar", "Vase", "Skull", "Moss",
	"Baranda", "Pilar", "Reja", "Craneo", "Vasija", "Musgo",
	"MarcoPuerta", "Puerta", "Armadura", "Estandarte", "Plinto",
	"Dintel", "Escalinata", "PuenteArco", "Tumba", "Pala", "Estatua", "Reliquia", "Moneda",
]

const GRUPOS_PROTEGIDOS := [
	"antorchas", "sellos", "enemigos", "llaves", "orbes", "jugador", "meta", "luz",
]

const PREFIJOS_PROTEGIDOS := [
	"Cofre", "Faro", "Orbe", "Lampara", "Antorcha", "Ventana", "Trampa", "Moneda", "Portal",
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
		"niebla_bioma": Color(0.05, 0.05, 0.10),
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
		"niebla_bioma": Color(0.03, 0.03, 0.08),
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
		"niebla_bioma": Color(0.05, 0.08, 0.15),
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
		"niebla_bioma": Color(0.03, 0.10, 0.07),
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
		"niebla_bioma": Color(0.08, 0.04, 0.14),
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
		"niebla_bioma": Color(0.11, 0.03, 0.06),
		"particula": Color(1.0, 0.34, 0.42, 0.65),
		"particula_dir_y": 0.78,
	},
	"jardin": {
		"clave": "jardin",
		"nombre": "EL JARDÍN DE LAS TUMBAS",
		"ambient": Color("#132620"),
		"fog": Color("#05110E"),
		"dir_light": Color("#88C8AE"),
		"toast": Color("#7EE8B8"),
		"base": Color("#15211D"),
		"sombra": Color("#080F0D"),
		"tope": Color("#4E7B64"),
		"acento": Color("#56C98E"),
		"emision_acento": 0.14,
		"pulso": 0.0,
		"trim": Color("#78B894", 0.84),
		"prop_tinte": Color("#709A82"),
		"niebla_bioma": Color(0.03, 0.07, 0.06, 1.0),
		"particula": Color(0.58, 0.92, 0.74, 0.50),
		"particula_dir_y": 0.25,
	},
	"osario": {
		"clave": "osario",
		"nombre": "EL OSARIO PROFUNDO",
		"ambient": Color("#1A102A"),
		"fog": Color("#080412"),
		"dir_light": Color("#A88BE0"),
		"toast": Color("#C29DFF"),
		"base": Color("#171124"),
		"sombra": Color("#090612"),
		"tope": Color("#5C507E"),
		"acento": Color("#9E6BFF"),
		"emision_acento": 0.35,
		"pulso": 0.7,
		"trim": Color("#A388E0", 0.85),
		"prop_tinte": Color("#8070A6"),
		"niebla_bioma": Color(0.04, 0.02, 0.09, 1.0),
		"particula": Color(0.68, 0.45, 1.0, 0.55),
		"particula_dir_y": 0.55,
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
var _col_mats: Dictionary = {}
var _silueta_mats: Dictionary = {}
var _haz_mats: Dictionary = {}
var _liana_mats: Dictionary = {}
var _caja_unitaria: BoxMesh = null
var _quad_unitario: QuadMesh = null
var _tex_haz_luz: ImageTexture = null
var _bisel_material: StandardMaterial3D = null
var _particulas_bioma: CPUParticles3D = null

var _zona_actual: String = ""
var _toast_capa: CanvasLayer = null
var _toast_panel: PanelContainer = null
var _toast_label: Label = null
var _toast_tween: Tween = null

var _cofres_secretos: Dictionary = {}


func _ready() -> void:
	_armar_toast_ui()
	await get_tree().process_frame
	if not is_inside_tree():
		return
	await get_tree().physics_frame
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
		_construir_profundidad_escenarios()
		_preparar_cofres_secretos()

	_armar_particulas_bioma(escena)

	if jugador != null:
		var pal: Dictionary = _paleta_bioma(jugador.global_position)
		_zona_actual = str(pal["nombre"])
		if _particulas_bioma != null:
			_particulas_bioma.color = pal["particula"]
			var dir_y: float = float(pal["particula_dir_y"])
			_particulas_bioma.direction = Vector3(0.15, dir_y, 0.0).normalized()
			_particulas_bioma.gravity = Vector3(0.0, dir_y * 0.25, 0.0)

	_armar_portales()


func _process(delta: float) -> void:
	if jugador == null or not is_instance_valid(jugador):
		return

	for info in _cofres_secretos.values():
		var d: Dictionary = info
		if not bool(d["abierto"]):
			var part: CPUParticles3D = d["particulas"]
			if part != null and is_instance_valid(part):
				var dist_sq := jugador.global_position.distance_squared_to(part.global_position)
				part.emitting = dist_sq <= DIST_PARTICULAS_SQ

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


# Clasifica la posicion (x, y) en uno de los 8 biomas conectados con su paleta completa.
func _paleta_bioma(pos: Vector3) -> Dictionary:
	if pos.y < -19.0 and pos.x >= 122.0:
		return PALETAS["trono"]
	if pos.y < -19.0 and pos.x < 122.0:
		return PALETAS["osario"]
	if pos.x < 0.0:
		return PALETAS["jardin"]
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
	mat.set_shader_parameter("color_niebla_bioma", pal["niebla_bioma"])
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


func _asegurar_recursos_profundidad() -> void:
	if _caja_unitaria == null:
		_caja_unitaria = BoxMesh.new()
		_caja_unitaria.size = Vector3.ONE
	if _quad_unitario == null:
		_quad_unitario = QuadMesh.new()
		_quad_unitario.size = Vector2.ONE
	if _tex_haz_luz == null:
		var w := 64
		var h := 128
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		for y in h:
			var v := (float(y) + 0.5) / float(h)
			var vy_top := smoothstep(0.0, 0.18, v)
			var vy_bot := smoothstep(1.0, 0.35, v)
			var vy := vy_top * vy_bot
			for x in w:
				var u := (float(x) + 0.5) / float(w)
				var dx := absf(u - 0.5) * 2.0
				var hx := pow(maxf(0.0, 1.0 - dx * dx), 1.85)
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, hx * vy))
		_tex_haz_luz = ImageTexture.create_from_image(img)


func _material_columna_bioma(clave: String) -> StandardMaterial3D:
	if _col_mats.has(clave):
		return _col_mats[clave] as StandardMaterial3D
	var tope: Color = PALETAS[clave]["tope"]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tope.r * 0.52, tope.g * 0.52, tope.b * 0.52, 1.0)
	mat.roughness = 0.92
	_col_mats[clave] = mat
	return mat


func _material_silueta_bioma(clave: String) -> StandardMaterial3D:
	if _silueta_mats.has(clave):
		return _silueta_mats[clave] as StandardMaterial3D
	var base: Color = PALETAS[clave]["base"]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(base.r * 0.35, base.g * 0.35, base.b * 0.35, 1.0)
	mat.roughness = 0.96
	_silueta_mats[clave] = mat
	return mat


func _material_haz(clave_cache: String, color: Color) -> StandardMaterial3D:
	if _haz_mats.has(clave_cache):
		return _haz_mats[clave_cache] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = _tex_haz_luz
	mat.albedo_color = color
	_haz_mats[clave_cache] = mat
	return mat


func _material_liana(es_brillante: bool) -> StandardMaterial3D:
	var key := "brillante" if es_brillante else "oscura"
	if _liana_mats.has(key):
		return _liana_mats[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#2E8F5E") if es_brillante else Color("#153A29")
	mat.roughness = 0.9
	if es_brillante:
		mat.emission_enabled = true
		mat.emission = Color("#34CC7A")
		mat.emission_energy_multiplier = 0.35
	_liana_mats[key] = mat
	return mat


func _crear_caja_profundidad(padre: Node3D, nombre: String, pos: Vector3, escala: Vector3, mat: Material, rot_z: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	mi.name = nombre
	mi.mesh = _caja_unitaria
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = escala
	if not is_zero_approx(rot_z):
		mi.rotation.z = rot_z
	padre.add_child(mi)


func _crear_haz_luz(padre: Node3D, nombre: String, pos: Vector3, tamano: Vector2, rot_deg: float, clave_mat: String, color: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.name = nombre
	mi.mesh = _quad_unitario
	mi.material_override = _material_haz(clave_mat, color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = Vector3(tamano.x, tamano.y, 1.0)
	mi.rotation.z = deg_to_rad(rot_deg)
	padre.add_child(mi)


func _construir_profundidad_escenarios() -> void:
	_asegurar_recursos_profundidad()
	var raiz := Node3D.new()
	raiz.name = "ProfundidadEscenarios"
	nivel.add_child(raiz)

	var space_state := nivel.get_world_3d().direct_space_state
	_construir_columnas_soporte(raiz, space_state)
	_construir_haces_y_alcantarillas(raiz)
	_construir_arcos_y_cadenas(raiz, space_state)


func _construir_columnas_soporte(raiz: Node3D, space_state: PhysicsDirectSpaceState3D) -> void:
	var idx := 0
	for sb in nivel.find_children("*", "StaticBody3D", true, false):
		if sb.collision_layer != 2:
			continue
		if str(sb.name) in PUENTES_CRITICOS:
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
		if sz.x < 5.0:
			continue
		var centro_w: Vector3 = sb.to_global(cs_box.position)
		var y_bottom := centro_w.y - sz.y * 0.5
		var pal := _paleta_bioma(centro_w)
		var mat_col := _material_columna_bioma(str(pal["clave"]))
		var excl: Array[RID] = [sb.get_rid()]

		for lado in [-1.0, 1.0]:
			var rx := centro_w.x + float(lado) * sz.x * 0.42
			var query := PhysicsRayQueryParameters3D.create(
				Vector3(rx, y_bottom - 0.1, 0.0),
				Vector3(rx, y_bottom - 14.1, 0.0),
				1,
				excl
			)
			var hit := space_state.intersect_ray(query)
			if hit.is_empty():
				continue
			var y_suelo := (hit["position"] as Vector3).y
			var h := y_bottom - y_suelo
			if h < 2.0 or h > 12.0:
				continue
			idx += 1
			_crear_caja_profundidad(
				raiz,
				"ColumnaSoporte_%d" % idx,
				Vector3(rx, y_suelo + h * 0.5, -1.28),
				Vector3(0.26, h, 0.26),
				mat_col
			)
			_crear_caja_profundidad(
				raiz,
				"CapitelSoporte_%d" % idx,
				Vector3(rx, y_bottom - 0.11, -1.28),
				Vector3(0.44, 0.22, 0.34),
				mat_col
			)


func _construir_haces_y_alcantarillas(raiz: Node3D) -> void:
	var haces := [
		# El Jardin de las Tumbas
		{"n": "HazJardin_0", "p": Vector3(-50.0, 10.5, -2.25), "s": Vector2(3.8, 13.0), "r": -16.0, "k": "jardin", "c": Color(0.66, 0.90, 0.78, 0.19)},
		{"n": "HazJardin_1", "p": Vector3(-30.0, 9.0, -2.25), "s": Vector2(3.8, 13.0), "r": -16.0, "k": "jardin", "c": Color(0.66, 0.90, 0.78, 0.19)},
		{"n": "HazJardin_2", "p": Vector3(-12.0, 7.5, -2.25), "s": Vector2(3.8, 13.0), "r": -16.0, "k": "jardin", "c": Color(0.66, 0.90, 0.78, 0.19)},
		# El Osario Profundo
		{"n": "HazOsario_0", "p": Vector3(38.0, -27.5, -2.25), "s": Vector2(4.0, 11.5), "r": -16.0, "k": "osario", "c": Color(0.68, 0.42, 0.98, 0.21)},
		{"n": "HazOsario_1", "p": Vector3(66.0, -27.5, -2.25), "s": Vector2(4.0, 11.5), "r": -16.0, "k": "osario", "c": Color(0.68, 0.42, 0.98, 0.21)},
		{"n": "HazOsario_2", "p": Vector3(96.0, -27.5, -2.25), "s": Vector2(4.0, 11.5), "r": -16.0, "k": "osario", "c": Color(0.68, 0.42, 0.98, 0.21)},
		# Las Tumbas / Atalaya
		{"n": "HazTumbas_0", "p": Vector3(16.0, 6.5, -2.25), "s": Vector2(3.8, 13.0), "r": -16.0, "k": "tumbas", "c": Color(0.86, 0.78, 0.60, 0.20)},
		{"n": "HazTumbas_1", "p": Vector3(28.0, 11.5, -2.25), "s": Vector2(3.8, 13.0), "r": -16.0, "k": "tumbas", "c": Color(0.86, 0.78, 0.60, 0.20)},
		{"n": "HazTumbas_2", "p": Vector3(42.0, 6.5, -2.25), "s": Vector2(3.8, 13.0), "r": -16.0, "k": "tumbas", "c": Color(0.86, 0.78, 0.60, 0.20)},
		# El Campanario / Aguja
		{"n": "HazCamp_0", "p": Vector3(92.0, 22.0, -2.25), "s": Vector2(4.2, 14.0), "r": -16.0, "k": "campanario", "c": Color(0.72, 0.86, 1.0, 0.22)},
		{"n": "HazCamp_1", "p": Vector3(112.0, 28.0, -2.25), "s": Vector2(4.2, 14.0), "r": -16.0, "k": "campanario", "c": Color(0.72, 0.86, 1.0, 0.22)},
		{"n": "HazCamp_2", "p": Vector3(114.0, 22.0, -2.25), "s": Vector2(4.2, 14.0), "r": -16.0, "k": "campanario", "c": Color(0.72, 0.86, 1.0, 0.22)},
		{"n": "HazCamp_3", "p": Vector3(134.0, 22.0, -2.25), "s": Vector2(4.2, 14.0), "r": -16.0, "k": "campanario", "c": Color(0.72, 0.86, 1.0, 0.22)},
		# Alcantarillas Musgosas
		{"n": "HazAlc_0", "p": Vector3(92.0, -11.5, -2.25), "s": Vector2(3.6, 11.5), "r": -16.0, "k": "alcantarillas", "c": Color(0.32, 0.92, 0.62, 0.18)},
		{"n": "HazAlc_1", "p": Vector3(145.0, -11.5, -2.25), "s": Vector2(3.6, 11.5), "r": -16.0, "k": "alcantarillas", "c": Color(0.32, 0.92, 0.62, 0.18)},
		{"n": "HazAlc_2", "p": Vector3(185.0, -11.5, -2.25), "s": Vector2(3.6, 11.5), "r": -16.0, "k": "alcantarillas", "c": Color(0.32, 0.92, 0.62, 0.18)},
		# Murallas / Pozo del Abismo / Bastion
		{"n": "HazMur_0", "p": Vector3(186.0, 6.5, -2.25), "s": Vector2(4.0, 13.5), "r": -16.0, "k": "murallas", "c": Color(0.76, 0.48, 0.96, 0.21)},
		{"n": "HazMur_1", "p": Vector3(204.0, 12.5, -2.25), "s": Vector2(4.0, 13.5), "r": -16.0, "k": "murallas", "c": Color(0.76, 0.48, 0.96, 0.21)},
		{"n": "HazMur_2", "p": Vector3(224.0, 6.5, -2.25), "s": Vector2(4.0, 13.5), "r": -16.0, "k": "murallas", "c": Color(0.76, 0.48, 0.96, 0.21)},
		{"n": "ResplandorPozoAbismo", "p": Vector3(234.0, -16.5, -2.25), "s": Vector2(7.0, 16.0), "r": 180.0, "k": "pozo_abismo", "c": Color(0.68, 0.26, 0.92, 0.26)},
		# El Trono de la Sombra y El Faro
		{"n": "HazTrono_0", "p": Vector3(168.0, -22.5, -2.25), "s": Vector2(4.2, 12.5), "r": -16.0, "k": "trono", "c": Color(0.95, 0.22, 0.36, 0.22)},
		{"n": "HazTrono_1", "p": Vector3(182.0, -22.5, -2.25), "s": Vector2(4.2, 12.5), "r": -16.0, "k": "trono", "c": Color(0.95, 0.22, 0.36, 0.22)},
		{"n": "HazTrono_2", "p": Vector3(198.0, -22.5, -2.25), "s": Vector2(4.2, 12.5), "r": -16.0, "k": "trono", "c": Color(0.95, 0.22, 0.36, 0.22)},
		{"n": "HazTrono_3", "p": Vector3(212.0, -22.5, -2.25), "s": Vector2(4.2, 12.5), "r": -16.0, "k": "trono", "c": Color(0.95, 0.22, 0.36, 0.22)},
		{"n": "HazFaroSagrado", "p": Vector3(136.96, -20.8, -2.25), "s": Vector2(4.5, 12.0), "r": -12.0, "k": "faro_dorado", "c": Color(1.0, 0.86, 0.40, 0.32)},
	]
	for h in haces:
		_crear_haz_luz(raiz, str(h["n"]), h["p"], h["s"], float(h["r"]), str(h["k"]), h["c"])

	# Franja de bruma/agua toxica esmeralda luminosa en el fondo bajo de Alcantarillas (X = 76..202).
	var tramos_tox := [92.0, 122.0, 154.0, 186.0]
	for i in tramos_tox.size():
		_crear_haz_luz(
			raiz,
			"BrumaToxica_%d" % i,
			Vector3(float(tramos_tox[i]), -17.3, -1.85),
			Vector2(2.2, 36.0),
			90.0,
			"bruma_toxica",
			Color(0.20, 0.90, 0.56, 0.26)
		)
		_crear_haz_luz(
			raiz,
			"ReflejoToxico_%d" % i,
			Vector3(float(tramos_tox[i]), -17.15, -1.82),
			Vector2(0.85, 36.0),
			90.0,
			"reflejo_toxico",
			Color(0.45, 1.0, 0.72, 0.16)
		)

	# Lianas y cortinas de musgo pixelado colgando bajo las plataformas de Alcantarillas (z = -0.85).
	var liana_idx := 0
	for sb in nivel.find_children("*", "StaticBody3D", true, false):
		if sb.collision_layer != 2:
			continue
		var en_alc := str(_paleta_bioma(sb.global_position)["clave"]) == "alcantarillas"
		if not en_alc and sb.get_parent() != null and str(sb.get_parent().name) == "Alcantarillas":
			en_alc = true
		if not en_alc:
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
		var centro_w: Vector3 = sb.to_global(cs_box.position)
		var y_bottom := centro_w.y - sz.y * 0.5
		var pasos := maxi(2, int(floor(sz.x / 1.05)))
		for k in pasos:
			var t := float(k) / float(pasos - 1) if pasos > 1 else 0.5
			var lx := centro_w.x + lerpf(-sz.x * 0.44, sz.x * 0.44, t)
			var h_rand := fposmod(absf(sin(lx * 12.9898 + y_bottom * 78.233)) * 43758.5453, 1.0)
			var largo := lerpf(0.65, 2.05, h_rand)
			var mat_l := _material_liana(h_rand > 0.58)
			liana_idx += 1
			_crear_caja_profundidad(
				raiz,
				"LianaAlc_%d" % liana_idx,
				Vector3(lx, y_bottom - largo * 0.5, -0.85),
				Vector3(0.065, largo, 0.045),
				mat_l
			)


func _construir_arcos_y_cadenas(raiz: Node3D, space_state: PhysicsDirectSpaceState3D) -> void:
	var sondas := [
		Vector3(-50.0, 8.0, 0.0), Vector3(-26.0, 6.0, 0.0), Vector3(-12.0, 6.0, 0.0),
		Vector3(40.0, -29.0, 0.0), Vector3(66.0, -29.0, 0.0), Vector3(96.0, -29.0, 0.0),
		Vector3(12.0, 8.0, 0.0), Vector3(28.0, 12.0, 0.0), Vector3(44.0, 8.0, 0.0),
		Vector3(22.0, -10.0, 0.0), Vector3(42.0, -10.0, 0.0), Vector3(58.0, -10.0, 0.0),
		Vector3(98.0, 25.0, 0.0), Vector3(112.0, 25.0, 0.0), Vector3(126.0, 25.0, 0.0),
		Vector3(132.0, -10.0, 0.0), Vector3(156.0, -10.0, 0.0), Vector3(179.2, -10.0, 0.0),
		Vector3(184.0, 10.0, 0.0), Vector3(200.0, 10.0, 0.0), Vector3(218.0, 10.0, 0.0),
		Vector3(136.96, -23.0, 0.0), Vector3(176.0, -23.0, 0.0), Vector3(198.0, -23.0, 0.0), Vector3(214.0, -23.0, 0.0),
	]
	for i in sondas.size():
		var p: Vector3 = sondas[i]
		var query := PhysicsRayQueryParameters3D.create(p, p + Vector3(0.0, 18.0, 0.0), 1)
		var hit := space_state.intersect_ray(query)
		if hit.is_empty():
			continue
		var y_techo := (hit["position"] as Vector3).y
		var espacio := y_techo - p.y
		if espacio < 2.2:
			continue
		var pal := _paleta_bioma(p)
		var mat_sil := _material_silueta_bioma(str(pal["clave"]))

		# Viga y nervaduras de arco gotico superior (z = -1.75)
		_crear_caja_profundidad(
			raiz,
			"VigaArco_%d" % i,
			Vector3(p.x, y_techo - 0.16, -1.75),
			Vector3(5.8, 0.32, 0.24),
			mat_sil
		)
		_crear_caja_profundidad(
			raiz,
			"NervaduraIzq_%d" % i,
			Vector3(p.x - 2.15, y_techo - 0.92, -1.75),
			Vector3(0.26, 2.1, 0.20),
			mat_sil,
			deg_to_rad(36.0)
		)
		_crear_caja_profundidad(
			raiz,
			"NervaduraDer_%d" % i,
			Vector3(p.x + 2.15, y_techo - 0.92, -1.75),
			Vector3(0.26, 2.1, 0.20),
			mat_sil,
			deg_to_rad(-36.0)
		)

		# Cadenas colgantes delgadas (0.08 x h x 0.08) en plano medio
		for j in 2:
			var cx := p.x + (-1.35 if j == 0 else 1.35)
			var r_cad := fposmod(absf(sin(cx * 19.31 + y_techo * 41.17)) * 15731.7, 1.0)
			var h_cad := minf(lerpf(2.0, 4.6, r_cad), maxf(1.4, espacio * 0.62))
			_crear_caja_profundidad(
				raiz,
				"CadenaTecho_%d_%d" % [i, j],
				Vector3(cx, y_techo - h_cad * 0.5, -1.75),
				Vector3(0.08, h_cad, 0.08),
				mat_sil
			)


func _preparar_cofres_secretos() -> void:
	for cfg in COFRES_SECRETOS:
		var nombre: String = str(cfg["nombre"])
		var cofre := nivel.find_child(nombre, true, false) as Node3D
		if cofre == null:
			continue

		var padre := cofre.get_parent()
		var pos_cofre := cofre.global_position

		var luz := OmniLight3D.new()
		luz.name = "Luz_" + nombre
		luz.light_color = DORADO
		luz.light_energy = 1.6
		luz.omni_range = 4.5
		luz.shadow_enabled = false
		luz.distance_fade_enabled = true
		luz.distance_fade_begin = 22.0
		luz.distance_fade_length = 6.0
		padre.add_child(luz)
		luz.global_position = pos_cofre + Vector3(0.0, 0.65, 0.5)

		var part := CPUParticles3D.new()
		part.name = "Particulas_" + nombre
		part.amount = 14
		part.lifetime = 1.2
		part.emitting = false
		part.direction = Vector3.UP
		part.spread = 28.0
		part.gravity = Vector3(0.0, 0.3, 0.0)
		part.initial_velocity_min = 0.25
		part.initial_velocity_max = 0.65
		part.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		part.emission_sphere_radius = 0.55
		part.scale_amount_min = 0.7
		part.scale_amount_max = 1.3
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.color = DORADO
		var grad := Gradient.new()
		grad.set_color(0, Color(1.0, 0.9, 0.5, 0.9))
		grad.set_color(1, Color(0.95, 0.75, 0.3, 0.0))
		part.color_ramp = grad
		var mp := StandardMaterial3D.new()
		mp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mp.vertex_color_use_as_albedo = true
		mp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mp.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		var q := QuadMesh.new()
		q.size = Vector2(0.11, 0.11)
		q.material = mp
		part.mesh = q
		padre.add_child(part)
		part.global_position = pos_cofre + Vector3(0.0, 0.45, 0.2)

		var area := Area3D.new()
		area.name = "Area_" + nombre
		area.collision_layer = 0
		area.collision_mask = 1
		area.monitoring = true
		area.monitorable = false
		var forma := CollisionShape3D.new()
		var esfera := SphereShape3D.new()
		esfera.radius = 1.6
		forma.shape = esfera
		area.add_child(forma)
		padre.add_child(area)
		# Centra en Z=-0.45 para cubrir tanto el plano de Ceniza (Z=0) como la posicion del cofre (Z=-0.95).
		area.global_position = Vector3(pos_cofre.x, pos_cofre.y + 0.45, -0.45)
		area.body_entered.connect(_al_tocar_cofre_secreto.bind(nombre))

		_cofres_secretos[nombre] = {
			"nodo": cofre,
			"luz": luz,
			"particulas": part,
			"area": area,
			"abierto": false,
			"mensaje": str(cfg["mensaje"]),
		}


func _al_tocar_cofre_secreto(cuerpo: Node, nombre: String) -> void:
	if not _cofres_secretos.has(nombre):
		return
	var info: Dictionary = _cofres_secretos[nombre]
	if bool(info["abierto"]) or not cuerpo.is_in_group("jugador"):
		return
	info["abierto"] = true
	Sonido.tocar("cofre", 1.0, 0.02)

	var area: Area3D = info["area"]
	if area != null and is_instance_valid(area):
		area.set_deferred("monitoring", false)
	var part: CPUParticles3D = info["particulas"]
	if part != null and is_instance_valid(part):
		part.emitting = false

	var cofre: Node3D = info["nodo"]
	if cofre != null and is_instance_valid(cofre):
		var pos_fx := Vector3(cofre.global_position.x, cofre.global_position.y + 0.5, 0.0)
		Efectos.chispas(nivel, pos_fx, DORADO, 32)
		Efectos.anillo(nivel, Vector3(cofre.global_position.x, cofre.global_position.y, 0.0), DORADO, 2.4)
		var tapa := cofre.find_child("ChestCover", true, false)
		if tapa != null:
			var t_tapa := create_tween()
			t_tapa.tween_property(tapa, "rotation_degrees:x", -65.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var escala_base := cofre.scale
		var t_cofre := create_tween()
		t_cofre.tween_property(cofre, "scale", escala_base * 1.18, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t_cofre.tween_property(cofre, "scale", escala_base * 1.05, 0.2)

	Efectos.temblar(cuerpo, 0.16, 0.25)

	var luz: OmniLight3D = info["luz"]
	if luz != null and is_instance_valid(luz):
		var t_luz := create_tween()
		t_luz.tween_property(luz, "light_energy", 0.0, 0.8)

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

	Efectos.numero(nivel, cuerpo.global_position + Vector3(0, 2.2, 0), str(info["mensaje"]), DORADO)


func _armar_portales() -> void:
	if nivel == null:
		return
	var tiene_jardin := nivel.find_child("SueloJardin", true, false) != null
	var tiene_osario := nivel.find_child("SueloOsario", true, false) != null

	var portales_raiz := Node3D.new()
	portales_raiz.name = "Portales"
	nivel.add_child(portales_raiz)

	var defs := []
	if tiene_jardin:
		defs.append({
			"nombre": "PortalJardin_Atalaya",
			"pos": Vector3(-54.0, 8.4, 0.0),
			"destino": Vector3(13.0, 10.6, 0.0),
			"etiqueta": "ATALAYA",
			"c1": Color("#4DE8C2"),
			"c2": Color("#F2C14E"),
		})
		defs.append({
			"nombre": "PortalAtalaya_Jardin",
			"pos": Vector3(13.0, 10.6, 0.0),
			"destino": Vector3(-54.0, 8.4, 0.0),
			"etiqueta": "JARDIN",
			"c1": Color("#4DE8C2"),
			"c2": Color("#F2C14E"),
		})
	if tiene_osario:
		defs.append({
			"nombre": "PortalCripta_Osario",
			"pos": Vector3(24.0, -14.0, 0.0),
			"destino": Vector3(32.0, -32.0, 0.0),
			"etiqueta": "OSARIO PROFUNDO",
			"c1": Color("#A855F7"),
			"c2": Color("#3B0764"),
		})
		defs.append({
			"nombre": "PortalOsario_Cripta",
			"pos": Vector3(32.0, -32.0, 0.0),
			"destino": Vector3(24.0, -14.0, 0.0),
			"etiqueta": "CRIPTA",
			"c1": Color("#A855F7"),
			"c2": Color("#3B0764"),
		})
		defs.append({
			"nombre": "PortalOsario_Salida",
			"pos": Vector3(106.0, -32.0, 0.0),
			"destino": Vector3(50.0, -14.0, 0.0),
			"etiqueta": "CRIPTA ESTE",
			"c1": Color("#A855F7"),
			"c2": Color("#F2C14E"),
		})

	defs.append({
		"nombre": "PortalAguja_Alc",
		"pos": Vector3(116.0, 29.8, 0.0),
		"destino": Vector3(119.0, -11.2, 0.0),
		"etiqueta": "ALCANTARILLAS",
		"c1": Color("#34D399"),
		"c2": Color("#064E3B"),
	})
	defs.append({
		"nombre": "PortalAlc_Aguja",
		"pos": Vector3(119.0, -11.2, 0.0),
		"destino": Vector3(116.0, 29.8, 0.0),
		"etiqueta": "AGUJA CAMPANARIO",
		"c1": Color("#34D399"),
		"c2": Color("#1E3A8A"),
	})

	for d in defs:
		var portal: Node3D = PORTAL.new()
		portal.name = str(d["nombre"])
		portales_raiz.add_child(portal)
		portal.armar(d["pos"], d["destino"], str(d["etiqueta"]), d["c1"], d["c2"])
