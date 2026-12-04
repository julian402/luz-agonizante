extends CharacterBody3D

enum Estado { QUIETO, CORRER, AIRE }
# altura del salto que se puede hacer desde cada estado (en el aire es el 2.º salto)
# El mapa tiene muchos escalones de ~2.6 m: el salto doble llega a 3.6 m con margen.
const ALTURA = [2.0, 2.0, 1.6]   # metros, en el orden del enum

@export var camara: Camera3D
@export var speed_caminar = 6.0
@export var speed_correr = 6.0
@export var tiempo_arranque = 0.07   # segundos hasta la rapidez maxima
@export var tiempo_frenado = 0.05    # segundos hasta quedar quieta al soltar
@export var control_aire = 0.8       # en el aire acelera un poco menos
@export var gravedad = 25.0
@onready var anim = $Modelo/AnimationPlayer

# Nombres viejos (los que usan los scripts) -> animacion del modelo KayKit y su rapidez.
# Asi apuntar.gd y esquivar.gd siguen pidiendo "crouch", "attack-melee-right", etc.
const ANIM = {
	"idle": ["Idle", 1.0],
	"sprint": ["Running_A", 1.1],
	"jump": ["Jump_Start", 1.4],
	"fall": ["Jump_Idle", 1.0],
	"attack-melee-right": ["1H_Melee_Attack_Chop", 4.0],
	"attack-melee-left": ["1H_Melee_Attack_Slice_Diagonal", 4.0],
	"attack-remate": ["1H_Melee_Attack_Slice_Horizontal", 3.5],
	"crouch": ["Dodge_Forward", 1.6],
	"hit": ["Hit_A", 2.0],
	"die": ["Death_A", 1.0],
	"poder": ["Spellcast_Shoot", 2.2],
}
const EN_BUCLE = ["Idle", "Running_A", "Jump_Idle"]
# Armas del pack que Ceniza no usa (se queda con las dagas).
const OCULTAR = ["1H_Crossbow", "2H_Crossbow", "Throwable"]
const TEXTURA_CENIZA = preload("res://Assets/Personajes/Ceniza/ceniza_dc.png")
const BRASA = Color("#FF9A3C")
const PROPORCIONES = preload("res://proporciones.gd")
const BUFANDA = preload("res://bufanda.gd")

# Enchufes: otros scripts (las acciones del juego) cambian estas tres variables.
var multiplicador = 1.0     # 1 = rapidez normal, 0.5 = la mitad, 0 = quieto
var empuje = Vector3.ZERO   # velocidad extra en m/s (dash, retroceso)
var accion = ""             # animación de la acción; "" = ninguna
var avance = Vector3.ZERO   # la parte de la velocidad que dan las teclas
var estado = Estado.QUIETO
var altura = 0.0
var saltos = 0   # vuelve a 0 al tocar el suelo
var soltar_plataforma = 0.0
var reloj_coyote = 0.0
var reloj_buffer_salto = 0.0
var forma_plataforma = CapsuleShape3D.new()
var plataformas_ignoradas = {}   # plataformas que el cuerpo está atravesando
var plataforma_soltada = null    # la tabla de la que se bajó con abajo + saltar
const AYUDA_SUBIR = 1.0          # si el tope de la tabla queda hasta 1 m sobre los pies, sube a ella
var enemigos_atravesados = {}
var consulta_plataforma = PhysicsShapeQueryParameters3D.new()
var consulta_suelo: PhysicsRayQueryParameters3D
var consulta_techo: PhysicsRayQueryParameters3D
var esqueleto: Skeleton3D
var hueso_cabeza = -1
var pose_cabeza = Transform3D.IDENTITY
var dagas = []          # materiales de las dagas (brillan al atacar)
var brillo = 0.0
var llama: CPUParticles3D
var luz_llama: OmniLight3D
@onready var salud = get_node_or_null("Salud")
var _en_suelo_antes := true
var _reloj_paso := 0.0
var _vel_y_antes := 0.0


