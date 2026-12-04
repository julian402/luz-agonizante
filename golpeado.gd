extends Node

# El golpe empuja a Ceniza lejos del enemigo con un saltito y la deja un rato sin atacar:
# así no se puede ganar quedándose quieta y apretando J.
@export var retroceso = 9.0          # m/s hacia atrás
@export var salto_retroceso = 4.5    # m/s hacia arriba
@export var aturdido = 0.45          # segundos sin poder atacar

@onready var pj = get_parent()
@onready var salud = pj.get_node("Salud")
@onready var modelo = pj.get_node("Modelo")

var parpadeando = false

func _ready():
	salud.golpeado.connect(_al_golpe)

func _al_golpe(danio, fuente = null):
	var esquiva = pj.get_node_or_null("Esquivar")
	if esquiva == null or esquiva.estado != 1:
		if fuente != null and fuente.is_in_group("trampas"):
			# Las trampas aplican su propio impulso (lanzar / empuje del hacha); solo limpiamos empuje despues.
			_quitar_empuje()
		else:
			_empujar_lejos(fuente)
	var cam = get_viewport().get_camera_3d()
	if cam != null and cam.has_method("temblar"):
		if danio >= 20:
			cam.temblar(0.25, 0.3)
		else:
			cam.temblar(0.15, 0.2)
	Efectos.numero(pj.get_parent(), pj.global_position + Vector3(0, 2, 0), "-" + str(danio), Color.RED)
	if pj.accion == "":
		pj.accion = "hit"
		get_tree().create_timer(0.3).timeout.connect(func():
			if is_instance_valid(pj) and pj.accion == "hit":
				pj.accion = "")
	if not parpadeando:
		_parpadear()

# Lejos de la fuente del golpe (enemigo/proyectil); si falta, del enemigo más cercano.
func _empujar_lejos(fuente = null):
	var lado = signf(pj.basis.z.x)
	if fuente is Node3D:
		lado = signf(pj.global_position.x - fuente.global_position.x)
	else:
		var cerca = INF
		for e in get_tree().get_nodes_in_group("enemigos"):
			var d = pj.global_position.distance_to(e.global_position)
			if d < cerca:
				cerca = d
				lado = signf(pj.global_position.x - e.global_position.x)
	if lado == 0.0:
		lado = 1.0
	pj.empuje = Vector3(lado * retroceso, 0, 0)
	pj.velocity.y = salto_retroceso
	var apuntar = pj.get_node_or_null("Apuntar")
	if apuntar != null:
		apuntar.espera = maxf(apuntar.espera, aturdido)
	_quitar_empuje()


func _quitar_empuje():
	await get_tree().create_timer(0.2).timeout
	if not is_instance_valid(pj):
		return
	var esquiva = pj.get_node_or_null("Esquivar")
	if esquiva == null or esquiva.estado != 1:
		pj.empuje = Vector3.ZERO

func _parpadear():
	parpadeando = true
	while is_instance_valid(salud) and is_instance_valid(modelo) and salud.es_invulnerable():
		modelo.visible = not modelo.visible
		await get_tree().create_timer(0.05).timeout
	if is_instance_valid(modelo):
		modelo.visible = true
	parpadeando = false
