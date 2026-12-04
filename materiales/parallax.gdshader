// Fondo parallax 2.5D en capas para compatibility (GL Compatibility).
// Soporta crossfade suave entre biomas (tex_a -> tex_b con mezcla) y repeticion horizontal sin costura.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D tex_a : source_color, filter_nearest, repeat_enable;
uniform sampler2D tex_b : source_color, filter_nearest, repeat_enable;
uniform float mezcla = 0.0;
uniform vec2 desplazamiento = vec2(0.0);
uniform vec2 escala_uv = vec2(1.0);
uniform vec4 tinte : source_color = vec4(1.0);
uniform float opacidad = 1.0;

void fragment() {
	vec2 uv = UV * escala_uv + desplazamiento;
	uv.y = clamp(uv.y, 0.002, 0.998);
	vec4 ca = texture(tex_a, uv);
	vec4 cb = texture(tex_b, uv);
	vec4 c = mix(ca, cb, clamp(mezcla, 0.0, 1.0));
	ALBEDO = c.rgb * tinte.rgb;
	ALPHA = c.a * tinte.a * opacidad;
}