func _ready():
	if camara == null:
		camara = get_viewport().get_camera_3d()
	_fisica_al_ritmo_de_la_pantalla()
	safe_margin = 0.02
	floor_snap_length = 0.15
	floor_max_angle = deg_to_rad(50.0)
	set_collision_mask_value(1, true)
	set_collision_mask_value(2, true)
	forma_plataforma.radius = 0.37
	forma_plataforma.height = 1.75
	consulta_plataforma.shape = forma_plataforma
	consulta_plataforma.collision_mask = 2
	consulta_plataforma.exclude = [get_rid()]
	consulta_suelo = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 2)
	consulta_suelo.exclude = [get_rid()]
	consulta_techo = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, 1)
	consulta_techo.exclude = [get_rid()]
	for n in EN_BUCLE:
		if anim.has_animation(n):
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	for n in OCULTAR:
		var arma = $Modelo.find_child(n, true, false)
		if arma != null:
			arma.visible = false
	# Estilo Dead Cells: capa indigo, luz en bandas, borde de brasa y contorno oscuro.
	Estilo.aplicar($Modelo, BRASA, Color.WHITE, 0.02, TEXTURA_CENIZA)
	_silueta()
	_llama_en_la_cabeza()
	_brillo_de_las_dagas()
	var b = BUFANDA.new()
	b.pj = self
	b.ancla = func(): return _punto_de_la_cabeza(0.05) + Vector3(0, 0, 0.3)   # nuca, por fuera de la capa
	add_child(b)
	_iniciar_atravesar_enemigos()


# La fisica corre a 60 cuadros por segundo; en un monitor de 120/144 Hz el dibujo va mas rapido
# que el movimiento y Ceniza se ve a saltos. Se pone la fisica al mismo ritmo que la pantalla.
func _fisica_al_ritmo_de_la_pantalla():
	var hz = DisplayServer.screen_get_refresh_rate()
	if hz <= 0.0 or OS.has_feature("web"):
		hz = 60.0
	Engine.physics_ticks_per_second = clampi(int(round(hz)), 60, 165)
	Engine.max_physics_steps_per_frame = 8


# Silueta de acción: el modelo más delgado y alto, y proporciones nuevas en el esqueleto
# (cabeza chica, piernas y brazos largos; ver proporciones.gd).
func _silueta():
	$Modelo.transform.basis = Basis.from_scale(Vector3(-0.74, 0.9, -0.74))
	esqueleto = $Modelo.find_children("*", "Skeleton3D", true, false)[0]
	var prop = PROPORCIONES.new()
	esqueleto.add_child(prop)
	hueso_cabeza = esqueleto.find_bone("head")
	# la pose de la cabeza ya con las proporciones nuevas (fuera de esta señal se lee la de antes)
	prop.modification_processed.connect(func(): pose_cabeza = esqueleto.get_bone_global_pose(hueso_cabeza))


# Un punto de la cabeza en el mundo: alto = sobre el cuello (en unidades del hueso), atras = hacia la espalda.
func _punto_de_la_cabeza(alto, atras = 0.0):
	return esqueleto.global_transform * pose_cabeza * Vector3(0, alto, atras)


# Las dagas brillan como brasa al atacar y, más suave, cuando el Estallido está cargado.
func _brillo_de_las_dagas():
	for n in ["Knife", "Knife_Offhand"]:
		var d = $Modelo.find_child(n, true, false)
		if d == null:
			continue
		var m = d.get_surface_override_material(0).duplicate()
		d.set_surface_override_material(0, m)
		dagas.append(m)


func _actualizar_brillos(delta):
	var poder = get_node_or_null("Poder")
	var meta = 0.0
	if accion.begins_with("attack"):
		meta = 2.2
	elif poder != null and poder.listo():
		meta = 0.9 + 0.3 * sin(Time.get_ticks_msec() * 0.008)
	brillo = move_toward(brillo, meta, delta * 10.0)
	for m in dagas:
		m.set_shader_parameter("emision", Color(1.0, 0.35, 0.05) * brillo)
		m.set_shader_parameter("tinte", Color.WHITE.lerp(Color(1.0, 0.45, 0.15), clampf(brillo * 0.45, 0.0, 1.0)))
	if llama != null:
		llama.global_position = _punto_de_la_cabeza(0.95)
		var parpadeo = 1.0 + 0.15 * sin(Time.get_ticks_msec() * 0.023) + 0.1 * sin(Time.get_ticks_msec() * 0.051)
		luz_llama.light_energy = 0.6 * parpadeo


