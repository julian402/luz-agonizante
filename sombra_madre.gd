extends CharacterBody3D

# Sombra Madre: jefe final multi-fase en el Trono de la Sombra.
# Compatible con etapas.gd, partida.gd, mapa.gd, apuntar.gd y poder.gd.

enum Estado {
	IDLE_ESPERA,
	PERSIGUIENDO,
	AVISO_TAJO,
	AVISO_SALTO,
	EN_SALTO,
	AVISO_RAFAGA,
	AVISO_PASO,
	DESAPARECIDO,
	RECARGA,
	MUERTO,
}

enum Ataque {
	NINGUNO,
	TAJO_ABISAL,
	SALTO_DEVASTADOR,
	RAFAGA_SOMBRAS,
	PASO_SOMBRA,
}

const COLOR_CARMESI = Color("#FF2A5F")
const COLOR_HUESO = Color("#4B2838")
const COLOR_ORO = Color("#FFD07A")
const COLOR_RAFAGA = Color("#E836FF")
const COLOR_PASO = Color("#9D4EDD")

const PROYECTIL = preload("res://proyectil.tscn")
const ORBE = preload("res://orbe.tscn")
const BARRA = preload("res://barra_enemigo.tscn")

const CORONA_Y = 4.02
const ORBITA_Y = 1.9
const ORBITA_RADIO = 1.65
const GRAVEDAD_SALTO = 22.0
const VEL_SALTO_Y = 11.5

# Exports compatibles con Coloso/nivel.tscn + limites propios de arena.
@export var rapidez = 3.6
@export var rango_ver = 22.0
@export var rango_ataque = 4.2
@export var tiempo_aviso = 0.68
@export var tiempo_recarga = 1.15
@export var alcance_golpe = 3.2
@export var danio = 24
@export var vida = 95.0
@export var vida_huida = 0.0
@export var orbe_valor = 0
@export var es_meta = true
@export var retroceso = 0.6
@export var tiempo_retroceso = 0.08
@export var arena_min_x = 164.0
@export var arena_max_x = 225.0

var estado = Estado.IDLE_ESPERA
var ultimo_ataque = Ataque.NINGUNO
var vida_max = 95.0
var muerto = false
var fase2 = false
var enfurecido = false   # alias de fase2 para compatibilidad

var jugador = null
var etapas_ref = null
@onready var anim = $Modelo/AnimationPlayer

var corona: Node3D = null
var orbita: Node3D = null
var destello: OmniLight3D = null
var particulas_aura: CPUParticles3D = null
var aviso: Label3D = null
var barra_interna = null

var _mats_corona: Array[StandardMaterial3D] = []
var _mats_orbita: Array[StandardMaterial3D] = []
var _fragmentos: Array[Node3D] = []
var _escala_modelo_base = Vector3.ONE
var _layer_inicial = 1

var despertado = false
var reloj = 0.0
var reloj_perseguir = 0.0
var reloj_aviso_dur = 0.68
var t_invuln = 0.0
var t_visual = 0.0
var empujon = Vector3.ZERO
var reloj_empujon = 0.0

var salto_vx = 0.0
var salto_tiempo = 0.0
var salto_despego = false


func _ready():
	add_to_group("enemigos")
	if es_meta:
		add_to_group("meta")
	_layer_inicial = collision_layer
	axis_lock_linear_z = true
	set_collision_mask_value(1, true)
	set_collision_mask_value(2, true)

	vida_max = maxf(vida, 1.0)
	jugador = get_tree().get_first_node_in_group("jugador")
	etapas_ref = get_tree().get_first_node_in_group("etapas")

	_preparar_modelo()
	_construir_corona()
	_construir_orbita()
	_construir_destello()
	_construir_particulas()
	_construir_aviso()
	_construir_barra()
	mostrar_vida()


func _preparar_modelo():
	$Modelo.scale *= 1.48
	_escala_modelo_base = $Modelo.scale
	Esqueleto.preparar($Modelo, COLOR_CARMESI, 14.0, 0.55, 0.052)
	var es_ojo = func(m): return m is BaseMaterial3D and m.resource_name.begins_with("EyeGlow")
	# Limpia overrides previos que no son ojos para que Estilo.aplicar lea la textura original.
	for mi in $Modelo.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var ov = mi.get_surface_override_material(i)
			if ov != null and not es_ojo.call(ov):
				mi.set_surface_override_material(i, null)
	Estilo.aplicar($Modelo, COLOR_CARMESI, COLOR_HUESO, 0.052, null, es_ojo, 2.1)


