extends CanvasLayer

# Guia hacia el objetivo de la etapa:
#  - Un rombo dorado con "OBJETIVO" flota sobre lo que hay que hacer (guardian, llave, jefe,
#    o el enemigo mas cercano en la etapa de "derrota N").
#  - Si no esta en pantalla, una flecha dorada en el borde apunta hacia alla y dice a cuantos metros.

const DORADO = Color("#F2C14E")
const CONTORNO = Color("#0B0912")
const FONDO_BADGE = Color("#141122")
const MARGEN = 56.0

var etapas = null
var jugador: Node3D = null
var camara: Camera3D = null
var lienzo = Control.new()
var marca = Node3D.new()
var rombo = MeshInstance3D.new()
var texto = Label3D.new()
var objetivo = null        # Vector3 o null
var t = 0.0


func _ready():
	layer = 3
	lienzo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lienzo.set_anchors_preset(Control.PRESET_FULL_RECT)
	lienzo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lienzo.draw.connect(_dibujar)
	add_child(lienzo)
	await get_tree().process_frame
	etapas = get_tree().get_first_node_in_group("etapas")
	jugador = get_tree().get_first_node_in_group("jugador")
	var nivel = get_tree().current_scene.get_node_or_null("Nivel")
	if nivel == null:
		return
	# Marca 3D: rombo dorado que gira y el texto "OBJETIVO" (se ven a traves de las paredes).
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = DORADO
	mat.no_depth_test = true
	mat.render_priority = 10
	var caja = BoxMesh.new()
	caja.size = Vector3(0.32, 0.32, 0.32)
	caja.material = mat
	rombo.mesh = caja
	rombo.rotation_degrees = Vector3(0, 0, 45)
	rombo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marca.add_child(rombo)
	texto.text = "OBJETIVO"
	texto.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	texto.no_depth_test = true
	texto.render_priority = 10
	texto.pixel_size = 0.006
	texto.font_size = 34
	texto.outline_size = 12
	texto.modulate = DORADO
	texto.outline_modulate = Color(0.03, 0.03, 0.05, 0.95)
	texto.position.y = 0.55
	marca.add_child(texto)
	marca.visible = false
	nivel.add_child(marca)


func _buscar_objetivo():
	if etapas == null or etapas.hecho:
		return null
	var p = etapas.objetivo_pos()
	if p != null:
		return p + Vector3(0, 1.4, 0)
	# Etapa de "derrota N": el enemigo vivo mas cercano de la etapa.
	if etapas.ETAPAS[etapas.actual]["tipo"] == "matar" and jugador != null:
		var mejor = null
		var d_mejor = INF
		for e in etapas.enemigos_vivos():
			var d = e.global_position.distance_to(jugador.global_position)
			if d < d_mejor:
				d_mejor = d
				mejor = e
		if mejor != null:
			return mejor.global_position + Vector3(0, 2.6, 0)
	return null


func _process(delta):
	t += delta
	if camara == null or not is_instance_valid(camara):
		camara = get_viewport().get_camera_3d()
	var mapa = get_tree().get_first_node_in_group("mapa")
	var oculto = get_tree().paused or (mapa != null and mapa.abierto) or jugador == null
	objetivo = null if oculto else _buscar_objetivo()
	if objetivo == null:
		marca.visible = false
	else:
		var d = objetivo.distance_to(jugador.global_position)
		if etapas != null and etapas.actual == etapas.ETAPAS.size() - 1 and d < 24.0:
			marca.visible = false
			objetivo = null
		else:
			marca.visible = true
			marca.global_position = objetivo + Vector3(0, 0.12 * sin(t * 3.0), 0)
			rombo.rotation.y = t * 2.0
			texto.text = "OBJETIVO" if d < 12.0 else "OBJETIVO  %d m" % roundi(d)
	lienzo.queue_redraw()


