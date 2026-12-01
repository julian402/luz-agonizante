extends SkeletonModifier3D

# Cambia la silueta del modelo KayKit (cabezón, tipo chibi) a una de personaje de acción:
# cabeza más chica, piernas y brazos más largos. Corre después de la animación en cada cuadro,
# así todas las animaciones del pack siguen sirviendo sin tocarlas.

@export var cabeza = 0.62     # tamaño de la cabeza (1 = como viene)
@export var pierna = 1.3      # largo de las piernas
@export var brazo = 1.12      # largo de los brazos

var h_cadera = -1
var h_cabeza = -1
var h_piernas = []
var h_brazos = []
var subir_cadera = 0.0       # cuánto sube la cadera para que los pies sigan tocando el suelo


func _ready():
	var sk = get_skeleton()
	h_cadera = sk.find_bone("hips")
	h_cabeza = sk.find_bone("head")
	h_piernas = [sk.find_bone("upperleg.l"), sk.find_bone("upperleg.r")]
	h_brazos = [sk.find_bone("upperarm.l"), sk.find_bone("upperarm.r")]
	# largo de la pierna en reposo: muslo (hasta la rodilla) + canilla (hasta el tobillo)
	var largo = sk.get_bone_rest(sk.find_bone("lowerleg.l")).origin.length() \
		+ sk.get_bone_rest(sk.find_bone("foot.l")).origin.length()
	subir_cadera = largo * (pierna - 1.0)


func _process_modification():
	var sk = get_skeleton()
	if sk == null or h_cadera < 0:
		return
	sk.set_bone_pose_position(h_cadera, sk.get_bone_pose_position(h_cadera) + Vector3(0, subir_cadera, 0))
	sk.set_bone_pose_scale(h_cabeza, Vector3.ONE * cabeza)
	for h in h_piernas:
		sk.set_bone_pose_scale(h, Vector3(1.0, pierna, 1.0))
	for h in h_brazos:
		sk.set_bone_pose_scale(h, Vector3(1.0, brazo, 1.0))