func _construir_corona():
	corona = Node3D.new()
	corona.name = "CoronaAbisal"
	corona.position = Vector3(0.0, CORONA_Y, 0.0)
	add_child(corona)

	var mat_aro = StandardMaterial3D.new()
	mat_aro.albedo_color = Color("#18101C")
	mat_aro.metallic = 0.72
	mat_aro.roughness = 0.28
	mat_aro.emission_enabled = true
	mat_aro.emission = Color("#3D0819")
	mat_aro.emission_energy_multiplier = 1.4

	var aro_mesh = TorusMesh.new()
	aro_mesh.inner_radius = 0.34
	aro_mesh.outer_radius = 0.48
	aro_mesh.rings = 24
	aro_mesh.ring_segments = 8

	var aro = MeshInstance3D.new()
	aro.mesh = aro_mesh
	aro.material_override = mat_aro
	aro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	corona.add_child(aro)

	var total_picos = 5
	for i in total_picos:
		var ang = TAU * float(i) / float(total_picos)
		var mat_pico = StandardMaterial3D.new()
		mat_pico.albedo_color = COLOR_CARMESI
		mat_pico.emission_enabled = true
		mat_pico.emission = COLOR_CARMESI
		mat_pico.emission_energy_multiplier = 3.2
		mat_pico.roughness = 0.2
		_mats_corona.append(mat_pico)

		var pico_mesh = PrismMesh.new()
		var alto = 0.56 if i == 0 else 0.42
		pico_mesh.size = Vector3(0.15, alto, 0.13)

		var pivote = Node3D.new()
		pivote.rotation.y = ang
		corona.add_child(pivote)

		var pico = MeshInstance3D.new()
		pico.mesh = pico_mesh
		pico.material_override = mat_pico
		pico.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pico.position = Vector3(0.0, alto * 0.42, -0.41)
		pico.rotation.x = deg_to_rad(-18.0)
		pivote.add_child(pico)


func _construir_orbita():
	orbita = Node3D.new()
	orbita.name = "OrbitaSombras"
	orbita.position = Vector3(0.0, ORBITA_Y, 0.0)
	add_child(orbita)

	var malla_exterior = BoxMesh.new()
	malla_exterior.size = Vector3(0.24, 0.44, 0.12)
	var malla_nucleo = BoxMesh.new()
	malla_nucleo.size = Vector3(0.13, 0.32, 0.16)

	var mat_obs = StandardMaterial3D.new()
	mat_obs.albedo_color = Color("#130C18")
	mat_obs.metallic = 0.6
	mat_obs.roughness = 0.35

	for i in 4:
		var ang = TAU * float(i) / 4.0
		var nodo = Node3D.new()
		nodo.position = Vector3(cos(ang) * ORBITA_RADIO, 0.0, sin(ang) * ORBITA_RADIO)
		nodo.rotation.z = deg_to_rad(25.0)
		nodo.rotation.x = deg_to_rad(15.0)
		orbita.add_child(nodo)
		_fragmentos.append(nodo)

		var cuerpo = MeshInstance3D.new()
		cuerpo.mesh = malla_exterior
		cuerpo.material_override = mat_obs
		cuerpo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nodo.add_child(cuerpo)

		var mat_runa = StandardMaterial3D.new()
		mat_runa.albedo_color = COLOR_CARMESI
		mat_runa.emission_enabled = true
		mat_runa.emission = COLOR_CARMESI
		mat_runa.emission_energy_multiplier = 3.4
		_mats_orbita.append(mat_runa)

		var nucleo = MeshInstance3D.new()
		nucleo.mesh = malla_nucleo
		nucleo.material_override = mat_runa
		nucleo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nodo.add_child(nucleo)


