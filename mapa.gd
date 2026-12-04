extends CanvasLayer

# Mapa estilo metroidvania, dibujado en 2D (sin segunda camara: es pesado en web).
# - Al empezar lee los pisos y paredes del nivel (sus CollisionShape3D) como rectangulos.
# - El mundo se divide en celdas de 6 x 6 m; se descubren la celda de Ceniza y sus vecinas.
# - La etapa actual (y las ya pasadas) se ven en tenue aunque no se hayan recorrido: asi se sabe por donde ir.
# - Minimapa arriba a la derecha con una flecha al objetivo; con M el mapa completo (pausa el juego).
# - Iconos: Ceniza (TU), objetivo, salidas (sellos), antorchas, llaves, boveda y jefe.

@export var celda = 6.0
@export var tamano_mini = Vector2(240, 150)
@export var escala_mini = 4.0          # pixeles por metro en el minimapa
const MURO = Color("#5A5A72")
const AIRE_TENUE = Color(0.22, 0.17, 0.36, 0.4)   # pasillos que se conocen pero no se recorrieron
const FINO = 1.5                                   # metros de cada cuadrito de pasillo tenue
const TABLA = Color("#9A9AB4")
const DORADO = Color("#F2C14E")
const ROJO = Color("#E8433A")
const VERDE = Color("#7BD389")
const MORADO = Color(0.7, 0.5, 1.0)
const CIAN_PORTAL = Color("#5EEAD4")
const CONTORNO = Color("#0B0912")
const FONDO = Color(0.03, 0.02, 0.05, 0.92)
const NIEBLA = Color(0.22, 0.17, 0.36, 0.85)   # celdas recorridas (el aire por donde se camina)
# Donde va el nombre de cada etapa en el mapa grande (metros).
const ANCLAS = [Vector2(30.7, 6), Vector2(112.6, 15), Vector2(207.4, 6), Vector2(186.9, -23)]

var rects = []          # [Rect2 en metros, es_tabla]
var vistas = {}         # Vector2i -> true
var piezas = []         # lo que se dibuja: [Rect2, color], se rehace al descubrir algo
var antorchas = []      # posiciones (Vector2)
var portales = []       # posiciones (Vector2)
var boveda = null       # Vector2 o null
var mundo = Rect2()     # lo que ocupa todo el nivel
var aire = []           # cuadritos de FINO m donde se puede caminar (Vector2i)
var jugador = null
var etapas = null
var etapa_vista = -1    # con que etapa se armaron las piezas
var abierto = false
var tiempo = 0.0
var _ultima_pos_mapa = Vector3(INF, INF, INF)
var _reloj_mini = 0.0
var fuente: Font = null
var panel_oro: StyleBoxTexture = null
var panel_oro_caja: StyleBoxTexture = null
var panel_piedra: StyleBoxTexture = null
var iconos_tex: Dictionary = {}
@onready var lienzo = Control.new()


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 5
	add_to_group("mapa")
	fuente = UiPixel.fuente()
	panel_oro = UiPixel.panel("oro", 0)
	panel_oro_caja = UiPixel.panel("oro", 6)
	panel_piedra = UiPixel.panel("piedra", 6)
	iconos_tex = {
		"tu": UiPixel.tex("ico_ceniza"),
		"antorcha": UiPixel.tex("ico_antorcha"),
		"llave": UiPixel.tex("ico_llave"),
		"sello": UiPixel.tex("ico_sello"),
		"enemigo": UiPixel.tex("ico_craneo"),
		"jefe": UiPixel.tex("ico_jefe"),
		"boveda": UiPixel.tex("ico_cofre"),
	}
	lienzo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lienzo.set_anchors_preset(Control.PRESET_FULL_RECT)
	lienzo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lienzo.draw.connect(_dibujar)
	add_child(lienzo)
	jugador = get_tree().get_first_node_in_group("jugador")
	# Espera un cuadro: el nivel termina de ponerse en su lugar.
	await get_tree().process_frame
	leer_nivel()


