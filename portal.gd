extends Node3D

# Portal pixel-art interactivo (E / W / Arriba) que teletransporta a Ceniza y ajusta la camara.

const SHADER_PORTAL := preload("res://materiales/portal_pixel.gdshader")
const COOLDOWN_MS := 1200

static var _ultimo_uso_ms: int = 0

var destino: Vector3 = Vector3.ZERO
var etiqueta: String = ""
var destino_nombre: String = ""
var jugador_cerca: Node3D = null

var _color_primario: Color = Color("#4DE8C2")
var _luz: OmniLight3D = null
var _etiqueta_3d: Label3D = null
var _tiempo: float = 0.0
var _was_e: bool = false


func _ready() -> void:
	add_to_group("portales")


func armar(
	pos: Vector3,
	nuevo_destino: Vector3,
	nueva_etiqueta: String,
	color_primario: Color,
	color_secundario: Color,
	nombre_destino: String = ""
) -> void:
	position = pos
	destino = nuevo_destino
	etiqueta = nueva_etiqueta
	destino_nombre = nombre_destino if nombre_destino != "" else nueva_etiqueta
	_color_primario = color_primario

	var mat := ShaderMaterial.new()
	mat.shader = SHADER_PORTAL
	mat.set_shader_parameter("color_one", color_primario)
	mat.set_shader_parameter("color_two", color_secundario)
	mat.set_shader_parameter("layers", 10)
	mat.set_shader_parameter("pixel_size", 10.0)
	mat.set_shader_parameter("resolution", Vector2(256.0, 256.0))
	mat.set_shader_parameter("radius", 0.42)
	mat.set_shader_parameter("depth_amount", 0.7)

	var quad := QuadMesh.new()
	quad.size = Vector2(1.9, 2.7)

	var malla := MeshInstance3D.new()
	malla.name = "MallaPortal"
	malla.mesh = quad
	malla.material_override = mat
	malla.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	malla.position = Vector3(0.0, 1.35, -0.85)
	add_child(malla)

	_armar_marco_runico(color_primario)

	_luz = OmniLight3D.new()
	_luz.name = "LuzPortal"
	_luz.light_color = color_primario
	_luz.light_energy = 2.0
	_luz.omni_range = 6.0
	_luz.shadow_enabled = false
	_luz.distance_fade_enabled = true
	_luz.distance_fade_begin = 22.0
	_luz.distance_fade_length = 6.0
	_luz.position = Vector3(0.0, 1.35, -0.3)
	add_child(_luz)

	var area := Area3D.new()
	area.name = "AreaPortal"
	area.collision_layer = 0
	area.collision_mask = 1
	area.monitoring = true
	area.monitorable = false
	area.position = Vector3(0.0, 1.1, 0.0)

	var forma := CollisionShape3D.new()
	var esfera := SphereShape3D.new()
	esfera.radius = 1.65
	forma.shape = esfera
	area.add_child(forma)
	area.body_entered.connect(_al_entrar)
	area.body_exited.connect(_al_salir)
	add_child(area)

	_etiqueta_3d = Label3D.new()
	_etiqueta_3d.name = "EtiquetaPortal"
	_etiqueta_3d.text = "[E / W] " + etiqueta
	_etiqueta_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_etiqueta_3d.no_depth_test = true
	_etiqueta_3d.position = Vector3(0.0, 3.05, 0.2)
	_etiqueta_3d.font_size = 38
	_etiqueta_3d.pixel_size = 0.006
	_etiqueta_3d.outline_size = 12
	_etiqueta_3d.modulate = Color("#F2C14E")
	_etiqueta_3d.visible = false
	add_child(_etiqueta_3d)


