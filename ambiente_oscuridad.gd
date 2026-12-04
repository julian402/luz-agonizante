extends Node

# Contraste solo en la oscuridad. Con luz el juego se ve como siempre; cuando Ceniza entra en
# penumbra u oscuridad, el fondo se apaga y su farol alumbra mas, para que la luz se distinga del fondo.
# Cambia suave (no de golpe) y vuelve a lo normal al llegar a una antorcha.

const OSCURO = {          # valores con Ceniza en plena oscuridad
	"ambiente": 0.055,
	"sol": 0.07,
	"niebla": 0.055,
	"contraste": 1.35,
	"farol": 2.45,
	"alcance": 6.8,
}
const RAPIDEZ = 2.5       # que tan rapido entra y sale el efecto
const SHADER_OSCURIDAD = preload("res://materiales/oscuridad_pantalla.gdshader")

var entorno: Environment
var sol: DirectionalLight3D
var farol: OmniLight3D
var salud = null
var jugador: Node3D = null
var normal = {}
var nivel = 0.0           # 0 = luz, 0.5 = penumbra, 1 = oscuridad
var _capa_oscuridad: CanvasLayer = null
var _mat_oscuridad: ShaderMaterial = null
var _vineta_int := 0.24
var _vineta_luz := 0.46
var _vineta_borde := 0.94


func _ready():
	var escena = get_parent()
	var we = escena.get_node_or_null("WorldEnvironment")
	entorno = we.environment if we != null else null
	sol = escena.get_node_or_null("DirectionalLight3D")
	farol = escena.get_node_or_null("Personaje/Farol")
	salud = escena.get_node_or_null("Personaje/Salud")
	jugador = escena.get_node_or_null("Personaje")
	if entorno == null or sol == null or farol == null or salud == null:
		set_process(false)
		return
	normal = {
		"ambiente": entorno.ambient_light_energy,
		"sol": sol.light_energy,
		"niebla": entorno.fog_density,
		"contraste": entorno.adjustment_contrast,
		"farol": farol.light_energy,
		"alcance": farol.omni_range,
	}
	_armar_capa_oscuridad()


func _armar_capa_oscuridad():
	_capa_oscuridad = CanvasLayer.new()
	_capa_oscuridad.name = "CapaOscuridad"
	_capa_oscuridad.layer = 1
	add_child(_capa_oscuridad)

	var rect := ColorRect.new()
	rect.name = "VinetaOscuridad"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat_oscuridad = ShaderMaterial.new()
	_mat_oscuridad.shader = SHADER_OSCURIDAD
	_mat_oscuridad.set_shader_parameter("intensidad", _vineta_int)
	_mat_oscuridad.set_shader_parameter("radio_luz", _vineta_luz)
	_mat_oscuridad.set_shader_parameter("radio_borde", _vineta_borde)
	rect.material = _mat_oscuridad
	_capa_oscuridad.add_child(rect)


func _process(delta):
	var meta = 0.0
	if salud.en_luz <= 0:
		meta = 0.5 if salud.en_penumbra > 0 else 1.0
	nivel = move_toward(nivel, meta, RAPIDEZ * delta * 0.5)
	var k = smoothstep(0.0, 1.0, nivel)
	entorno.ambient_light_energy = lerpf(normal.ambiente, OSCURO.ambiente, k)
	entorno.fog_density = lerpf(normal.niebla, OSCURO.niebla, k)
	entorno.adjustment_contrast = lerpf(normal.contraste, OSCURO.contraste, k)
	sol.light_energy = lerpf(normal.sol, OSCURO.sol, k)
	farol.light_energy = lerpf(normal.farol, OSCURO.farol, k)
	farol.omni_range = lerpf(normal.alcance, OSCURO.alcance, k)

	if _mat_oscuridad != null:
		var peso := clampf(delta * 4.5, 0.0, 1.0)
		var obj_int := lerpf(0.22, 0.52, clampf(k * 2.0, 0.0, 1.0)) if k <= 0.5 else lerpf(0.52, 0.76, (k - 0.5) * 2.0)
		var obj_luz := lerpf(0.46, 0.28, clampf(k * 2.0, 0.0, 1.0)) if k <= 0.5 else lerpf(0.28, 0.18, (k - 0.5) * 2.0)
		var obj_borde := lerpf(0.94, 0.72, clampf(k * 2.0, 0.0, 1.0)) if k <= 0.5 else lerpf(0.72, 0.56, (k - 0.5) * 2.0)
		_vineta_int = lerpf(_vineta_int, obj_int, peso)
		_vineta_luz = lerpf(_vineta_luz, obj_luz, peso)
		_vineta_borde = lerpf(_vineta_borde, obj_borde, peso)
		_mat_oscuridad.set_shader_parameter("intensidad", _vineta_int)
		_mat_oscuridad.set_shader_parameter("radio_luz", _vineta_luz)
		_mat_oscuridad.set_shader_parameter("radio_borde", _vineta_borde)

		var cam := get_viewport().get_camera_3d()
		var vp_size := get_viewport().get_visible_rect().size
		if vp_size.y > 1.0:
			_mat_oscuridad.set_shader_parameter("aspecto", Vector2(vp_size.x / vp_size.y, 1.0))
		if cam != null and jugador != null and is_instance_valid(jugador) and vp_size.x > 1.0 and vp_size.y > 1.0:
			var p_uv := cam.unproject_position(jugador.global_position + Vector3(0.0, 1.1, 0.0)) / vp_size
			_mat_oscuridad.set_shader_parameter("centro_uv", Vector2(clampf(p_uv.x, 0.15, 0.85), clampf(p_uv.y, 0.15, 0.85)))