func leer_nivel():
	var nivel = get_tree().current_scene.get_node_or_null("Nivel")
	if nivel == null:
		nivel = get_tree().current_scene
	var primero = true
	for cs in nivel.find_children("*", "CollisionShape3D", true, false):
		var cuerpo = cs.get_parent()
		if not cuerpo is StaticBody3D or cs.shape == null or cs.disabled or cuerpo.is_in_group("sellos"):
			continue
		var caja: AABB
		if cs.shape is BoxShape3D:
			caja = AABB(-cs.shape.size * 0.5, cs.shape.size)
		else:
			caja = cs.shape.get_debug_mesh().get_aabb()
		caja = cs.global_transform * caja
		var r = Rect2(caja.position.x, caja.position.y, caja.size.x, caja.size.y)
		if r.size.x < 0.05 or r.size.y < 0.05:
			continue
		var es_tabla = cuerpo.collision_layer == 2
		rects.append([r, es_tabla])
		mundo = r if primero else mundo.merge(r)
		primero = false
	for a in get_tree().get_nodes_in_group("antorchas"):
		if nivel.is_ancestor_of(a):
			antorchas.append(Vector2(a.global_position.x, a.global_position.y))
	# Donde hay aire (no roca): asi la parte no recorrida se dibuja como pasillos y no como bloques.
	var macizos = rects.filter(func(par): return not par[1]).map(func(par): return par[0])
	for fx in range(floori(mundo.position.x / FINO), ceili(mundo.end.x / FINO)):
		for fy in range(floori(mundo.position.y / FINO), ceili(mundo.end.y / FINO)):
			var centro = Vector2((fx + 0.5) * FINO, (fy + 0.5) * FINO)
			var libre = true
			for m in macizos:
				if m.has_point(centro):
					libre = false
					break
			if libre:
				aire.append(Vector2i(fx, fy))
	var cofre = nivel.find_child("CofreBoveda", true, false)
	if cofre != null:
		boveda = Vector2(cofre.global_position.x, cofre.global_position.y)
	_recolectar_portales()
	if etapas == null:
		etapas = get_tree().get_first_node_in_group("etapas")
	if not vistas.is_empty() or (etapas != null):
		rehacer_piezas()
	print("mapa: ", rects.size(), " piezas de nivel, ", antorchas.size(), " antorchas")


func _recolectar_portales():
	portales.clear()
	for p in get_tree().get_nodes_in_group("portales"):
		if is_instance_valid(p):
			portales.append(Vector2(p.global_position.x, p.global_position.y))


func _process(delta):
	tiempo += delta
	if etapas == null:
		etapas = get_tree().get_first_node_in_group("etapas")
	if get_tree().get_node_count_in_group("portales") != portales.size():
		_recolectar_portales()
	if Input.is_action_just_pressed("mapa"):
		alternar()
	var rehacer = false
	if etapas != null and etapas.actual != etapa_vista:
		etapa_vista = etapas.actual
		rehacer = true
	var pos_actual = Vector3.ZERO
	var tiene_jugador = jugador != null and is_instance_valid(jugador)
	if tiene_jugador:
		pos_actual = jugador.global_position
		var c = celda_de(pos_actual)
		if not vistas.has(c):
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					vistas[c + Vector2i(dx, dy)] = true
			rehacer = true
	if rehacer and not rects.is_empty():
		rehacer_piezas()
	var movio = tiene_jugador and pos_actual.distance_squared_to(_ultima_pos_mapa) > 0.0225
	_reloj_mini += delta
	if abierto or rehacer or movio or _reloj_mini >= 0.055:
		_reloj_mini = 0.0
		if tiene_jugador:
			_ultima_pos_mapa = pos_actual
		lienzo.queue_redraw()


func alternar():
	var partida = get_tree().get_first_node_in_group("partida")
	if partida != null and partida.estado != 0:   # la partida ya termino
		return
	if get_tree().paused and not abierto:   # otra cosa pauso (una cinematica)
		return
	abierto = not abierto
	get_tree().paused = abierto
	Sonido.atenuar_musica(abierto)
	Sonido.tocar("ui_confirmar" if abierto else "ui_cancelar", -4.0, 0.03)
	# El HUD y el panel de la etapa se esconden mientras se mira el mapa.
	var hud = get_tree().get_first_node_in_group("hud")
	if hud != null:
		hud.visible = not abierto
	if etapas != null:
		etapas.caja_objetivo.visible = not abierto
	lienzo.queue_redraw()


func celda_de(p):
	return Vector2i(floori(p.x / celda), floori(p.y / celda))


func visto(p):
	return vistas.has(celda_de(p))


# Celda conocida: recorrida, o de una etapa ya abierta (la actual o una pasada).
func conocida(c):
	if vistas.has(c):
		return true
	if etapas == null:
		return false
	var centro = Vector3((c.x + 0.5) * celda, (c.y + 0.5) * celda, 0)
	return etapas.etapa_de(centro) <= etapas.actual