func _armar_marco_runico(color_primario: Color) -> void:
	var mat_marco := StandardMaterial3D.new()
	mat_marco.albedo_color = color_primario.darkened(0.78)
	mat_marco.roughness = 0.88
	mat_marco.emission_enabled = true
	mat_marco.emission = color_primario
	mat_marco.emission_energy_multiplier = 0.32

	var mesh_pilar := BoxMesh.new()
	mesh_pilar.size = Vector3(0.12, 2.65, 0.14)

	for lado in [-1.0, 1.0]:
		var pilar := MeshInstance3D.new()
		pilar.name = "PilarIzq" if lado < 0.0 else "PilarDer"
		pilar.mesh = mesh_pilar
		pilar.material_override = mat_marco
		pilar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pilar.position = Vector3(float(lado) * 1.01, 1.325, -0.88)
		add_child(pilar)

	var mesh_dintel := BoxMesh.new()
	mesh_dintel.size = Vector3(2.15, 0.14, 0.16)

	var dintel := MeshInstance3D.new()
	dintel.name = "Dintel"
	dintel.mesh = mesh_dintel
	dintel.material_override = mat_marco
	dintel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dintel.position = Vector3(0.0, 2.72, -0.88)
	add_child(dintel)


func _al_entrar(cuerpo: Node) -> void:
	if cuerpo is Node3D and cuerpo.is_in_group("jugador"):
		jugador_cerca = cuerpo as Node3D
		if _etiqueta_3d != null:
			_etiqueta_3d.visible = true


func _al_salir(cuerpo: Node) -> void:
	if cuerpo == jugador_cerca:
		jugador_cerca = null
		if _etiqueta_3d != null:
			_etiqueta_3d.visible = false


func _process(delta: float) -> void:
	_tiempo += delta

	if _luz != null and is_instance_valid(_luz):
		_luz.light_energy = 1.9 + 0.3 * sin(_tiempo * 3.2)

	var e_ahora := Input.is_physical_key_pressed(KEY_E)
	var e_flanco := e_ahora and not _was_e
	_was_e = e_ahora

	if jugador_cerca != null and is_instance_valid(jugador_cerca):
		if _etiqueta_3d != null:
			_etiqueta_3d.visible = true
			_etiqueta_3d.position.y = 3.05 + 0.06 * sin(_tiempo * 4.5)
		if not get_tree().paused:
			if e_flanco or Input.is_action_just_pressed("ui_up") or Input.is_action_just_pressed("move_up"):
				activar(jugador_cerca)
	else:
		if _etiqueta_3d != null and _etiqueta_3d.visible:
			_etiqueta_3d.visible = false


func activar(cuerpo: Node3D) -> bool:
	if cuerpo == null or not is_instance_valid(cuerpo):
		return false
	var ahora_ms := Time.get_ticks_msec()
	if ahora_ms - _ultimo_uso_ms < COOLDOWN_MS:
		return false
	_ultimo_uso_ms = ahora_ms

	var padre_fx := get_parent()
	if padre_fx == null:
		padre_fx = get_tree().current_scene

	if padre_fx != null:
		Efectos.chispas(padre_fx, global_position + Vector3(0.0, 1.0, 0.0), _color_primario, 20)
		Efectos.anillo(padre_fx, global_position + Vector3(0.0, 1.0, 0.0), _color_primario, 1.8)

	cuerpo.global_position = destino + Vector3(0.0, 0.25, 0.0)
	if "velocity" in cuerpo:
		cuerpo.velocity = Vector3.ZERO

	var cam := get_viewport().get_camera_3d()
	if cam != null and "posicion_suave" in cam:
		cam.posicion_suave = Vector3(destino.x, destino.y + 2.0, cam.global_position.z)
		cam.global_position = cam.posicion_suave

	if padre_fx != null:
		Efectos.chispas(padre_fx, destino + Vector3(0.0, 1.0, 0.0), _color_primario, 24)
		Efectos.anillo(padre_fx, destino, _color_primario, 2.0)
		if destino_nombre != "":
			Efectos.numero(padre_fx, destino + Vector3(0.0, 2.5, 0.0), destino_nombre, Color("#7CE8FF"))

	Sonido.tocar("sello_romper", -2.0, 0.08)
	return true
