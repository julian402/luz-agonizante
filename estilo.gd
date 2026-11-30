class_name Estilo
extends RefCounted

# Estilo visual de los personajes, inspirado en Dead Cells: luz en bandas, colores saturados,
# un borde de luz del color de cada uno y un contorno oscuro. Asi se leen como siluetas claras
# encima del fondo oscuro. Se llama una vez en _ready() con el modelo.

const TOON = preload("res://materiales/toon.gdshader")
const CONTORNO = preload("res://materiales/contorno.gdshader")


# modelo: el nodo del .glb. color_borde: la luz del contorno (el color del personaje).
# tinte: multiplica la textura. textura: si se da, reemplaza la del modelo.
# saltar: superficies que no se tocan (devuelve true), p. ej. los ojos que brillan.
static func aplicar(modelo, color_borde, tinte = Color.WHITE, grosor = 0.022, textura = null, saltar = null, fuerza_borde = 1.2):
	var contorno = ShaderMaterial.new()
	contorno.shader = CONTORNO
	contorno.set_shader_parameter("grosor", grosor)
	contorno.set_shader_parameter("color", Color(0.03, 0.02, 0.06).lerp(color_borde, 0.12))
	var hechos = {}   # un material por textura (no uno por malla)
	for mi in modelo.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for i in mi.mesh.get_surface_count():
			var mat = mi.get_surface_override_material(i)
			if mat == null:
				mat = mi.mesh.surface_get_material(i)
			if saltar != null and saltar.call(mat):
				continue
			var tex = textura
			if tex == null and mat is BaseMaterial3D:
				tex = mat.albedo_texture
			var clave = str(tex) + (str(mat.albedo_color) if tex == null and mat is BaseMaterial3D else "")
			if not hechos.has(clave):
				var m = ShaderMaterial.new()
				m.shader = TOON
				if tex != null:
					m.set_shader_parameter("textura", tex)
				var t = tinte
				if tex == null and mat is BaseMaterial3D:
					t = mat.albedo_color * tinte
					m.set_shader_parameter("textura", _blanca())
				m.set_shader_parameter("tinte", t)
				m.set_shader_parameter("color_borde", color_borde)
				m.set_shader_parameter("fuerza_borde", fuerza_borde)
				m.next_pass = contorno
				hechos[clave] = m
			mi.set_surface_override_material(i, hechos[clave])


static var _tex_blanca = null


static func _blanca():
	if _tex_blanca == null:
		var img = Image.create(2, 2, false, Image.FORMAT_RGB8)
		img.fill(Color.WHITE)
		_tex_blanca = ImageTexture.create_from_image(img)
	return _tex_blanca