func _construir_destello():
	destello = OmniLight3D.new()
	destello.name = "Destello"
	destello.light_color = COLOR_CARMESI
	destello.light_energy = 1.4
	destello.omni_range = 7.5
	destello.position = Vector3(0.0, 2.0, 0.0)
	add_child(destello)


func _construir_particulas():
	particulas_aura = CPUParticles3D.new()
	particulas_aura.name = "ParticulasAura"
	particulas_aura.amount = 22
	particulas_aura.lifetime = 1.25
	particulas_aura.position = Vector3(0.0, 1.8, 0.0)
	particulas_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particulas_aura.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particulas_aura.emission_box_extents = Vector3(0.95, 1.5, 0.35)
	particulas_aura.direction = Vector3.UP
	particulas_aura.spread = 28.0
	particulas_aura.gravity = Vector3(0.0, 0.65, 0.0)
	particulas_aura.initial_velocity_min = 0.6
	particulas_aura.initial_velocity_max = 1.4
	particulas_aura.scale_amount_min = 0.6
	particulas_aura.scale_amount_max = 1.35

	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var esfera = SphereMesh.new()
	esfera.radius = 0.055
	esfera.height = 0.11
	esfera.radial_segments = 6
	esfera.rings = 3
	esfera.material = mat
	particulas_aura.mesh = esfera

	var grad = Gradient.new()
	grad.set_color(0, Color("#FF2A5F", 0.85))
	grad.add_point(0.5, Color("#D81B60", 0.45))
	grad.set_color(grad.get_point_count() - 1, Color("#3B1026", 0.0))
	particulas_aura.color_ramp = grad
	add_child(particulas_aura)


func _construir_aviso():
	aviso = Label3D.new()
	aviso.name = "Aviso"
	aviso.text = "!"
	aviso.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	aviso.no_depth_test = true
	aviso.position = Vector3(0.0, 5.4, 0.0)
	aviso.font_size = 180
	aviso.pixel_size = 0.009
	aviso.outline_size = 36
	aviso.modulate = Color("#FF4D6D")
	aviso.outline_modulate = Color("#1A0510")
	aviso.visible = false
	add_child(aviso)


func _construir_barra():
	barra_interna = BARRA.instantiate()
	barra_interna.name = "BarraInterna"
	barra_interna.position = Vector3(0.0, 4.9, 0.0)
	barra_interna.ancho = 1.2
	barra_interna.scale = Vector3(1.15, 0.9, 1.0)
	add_child(barra_interna)


func _process(delta):
	if muerto:
		return
	t_visual += delta
	if corona != null and corona.visible:
		corona.position.y = CORONA_Y + sin(t_visual * 2.4) * 0.07
		corona.rotation.y += delta * (1.2 if fase2 else 0.5)
	if orbita != null and orbita.visible:
		var vel_orb = 3.4 if fase2 else 1.8
		orbita.rotation.y += delta * vel_orb
		for i in _fragmentos.size():
			var f = _fragmentos[i]
			f.position.y = sin(t_visual * 3.0 + float(i) * 1.57) * 0.16
			f.rotation.y += delta * 1.4
	if destello != null:
		if _en_aviso():
			var p = clampf(1.0 - reloj / maxf(reloj_aviso_dur, 0.01), 0.0, 1.0)
			destello.light_energy = lerpf(2.2 if fase2 else 1.4, 5.0, p)
		else:
			var base_e = 2.6 if fase2 else 1.4
			destello.light_energy = base_e + sin(t_visual * (5.0 if fase2 else 2.8)) * 0.25