# Brasas que suben de la capucha: Ceniza lleva la ultima llama.
# Van en Ceniza (no en el hueso de la cabeza) para no heredar la escala del esqueleto del modelo;
# cada cuadro se ponen arriba de la capucha (_actualizar_brillos).
func _llama_en_la_cabeza():
	var p = CPUParticles3D.new()
	p.amount = 40
	p.lifetime = 0.75
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 18.0
	p.gravity = Vector3(0, 1.5, 0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.3
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.1
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	var curva = Curve.new()
	curva.add_point(Vector2(0, 1))
	curva.add_point(Vector2(1, 0))
	p.scale_amount_curve = curva
	var grad = Gradient.new()
	grad.set_color(0, Color(1.0, 0.85, 0.4, 1))
	grad.set_color(1, Color(1.0, 0.3, 0.05, 0))
	p.color_ramp = grad
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var q = QuadMesh.new()
	q.size = Vector2(0.16, 0.16)
	q.material = m
	p.mesh = q
	p.top_level = true
	add_child(p)
	llama = p
	# una luz chica que parpadea: la llama ilumina la capucha y lo que está cerca
	luz_llama = OmniLight3D.new()
	luz_llama.light_color = Color(1.0, 0.55, 0.2)
	luz_llama.omni_range = 1.6
	p.add_child(luz_llama)


func _physics_process(delta):
	_actualizar_brillos(delta)
	soltar_plataforma = maxf(soltar_plataforma - delta, 0.0)
	reloj_buffer_salto = maxf(reloj_buffer_salto - delta, 0.0)
	var muerta = accion == "die" or (salud != null and salud.vida <= 0)

	if is_on_floor():
		saltos = 0
		reloj_coyote = 0.14
	else:
		reloj_coyote = maxf(reloj_coyote - delta, 0.0)
		var g = gravedad * (1.25 if velocity.y < 0.0 else 1.0)
		velocity.y -= g * delta

	if not muerta:
		if Input.is_action_just_pressed("saltar"):
			if Input.is_action_pressed("move_down") and is_on_floor() and _sobre_plataforma():
				soltar_plataforma = 0.24
				velocity.y = -2.0
				reloj_coyote = 0.0
				reloj_buffer_salto = 0.0
			else:
				reloj_buffer_salto = 0.15

		if reloj_buffer_salto > 0.0:
			if reloj_coyote > 0.0:
				velocity.y = sqrt(2 * gravedad * ALTURA[Estado.CORRER])
				saltos = 1
				reloj_coyote = 0.0
				reloj_buffer_salto = 0.0
				Sonido.tocar("salto", -3.0, 0.06)
			elif saltos < 2:
				velocity.y = sqrt(2 * gravedad * ALTURA[Estado.AIRE])
				saltos = 2
				reloj_buffer_salto = 0.0
				Sonido.tocar("doble_salto", -2.0, 0.05)

		if Input.is_action_just_released("saltar") and velocity.y > 0.0:
			velocity.y *= 0.58
	else:
		reloj_buffer_salto = 0.0

	# subiendo o bajando a propósito: se ignoran todas las plataformas atravesables
	var atravesando = soltar_plataforma > 0.0 or velocity.y > 0.05
	set_collision_mask_value(2, not atravesando)
	# si no, solo se ignoran las que el cuerpo ya tiene encima de los pies
	_actualizar_plataformas_ignoradas()

	if muerta:
		avance = Vector3.ZERO
		velocity.x = empuje.x
		velocity.z = empuje.z
	else:
		var entrada = Vector3.ZERO
		if prueba == 0:
			entrada.x = Input.get_axis("move_left", "move_right")
		else:
			var input_dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
			entrada = Vector3(input_dir.x, 0.0, input_dir.y)
		# solo el giro de la cámara en Y, para que la inclinación no afecte
		var giro_cam = camara.global_rotation.y
		var direction = entrada.rotated(Vector3.UP, giro_cam).normalized()

		var corre = Input.is_action_pressed("correr")
		var speed = speed_correr if corre else speed_caminar
		var objetivo = direction * speed * multiplicador
		var tiempo = tiempo_arranque if direction.length() > 0.0 else tiempo_frenado
		var paso = speed / tiempo * delta
		if not is_on_floor():
			paso *= control_aire
		avance = avance.move_toward(objetivo, paso)
		velocity.x = avance.x + empuje.x
		velocity.z = avance.z + empuje.z

		if direction.length() > 0:
			basis = Basis.looking_at(direction)

	_en_suelo_antes = is_on_floor()
	_vel_y_antes = velocity.y
	move_and_slide()
	if not _en_suelo_antes and is_on_floor() and _vel_y_antes < -3.5:
		Sonido.tocar("aterrizar", -4.0, 0.08)
		_reloj_paso = 0.16
	if is_on_floor() and accion == "" and absf(velocity.x) > 1.8 and not muerta:
		_reloj_paso -= delta
		if _reloj_paso <= 0.0:
			Sonido.tocar("paso", -9.0, 0.10, 0.18)
			_reloj_paso = 0.28
	else:
		_reloj_paso = minf(_reloj_paso, 0.08)
	_resbalar_del_borde(delta)
	if prueba == 0:
		global_position.z = 0.0
	estado = elegir_estado()
	altura = ALTURA[estado]
	animar()
	_prueba()


# Ceniza y los enemigos no chocan entre si: antes, al saltar mucho o con el empujon de un golpe,
# Ceniza caia sobre la cabeza de un enemigo y quedaba parada ahi, como volando sobre el piso.
# Los golpes no cambian: se buscan con consultas aparte, no con el choque de los cuerpos.
func _iniciar_atravesar_enemigos():
	if not is_inside_tree():
		return
	for e in get_tree().get_nodes_in_group("enemigos"):
		_registrar_enemigo(e)
	if not get_tree().node_added.is_connected(_al_agregar_nodo):
		get_tree().node_added.connect(_al_agregar_nodo)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	for e in get_tree().get_nodes_in_group("enemigos"):
		_registrar_enemigo(e)


func _al_agregar_nodo(n: Node):
	if n is PhysicsBody3D:
		_registrar_enemigo.call_deferred(n)


func _registrar_enemigo(e: Node):
	if not is_inside_tree() or not is_instance_valid(e) or not e.is_inside_tree():
		return
	if e is PhysicsBody3D and e.is_in_group("enemigos") and not enemigos_atravesados.has(e):
		add_collision_exception_with(e)
		e.add_collision_exception_with(self)
		enemigos_atravesados[e] = true
		e.tree_exited.connect(func(): enemigos_atravesados.erase(e))


# Al borde de un piso la capsula se apoya solo con la curva y Ceniza parecia flotar en el aire.
# Si bajo el centro no hay piso, se la empuja hacia afuera hasta que cae.
const RESBALAR = 3.0   # m/s
var consulta_borde: PhysicsRayQueryParameters3D


func _hay_piso(dx) -> bool:
	if consulta_borde == null:
		consulta_borde = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO)
		consulta_borde.exclude = [get_rid()]
	consulta_borde.collision_mask = collision_mask
	consulta_borde.from = global_position + Vector3(dx, 0.3, 0)
	consulta_borde.to = global_position + Vector3(dx, -0.2, 0)
	return not get_world_3d().direct_space_state.intersect_ray(consulta_borde).is_empty()