# Lo recorrido: celdas con niebla y paredes claras. Lo conocido sin recorrer: solo los pasillos en tenue.
func rehacer_piezas():
	piezas.clear()
	for f in aire:
		var centro = Vector2((f.x + 0.5) * FINO, (f.y + 0.5) * FINO)
		var c = celda_de(centro)
		if not vistas.has(c) and conocida(c):
			piezas.append([Rect2(f.x * FINO, f.y * FINO, FINO, FINO), AIRE_TENUE])
	for c in vistas:
		piezas.append([Rect2(c.x * celda, c.y * celda, celda, celda), NIEBLA])
	for par in rects:
		var r = par[0]
		var c0 = celda_de(r.position)
		var c1 = celda_de(r.end - Vector2(0.001, 0.001))
		for cx in range(c0.x, c1.x + 1):
			for cy in range(c0.y, c1.y + 1):
				var c = Vector2i(cx, cy)
				if not vistas.has(c):
					continue
				var color = TABLA if par[1] else MURO
				var corte = r.intersection(Rect2(cx * celda, cy * celda, celda, celda))
				if corte.has_area():
					piezas.append([corte, color])


func _dibujar():
	var pantalla = lienzo.size
	if abierto:
		_dibujar_completo(pantalla)
	else:
		_dibujar_mini(pantalla)


func _rect_int(r: Rect2) -> Rect2:
	var x0 = floori(r.position.x)
	var y0 = floori(r.position.y)
	var x1 = ceili(r.end.x)
	var y1 = ceili(r.end.y)
	return Rect2(x0, y0, maxi(1, x1 - x0), maxi(1, y1 - y0))