func _physics_process(delta):
	if muerto:
		velocity += get_gravity() * delta
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		_clamping_arena()
		return

	if jugador == null or not is_instance_valid(jugador):
		jugador = get_tree().get_first_node_in_group("jugador")
		if jugador == null or not is_instance_valid(jugador):
			velocity += get_gravity() * delta
			velocity.x = 0.0
			velocity.z = 0.0
			move_and_slide()
			_clamping_arena()
			return

	t_invuln = maxf(t_invuln - delta, 0.0)
	reloj = maxf(reloj - delta, 0.0)

	if estado == Estado.EN_SALTO:
		velocity.y -= GRAVEDAD_SALTO * delta
		velocity.x = salto_vx
		salto_tiempo += delta
		if not is_on_floor():
			salto_despego = true
		# Evita trabarse con balcones mientras sube; al bajar puede aterrizar en ellos.
		set_collision_mask_value(2, velocity.y <= 0.0)
	elif estado == Estado.DESAPARECIDO:
		velocity = Vector3.ZERO
	else:
		velocity += get_gravity() * delta
		set_collision_mask_value(2, true)

	_actualizar_ia(delta)

	if reloj_empujon > 0.0:
		reloj_empujon -= delta
		if estado != Estado.EN_SALTO and estado != Estado.DESAPARECIDO:
			velocity.x += empujon.x

	velocity.z = 0.0
	move_and_slide()
	_clamping_arena()

	# Aterrizaje del salto devastador tras moverse.
	if estado == Estado.EN_SALTO and is_on_floor() and (salto_despego or salto_tiempo >= 0.12):
		_aterrizar_salto()


func _clamping_arena():
	if global_position.x <= arena_min_x and velocity.x < 0.0:
		velocity.x = 0.0
	elif global_position.x >= arena_max_x and velocity.x > 0.0:
		velocity.x = 0.0
	global_position.x = clampf(global_position.x, arena_min_x, arena_max_x)
	global_position.z = 0.0


func _actualizar_ia(delta):
	var dx_vec = jugador.global_position.x - global_position.x
	var dx = absf(dx_vec)
	var dy = absf(jugador.global_position.y - global_position.y)
	var dist = global_position.distance_to(jugador.global_position)

	match estado:
		Estado.IDLE_ESPERA:
			mirar_a(jugador.global_position)
			frenar("idle")
			if dist <= rango_ver and dy <= 6.0:
				_despertar()

		Estado.PERSIGUIENDO:
			reloj_perseguir = maxf(reloj_perseguir - delta, 0.0)
			ir_a(jugador.global_position)
			if dx <= rango_ataque and dy <= 2.6:
				_elegir_ataque(dx, dy, dist)
			elif reloj_perseguir <= 0.0 and dist <= 18.0:
				_elegir_ataque(dx, dy, dist)

		Estado.AVISO_TAJO:
			mirar_a(jugador.global_position)
			frenar("interact-right")
			if reloj <= 0.001:
				_ejecutar_tajo()

		Estado.AVISO_SALTO:
			mirar_a(jugador.global_position)
			frenar("interact-right")
			if reloj <= 0.001:
				_iniciar_salto()

		Estado.AVISO_RAFAGA:
			mirar_a(jugador.global_position)
			frenar("scream")
			if reloj <= 0.001:
				_ejecutar_rafaga()

		Estado.AVISO_PASO:
			mirar_a(jugador.global_position)
			frenar("idle")
			if reloj <= 0.001:
				_desaparecer_paso()

		Estado.DESAPARECIDO:
			if reloj <= 0.001:
				_reaparecer_paso()

		Estado.RECARGA:
			mirar_a(jugador.global_position)
			frenar("idle")
			if reloj <= 0.001:
				_entrar_persiguiendo()


func _despertar():
	if not despertado:
		despertado = true
		tocar("scream")
		Efectos.anillo(get_parent(), global_position, COLOR_CARMESI, 4.0)
		if is_instance_valid(jugador):
			Sonido.tocar_3d("coloso_golpe", global_position, jugador.global_position, 24.0, 0.5, 0.05)
	_entrar_recarga(0.55)


func _entrar_persiguiendo():
	estado = Estado.PERSIGUIENDO
	aviso.visible = false
	reloj_perseguir = 0.38 if fase2 else 0.55


func _entrar_recarga(dur = -1.0):
	estado = Estado.RECARGA
	aviso.visible = false
	if dur > 0.0:
		reloj = dur
	else:
		reloj = tiempo_recarga * (0.75 if fase2 else 1.0)


