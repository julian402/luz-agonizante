// Estilo tipo Dead Cells: luz en bandas (cel-shading), colores saturados y un borde de luz
// del color del personaje. Funciona en el render Compatibility (web).
shader_type spatial;
render_mode cull_back, specular_disabled;

uniform sampler2D textura : source_color, filter_linear_mipmap;
uniform vec4 tinte : source_color = vec4(1.0);
uniform float saturacion = 1.25;
uniform vec4 color_borde : source_color = vec4(1.0, 0.55, 0.2, 1.0);  // luz de contorno
uniform float fuerza_borde = 1.2;
uniform float ancho_borde = 0.55;          // 0 = solo el filo, 1 = casi todo
uniform vec4 sombra : source_color = vec4(0.22, 0.2, 0.42, 1.0);      // color de la parte en sombra
uniform vec4 emision : source_color = vec4(0.0, 0.0, 0.0, 1.0);

void fragment() {
	vec3 c = texture(textura, UV).rgb * tinte.rgb;
	float gris = dot(c, vec3(0.299, 0.587, 0.114));
	c = clamp(mix(vec3(gris), c, saturacion), 0.0, 1.0);
	ALBEDO = c;
	float filo = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = smoothstep(1.0 - ancho_borde, 1.0 - ancho_borde + 0.08, filo);
	// Sombra de color (no negra) para que el cuerpo nunca se pierda en lo oscuro.
	EMISSION = color_borde.rgb * rim * fuerza_borde + c * sombra.rgb * 0.5 + emision.rgb;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	// Tres bandas: sombra, medio tono y luz.
	float banda = step(0.0, ndl) * 0.55 + step(0.45, ndl) * 0.45;
	DIFFUSE_LIGHT += banda * ATTENUATION * LIGHT_COLOR / PI;
}