func _dibujar():
	if objetivo == null or camara == null:
		return
	var r = lienzo.get_rect()
	var detras = camara.is_position_behind(objetivo)
	var p = camara.unproject_position(objetivo)
	var dentro = Rect2(r.position + Vector2(MARGEN, MARGEN), r.size - Vector2(MARGEN, MARGEN) * 2)
	if not detras and dentro.has_point(p):
		return   # se ve en pantalla: basta la marca 3D
	var centro = r.size * 0.5
	var dir = (p - centro)
	if detras:
		dir = -dir
	if dir.length() < 1.0:
		return
	dir = dir.normalized()
	# Punto en el borde del rectangulo interior en esa direccion.
	var esc = minf(
		(dentro.size.x * 0.5) / maxf(absf(dir.x), 0.001),
		(dentro.size.y * 0.5) / maxf(absf(dir.y), 0.001))
	var punta = centro + dir * esc
	var latido = 1.0 + 0.12 * sin(t * 6.0)
	var lado = dir.orthogonal()
	# Flecha chevron escalonada pixel-art con bloques de 4px alineados a rejilla de 2px.
	var paso = 4.0 * latido
	var puntos_flecha: Array[Vector2i] = []
	for k in 5:
		var base = punta - dir * (float(k) * paso)
		if k == 0:
			puntos_flecha.append(Vector2i(roundi(base.x * 0.5) * 2, roundi(base.y * 0.5) * 2))
		else:
			var p1 = base + lado * (float(k) * paso * 0.9)
			var p2 = base - lado * (float(k) * paso * 0.9)
			puntos_flecha.append(Vector2i(roundi(p1.x * 0.5) * 2, roundi(p1.y * 0.5) * 2))
			puntos_flecha.append(Vector2i(roundi(p2.x * 0.5) * 2, roundi(p2.y * 0.5) * 2))
	var nucleo = punta - dir * (paso * 1.6)
	puntos_flecha.append(Vector2i(roundi(nucleo.x * 0.5) * 2, roundi(nucleo.y * 0.5) * 2))
	for pt in puntos_flecha:
		lienzo.draw_rect(Rect2(pt.x - 4, pt.y - 4, 8, 8), CONTORNO)
	for i in puntos_flecha.size():
		var pt = puntos_flecha[i]
		var c = Color("#FFF0B8") if i == 0 or i == puntos_flecha.size() - 1 else DORADO
		lienzo.draw_rect(Rect2(pt.x - 2, pt.y - 2, 4, 4), c)

	var d = roundi(objetivo.distance_to(jugador.global_position))
	var fuente = UiPixel.fuente()
	var tam_txt = 14
	var cadena = "OBJETIVO  %d m" % d
	var sz = fuente.get_string_size(cadena, HORIZONTAL_ALIGNMENT_LEFT, -1, tam_txt)
	var pad_x = 10
	var pad_y = 6
	var badge_w = ceili(sz.x) + pad_x * 2
	var badge_h = ceili(fuente.get_height(tam_txt)) + pad_y * 2
	var badge_pos = punta - dir * 50.0 - Vector2(float(badge_w) * 0.5, float(badge_h) * 0.5)
	var bx = clampi(roundi(badge_pos.x), 14, maxi(14, floori(r.size.x) - badge_w - 14))
	var by = clampi(roundi(badge_pos.y), 14, maxi(14, floori(r.size.y) - badge_h - 14))
	# Evitar que la insignia tape el HUD inferior izquierdo, el recuadro superior izquierdo o el minimapa.
	if bx < 575 and by + badge_h > floori(r.size.y) - 168:
		by = maxi(14, floori(r.size.y) - 168 - badge_h)
	elif bx < 490 and by < 104:
		by = 104
	elif bx + badge_w > floori(r.size.x) - 275 and by < 192:
		by = 192
	# Marco pixelado doble: 2px #0B0912 exterior + 2px #F2C14E oro + 2px #9A631B acento interior.
	lienzo.draw_rect(Rect2(bx - 4, by - 4, badge_w + 8, badge_h + 8), CONTORNO)
	lienzo.draw_rect(Rect2(bx - 2, by - 2, badge_w + 4, badge_h + 4), DORADO)
	lienzo.draw_rect(Rect2(bx, by, badge_w, badge_h), Color("#9A631B"))
	lienzo.draw_rect(Rect2(bx + 2, by + 2, badge_w - 4, badge_h - 4), FONDO_BADGE)
	# Remaches pixelados de 2x2 en las cuatro esquinas.
	for esq in [Vector2i(bx - 2, by - 2), Vector2i(bx + badge_w, by - 2), Vector2i(bx - 2, by + badge_h), Vector2i(bx + badge_w, by + badge_h)]:
		lienzo.draw_rect(Rect2(esq.x, esq.y, 2, 2), Color("#FFE394"))
	var txt_pos = Vector2(bx + pad_x, by + pad_y + roundi(fuente.get_ascent(tam_txt)))
	lienzo.draw_string_outline(fuente, txt_pos, cadena, HORIZONTAL_ALIGNMENT_LEFT, -1, tam_txt, 2, CONTORNO)
	lienzo.draw_string(fuente, txt_pos, cadena, HORIZONTAL_ALIGNMENT_LEFT, -1, tam_txt, DORADO)