func _elegir_ataque(dx: float, dy: float, dist: float):
	var opciones: Array[int] = []

	if dx <= 4.2 and dy <= 2.6:
		if ultimo_ataque != Ataque.TAJO_ABISAL:
			_iniciar_aviso(Ataque.TAJO_ABISAL)
			return
		opciones.append(Ataque.RAFAGA_SOMBRAS)
		if fase2:
			opciones.append(Ataque.PASO_SOMBRA)
		elif is_on_floor():
			opciones.append(Ataque.SALTO_DEVASTADOR)
	else:
		if dx >= 3.5 and dx <= 13.5 and is_on_floor() and ultimo_ataque != Ataque.SALTO_DEVASTADOR:
			opciones.append(Ataque.SALTO_DEVASTADOR)
		if dist <= 18.0 and ultimo_ataque != Ataque.RAFAGA_SOMBRAS:
			opciones.append(Ataque.RAFAGA_SOMBRAS)
		if fase2 and ultimo_ataque != Ataque.PASO_SOMBRA:
			opciones.append(Ataque.PASO_SOMBRA)
		if dx <= 4.8 and ultimo_ataque != Ataque.TAJO_ABISAL:
			opciones.append(Ataque.TAJO_ABISAL)

	if opciones.is_empty():
		opciones.append(Ataque.RAFAGA_SOMBRAS if ultimo_ataque != Ataque.RAFAGA_SOMBRAS else Ataque.TAJO_ABISAL)

	var elegido = opciones[randi() % opciones.size()]
	_iniciar_aviso(elegido)


func _iniciar_aviso(ataque: int):
	ultimo_ataque = ataque
	aviso.visible = true
	if is_instance_valid(jugador):
		Sonido.tocar_3d("enemigo_aviso", global_position, jugador.global_position, 22.0, -0.5, 0.06)

	match ataque:
		Ataque.TAJO_ABISAL:
			estado = Estado.AVISO_TAJO
			reloj_aviso_dur = 0.52 if fase2 else 0.68
			reloj = reloj_aviso_dur
			tocar("interact-right", reloj_aviso_dur)
		Ataque.SALTO_DEVASTADOR:
			estado = Estado.AVISO_SALTO
			reloj_aviso_dur = 0.42 if fase2 else 0.55
			reloj = reloj_aviso_dur
			tocar("interact-right", reloj_aviso_dur)
		Ataque.RAFAGA_SOMBRAS:
			estado = Estado.AVISO_RAFAGA
			reloj_aviso_dur = 0.50 if fase2 else 0.65
			reloj = reloj_aviso_dur
			tocar("scream")
		Ataque.PASO_SOMBRA:
			estado = Estado.AVISO_PASO
			reloj_aviso_dur = 0.25
			reloj = reloj_aviso_dur


func _ejecutar_tajo():
	aviso.visible = false
	tocar("attack-melee-right", reloj_aviso_dur)
	Efectos.temblar(self, 0.22, 0.24)
	if is_instance_valid(jugador):
		Sonido.tocar_3d("coloso_golpe", global_position, jugador.global_position, 22.0, 0.5, 0.05)

	var dir = _dir_hacia_jugador()
	# Golpe melee frontal/cercano.
	if is_instance_valid(jugador):
		var dx = absf(jugador.global_position.x - global_position.x)
		var dy = absf(jugador.global_position.y - global_position.y)
		if dx <= maxf(alcance_golpe, 3.2) and dy <= 2.2:
			_danar_jugador(24)

	# Onda rasa carmesi saltable o rompible con J/K.
	var origen = global_position + Vector3(dir * 0.9, 0.55, 0.0)
	var vel_onda = 11.5 if fase2 else 9.5
	_lanzar_proyectil(origen, Vector3(dir, 0.0, 0.0), vel_onda, 18, COLOR_CARMESI)
	_entrar_recarga()


func _iniciar_salto():
	aviso.visible = false
	estado = Estado.EN_SALTO
	salto_tiempo = 0.0
	salto_despego = false
	var target_x = clampf(jugador.global_position.x, arena_min_x, arena_max_x)
	var t_vuelo = 2.0 * VEL_SALTO_Y / GRAVEDAD_SALTO
	salto_vx = clampf((target_x - global_position.x) / maxf(t_vuelo, 0.35), -13.0, 13.0)
	velocity.y = VEL_SALTO_Y
	velocity.x = salto_vx
	mirar_a(Vector3(target_x, global_position.y, 0.0))
	Efectos.anillo(get_parent(), global_position, COLOR_CARMESI, 2.2)


