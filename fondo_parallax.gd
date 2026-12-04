extends Node3D

# Fondo parallax en 3 capas detras del nivel 3D:
# - Capa 0 (z = -18.0): paisaje del bioma con crossfade suave entre zonas y niebla en bordes.
# - Capa 1 (z = -11.5): silueta de arcos y pilares goticos tenidos por el bioma.
# - Capa 2 (z = -5.5): silueta de cadenas colgantes y bruma cercana.
# Funciona tanto en juego activo como en las cinematicas en pausa de Etapas.

const SHADER_PARALLAX = preload("res://materiales/parallax.gdshader")
const BG_TUMBAS = preload("res://Assets/Fondos/bg_tumbas.png")
const BG_CAMPANARIO = preload("res://Assets/Fondos/bg_campanario.png")
const BG_ALCANTARILLAS = preload("res://Assets/Fondos/bg_alcantarillas.png")
const BG_TRONO = preload("res://Assets/Fondos/bg_trono.png")
const TEX_ARCOS = preload("res://Assets/Fondos/parallax_arcos.png")
const TEX_CADENAS = preload("res://Assets/Fondos/parallax_cadenas.png")

const TIEMPO_CROSSFADE = 1.4
const MARGEN_QUAD = 1.24
const ASPECTO_TEX = 16.0 / 9.0
const FUERZA_NIEBLA_CAPA0 = 0.24

const CAPAS_CONFIG = [
	{"z": -18.0, "factor_x": 0.15, "factor_y": 0.35, "prio": -30, "opacidad": 1.0},
	{"z": -11.5, "factor_x": 0.38, "factor_y": 0.55, "prio": -20, "opacidad": 0.78},
	{"z": -5.5, "factor_x": 0.62, "factor_y": 0.75, "prio": -10, "opacidad": 0.68},
]

const BIOMAS = {
	"tumbas": {
		"tex": BG_TUMBAS,
		"tinte_bg": Color(0.80, 0.81, 0.88, 1.0),
		"tinte_silueta": Color(0.64, 0.68, 0.84, 1.0),
		"color_niebla": Color(0.05, 0.05, 0.10, 1.0),
	},
	"campanario": {
		"tex": BG_CAMPANARIO,
		"tinte_bg": Color(0.78, 0.83, 0.88, 1.0),
		"tinte_silueta": Color(0.62, 0.76, 0.94, 1.0),
		"color_niebla": Color(0.05, 0.08, 0.15, 1.0),
	},
	"alcantarillas": {
		"tex": BG_ALCANTARILLAS,
		"tinte_bg": Color(0.78, 0.86, 0.82, 1.0),
		"tinte_silueta": Color(0.56, 0.82, 0.70, 1.0),
		"color_niebla": Color(0.03, 0.10, 0.07, 1.0),
	},
	"murallas": {
		"tex": BG_CAMPANARIO,
		"tinte_bg": Color(0.84, 0.72, 0.96, 1.0),
		"tinte_silueta": Color(0.76, 0.56, 0.94, 1.0),
		"color_niebla": Color(0.08, 0.04, 0.14, 1.0),
	},
	"trono": {
		"tex": BG_TRONO,
		"tinte_bg": Color(0.86, 0.78, 0.82, 1.0),
		"tinte_silueta": Color(0.90, 0.56, 0.66, 1.0),
		"color_niebla": Color(0.11, 0.03, 0.06, 1.0),
	},
	"jardin": {
		"tex": BG_TUMBAS,
		"tinte_bg": Color(0.72, 0.86, 0.78, 1.0),
		"tinte_silueta": Color(0.55, 0.78, 0.68, 1.0),
		"color_niebla": Color(0.03, 0.07, 0.06, 1.0),
	},
	"osario": {
		"tex": BG_TUMBAS,
		"tinte_bg": Color(0.68, 0.62, 0.86, 1.0),
		"tinte_silueta": Color(0.62, 0.50, 0.88, 1.0),
		"color_niebla": Color(0.04, 0.02, 0.09, 1.0),
	},
}

var mallas: Array[MeshInstance3D] = []
var materiales: Array[ShaderMaterial] = []

var jugador: Node3D = null
var etapas: Node = null
var ambiente: Node = null