func _resbalar_del_borde(delta):
	if not is_on_floor() or velocity.y > 0.05 or _hay_piso(0.0):
		return
	var lado = 0.0
	if _hay_piso(-0.3):
		lado = 1.0      # el piso esta a la izquierda: cae por la derecha
	elif _hay_piso(0.3):
		lado = -1.0
	if lado != 0.0:
		var antes = global_position
		move_and_collide(Vector3(lado * RESBALAR * delta, 0, 0))
		global_position.z = antes.z


func _sobre_plataforma() -> bool:
	consulta_suelo.from = global_position + Vector3(0, 0.2, 0)
	consulta_suelo.to = global_position + Vector3(0, -0.25, 0)
	var r = get_world_3d().direct_space_state.intersect_ray(consulta_suelo)
	if r.is_empty():
		return false
	plataforma_soltada = r.collider
	return true


# Cada tabla atravesable que el cuerpo toca y que queda por encima de los pies:
#  - si el tope está cerca (hasta AYUDA_SUBIR) y no vamos subiendo, el personaje
#    se impulsa un poquito y queda parado encima (no hace falta caer justo con los pies);
#  - si está más alta, se atraviesa (excepción de colisión).
# La tabla que se pisa sigue siendo sólida.
func _actualizar_plataformas_ignoradas():
	consulta_plataforma.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, 0.875, 0))
	var dentro = {}
	var pies = global_position.y
	for r in get_world_3d().direct_space_state.intersect_shape(consulta_plataforma, 8):
		var c = r.collider
		if not c is CollisionObject3D:
			continue
		var caja = _caja_plataforma(c, r.shape)
		var tope = caja.end.y
		if tope <= pies + 0.05:
			continue
		dentro[c] = true
		# un poco de margen: si los pies quedan justo en la orilla igual sube
		var encima = global_position.x > caja.position.x - 0.15 and global_position.x < caja.end.x + 0.15
		var subir = encima and tope - pies <= AYUDA_SUBIR and velocity.y <= 0.05
		if subir and soltar_plataforma <= 0.0 and c != plataforma_soltada:
			consulta_techo.from = Vector3(global_position.x, tope + 0.08, 0.0)
			consulta_techo.to = Vector3(global_position.x, tope + 1.85, 0.0)
			if get_world_3d().direct_space_state.intersect_ray(consulta_techo).is_empty():
				velocity.y = sqrt(2.0 * gravedad * (tope - pies + 0.15))
	if plataforma_soltada != null and not dentro.has(plataforma_soltada) and soltar_plataforma <= 0.0:
		plataforma_soltada = null
	for c in plataformas_ignoradas.keys():
		if not dentro.has(c) and is_instance_valid(c):
			remove_collision_exception_with(c)
	for c in dentro:
		if not plataformas_ignoradas.has(c):
			add_collision_exception_with(c)
	plataformas_ignoradas = dentro