func _aterrizar_salto():
	velocity.x = 0.0
	set_collision_mask_value(2, true)
	Efectos.temblar(self, 0.28, 0.32)
	Efectos.anillo(get_parent(), global_position, COLOR_CARMESI, 4.5)
	if is_instance_valid(jugador):
		Sonido.tocar_3d("coloso_golpe", global_position, jugador.global_position, 24.0, 1.0, 0.05)
		var dx = absf(jugador.global_position.x - global_position.x)
		var dy = absf(jugador.global_position.y - global_position.y)
		if dx <= 3.3 and dy <= 2.2:
			_danar_jugador(28)

	if fase2:
		_lanzar_proyectil(global_position + Vector3(0.9, 0.55, 0.0), Vector3.RIGHT, 10.5, 18, COLOR_CARMESI)
		_lanzar_proyectil(global_position + Vector3(-0.9, 0.55, 0.0), Vector3.LEFT, 10.5, 18, COLOR_CARMESI)

	_entrar_recarga()


func _ejecutar_rafaga():
	aviso.visible = false
	if is_instance_valid(jugador):
		Sonido.tocar_3d("escupir", global_position, jugador.global_position, 22.0, 0.0, 0.06)

	var dir_x = _dir_hacia_jugador()
	var origen = global_position + Vector3(dir_x * 0.7, 1.65, 0.0)
	var objetivo = jugador.global_position + Vector3(0.0, 0.9, 0.0)
	var base_dir = Vector3(objetivo.x - origen.x, objetivo.y - origen.y, 0.0)
	if absf(base_dir.x) < 0.25:
		base_dir.x = dir_x * 0.25
	base_dir = base_dir.normalized()
	# Evita apuntar demasiado hacia abajo para que los orbes inferiores del abanico no choquen al instante contra el suelo.
	if base_dir.y < -0.05:
		base_dir.y = -0.05
		base_dir = base_dir.normalized()

	var angulos = [-0.48, -0.24, 0.0, 0.24, 0.48] if fase2 else [-0.32, 0.0, 0.32]
	var vel = 9.0 if fase2 else 7.6
	for a in angulos:
		var d = base_dir.rotated(Vector3.BACK, a)
		_lanzar_proyectil(origen, d, vel, 16, COLOR_RAFAGA)

	_entrar_recarga()


func _desaparecer_paso():
	aviso.visible = false
	estado = Estado.DESAPARECIDO
	reloj = 0.22
	Efectos.chispas(get_parent(), global_position + Vector3(0.0, 1.8, 0.0), COLOR_PASO, 22)
	if is_instance_valid(jugador):
		Sonido.tocar_3d("espectro_picada", global_position, jugador.global_position, 22.0, 0.0, 0.06)
	$Modelo.visible = false
	if corona != null:
		corona.visible = false
	if orbita != null:
		orbita.visible = false
	collision_layer = 0
	velocity = Vector3.ZERO


func _reaparecer_paso():
	var lado = 1.0 if global_position.x < jugador.global_position.x else -1.0
	var nueva_x = clampf(jugador.global_position.x + lado * 6.5, arena_min_x, arena_max_x)
	# Si el muro deja al jefe demasiado cerca al lado elegido, flanquea por el lado opuesto.
	if absf(nueva_x - jugador.global_position.x) < 3.5:
		nueva_x = clampf(jugador.global_position.x - lado * 6.5, arena_min_x, arena_max_x)
	global_position.x = nueva_x
	global_position.z = 0.0

	$Modelo.visible = true
	if corona != null:
		corona.visible = true
	if orbita != null:
		orbita.visible = true
	collision_layer = _layer_inicial

	mirar_a(jugador.global_position)
	Efectos.chispas(get_parent(), global_position + Vector3(0.0, 1.8, 0.0), COLOR_PASO, 22)
	Efectos.anillo(get_parent(), global_position, COLOR_PASO, 3.2)
	if is_instance_valid(jugador):
		Sonido.tocar_3d("espectro_picada", global_position, jugador.global_position, 22.0, -1.0, 0.08)

	# 0.45s de respiro justo antes del siguiente ataque.
	_entrar_recarga(0.45)


