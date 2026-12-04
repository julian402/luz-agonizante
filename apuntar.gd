extends Node

@export var tecla = "chispazo"
@export var alcance = 2.0
@export_enum("Personaje", "Centro de la cámara", "Mouse") var desde = 0
@export var danio = 2
@export var cadencia = 0.3
@export var danio_remate = 4   # daño del 3.er golpe del combo
# Desde el Personaje ya no es un rayo: es una bola delante de Ceniza (se falla menos).
# Alcance corto (0.55 + 0.5 = 1.05 m): más corto que el ataque del Carroñero (1.5 m), así que
# quedarse quieta apretando J no basta: hay que meterse cuando el enemigo termina su golpe.
@export var radio_golpe = 0.5
@export var distancia_golpe = 0.55
# Empujoncito hacia adelante al atacar (m/s) y lo que dura la animación.
@export var empujon = 2.0
@export var tiempo_animacion = 0.2
@export var ventana_combo = 0.55
@onready var pj = get_parent()

var origen = Vector3.ZERO   # de dónde sale el rayo
var hasta = Vector3.ZERO    # dónde termina el rayo
var espera = 0.0
var reloj_combo = 0.0
var combo = 0   # golpes seguidos; vuelve a 0 al expirar la ventana de combo
var bola_golpe = SphereShape3D.new()
var consulta_golpe = PhysicsShapeQueryParameters3D.new()
var salud = null


func _ready():
	if pj != null:
		salud = pj.get_node_or_null("Salud")
	bola_golpe.radius = radio_golpe
	consulta_golpe.shape = bola_golpe
	consulta_golpe.exclude = [pj.get_rid()]
	# Tambien areas: las bolas de veneno (grupo "rompibles") se rompen con la espada.
	consulta_golpe.collide_with_areas = true


func _physics_process(delta):
	if pj == null or pj.accion == "die" or (salud != null and salud.vida <= 0):
		return
	espera -= delta
	reloj_combo = maxf(reloj_combo - delta, 0.0)
	if reloj_combo <= 0.0:
		combo = 0
	if Input.is_action_pressed(tecla) and espera <= 0.001:
		espera = cadencia
		reloj_combo = ventana_combo
		combo += 1
		var este_danio = danio
		var remate = combo == 3
		if remate:   # el remate del combo
			este_danio = danio_remate
			combo = 0
		animar_ataque(remate, combo)
		mostrar_arco(remate)
		Sonido.tocar("ataque_remate" if remate else "ataque1", -1.5, 0.07)
		if remate:
			Efectos.temblar(pj, 0.08, 0.15)
		if desde == 0:
			golpe_cercano(este_danio)
		else:
			golpe_rayo(este_danio)


# Una bola delante del pecho: le pega a todo lo que toque, no solo a lo del centro.
func golpe_cercano(este_danio):
	var adelante = -pj.global_basis.z
	var centro = pj.global_position + Vector3(0, 0.9, 0) + adelante * distancia_golpe
	bola_golpe.radius = radio_golpe
	consulta_golpe.transform = Transform3D(Basis.IDENTITY, centro)
	var tocados = pj.get_world_3d().direct_space_state.intersect_shape(consulta_golpe, 16)
	var golpeados = []
	var golpeo_enemigo := false
	for t in tocados:
		var c = t.collider
		if c in golpeados or not c.has_method("recibir_golpe"):
			continue
		golpeados.append(c)
		# Cada golpe a un enemigo carga el Estallido de luz.
		var poder = pj.get_node_or_null("Poder")
		if c.is_in_group("enemigos"):
			golpeo_enemigo = true
			if poder != null:
				poder.sumar(poder.por_golpe)
		mostrar_chispa(c.global_position + Vector3(0, 1, 0) - adelante * 0.3, 0.3)
		c.recibir_golpe(este_danio)
	if golpeo_enemigo:
		Sonido.tocar("golpe_enemigo", -1.0, 0.08)


# Desde la cámara o el mouse se sigue usando el rayo del Taller 8.
func golpe_rayo(este_danio):
	var golpe = lanzar_rayo()
	if golpe.is_empty():
		mostrar_chispa(hasta, 0.12)
		return
	mostrar_chispa(golpe.position, 0.3)
	if golpe.collider.has_method("recibir_golpe"):
		golpe.collider.recibir_golpe(este_danio)


