extends Node

enum Estado { JUGANDO, GANO, PERDIO }

@export var tiempo_limite = 720.0
# false: al acabarse el tiempo se pierde. true: sobrevivir gana.
@export var gana_con_tiempo = false
# Cuántas metas hay que cumplir para ganar. 0 = no se cuentan.
@export var metas = 1
@export var espera_reinicio = 1.5

# static: es del script, no del nodo. Sobrevive a recargar la escena.
static var intentos = 1
static var mejor = 0.0

var estado = Estado.JUGANDO
var tiempo = 0.0
var hechas = 0
var reloj = 0.0

func _ready():
	# Always: este nodo sigue vivo aunque el juego quede en pausa.
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("partida")
	tiempo = tiempo_limite
	print("intento ", intentos, " · mejor tiempo ", snappedf(mejor, 0.01))

func _physics_process(delta):
	if estado != Estado.JUGANDO:
		return
	# Con el mapa abierto o en una cinematica el reloj no corre.
	if get_tree().paused:
		return
	tiempo = maxf(tiempo - delta, 0.0)
	if tiempo <= 0.001:
		if gana_con_tiempo:
			ganar()
		else:
			perder("se acabó el tiempo")

# La llaman los objetivos del juego: no saben qué pasa después.
func avisar_meta():
	if estado != Estado.JUGANDO:
		return
	hechas += 1
	print("meta ", hechas, " de ", metas)
	if metas > 0 and hechas >= metas:
		ganar()

func ganar():
	terminar(Estado.GANO, "ganó")

func perder(motivo):
	terminar(Estado.PERDIO, motivo)

# La guarda: la partida termina una sola vez.
func terminar(nuevo, motivo):
	if estado != Estado.JUGANDO:
		return
	estado = nuevo
	print("fin: ", Estado.keys()[estado], " cuadro ",
		Engine.get_physics_frames(), " (", motivo, ")")
	get_tree().paused = true
	Sonido.reproducir_musica("", 0.6)
	Sonido.tocar("victoria" if estado == Estado.GANO else "derrota", 0.0, 0.0)
	reloj = espera_reinicio
	var usado = tiempo_limite - tiempo
	if estado == Estado.GANO and (mejor == 0.0 or usado < mejor):
		mejor = usado
	avisar_hud(motivo, usado)


# El texto de fin va en el HUD; si no hay HUD, queda solo el print.
func avisar_hud(motivo, usado):
	var hud = get_tree().get_first_node_in_group("hud")
	if hud == null:
		return
	var reloj_texto = "%d:%02d" % [int(usado) / 60, int(usado) % 60]
	var gano = estado == Estado.GANO
	if gano:
		hud.mostrar_fin("GANASTE", "Tiempo " + reloj_texto, Color("#F2C14E"), true)
	else:
		hud.mostrar_fin("PERDISTE", motivo + " · " + reloj_texto, Color("#E8433A"), false)

func reiniciar():
	Engine.time_scale = 1.0
	intentos += 1
	Sonido.atenuar_musica(false)
	# Primero quitar la pausa: si no, la escena nueva nace congelada.
	get_tree().paused = false
	get_tree().reload_current_scene()

func ir_al_menu():
	Engine.time_scale = 1.0
	Sonido.atenuar_musica(false)
	get_tree().paused = false
	get_tree().change_scene_to_file("res://menu_principal.tscn")