func _lanzar_proyectil(origen: Vector3, dir: Vector3, vel: float, danio_proy: int, col: Color):
	var padre = get_parent()
	if padre == null:
		padre = get_tree().current_scene
	if padre == null:
		return
	var p = PROYECTIL.instantiate()
	p.dueno = self
	padre.add_child(p)
	p.lanzar(origen, dir, vel, danio_proy, col)


func _danar_jugador(cuanto: int):
	if jugador == null or not is_instance_valid(jugador):
		return
	var salud = jugador.get_node_or_null("Salud")
	if salud != null:
		salud.recibir_golpe(cuanto, self)


func recibir_golpe(cuanto):
	if muerto or t_invuln > 0.0 or estado == Estado.DESAPARECIDO:
		return
	vida -= float(cuanto)
	Efectos.chispas(get_parent(), global_position + Vector3(0.0, 1.8, 0.0), COLOR_CARMESI, 16)
	mostrar_vida()
	Efectos.destello($Modelo, 0.1)
	Efectos.numero(get_parent(), global_position + Vector3(0.0, 3.3, 0.0), "-" + str(cuanto), Color.WHITE)

	if jugador != null and is_instance_valid(jugador):
		var dx = global_position.x - jugador.global_position.x
		var dir = signf(dx) if absf(dx) > 0.05 else 1.0
		empujon = Vector3(dir * retroceso, 0.0, 0.0)
		reloj_empujon = tiempo_retroceso

	if not fase2 and vida > 0.0 and vida <= vida_max * 0.5:
		_entrar_fase2()

	if vida <= 0.0:
		Efectos.hitstop(get_tree(), 0.14)
		morir()
		return

	if estado in [Estado.IDLE_ESPERA, Estado.PERSIGUIENDO, Estado.RECARGA]:
		tocar("hit")
	Efectos.hitstop(get_tree(), 0.05 if cuanto < 2 else 0.10)


func _entrar_fase2():
	fase2 = true
	enfurecido = true
	t_invuln = 0.55
	tiempo_recarga *= 0.75
	rapidez *= 1.18

	if estado != Estado.EN_SALTO:
		aviso.visible = false
		_entrar_recarga(0.55)

	tocar("scream")
	Efectos.anillo(get_parent(), global_position, COLOR_CARMESI, 6.0)
	Efectos.anillo(get_parent(), global_position + Vector3(0.0, 0.6, 0.0), COLOR_ORO, 4.2)
	Efectos.temblar(self, 0.28, 0.35)
	Sonido.tocar("sello_romper", 0.5, 0.03)
	Efectos.numero(get_parent(), global_position + Vector3(0.0, 4.2, 0.0), "¡FURIA ABISAL!", COLOR_ORO)

	var carmesi_oro = COLOR_CARMESI.lerp(COLOR_ORO, 0.48)
	for m in _mats_corona:
		m.albedo_color = carmesi_oro
		m.emission = carmesi_oro
		m.emission_energy_multiplier = 4.6
	for m in _mats_orbita:
		m.albedo_color = COLOR_ORO
		m.emission = carmesi_oro
		m.emission_energy_multiplier = 4.8
	if destello != null:
		destello.light_color = COLOR_CARMESI.lerp(COLOR_ORO, 0.28)
		destello.light_energy = 2.6