func lanzar_rayo():
	var hacia
	if desde == 0:   # desde el pecho, hacia donde mira el personaje
		origen = pj.global_position + Vector3(0, 0.8, 0)
		hacia = origen - pj.global_basis.z * alcance
	else:            # desde la cámara, por un punto de la pantalla
		var cam = get_viewport().get_camera_3d()
		var punto = get_viewport().get_visible_rect().size / 2
		if desde == 2:
			punto = get_viewport().get_mouse_position()
		origen = cam.project_ray_origin(punto)
		hacia = origen + cam.project_ray_normal(punto) * alcance
	hasta = hacia
	var consulta = PhysicsRayQueryParameters3D.create(origen, hacia)
	consulta.exclude = [pj.get_rid()]
	return pj.get_world_3d().direct_space_state.intersect_ray(consulta)


# Usa los enchufes del Personaje: animación y empujón (sin tocar personaje.gd).
# Si la esquiva está activa (ya usa accion y empuje), no se pisa.
func animar_ataque(remate = false, golpe = 1):
	var esquiva = pj.get_node_or_null("Esquivar")
	if esquiva != null and esquiva.estado == 1:
		return
	if pj.accion != "" or pj.empuje != Vector3.ZERO:
		return
	var nombre = "attack-remate" if remate else ("attack-melee-left" if golpe == 2 else "attack-melee-right")
	pj.accion = nombre
	var empuje = -pj.global_basis.z * empujon
	empuje.y = 0.0
	pj.empuje = empuje
	get_tree().create_timer(0.1).timeout.connect(func():
		if pj.empuje == empuje:
			pj.empuje = Vector3.ZERO)
	get_tree().create_timer(tiempo_animacion).timeout.connect(func():
		if pj.accion == nombre:
			pj.accion = "")


# Un tajo fino delante de Ceniza que gira 90 grados de arriba hacia abajo en 0.1 s.
# Golpe normal naranja; el remate es blanco y más grande.
func mostrar_arco(remate):
	var adentro = 0.95
	var afuera = 1.25
	var color = Color(1.0, 0.7, 0.28, 0.85)
	var dura = 0.1
	if remate:
		adentro = 1.1
		afuera = 1.65
		color = Color(1, 1, 1, 0.95)
		dura = 0.14
	var malla = ImmediateMesh.new()
	malla.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var pasos = 10
	for i in pasos + 1:
		# Un arco de 70 grados centrado adelante (-z); la punta es más fina.
		var t = float(i) / pasos
		var a = deg_to_rad(lerpf(35.0, -35.0, t))
		var dir = Vector3(0, sin(a), -cos(a))
		var grosor = lerpf(afuera, adentro + 0.04, t)
		malla.surface_add_vertex(dir * adentro)
		malla.surface_add_vertex(dir * grosor)
	malla.surface_end()
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	# El pivote tiene la orientación de Ceniza; el arco gira dentro de él.
	var pivote = Node3D.new()
	pj.get_parent().add_child(pivote)
	pivote.global_transform = Transform3D(pj.global_basis.orthonormalized(), pj.global_position + Vector3(0, 0.9, 0))
	var arco = MeshInstance3D.new()
	arco.mesh = malla
	arco.material_override = mat
	arco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivote.add_child(arco)
	arco.rotation.x = deg_to_rad(-55.0)
	var t = arco.create_tween()
	t.tween_property(arco, "rotation:x", deg_to_rad(35.0), dura).set_ease(Tween.EASE_OUT)
	t.tween_property(mat, "albedo_color:a", 0.0, 0.08)
	t.tween_callback(pivote.queue_free)


# El golpe se marca con una chispa naranja donde pega (o donde termina).
func mostrar_chispa(punto, tamano):
	var chispa = MeshInstance3D.new()
	var bola = SphereMesh.new()
	bola.radius = tamano
	bola.height = tamano * 2
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("#FFB347")
	# Se dibuja encima del modelo: si no, queda escondida dentro del Coloso.
	mat.no_depth_test = true
	bola.material = mat
	chispa.mesh = bola
	var luz = OmniLight3D.new()
	luz.light_color = Color("#FFB347")
	luz.light_energy = 3.0
	luz.omni_range = 2.5
	chispa.add_child(luz)
	pj.get_parent().add_child(chispa)
	chispa.global_position = punto
	# Dura 0.1 s y se borra.
	get_tree().create_timer(0.1).timeout.connect(chispa.queue_free)
