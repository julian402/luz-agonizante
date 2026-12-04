class_name UiPixel
extends RefCounted

# Helpers compartidos de estilo pixel-art para UI (fuente bitmap, marcos 9-slice, botones, barras e iconos).

const RUTA_FUENTE := "res://Assets/UI/pixel_font.fnt"
const RUTA_BASE := "res://Assets/UI/"
const COLOR_CONTORNO := Color(0.04, 0.03, 0.07, 1.0)
const COLOR_SOMBRA := Color(0.04, 0.03, 0.07, 0.85)
const COLOR_TEXTO_NORMAL := Color("#ECE8DF")
const COLOR_TEXTO_HOVER := Color("#FFE394")
const COLOR_TEXTO_PRESSED := Color("#F2C14E")

static var _fuente_cache: Font = null
static var _tex_cache: Dictionary = {}
static var _panel_cache: Dictionary = {}
static var _boton_cache: Dictionary = {}
static var _barra_fondo_cache: StyleBoxTexture = null
static var _barra_relleno_cache: Dictionary = {}


static func fuente() -> Font:
	if _fuente_cache == null:
		var cargada = ResourceLoader.load(RUTA_FUENTE)
		if cargada is Font:
			_fuente_cache = cargada
		else:
			_fuente_cache = ThemeDB.fallback_font
	return _fuente_cache


static func tex(nombre: String) -> Texture2D:
	var clave := nombre.strip_edges()
	if clave.is_empty():
		return null
	if _tex_cache.has(clave):
		return _tex_cache[clave]
	var ruta := clave
	if not ruta.begins_with("res://"):
		if not ruta.ends_with(".png"):
			ruta += ".png"
		ruta = RUTA_BASE + ruta
	var t = ResourceLoader.load(ruta)
	if t is Texture2D:
		_tex_cache[clave] = t
		return t
	return null


static func panel(tipo: String = "piedra", margen: int = 12) -> StyleBoxTexture:
	var tipo_norm := tipo if tipo in ["piedra", "oro", "jefe"] else "piedra"
	var clave := "%s_%d" % [tipo_norm, margen]
	if _panel_cache.has(clave):
		return _panel_cache[clave]
	var sb := StyleBoxTexture.new()
	sb.texture = tex("panel_" + tipo_norm)
	sb.texture_margin_left = 8
	sb.texture_margin_top = 8
	sb.texture_margin_right = 8
	sb.texture_margin_bottom = 8
	sb.content_margin_left = margen
	sb.content_margin_top = margen
	sb.content_margin_right = margen
	sb.content_margin_bottom = margen
	_panel_cache[clave] = sb
	return sb


static func boton_estilo(estado: String) -> StyleBoxTexture:
	var est := estado if estado in ["normal", "hover", "pressed"] else "normal"
	if _boton_cache.has(est):
		return _boton_cache[est]
	var sb := StyleBoxTexture.new()
	sb.texture = tex("btn_" + est)
	sb.texture_margin_left = 8
	sb.texture_margin_top = 8
	sb.texture_margin_right = 8
	sb.texture_margin_bottom = 8
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	_boton_cache[est] = sb
	return sb


static func barra_fondo() -> StyleBoxTexture:
	if _barra_fondo_cache == null:
		var sb := StyleBoxTexture.new()
		sb.texture = tex("barra_marco")
		sb.texture_margin_left = 8
		sb.texture_margin_top = 8
		sb.texture_margin_right = 8
		sb.texture_margin_bottom = 8
		_barra_fondo_cache = sb
	return _barra_fondo_cache


static func barra_relleno(color: Color) -> StyleBoxTexture:
	var clave := color.to_html(true)
	if _barra_relleno_cache.has(clave):
		return _barra_relleno_cache[clave]
	var sb := StyleBoxTexture.new()
	sb.texture = tex("barra_relleno")
	sb.modulate_color = color
	sb.texture_margin_left = 6
	sb.texture_margin_top = 6
	sb.texture_margin_right = 6
	sb.texture_margin_bottom = 6
	_barra_relleno_cache[clave] = sb
	return sb


static func separador(dorado: bool = true) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = tex("separador_oro" if dorado else "separador_piedra")
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.custom_minimum_size = Vector2(0, 8)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


static func estilizar_label(label: Label, tam: int, color: Color, sombra: bool = true) -> void:
	if label == null:
		return
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	label.add_theme_font_override("font", fuente())
	label.add_theme_font_size_override("font_size", tam)
	label.add_theme_color_override("font_color", color)
	if sombra:
		label.add_theme_color_override("font_outline_color", COLOR_CONTORNO)
		label.add_theme_constant_override("outline_size", maxi(2, tam / 6))
		label.add_theme_color_override("font_shadow_color", COLOR_SOMBRA)
		label.add_theme_constant_override("shadow_offset_x", 2)
		label.add_theme_constant_override("shadow_offset_y", 2)
	else:
		label.add_theme_constant_override("outline_size", 0)
		label.add_theme_constant_override("shadow_offset_x", 0)
		label.add_theme_constant_override("shadow_offset_y", 0)


static func crear_boton(texto: String, tam: int = 20) -> Button:
	var b := Button.new()
	b.text = texto
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.add_theme_font_override("font", fuente())
	b.add_theme_font_size_override("font_size", tam)
	b.add_theme_stylebox_override("normal", boton_estilo("normal"))
	b.add_theme_stylebox_override("hover", boton_estilo("hover"))
	b.add_theme_stylebox_override("focus", boton_estilo("hover"))
	b.add_theme_stylebox_override("pressed", boton_estilo("pressed"))
	b.add_theme_stylebox_override("hover_pressed", boton_estilo("pressed"))
	# Texto claro en estado hover/pressed para mantener alto contraste sobre los marcos #2B2018 / #1A120C.
	b.add_theme_color_override("font_color", COLOR_TEXTO_NORMAL)
	b.add_theme_color_override("font_hover_color", COLOR_TEXTO_HOVER)
	b.add_theme_color_override("font_focus_color", COLOR_TEXTO_HOVER)
	b.add_theme_color_override("font_pressed_color", COLOR_TEXTO_PRESSED)
	b.add_theme_color_override("font_hover_pressed_color", COLOR_TEXTO_PRESSED)
	b.add_theme_color_override("font_outline_color", COLOR_CONTORNO)
	b.add_theme_constant_override("outline_size", maxi(2, tam / 6))
	return b


static func aplicar_pixel(nodo: Node) -> void:
	if nodo == null:
		return
	if nodo is CanvasItem:
		(nodo as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for hijo in nodo.get_children():
		aplicar_pixel(hijo)
