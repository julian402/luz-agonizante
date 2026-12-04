// Shader procedural pixel-masonry por bioma en espacio mundial para bloques y plataformas.
// Compatible con GL Compatibility; evita texturas estiradas en mallas escaladas y armoniza
// el cel-shading de 3 bandas con materiales/toon.gdshader.
shader_type spatial;
render_mode cull_back, specular_disabled;

uniform vec4 color_base : source_color = vec4(0.106, 0.118, 0.196, 1.0);
uniform vec4 color_sombra : source_color = vec4(0.051, 0.055, 0.106, 1.0);
uniform vec4 color_tope : source_color = vec4(0.369, 0.392, 0.494, 1.0);
uniform vec4 color_acento : source_color = vec4(0.231, 0.369, 0.259, 1.0);
uniform float emision_acento = 0.0;
uniform float pulso_emision = 0.0;
uniform float escala_pixel = 16.0;
uniform vec4 color_niebla_bioma : source_color = vec4(0.05, 0.05, 0.10, 1.0);
uniform float fuerza_profundidad = 0.55;

varying vec3 v_world_pos;
varying vec3 v_world_norm;
varying vec3 v_local_pos;

float hash21(vec2 p) {
	vec2 q = mod(p, 512.0);
	return fract(sin(dot(q, vec2(127.1, 311.7))) * 43758.5453123);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_local_pos = VERTEX;
}

void fragment() {
	vec2 wp_xy = floor(v_world_pos.xy * escala_pixel) / escala_pixel;
	float wp_z = floor(v_world_pos.z * escala_pixel) / escala_pixel;

	// Selecciona el plano de proyeccion segun la orientacion de la cara para evitar estiramientos en cantos.
	float es_lado = step(0.55, abs(v_world_norm.x));
	float es_tope = step(0.45, v_world_norm.y);
	vec2 plano = mix(vec2(wp_xy.x + wp_z * 0.25, wp_xy.y), vec2(wp_z, wp_xy.y), es_lado);
	plano = mix(plano, vec2(wp_xy.x, wp_z), es_tope);

	vec2 px = floor(plano * escala_pixel + 0.001);

	// Sillares goticos escalonados (12x6 texels por sillar, 1 texel de mortero oscuro).
	float fila = floor(px.y / 6.0);
	float desp_fila = mod(fila, 2.0) * 6.0;
	float col_idx = floor((px.x + desp_fila) / 12.0);
	float lx = mod(px.x + desp_fila, 12.0);
	float ly = mod(px.y, 6.0);

	float junta = clamp(step(lx, 0.5) + step(ly, 0.5), 0.0, 1.0);
	float h_sillar = hash21(vec2(col_idx, fila));
	float h_px = hash21(px);

	// Cara superior caminable (lectura nitida estilo Dead Cells).
	float losa_x = mod(px.x, 8.0);
	float grieta_tope = step(losa_x, 0.5) * step(0.58, hash21(vec2(floor(px.x / 8.0), floor(px.y / 4.0))));
	vec3 col_tope = mix(color_tope.rgb, color_base.rgb, grieta_tope * 0.55);
	col_tope *= 0.92 + h_px * 0.14;
	float borde_frente = smoothstep(0.15, 0.65, v_world_pos.z);
	col_tope = mix(col_tope, min(col_tope * 1.18 + vec3(0.05), vec3(1.0)), borde_frente * 0.45);

	// Caras frontales y laterales: nucleo oscuro con relieve micro-pixel y borde superior bajo el canto.
	vec3 piedra = mix(color_sombra.rgb, color_base.rgb, 0.35 + h_sillar * 0.65);
	piedra *= 0.90 + h_px * 0.18;
	float bisel_sup = step(4.5, ly) * (1.0 - junta);
	float bisel_inf = step(0.5, ly) * step(ly, 1.5) * (1.0 - junta);
	piedra = mix(piedra, color_tope.rgb, bisel_sup * 0.16);
	piedra = mix(piedra, color_sombra.rgb, bisel_inf * 0.35);
	piedra = mix(piedra, color_sombra.rgb * 0.55, junta * 0.85);

	// Franja/rim iluminado justo bajo el canto superior de los bloques y cornisa organica.
	float rim_canto = smoothstep(0.04, 0.44, v_world_norm.y) * (1.0 - es_tope);
	float filo_vista = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim_suave = clamp(rim_canto * 0.85 + smoothstep(0.68, 0.95, filo_vista) * max(0.0, v_world_norm.y + 0.12) * 0.35, 0.0, 1.0);
	piedra = mix(piedra, color_tope.rgb, rim_suave * 0.62);
	float filo_cornisa = step(0.14, rim_canto);
	float pizca_cornisa = step(0.65, hash21(vec2(px.x, 9.0)));
	piedra = mix(piedra, color_tope.rgb, filo_cornisa * 0.30);
	piedra = mix(piedra, color_acento.rgb, filo_cornisa * pizca_cornisa * 0.58);

	// Vetas organicas / grietas de acento (musgo, runas o brasas segun el bioma).
	float macro_veta = hash21(floor(px * 0.25) + vec2(3.0, 11.0));
	float micro_veta = hash21(px + vec2(17.0, 5.0));
	float mask_acento = step(0.86, macro_veta) * step(0.50, micro_veta) * (0.25 + junta * 0.75);
	piedra = mix(piedra, color_acento.rgb, mask_acento * 0.65);
	col_tope = mix(col_tope, color_acento.rgb, mask_acento * 0.30);

	vec3 albedo_final = mix(piedra, col_tope, es_tope);

	// Fusion inferior/interior en muros gruesos para disolver cortes duros rectangulares.
	float fusion_inf = smoothstep(-0.2, -1.6, v_local_pos.y) * step(v_local_pos.y, -0.35) * (1.0 - es_tope);
	vec3 sombra_profunda = mix(color_sombra.rgb, color_niebla_bioma.rgb, 0.45);
	albedo_final = mix(albedo_final, sombra_profunda, fusion_inf * 0.42);

	// Perspectiva aerea en Z: puente tonal continuo hacia las capas parallax.
	float factor_z = smoothstep(-0.15, -1.35, v_world_pos.z);
	albedo_final = mix(albedo_final, color_niebla_bioma.rgb, factor_z * 0.38 * fuerza_profundidad);

	ALBEDO = clamp(albedo_final, 0.0, 1.0);

	float onda = sin(TIME * 2.6 + wp_xy.x * 0.45 + wp_xy.y * 0.35);
	float pulso = mix(1.0, 0.68 + 0.32 * onda, clamp(pulso_emision, 0.0, 1.0));
	EMISSION = color_acento.rgb * mask_acento * emision_acento * pulso;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float banda = step(0.0, ndl) * 0.55 + step(0.45, ndl) * 0.45;
	DIFFUSE_LIGHT += banda * ATTENUATION * LIGHT_COLOR / PI;
}
