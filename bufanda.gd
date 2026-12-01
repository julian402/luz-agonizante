extends MeshInstance3D

# Bufanda de brasa de Ceniza: una cadena de puntos que cuelga del cuello, se queda atrás al
# correr y ondea con un viento suave. Se dibuja como una cinta que mira a la cámara, del rojo
# oscuro del cuello al naranja de la punta, y suelta chispas por la punta.

const PUNTOS = 9
const TRAMO = 0.11          # metros entre puntos (largo total = 0.88 m)
const ANCHO = 0.16
const COLOR_CUELLO = Color(0.55, 0.08, 0.06)
const COLOR_PUNTA = Color(1.0, 0.55, 0.15)

var ancla: Callable          # devuelve la posición del cuello en el mundo
var pj: CharacterBody3D
var pos = []
var antes = []
var tiempo = 0.0
var malla = ImmediateMesh.new()
var chispas: CPUParticles3D


func _ready():
	top_level = true
	global_transform = Transform3D.IDENTITY   # los puntos se dibujan en coordenadas del mundo
	mesh = malla
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = m
	pos.resize(PUNTOS)
	antes.resize(PUNTOS)
	_reiniciar(ancla.call())
	_crear_chispas()


func _reiniciar(cuello):
	for i in PUNTOS:
		pos[i] = cuello + Vector3(0, -TRAMO * i, 0)
		antes[i] = pos[i]


func _physics_process(delta):
	tiempo += delta
	var viento = Vector3(sin(tiempo * 2.3) * 2.0, 0.6 * sin(tiempo * 3.1), 0)
	# al moverse, el aire empuja la bufanda hacia atrás
	var aire = Vector3(-pj.velocity.x, -pj.velocity.y * 0.5, 0) * 2.2
	var fuerza = Vector3(0, -16.0, 0) + viento + aire
	var cuello = ancla.call()
	if cuello.distance_to(pos[0]) > 0.6:
		_reiniciar(cuello)   # Ceniza apareció en otro lado (inicio, revivir): sin latigazo
	pos[0] = cuello
	antes[0] = pos[0]
	for i in range(1, PUNTOS):
		var v = (pos[i] - antes[i]) * 0.93
		antes[i] = pos[i]
		pos[i] += v + fuerza * delta * delta
		pos[i].z = lerpf(pos[i].z, pos[0].z, 0.3)   # siempre un poco hacia la cámara, por fuera de la capa
	for _k in 3:
		for i in range(1, PUNTOS):
			var d = pos[i] - pos[i - 1]
			var largo = d.length()
			if largo > 0.0001:
				pos[i] = pos[i - 1] + d / largo * TRAMO
	_dibujar()
	chispas.global_position = pos[PUNTOS - 1]
	chispas.emitting = visible


func _dibujar():
	malla.clear_surfaces()
	malla.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in PUNTOS:
		var dir = (pos[mini(i + 1, PUNTOS - 1)] - pos[maxi(i - 1, 0)])
		dir.z = 0
		var lado = Vector3(-dir.y, dir.x, 0).normalized()
		var t = float(i) / (PUNTOS - 1)
		var ancho = ANCHO * lerpf(1.0, 0.55, t)
		var c = COLOR_CUELLO.lerp(COLOR_PUNTA, t)
		malla.surface_set_color(c)
		malla.surface_add_vertex(pos[i] + lado * ancho * 0.5)
		malla.surface_set_color(c)
		malla.surface_add_vertex(pos[i] - lado * ancho * 0.5)
	malla.surface_end()


func _crear_chispas():
	chispas = CPUParticles3D.new()
	chispas.amount = 14
	chispas.lifetime = 0.6
	chispas.local_coords = false
	chispas.direction = Vector3.UP
	chispas.spread = 60.0
	chispas.gravity = Vector3(0, 0.8, 0)
	chispas.initial_velocity_min = 0.2
	chispas.initial_velocity_max = 0.6
	var curva = Curve.new()
	curva.add_point(Vector2(0, 1))
	curva.add_point(Vector2(1, 0))
	chispas.scale_amount_curve = curva
	var grad = Gradient.new()
	grad.set_color(0, Color(1.0, 0.8, 0.35, 1))
	grad.set_color(1, Color(1.0, 0.25, 0.05, 0))
	chispas.color_ramp = grad
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var q = QuadMesh.new()
	q.size = Vector2(0.05, 0.05)
	q.material = m
	chispas.mesh = q
	add_child(chispas)
