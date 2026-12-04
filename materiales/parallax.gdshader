// Fondo parallax 2.5D en capas para compatibility (GL Compatibility).
// Soporta crossfade suave entre biomas (tex_a -> tex_b con mezcla), repeticion horizontal sin costura
// y fundido sutil en bordes superior/inferior con la niebla del bioma.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D tex_a : source_color, filter_nearest, repeat_enable;
uniform sampler2D tex_b : source_color, filter_nearest, repeat_enable;
uniform float mezcla = 0.0;
uniform vec2 desplazamiento = vec2(0.0);
uniform vec2 escala_uv = vec2(1.0);
uniform vec4 tinte : source_color = vec4(1.0);
uniform float opacidad = 1.0;
uniform vec4 color_niebla_base : source_color = vec4(0.04, 0.04, 0.08, 1.0);
uniform float fuerza_niebla_abajo = 0.0;

void fragment() {
	vec2 uv = UV * escala_uv + desplazamiento;
	uv.y = clamp(uv.y, 0.002, 0.998);
	vec4 ca = texture(tex_a, uv);
	vec4 cb = texture(tex_b, uv);
	vec4 c = mix(ca, cb, clamp(mezcla, 0.0, 1.0));
	vec3 col = c.rgb * tinte.rgb;
	float es_capa_base = step(0.001, fuerza_niebla_abajo);
	float factor_niebla = clamp(
		smoothstep(0.68, 1.0, UV.y) * fuerza_niebla_abajo +
		0.10 * smoothstep(0.16, 0.0, UV.y) * es_capa_base,
		0.0,
		1.0
	);
	ALBEDO = mix(col, color_niebla_base.rgb, factor_niebla);
	ALPHA = c.a * tinte.a * opacidad;
}