var bg_actual: Texture2D = BG_TUMBAS
var bg_objetivo: Texture2D = BG_TUMBAS
var mezcla_bg := 0.0
var tinte_bg_actual := Color(0.80, 0.81, 0.88, 1.0)
var tinte_sil_actual := Color(0.64, 0.68, 0.84, 1.0)
var color_niebla_actual := Color(0.05, 0.05, 0.10, 1.0)
var brillo_actual := 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_crear_capas()
	call_deferred("_enlazar_escena")


func _enlazar_escena() -> void:
	if not is_inside_tree():
		return
	jugador = get_tree().get_first_node_in_group("jugador")
	etapas = get_tree().get_first_node_in_group("etapas")
	var escena := get_tree().current_scene
	if escena == null:
		escena = get_parent()
	if escena != null:
		ambiente = escena.get_node_or_null("AmbienteOscuridad")


func _crear_capas() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)

	for i in CAPAS_CONFIG.size():
		var cfg: Dictionary = CAPAS_CONFIG[i]
		var mat := ShaderMaterial.new()
		mat.shader = SHADER_PARALLAX
		mat.render_priority = int(cfg["prio"])
		mat.set_shader_parameter("opacidad", float(cfg["opacidad"]))
		mat.set_shader_parameter("mezcla", 0.0)
		mat.set_shader_parameter("escala_uv", Vector2(1.0, 0.86))
		mat.set_shader_parameter("desplazamiento", Vector2.ZERO)
		mat.set_shader_parameter("color_niebla_base", color_niebla_actual)
		mat.set_shader_parameter("fuerza_niebla_abajo", FUERZA_NIEBLA_CAPA0 if i == 0 else 0.0)

		if i == 0:
			mat.set_shader_parameter("tex_a", BG_TUMBAS)
			mat.set_shader_parameter("tex_b", BG_TUMBAS)
			mat.set_shader_parameter("tinte", tinte_bg_actual)
		elif i == 1:
			mat.set_shader_parameter("tex_a", TEX_ARCOS)
			mat.set_shader_parameter("tex_b", TEX_ARCOS)
			mat.set_shader_parameter("tinte", tinte_sil_actual)
		else:
			mat.set_shader_parameter("tex_a", TEX_CADENAS)
			mat.set_shader_parameter("tex_b", TEX_CADENAS)
			mat.set_shader_parameter("tinte", tinte_sil_actual)

		var mi := MeshInstance3D.new()
		mi.name = "CapaParallax%d" % i
		mi.mesh = quad
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 16384.0
		mi.ignore_occlusion_culling = true
		mi.position = Vector3(0.0, 0.0, float(cfg["z"]))
		add_child(mi)
		mallas.append(mi)
		materiales.append(mat)


func _bioma_en(pos: Vector3) -> Dictionary:
	if pos.y < -19.0 and pos.x >= 122.0:
		return BIOMAS["trono"]
	if pos.y < -19.0 and pos.x < 122.0:
		return BIOMAS["osario"]
	if pos.x < 0.0:
		return BIOMAS["jardin"]
	if pos.x >= 72.32 and pos.x < 166.4 and pos.y <= -6.0:
		return BIOMAS["alcantarillas"]
	if pos.x >= 166.4:
		return BIOMAS["murallas"]
	if pos.x >= 58.88 and pos.x < 166.4 and pos.y > 8.0:
		return BIOMAS["campanario"]
	return BIOMAS["tumbas"]