func _caja_plataforma(c: CollisionObject3D, indice: int) -> AABB:
	var duenio = c.shape_find_owner(indice)
	var forma = c.shape_owner_get_shape(duenio, 0)
	var xf = c.global_transform * c.shape_owner_get_transform(duenio)
	var caja: AABB
	if forma is BoxShape3D:
		caja = AABB(-forma.size * 0.5, forma.size)
	else:
		caja = forma.get_debug_mesh().get_aabb()
	return xf * caja


func elegir_estado():
	if not is_on_floor():
		return Estado.AIRE
	var rapidez = Vector2(velocity.x, velocity.z).length()
	if rapidez < 0.1:
		return Estado.QUIETO
	return Estado.CORRER   # Ceniza no camina: siempre corre


func animacion(n):
	return ANIM.get(n, [n, 1.0])[0]


# Pone la animacion traducida; si ya es la puesta no la reinicia
# (las de una vez, como saltar o morir, se quedan en su ultimo cuadro).
func tocar(n):
	var datos = ANIM.get(n, [n, 1.0])
	if not anim.has_animation(datos[0]):
		return
	if anim.assigned_animation == datos[0]:
		return
	anim.play(datos[0], 0.08, datos[1])


func animar():
	anim.speed_scale = 1.0
	if accion != "":
		tocar(accion)
		return
	match estado:
		Estado.QUIETO:
			tocar("idle")
		Estado.CORRER:
			tocar("sprint")
			anim.speed_scale = clampf(absf(velocity.x) / speed_correr, 0.6, 1.0)
		Estado.AIRE:
			tocar("jump" if velocity.y > 0 else "fall")