func morir():
	if muerto:
		return
	muerto = true
	estado = Estado.MUERTO
	aviso.visible = false
	if barra_interna != null:
		barra_interna.visible = false
	if destello != null:
		destello.light_energy = 0.0
	if particulas_aura != null:
		particulas_aura.emitting = false
	collision_layer = 0
	$Modelo.visible = true

	# Evita que la oscuridad mate a Ceniza durante la animacion de derrota del jefe.
	if es_meta and jugador != null and is_instance_valid(jugador):
		var salud = jugador.get_node_or_null("Salud")
		if salud != null:
			salud.proteger(2.5)

	Sonido.tocar("sello_romper", 0.4, 0.02)
	if is_instance_valid(jugador):
		Sonido.tocar_3d("enemigo_muerte", global_position, jugador.global_position, 26.0, 0.5, 0.06)

	var padre = get_parent()
	if padre == null:
		padre = get_tree().current_scene
	if padre != null:
		Efectos.anillo(padre, global_position, COLOR_CARMESI, 5.5)
		Efectos.anillo(padre, global_position + Vector3(0.0, 0.6, 0.0), COLOR_ORO, 4.2)
		Efectos.anillo(padre, global_position + Vector3(0.0, 1.2, 0.0), COLOR_RAFAGA, 3.2)
		Efectos.chispas(padre, global_position + Vector3(0.0, 1.8, 0.0), COLOR_ORO, 20)
		Efectos.chispas(padre, global_position + Vector3(0.0, 1.8, 0.0), COLOR_CARMESI, 20)

	if orbe_valor > 0:
		soltar_orbe()

	# Disuelve corona y fragmentos orbitantes.
	var t_dis = create_tween()
	t_dis.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t_dis.set_parallel(true)
	if corona != null:
		t_dis.tween_property(corona, "scale", Vector3.ZERO, 0.45).set_ease(Tween.EASE_IN)
	if orbita != null:
		t_dis.tween_property(orbita, "scale", Vector3(2.0, 0.01, 2.0), 0.45).set_ease(Tween.EASE_IN)

	tocar("die")
	await get_tree().create_timer(0.7, true).timeout
	if is_instance_valid($Modelo):
		await Efectos.muerte($Modelo, COLOR_CARMESI)

	if es_meta:
		var partida = get_tree().get_first_node_in_group("partida")
		if partida != null:
			partida.avisar_meta()

	queue_free()


func soltar_orbe():
	var padre = get_parent()
	if padre == null:
		return
	var orbe = ORBE.instantiate()
	orbe.valor = orbe_valor
	orbe.position = global_position + Vector3(0.0, 1.0, 0.0)
	padre.add_child.call_deferred(orbe)


func ir_a(destino: Vector3):
	var target_x = clampf(destino.x, arena_min_x, arena_max_x)
	var dx = target_x - global_position.x
	if absf(dx) <= 0.2:
		frenar("idle")
		return
	var dir_x = signf(dx)
	basis = Basis.looking_at(Vector3(dir_x, 0.0, 0.0))
	velocity.x = dir_x * rapidez
	tocar("walk")


func mirar_a(destino: Vector3):
	var dx = destino.x - global_position.x
	if absf(dx) > 0.12:
		basis = Basis.looking_at(Vector3(signf(dx), 0.0, 0.0))


func frenar(animacion: String):
	velocity.x = 0.0
	velocity.z = 0.0
	tocar(animacion)


func _dir_hacia_jugador() -> float:
	if jugador != null and is_instance_valid(jugador):
		var dx = jugador.global_position.x - global_position.x
		if absf(dx) > 0.05:
			return signf(dx)
	return -1.0 if basis.z.x > 0.0 else 1.0


func _en_aviso() -> bool:
	return estado in [Estado.AVISO_TAJO, Estado.AVISO_SALTO, Estado.AVISO_RAFAGA, Estado.AVISO_PASO]


func tocar(nombre: String, dur_aviso: float = -1.0):
	var r = 1.0
	var ref_aviso = dur_aviso if dur_aviso > 0.0 else tiempo_aviso
	match nombre:
		"walk":
			r = 0.9 if fase2 else 0.72
		"interact-right", "attack-melee-right":
			r = Esqueleto.rapidez_aviso(ref_aviso)
		"scream":
			r = 1.25 if fase2 else 1.0
		"hit":
			r = 3.0
		"die":
			r = 1.4
	Esqueleto.tocar(anim, nombre, r)


func mostrar_vida():
	if barra_interna == null:
		return
	barra_interna.poner(maxf(vida, 0.0), vida_max)
	if _barra_hud_activa():
		barra_interna.visible = false


func _barra_hud_activa() -> bool:
	if etapas_ref == null or not is_instance_valid(etapas_ref):
		etapas_ref = get_tree().get_first_node_in_group("etapas")
	if etapas_ref != null and "barra_jefe" in etapas_ref and etapas_ref.barra_jefe != null:
		return etapas_ref.barra_jefe.visible
	return false