func _actualizar_bioma(delta: float, cam: Camera3D) -> void:
	if jugador == null or not is_instance_valid(jugador):
		jugador = get_tree().get_first_node_in_group("jugador")
	var en_cinematica := etapas != null and is_instance_valid(etapas) and etapas.get("cinematica") != null
	var pos_ref: Vector3 = cam.global_position if (en_cinematica or jugador == null) else jugador.global_position
	var bioma: Dictionary = _bioma_en(pos_ref)
	var nuevo_bg: Texture2D = bioma["tex"]

	if nuevo_bg != bg_objetivo:
		if bg_actual == bg_objetivo or mezcla_bg >= 0.999:
			bg_actual = bg_objetivo
			bg_objetivo = nuevo_bg
			mezcla_bg = 0.0
		elif nuevo_bg == bg_actual:
			bg_actual = bg_objetivo
			bg_objetivo = nuevo_bg
			mezcla_bg = 1.0 - mezcla_bg
		else:
			if mezcla_bg > 0.5:
				bg_actual = bg_objetivo
			bg_objetivo = nuevo_bg
			mezcla_bg = 0.0

	if bg_actual != bg_objetivo:
		mezcla_bg = minf(1.0, mezcla_bg + delta / TIEMPO_CROSSFADE)
		if mezcla_bg >= 1.0:
			bg_actual = bg_objetivo
			mezcla_bg = 0.0

	var nivel_osc := 0.0
	if not en_cinematica and ambiente != null and is_instance_valid(ambiente):
		nivel_osc = clampf(float(ambiente.get("nivel")), 0.0, 1.0)
	var brillo_obj := lerpf(0.86, 0.34, nivel_osc)
	var peso := clampf(delta * 3.0, 0.0, 1.0)
	brillo_actual = lerpf(brillo_actual, brillo_obj, peso)
	tinte_bg_actual = tinte_bg_actual.lerp(bioma["tinte_bg"], peso)
	tinte_sil_actual = tinte_sil_actual.lerp(bioma["tinte_silueta"], peso)
	color_niebla_actual = color_niebla_actual.lerp(bioma["color_niebla"], peso)

	var mat0: ShaderMaterial = materiales[0]
	mat0.set_shader_parameter("tex_a", bg_actual)
	mat0.set_shader_parameter("tex_b", bg_objetivo)
	mat0.set_shader_parameter("mezcla", smoothstep(0.0, 1.0, mezcla_bg) if bg_actual != bg_objetivo else 0.0)
	mat0.set_shader_parameter("tinte", Color(tinte_bg_actual.r * brillo_actual, tinte_bg_actual.g * brillo_actual, tinte_bg_actual.b * brillo_actual, 1.0))
	mat0.set_shader_parameter("color_niebla_base", Color(color_niebla_actual.r * brillo_actual, color_niebla_actual.g * brillo_actual, color_niebla_actual.b * brillo_actual, 1.0))
	mat0.set_shader_parameter("fuerza_niebla_abajo", lerpf(0.24, 0.52, nivel_osc))

	var t_sil := Color(tinte_sil_actual.r * brillo_actual, tinte_sil_actual.g * brillo_actual, tinte_sil_actual.b * brillo_actual, 1.0)
	materiales[1].set_shader_parameter("tinte", t_sil)
	materiales[2].set_shader_parameter("tinte", t_sil)


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or mallas.is_empty():
		return

	_actualizar_bioma(delta, cam)

	var vp_size := get_viewport().get_visible_rect().size
	var aspect := maxf(0.5, vp_size.x / maxf(vp_size.y, 1.0))
	var half_tan := tan(deg_to_rad(cam.fov * 0.5))
	var t_y := clampf((-cam.global_position.y + 26.0) / 52.0, 0.0, 1.0)

	for i in mallas.size():
		var cfg: Dictionary = CAPAS_CONFIG[i]
		var z_capa: float = float(cfg["z"])
		var dist := maxf(2.0, cam.global_position.z - z_capa)
		var alto := 2.0 * dist * half_tan * MARGEN_QUAD
		var ancho := alto * aspect * MARGEN_QUAD

		var mi := mallas[i]
		mi.global_position = Vector3(cam.global_position.x, cam.global_position.y, z_capa)
		mi.scale = Vector3(ancho, alto, 1.0)

		var ey := clampf(alto / 40.0, 0.76, 0.94)
		var ex := ey * (ancho / alto) / ASPECTO_TEX
		var margen_y := maxf(0.0, 1.0 - ey)
		var desp_x := fposmod(cam.global_position.x * float(cfg["factor_x"]) * 0.045, 1.0)
		var desp_y := margen_y * lerpf(0.5, t_y, float(cfg["factor_y"]))

		var mat := materiales[i]
		mat.set_shader_parameter("escala_uv", Vector2(ex, ey))
		mat.set_shader_parameter("desplazamiento", Vector2(desp_x, desp_y))