# ---------------------------------------------------------------------------
# PRUEBAS AUTOMÁTICAS. No hace falta entender esta parte: en el Inspector del
# Personaje elijan "Prueba" (y, si la prueba usa una acción, escriban su nombre
# en "Accion Prueba"). Con F5 el personaje se mueve solo y escribe los números
# en el panel Output. La última línea de _physics_process() es _prueba().
# ---------------------------------------------------------------------------
@export_enum("Ninguna", "Avanzar 60 cuadros", "Avanzar 60 y soltar", "Avanzar y la acción desde el cuadro 30", "Mantener la acción 2 s") var prueba = 0
@export var accion_prueba = ""
var _cuadro = 0
var _termino = false
var _y_max = 0.0
var _cuadro_max = 0


func _prueba():
	if prueba == 0 or _termino:
		return
	_cuadro += 1
	var avanzar = "move_up"
	if _cuadro == 1:
		if prueba <= 3:
			_apretar(avanzar)
		if prueba == 4:
			_apretar(accion_prueba)
		return
	var n = _cuadro - 1
	if prueba == 3 and n == 30:
		_apretar(accion_prueba)
	if prueba == 2 and n == 60:
		Input.action_release(avanzar)
	var marcas = []
	if prueba == 1:
		marcas = [1, 2, 3, 5, 10, 15, 20, 30, 60]
	elif prueba == 2:
		marcas = [59, 60, 61, 62, 63, 65, 70, 80, 90]
	elif prueba == 3:
		marcas = [29, 30, 31, 32, 33, 35, 40, 45, 50, 60, 75, 90]
	else:
		marcas = [1, 15, 30, 45, 60, 75, 90, 105, 120, 135, 150]
	if n in marcas:
		print("[prueba] cuadro ", n, ": ", _resumen())
	_cambios(n)
	if global_position.y > _y_max + 0.0001:
		_y_max = global_position.y
		_cuadro_max = n
	if n == marcas[-1]:
		Input.action_release(avanzar)
		_soltar(accion_prueba)
		_termino = true
		if _y_max > 0.01:
			print("[prueba] altura máxima ", snappedf(_y_max, 0.01), " en el cuadro ", _cuadro_max)


func _resumen():
	var t = "posición " + str(global_position.snappedf(0.01))
	t += " · rapidez " + str(snappedf(Vector2(velocity.x, velocity.z).length(), 0.01))
	t += " · y " + str(snappedf(global_position.y, 0.01))
	t += " · animación " + str(anim.current_animation)
	for nodo in _con_estado():
		t += " · " + str(nodo.name) + ".estado " + _nombre(nodo)
	return t


# Escribe el cuadro exacto en el que cambia cualquier variable "estado".
var _antes = {}


func _cambios(n):
	for nodo in _con_estado():
		var e = _nombre(nodo)
		if _antes.has(nodo) and _antes[nodo] != e:
			print("[prueba] cuadro ", n, ": ", nodo.name, ".estado cambia a ", e)
		_antes[nodo] = e


func _con_estado():
	var lista = []
	for nodo in [self] + get_children() + get_tree().get_nodes_in_group("probar"):
		if nodo.get_script() != null and "estado" in nodo:
			lista.append(nodo)
	return lista


func _nombre(nodo):
	var nombres = nodo.get_script().get_script_constant_map().get("Estado", {})
	for k in nombres:
		if nombres[k] == nodo.estado:
			return k
	return str(nodo.estado)


func _apretar(a):
	if a == "":
		print("[prueba] escriban el nombre de la acción en 'Accion Prueba'")
	elif not InputMap.has_action(a):
		print("[prueba] falta la acción '", a, "' en el Input Map")
	else:
		Input.action_press(a)


func _soltar(a):
	if a != "" and InputMap.has_action(a):
		Input.action_release(a)