func _dibujar_mini(pantalla):
	var caja = Rect2(floori(pantalla.x - tamano_mini.x - 20.0), 20, roundi(tamano_mini.x), roundi(tamano_mini.y))
	lienzo.draw_style_box(panel_oro, caja.grow(6))
	lienzo.draw_rect(caja, FONDO)
	if jugador == null:
		return
	var centro = Vector2(jugador.global_position.x, jugador.global_position.y)
	var a_pantalla = func(p): return caja.get_center() + Vector2(p.x - centro.x, -(p.y - centro.y)) * escala_mini
	for pieza in piezas:
		var r = pieza[0]
		var esq = a_pantalla.call(Vector2(r.position.x, r.end.y))
		var rr = _rect_int(Rect2(esq, r.size * escala_mini)).intersection(caja)
		if rr.has_area():
			lienzo.draw_rect(rr, pieza[1])
	_iconos(a_pantalla, caja.grow(-4), 1.0, false)
	# Flecha pixelada al objetivo si queda fuera del minimapa.
	var obj = _objetivo()
	if obj != null:
		var p = a_pantalla.call(obj)
		if not caja.grow(-8).has_point(p):
			var dir = (p - caja.get_center()).normalized()
			var borde = _al_borde(caja.grow(-14), caja.get_center(), dir)
			_flecha(borde, dir, DORADO.lerp(Color.WHITE, 0.3 + 0.3 * sin(tiempo * 6.0)))
	var tx = roundi(caja.position.x + 6)
	var ty = roundi(caja.end.y - 22)
	lienzo.draw_rect(Rect2(tx - 2, ty - 2, 68, 20), CONTORNO)
	lienzo.draw_rect(Rect2(tx, ty, 64, 16), Color("#564D78"))
	lienzo.draw_rect(Rect2(tx + 2, ty + 2, 60, 12), Color(0.05, 0.04, 0.08, 0.92))
	var pos_m = Vector2(tx + 4, ty + 12)
	lienzo.draw_string_outline(fuente, pos_m, "M: MAPA", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 2, CONTORNO)
	lienzo.draw_string(fuente, pos_m, "M: MAPA", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ECE8DF"))


func _dibujar_completo(pantalla):
	lienzo.draw_rect(Rect2(0, 0, ceili(pantalla.x), ceili(pantalla.y)), Color(0.02, 0.01, 0.04, 1.0))
	var margen = Vector2(50, 120)
	var area = Rect2(margen, pantalla - margen * 2)
	var escala = minf(area.size.x / maxf(mundo.size.x, 1.0), area.size.y / maxf(mundo.size.y, 1.0))
	var desfase = area.position + (area.size - mundo.size * escala) * 0.5
	var a_pantalla = func(p): return desfase + Vector2(p.x - mundo.position.x, mundo.end.y - p.y) * escala
	for pieza in piezas:
		var r = pieza[0]
		var esq = a_pantalla.call(Vector2(r.position.x, r.end.y))
		lienzo.draw_rect(_rect_int(Rect2(esq, r.size * escala)), pieza[1])
	_nombres_etapas(a_pantalla)
	_iconos(a_pantalla, Rect2(Vector2.ZERO, pantalla), 1.5, true)
	# Encabezado: titulo, etapa y objetivo.
	var pw = roundi(pantalla.x)
	lienzo.draw_string_outline(fuente, Vector2(0, 46), "MAPA DE LAS RUINAS", HORIZONTAL_ALIGNMENT_CENTER, pw, 30, 5, CONTORNO)
	lienzo.draw_string(fuente, Vector2(0, 46), "MAPA DE LAS RUINAS", HORIZONTAL_ALIGNMENT_CENTER, pw, 30, DORADO)
	if etapas != null:
		var linea = etapas.panel_etapa.text + "     " + etapas.panel_objetivo.text
		lienzo.draw_string_outline(fuente, Vector2(0, 82), linea, HORIZONTAL_ALIGNMENT_CENTER, pw, 18, 3, CONTORNO)
		lienzo.draw_string(fuente, Vector2(0, 82), linea, HORIZONTAL_ALIGNMENT_CENTER, pw, 18, Color("#ECE8DF"))
	_leyenda(pantalla)


# Nombre de cada etapa con su estado: completada, actual o bloqueada.
func _nombres_etapas(a_pantalla):
	if etapas == null:
		return
	for i in etapas.ETAPAS.size():
		var e = etapas.ETAPAS[i]
		var estado = "BLOQUEADA"
		var color = Color(0.6, 0.6, 0.65)
		if i < etapas.actual or (i == etapas.actual and etapas.hecho):
			estado = "COMPLETADA"
			color = VERDE
		elif i == etapas.actual:
			estado = "ESTÁS AQUÍ"
			color = DORADO
		var p = a_pantalla.call(ANCLAS[i])
		var t1 = str(i + 1) + ". " + e["nombre"]
		var ancho = roundi(maxf(fuente.get_string_size(t1, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x, fuente.get_string_size(estado, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)) + 24
		var caja = Rect2(roundi(p.x - ancho * 0.5), roundi(p.y - 22), ancho, 44)
		lienzo.draw_style_box(panel_oro_caja if i == etapas.actual else panel_piedra, caja)
		var pos_t1 = Vector2(caja.position.x, caja.position.y + 18)
		var pos_est = Vector2(caja.position.x, caja.position.y + 35)
		var c_tit = Color("#ECE8DF") if i <= etapas.actual else Color(0.85, 0.85, 0.9, 0.55)
		lienzo.draw_string_outline(fuente, pos_t1, t1, HORIZONTAL_ALIGNMENT_CENTER, ancho, 14, 3, CONTORNO)
		lienzo.draw_string(fuente, pos_t1, t1, HORIZONTAL_ALIGNMENT_CENTER, ancho, 14, c_tit)
		lienzo.draw_string_outline(fuente, pos_est, estado, HORIZONTAL_ALIGNMENT_CENTER, ancho, 12, 2, CONTORNO)
		lienzo.draw_string(fuente, pos_est, estado, HORIZONTAL_ALIGNMENT_CENTER, ancho, 12, color)


func _leyenda(pantalla):
	var cosas = [["tu", "Ceniza (tú)"], ["objetivo", "Objetivo"], ["sello", "Salida"], ["antorcha", "Antorcha"], ["llave", "Llave"], ["enemigo", "Enemigo"], ["boveda", "Bóveda"], ["jefe", "Sombra Madre"]]
	var tam = 14
	var anchos: Array[int] = []
	var total = 0
	for c in cosas:
		var w = 24 + ceili(fuente.get_string_size(c[1], HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x) + 18
		anchos.append(w)
		total += w
	var x = roundi((pantalla.x - float(total)) * 0.5)
	var y = roundi(pantalla.y - 54)
	var caja_ley = Rect2(x - 16, y - 20, total + 24, 40)
	lienzo.draw_style_box(panel_piedra, caja_ley)
	var cx = x
	for i in cosas.size():
		_icono(cosas[i][0], Vector2(cx + 8, y), 1.0)
		var pos_txt = Vector2(cx + 22, y + 5)
		lienzo.draw_string_outline(fuente, pos_txt, cosas[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 2, CONTORNO)
		lienzo.draw_string(fuente, pos_txt, cosas[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color("#ECE8DF"))
		cx += anchos[i]
	var vistas_pct = mini(100, roundi(100.0 * vistas.size() / maxi(1, int(ceil(mundo.size.x / celda) * ceil(mundo.size.y / celda)))))
	var pie = "Explorado: %d%%      M: volver al juego" % vistas_pct
	var pos_pie = Vector2(0, roundi(pantalla.y - 12))
	lienzo.draw_string_outline(fuente, pos_pie, pie, HORIZONTAL_ALIGNMENT_CENTER, roundi(pantalla.x), 14, 2, CONTORNO)
	lienzo.draw_string(fuente, pos_pie, pie, HORIZONTAL_ALIGNMENT_CENTER, roundi(pantalla.x), 14, Color(0.85, 0.85, 0.9, 0.7))


func _objetivo():
	if etapas == null:
		return null
	var p = etapas.objetivo_pos()
	if p == null:
		return null
	return Vector2(p.x, p.y)


func _iconos(a_pantalla, limite, tam, grande):
	for a in antorchas:
		if visto(a):
			var p = a_pantalla.call(a)
			if limite.has_point(p):
				_icono("antorcha", p, tam)
	if boveda != null and visto(boveda):
		var p = a_pantalla.call(boveda)
		if limite.has_point(p):
			_icono("boveda", p, tam)
	for pt in portales:
		if visto(pt):
			var p = a_pantalla.call(pt)
			if limite.has_point(p):
				_icono("portal", p, tam)
	# Enemigos que faltan, solo en la etapa de "derrota N".
	if etapas != null and etapas.ETAPAS[etapas.actual]["tipo"] == "matar" and not etapas.hecho:
		for e in etapas.enemigos_vivos():
			var p = a_pantalla.call(Vector2(e.global_position.x, e.global_position.y + 1.0))
			if limite.has_point(p):
				_icono("enemigo", p, tam)
	# Salidas: los sellos de la etapa actual siempre; los demas si ya se vieron.
	for s in get_tree().get_nodes_in_group("sellos"):
		if not is_instance_valid(s) or s.abierto:
			continue
		var sp = Vector2(s.global_position.x, s.global_position.y)
		var de_esta = etapas != null and etapas.sellos[etapas.actual].has(s)
		if not (de_esta or visto(sp)):
			continue
		var med = Vector2(s.caja.x, s.caja.y) * 0.5
		var p0 = a_pantalla.call(Vector2(sp.x - med.x, sp.y + med.y))
		var p1 = a_pantalla.call(Vector2(sp.x + med.x, sp.y - med.y))
		var r = _rect_int(Rect2(p0, (p1 - p0).abs().max(Vector2(4, 4) * tam))).intersection(limite)
		if r.has_area():
			lienzo.draw_rect(r, Color(MORADO, 0.65 + 0.3 * sin(tiempo * 4.0)))
			lienzo.draw_rect(r, CONTORNO, false, 2.0)
			if grande and de_esta:
				_etiqueta(r.get_center() + Vector2(0, -r.size.y * 0.5 - 12), "SALIDA", MORADO)
	for l in get_tree().get_nodes_in_group("llaves"):
		var lp = Vector2(l.global_position.x, l.global_position.y)
		if visto(lp) or (etapas != null and etapas.llave == l):
			var p = a_pantalla.call(lp)
			if limite.has_point(p):
				_icono("llave", p, tam)
	for m in get_tree().get_nodes_in_group("meta"):
		var mp = Vector2(m.global_position.x, m.global_position.y + 1.5)
		if visto(mp) or (etapas != null and etapas.actual == etapas.ETAPAS.size() - 1):
			var p = a_pantalla.call(mp)
			if limite.has_point(p):
				_icono("jefe", p, tam)
	# Objetivo: anillo cuadrado pixelado que late.
	var obj = _objetivo()
	if obj != null:
		var p = a_pantalla.call(obj)
		if limite.has_point(p):
			_icono("objetivo", p, tam)
			if grande:
				_etiqueta(p + Vector2(0, -24 * tam), "OBJETIVO", DORADO)
	if jugador != null:
		var p = a_pantalla.call(Vector2(jugador.global_position.x, jugador.global_position.y + 0.9))
		_icono("tu", p, tam)
		if grande:
			_etiqueta(p + Vector2(0, 22 * tam), "TÚ", Color.WHITE)


func _dibujar_tex_icono(tipo: String, p: Vector2, tam: float):
	var t: Texture2D = iconos_tex.get(tipo, null)
	if t == null:
		return
	var lado = roundi(16.0 * tam)
	var x = roundi(p.x - lado * 0.5)
	var y = roundi(p.y - lado * 0.5)
	lienzo.draw_texture_rect(t, Rect2(x, y, lado, lado), false)


func _icono(tipo, p, tam):
	match tipo:
		"tu":
			var late = 1.0 + 0.2 * sin(tiempo * 6.0)
			var rp = roundi(9.0 * tam * late)
			lienzo.draw_rect(_rect_int(Rect2(roundi(p.x) - rp, roundi(p.y) - rp, rp * 2, rp * 2)), Color(1, 1, 1, 0.45), false, 2.0)
			_dibujar_tex_icono("tu", p, tam)
		"objetivo":
			var f = fmod(tiempo, 1.0)
			var r_base = roundi(7.0 * tam)
			var r_exp = roundi((7.0 + 9.0 * f) * tam)
			var cx = roundi(p.x)
			var cy = roundi(p.y)
			lienzo.draw_rect(_rect_int(Rect2(cx - r_exp, cy - r_exp, r_exp * 2, r_exp * 2)), Color(DORADO, 1.0 - f), false, 2.0)
			lienzo.draw_rect(_rect_int(Rect2(cx - r_base, cy - r_base, r_base * 2, r_base * 2)), DORADO, false, 2.0)
		"portal":
			var b := roundi(2.0 * tam)
			var cx := roundi(p.x)
			var cy := roundi(p.y)
			lienzo.draw_rect(Rect2(cx - 3 * b, cy - b, 6 * b, 2 * b), CONTORNO)
			lienzo.draw_rect(Rect2(cx - 2 * b, cy - 2 * b, 4 * b, 4 * b), CONTORNO)
			lienzo.draw_rect(Rect2(cx - b, cy - 3 * b, 2 * b, 6 * b), CONTORNO)
			lienzo.draw_rect(Rect2(cx - 2 * b, cy - b, 4 * b, 2 * b), CIAN_PORTAL)
			lienzo.draw_rect(Rect2(cx - b, cy - 2 * b, 2 * b, 4 * b), CIAN_PORTAL)
		_:
			_dibujar_tex_icono(tipo, p, tam)


func _etiqueta(p, texto, color):
	var w = roundi(fuente.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x) + 14
	var bx = roundi(p.x - w * 0.5)
	var by = roundi(p.y - 10)
	lienzo.draw_rect(Rect2(bx - 2, by - 2, w + 4, 24), CONTORNO)
	lienzo.draw_rect(Rect2(bx, by, w, 20), Color(color, 0.9))
	lienzo.draw_rect(Rect2(bx + 2, by + 2, w - 4, 16), Color(0.05, 0.04, 0.08, 0.92))
	var pos_t = Vector2(bx, by + 14)
	lienzo.draw_string_outline(fuente, pos_t, texto, HORIZONTAL_ALIGNMENT_CENTER, w, 12, 2, CONTORNO)
	lienzo.draw_string(fuente, pos_t, texto, HORIZONTAL_ALIGNMENT_CENTER, w, 12, color)


func _al_borde(caja, centro, dir):
	var tx = INF
	var ty = INF
	if absf(dir.x) > 0.001:
		tx = (caja.size.x * 0.5) / absf(dir.x)
	if absf(dir.y) > 0.001:
		ty = (caja.size.y * 0.5) / absf(dir.y)
	return centro + dir * minf(tx, ty)


func _flecha(p, dir, color):
	var lado = Vector2(-dir.y, dir.x)
	var pts: Array[Vector2i] = []
	for k in 4:
		var base = p - dir * (float(k) * 2.5)
		if k == 0:
			pts.append(Vector2i(roundi(base.x), roundi(base.y)))
		else:
			var p1 = base + lado * (float(k) * 2.3)
			var p2 = base - lado * (float(k) * 2.3)
			pts.append(Vector2i(roundi(p1.x), roundi(p1.y)))
			pts.append(Vector2i(roundi(p2.x), roundi(p2.y)))
	for pt in pts:
		lienzo.draw_rect(Rect2(pt.x - 2, pt.y - 2, 6, 6), CONTORNO)
	for pt in pts:
		lienzo.draw_rect(Rect2(pt.x, pt.y, 2, 2), color)
